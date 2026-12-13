# AI weather assessment: training and evaluation

This document describes the AI component of the trip weather feature (Issue #10): what it does, how it was trained and
evaluated, what the results show and what they do not show. Every number below comes from the saved training and
evaluation files listed under [Reproducibility](#reproducibility); nothing here was re-run for this document.

## 1. Purpose

For a trip and date, the backend sends the hourly forecast of the trip (Open-Meteo) to a local AI service
([ml/marine_ai_service.py](../ml/marine_ai_service.py)), which returns:

- a **risk level**: `LOWER_RISK`, `CAUTION`, `HIGH_RISK` or `UNKNOWN`, from a fine-tuned classifier;
- a short **recommendation** in Arabic or English that explains the forecast to passengers.

The assessment is decision support only. It never changes, cancels or blocks a booking, it is not an official
warning, and "lower risk" does not mean safe. If the forecast is incomplete or the AI service is unavailable, the risk
is `UNKNOWN` and the forecast is still shown. There is no rule-based fallback in the application.

## 2. Model choice

- **Base model: Qwen3-8B** (`Qwen/Qwen3-8B`), loaded in 4-bit. No written comparison with other base models exists,
  so this document does not claim that Qwen3-8B was the best choice. What the records do show: the model was
  already in the local Hugging Face cache when the experiments started, it runs on the team's single 16 GB GPU in
  4-bit form (section 9), and the same loaded model also writes the bilingual recommendation.
- **QLoRA fine-tuning**: the base model is quantized to 4-bit (NF4) and only a small LoRA adapter is trained
  (rank 16, alpha 32, dropout 0.05, all attention and MLP projections; 1 epoch, learning rate 1e-4 with cosine
  schedule and 3% warm-up, effective batch 16, loss on the answer token only, seed 20261204). This makes training and
  inference possible on one consumer GPU, and lets the service switch the adapter off to reuse the same model for the
  recommendation instead of loading a second model.
- **Why fine-tune instead of prompting**: on the 2025 test year (labels v1, 2,904 windows) the untuned model scored
  accuracy 0.194; with the written labelling rules in its prompt, 0.628 (macro-F1 0.610, HIGH_RISK recall 0.621);
  after fine-tuning (adapter v1), 0.977 (macro-F1 0.954, HIGH_RISK recall 0.889). Always answering `LOWER_RISK`
  scores 0.750 accuracy but finds no HIGH_RISK window.

## 3. Data and labels

**Weather data.** Hourly Open-Meteo archive data for 2020–2025, plus January–November 2026 from the same models for the
v2 training and sealed sets, for the two weather-zone reference points
(Red Sea Marina, North Obhur, and South Corniche, Jeddah): ECMWF IFS wind, gusts and rain, and Météo-France MFWAM
wave height (ERA5-Ocean only for early training windows where MFWAM has no data). These are the same forecast models
the application requests at inference. All values are model output for a grid cell 1.5–7 km from the marina, not
observations.

**Unit.** A 4-hour window in Saudi time (06–10, 10–14, 14–18 or 18–22) with four hourly rows of wind, gust,
significant wave height and rain. The model sees only these values, never the label, the criteria or the data source.

**Labels.** Labels are **provisional and derived from fixed thresholds** taken from published marine scales (labelling
protocol `scale_derived_v2_no_visibility`). No label has been reviewed by a person. "Frequent" means at least 2 of
the 4 hours.

| Label | Criterion (any one) | Source |
|---|---|---|
| HIGH_RISK | Sustained wind ≥ 20 kt (37.04 km/h), frequent | NWS Instruction 10-315 (2025), Small Craft Advisory |
| HIGH_RISK | Gusts ≥ 25 kt (46.3 km/h), frequent | NWS WFO Guam, Small Craft Advisory brochure |
| HIGH_RISK | Significant wave height ≥ 4 ft (1.22 m), any hour | NWS Instruction 10-315, Small Craft Advisory |
| CAUTION | Sustained wind ≥ 14 kt (25.9 km/h), frequent | NWS Melbourne, "Small Craft To Exercise Caution" |
| CAUTION | Gusts ≥ 20 kt (37.04 km/h), frequent | NWS Instruction 10-315 national bound |
| CAUTION | Wave height ≥ 1.0 m, any hour | Met Office Beaufort scale, force 4 |
| CAUTION | Rain > 2.5 mm in an hour | AMS Glossary of Meteorology, moderate rain |
| UNKNOWN | Wind, gust or wave height missing in any hour, and no HIGH_RISK criterion met | — |
| LOWER_RISK | All inputs present and no criterion met | — |

HIGH_RISK takes precedence, then UNKNOWN, then CAUTION. The first protocol version also had a visibility criterion; it
was removed in v2 because the forecast model's visibility showed no skill against observations at Jeddah airport
(OEJN METAR), so visibility is not a model input. The source documents (NWS, Met Office, AMS, accessed 2026-12-04) are
listed in the protocol file.

**Training set v2.** 9,617 examples (7,856 distinct windows): LOWER_RISK 3,300, CAUTION 2,965, HIGH_RISK 2,559 and
UNKNOWN 793. Windows close to a threshold were repeated, so CAUTION and HIGH_RISK are more frequent than in the raw
data, and 1,000 copies with masked values teach `UNKNOWN`.

## 4. Splits and leakage controls

| Split | Period | Use |
|---|---|---|
| Train | 2020–2023, plus 2026-01-08 to 2026-06-23 | Training |
| Validation | 2024 (2,904 windows + 300 masked copies) | Choosing the decision threshold |
| Test | 2025 (2,904 windows + 500 masked copies) | Development comparisons (v1 against v2) |
| Gap | 2026-06-24 to 2026-06-30 | Not used |
| **Sealed test** | **2026-07-01 to 2026-11-30, 1,224 windows** | **One final evaluation** |

- Splits are chronological; one weather event contributes to one split only, and events at split boundaries were
  excluded.
- The sealed set's SHA-256 hash was recorded when the set was created, before the v2 adapter was trained. The final
  check recorded: the file unchanged, no
  window shared with the training set, no training or evaluation script referring to it, and no prediction for it
  before the final run.
- The decision threshold was frozen on validation data before the sealed set was evaluated (section 5).
- Limitation: the 2025 test year was used for several development comparisons, and the 2026 training windows come
  after it, so its results are not an independent estimate. The sealed set is the only clean held-out result.

## 5. Decision threshold

The service picks `HIGH_RISK` when P(HIGH_RISK) ≥ 0.20, otherwise the most likely of the other labels. The threshold
was chosen on validation data only (3,204 windows, including the 300 masked copies), with this recorded rule: keep candidates whose macro-F1 is within
0.010 of plain argmax and whose false HIGH_RISK alarms are at most twice those of argmax; among them choose the fewest
dangerous underestimations (HIGH_RISK → CAUTION or CAUTION → LOWER_RISK).

| Candidate (validation) | Macro-F1 | HIGH_RISK recall | Dangerous underestimations | False HIGH_RISK alarms |
|---|---|---|---|---|
| Argmax | 0.966 | 0.986 | 4 | 30 |
| P(HIGH_RISK) ≥ 0.20 (chosen) | 0.958 | 0.991 | 3 | 43 |
| P(HIGH_RISK) ≥ 0.10 (not eligible: macro-F1 too low) | 0.949 | 0.995 | 2 | 56 |

The threshold trades more false alarms for fewer missed high-risk windows. Development reports used 0.30 before
this final selection.

## 6. Results on the sealed test set

1,224 windows, labels v2, model QLoRA v2 with P(HIGH_RISK) ≥ 0.20:

| Metric | Value |
|---|---|
| Accuracy (agreement with the rule-derived labels) | 0.9845 (1,205 of 1,224) |
| Macro-F1 (LOWER_RISK, CAUTION, HIGH_RISK) | 0.9505 |
| HIGH_RISK recall | 1.000 (56 of 56) |
| HIGH_RISK precision | 0.836 (56 of 67; 11 false alarms, all CAUTION windows) |
| CAUTION precision / recall | 0.959 / 0.931 |
| LOWER_RISK precision / recall | 0.999 / 0.993 |
| Dangerous underestimations | 1 (one CAUTION window rated LOWER_RISK) |

No sealed window is labelled `UNKNOWN`, so `UNKNOWN` was not measured there.

**Classification latency** on the deployment GPU: about 108 ms for one 4-hour window (median of 40 runs).

## 7. What the results mean

| Question | What the evidence shows |
|---|---|
| **Fidelity to the rule-derived labels** | High: the model reproduces the labelling thresholds on unseen later months with 98.45% agreement and no missed HIGH_RISK window. |
| **Real-world marine safety accuracy** | **Not measured.** No label was reviewed by a captain or forecaster, and no observed outcomes (incidents, cancelled trips, official warnings) were used. The results do not show that the model judges real sea conditions correctly. |
| **Classification performance** | Measured only on fixed 4-hour windows between 06:00 and 22:00 at two Jeddah grid points, with forecast data as input (sections 6 and 10). |
| **Recommendation quality** | Checked only manually on a small sample (section 8). No systematic metric exists. |

## 8. Bilingual recommendation

The recommendation is written by the **base Qwen3-8B with the adapter switched off**. Recommendation adapters were
trained in separate experiments (v1.1 and v1.2), but they are research only and not used by the application. The
service gives the model the
trip's forecast facts and the risk level, samples eight drafts (temperature 0.5, fixed seed) and keeps the first draft
that passes checks: only numbers and clock times that appear in the facts, only the requested language, at most two
sentences, no words that describe unmeasured conditions or promise safety, and for `HIGH_RISK` and `UNKNOWN` the
required advice to postpone or the statement that information is missing. If no draft passes, the recommendation is
empty and the app shows its own fixed Arabic or English text for the risk level.

Evidence of quality: the last change to these checks (commit `d782bbf`) reports a manual review of 23 scenarios in both
languages (46 notes), in which 11 notes fell back to the fixed text (15 before the change). It also reports that some
Arabic grammar errors and unsupported qualitative phrases remain. The checks reduce, but do not prove the absence of,
unsupported statements.

The service's checks let through "the boat will remain stable" for a live forecast (Issue #14). The backend's AI client
(`backend/app/marine_ai.py`) therefore leaves out a recommendation that explicitly states that the boat will be stable or
the trip safe, and the app shows its fixed text. It matches a few sentence forms in each language, so other wordings,
wrong causes and Arabic grammar errors still pass.

## 9. Why a model, when the labels come from rules?

The labels are defined by thresholds that could be written as a few `if` statements. This section answers the question
honestly.

**What rules do better for classification alone.** A direct implementation of the thresholds agrees with these labels
100% by definition, is transparent and auditable, answers instantly and needs no GPU. On the sealed set the model
disagreed with the rules on 19 of 1,224 windows (11 extra HIGH_RISK, 7 LOWER_RISK rated CAUTION, 1 CAUTION rated
LOWER_RISK). **There is no evidence that the model classifies better than the rules, and this document does not claim
it.**

**What the model costs.** A CUDA GPU (measured on an RTX 4070 Ti SUPER, 16,375 MiB): about 5,970 MiB allocated after
loading, 7,600 MiB at peak and 11,810 MiB reserved by PyTorch during evaluation, about 24 s to load, and a separate
service that must be running; without it the risk is `UNKNOWN`.

**Why the project still uses it.**

1. **The recommendation needs a language model.** MarineGo's goal is a short, contextual explanation of the trip's
   forecast in Arabic or English, not only a label. Fixed rules can produce a label and template sentences, but not
   this explanation. Because the same loaded model serves both tasks (adapter on for the label, off for the text),
   the classifier adds little deployment cost once the language model is present (one forward pass, about 0.1 s).
2. **A learned classifier can be retrained on better labels.** The current labels encode published scales because no
   human-reviewed or official labels were obtained (the Saudi NCM publishes no marine warning thresholds or archive,
   and its marine services are paid and were not purchased). The labelling protocol already defines how qualified reviewers
   (for example licensed captains or marine forecasters) would label windows without seeing the provisional label.
   With such labels, or with observed outcomes, the target is no longer a fixed function of the inputs, and the same
   pipeline can be retrained, which fixed thresholds cannot learn from. This is future work; it has not been done.
3. **The training and evaluation pipeline can be reused.** Data preparation, chronological splits, a sealed test set
   and a threshold frozen on validation can be applied unchanged when real labels exist.

**Limits of this argument.** The current classifier can at best match the rules it learned from, and the project
has no comparative evidence that the AI approach is more useful to passengers than rules with template text.

## 10. Known limitations

- **Provisional labels**: rule-derived, never reviewed by a person; the HIGH_RISK wave threshold was flagged for expert
  review in the protocol.
- **Different use in the application than in evaluation**: every training and evaluation example has exactly four
  hourly rows starting at 06:00, 10:00, 14:00 or 18:00. The application sends the trip's own hours: a trip of three
  hours or less is sent as one window of two to four rows, a longer trip as overlapping 4-hour windows starting at any
  hour (including night hours never seen in training), and the trip receives its most severe window. Trip-level
  results were not evaluated; long trips are likely to receive more false HIGH_RISK alarms than the window-level
  precision suggests.
- **Inputs**: forecasts, not observations, at grid cells near two reference marinas; not conditions along the route.
  Visibility, currents, wave period, thunderstorms and official NCM warnings are not considered.
- **Region**: two locations in Jeddah only.
- **`UNKNOWN`**: not measured on the sealed set. In the application the backend asks the AI only when every trip hour
  has wind, gusts and waves; otherwise it returns `INSUFFICIENT_DATA` itself.
- **Recommendation**: small manual evaluation only; some Arabic grammar errors remain.
- **Testing**: the repository's automated tests cover the request handling and recommendation checks of the AI service
  without loading the model; real inference is checked manually.

## Reproducibility

The model weights, adapters, datasets and training scripts are **not in Git** (they are large, and the weights are
downloaded from Hugging Face). They are kept in a `MarineGo-datasets/` folder next to the repository:

| Folder | Contents |
|---|---|
| `open-meteo-jeddah-obhur-2020-2025/` | Source weather data, preparation script and metadata |
| `oejn-metar-2020-2026/` | Airport visibility observations used to check the visibility criterion |
| `marine-risk-labels-pilot-v1/` | Labelling protocol (`protocol.md`) with sources |
| `marine-risk-training-v1/`, `marine-risk-training-v2/` | Windows, labels, splits, sealed set and build scripts |
| `marinego-qwen3-training/` | Training scripts (`run_experiment.py`, `run_experiment_v2.py`, `final_eval_v2.py`), adapters `qlora-v1` and `qlora-v2`, evaluation outputs (`evaluation/qlora-v2-final/`: `frozen_policy.json`, `seal_check.json`, `sealed_metrics.json`, `sealed_run.json`, `deployment_measurements.json`) |

Sealed set SHA-256: `fa226d1d0ba43c90318a058314d5dc4aa7cd29250fc30705716dffe2aaf77ccb`. Frozen policy SHA-256:
`04d5cbb840d0af0836530b4e01028831153e07729dd00d9e1cb5b1670991f542`.

To run the service: a CUDA GPU with about 12 GB of free memory (see section 9), Python with CUDA PyTorch (measured with
2.11.0+cu128), transformers, peft and bitsandbytes, the Qwen3-8B weights in the local Hugging Face cache and the `qlora-v2` adapter
(see [backend/README.md](../backend/README.md#run)).
