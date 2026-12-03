# Marina Locations

The project team supplied eight Google Maps links. Each short link was resolved on 17 November 2026 to the place name and address that Google Maps returns for it. Coordinates are listed only where the link contains a Google plus code; those were decoded relative to Jeddah, the locality given in the address. The app always opens the exact supplied link and does not store coordinates.

| # | Supplied link | Place returned by Google Maps | Plus code / coordinates | Used for |
|---|---|---|---|---|
| 1 | https://maps.app.goo.gl/DqnPCpgzVtGydgf47?g_st=iw | مرسى الأحلام، طريق الكورنيش الفرعي، أبحر الجنوبية، جدة | Not in link | Reef Snorkelling Trip |
| 2 | https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw | Red Sea Marina \| مرسى البحر الاحمر، أبحر الشمالية، جدة | P4F4+V48 → 21.72466, 39.10533 | Sunset Sailboat Cruise |
| 3 | https://maps.app.goo.gl/yZduoYxR5MpdB4r48?g_st=iw | مرسى البضيع، الكورنيش الجنوبي، الساحل، جدة | 74CC+CHJ → 21.27109, 39.12139 | Deep Sea Fishing Morning |
| 4 | https://maps.app.goo.gl/55gMxdvT2icbvbz56?g_st=iw | مرسى الطفية، Abu Shawk | X7VG+7MQ (not decoded: locality position not verified) | Not used |
| 5 | https://maps.app.goo.gl/qGH3Kj2axdDpQBP6A?g_st=iw | مرسى مستورة، مستورة | 4R75+HPW (not decoded: locality position not verified) | Coral Reef Diving Trip |
| 6 | https://maps.app.goo.gl/XuKKT6KV2PGX5ux56?g_st=iw | مركز حرس الحدود صروم، القوزين، جدة (Border Guard centre, not a marina) | 554C+73 → 21.15569, 39.17019 | Not used |
| 7 | https://maps.app.goo.gl/2ovV4nUGNLQHbhbM6?g_st=iw | مرسى القوارب بالشعيبة المفتوحة، شمال مجمع محطات التحلية والكهرباء بالشعيبة | Not in link | Coastal Fishing Trip |
| 8 | https://maps.app.goo.gl/j2wEkC1s78FQTEAR9?g_st=iw | مرسى اللؤلؤة، طريق الكورنيش الفرعي، أبحر الجنوبية، جدة | Not in link | Yacht Day Trip |

**Weather forecasts (Issue #10).** The app still opens the supplied links. The backend uses the two decoded coordinates, for Red Sea Marina (link 2) and Al Budai Marina (link 3), as forecast points (`FORECAST_LOCATIONS` in `backend/app/weather.py`, matched by the exact link). The other marinas have no verified coordinates, so their trips report the weather location as unavailable. To add one, verify its coordinates (for example from a plus code with a known locality), record them in this table and add the entry in the backend.

English labels in the showcase seed are transliterations of the Arabic names returned by Google Maps (Google returned an English name only for Red Sea Marina). Link 6 points to a Border Guard centre and link 4's locality could not be placed, so neither is assigned to a trip.
