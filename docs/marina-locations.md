# Marina Locations

The project team supplied eight Google Maps links. Each short link was resolved on 17 November 2026 to the place name and address that Google Maps returns for it. Coordinates are listed only where the link contains a Google plus code; those were decoded relative to Jeddah, the locality given in the address. The app opens the marina's link; verified coordinates are stored only in the marina registry, for weather forecasts.

| # | Supplied link | Place returned by Google Maps | Plus code / coordinates | Used for |
|---|---|---|---|---|
| 1 | https://maps.app.goo.gl/DqnPCpgzVtGydgf47?g_st=iw | مرسى الأحلام، طريق الكورنيش الفرعي، أبحر الجنوبية، جدة | Not in link | Reef Snorkelling Trip |
| 2 | https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8?g_st=iw | Red Sea Marina \| مرسى البحر الاحمر، أبحر الشمالية، جدة | P4F4+V48 → 21.72466, 39.10533 | Sunset Sailboat Cruise |
| 3 | https://maps.app.goo.gl/yZduoYxR5MpdB4r48?g_st=iw | مرسى البضيع، الكورنيش الجنوبي، الساحل، جدة | 74CC+CHJ → 21.27109, 39.12139 | Deep Sea Fishing Morning |
| 4 | https://maps.app.goo.gl/55gMxdvT2icbvbz56?g_st=iw | مرسى الطفية، Abu Shawk | X7VG+7MQ (not decoded: locality position not verified) | Not used |
| 5 | https://maps.app.goo.gl/qGH3Kj2axdDpQBP6A?g_st=iw | مرسى مستورة، مستورة | 4R75+HPW (not decoded: locality position not verified) | Not used (outside Jeddah) |
| 6 | https://maps.app.goo.gl/XuKKT6KV2PGX5ux56?g_st=iw | مركز حرس الحدود صروم، القوزين، جدة (Border Guard centre, not a marina) | 554C+73 → 21.15569, 39.17019 | Not used |
| 7 | https://maps.app.goo.gl/2ovV4nUGNLQHbhbM6?g_st=iw | مرسى القوارب بالشعيبة المفتوحة، شمال مجمع محطات التحلية والكهرباء بالشعيبة | Not in link | Not used (outside Jeddah) |
| 8 | https://maps.app.goo.gl/j2wEkC1s78FQTEAR9?g_st=iw | مرسى اللؤلؤة، طريق الكورنيش الفرعي، أبحر الجنوبية، جدة | Not in link | Yacht Day Trip |

The project owner approved three more marinas on 3 December 2026. Their links resolve to Google Maps place pins, whose coordinates are recorded below (rounded to five decimals, about 1 m).

| Supplied link | Place returned by Google Maps | Pin |
|---|---|---|
| https://maps.app.goo.gl/RpzYXemDptRBxDXD9 | مرسى أمانة جدة | 21.71714, 39.10480 |
| https://maps.app.goo.gl/s1VHHcHcKKXpShqH8 | مرسى جدة لليخوت | 21.75602, 39.13055 |
| https://maps.app.goo.gl/eVGhHm43v7ui621EA | مارينا ساماكو | 21.71727, 39.10188 |

## Marina registry (migration 0009)

Owners choose one of these marinas for a listing; the names shown are the registered ones. Each marina belongs to a weather zone, forecast from the pin of the zone's reference marina, so all marinas in a zone share one cached forecast.

| Marina | Evidence | Weather zone (reference) | Basis |
|---|---|---|---|
| Red Sea Marina, North Obhur (link 2) | Plus code; postal code 23813 | Obhur (reference) | `exact_marina` |
| Jeddah Municipality Marina | Place pin, 0.8 km from Red Sea Marina | Obhur | `nearby_marina` |
| Samaco Marina | Place pin, 0.9 km from Red Sea Marina | Obhur | `nearby_marina` |
| Jeddah Yacht Club & Marina | Place pin, 4.4 km from Red Sea Marina, inside Sharm Obhur | Obhur | `nearby_marina` |
| Al Lulua Marina, South Obhur (link 8) | Google Maps address: South Obhur, postal code 23732; no pin | Obhur | `nearby_marina` |
| Al Ahlam Marina, South Obhur (link 1) | Google Maps address: South Obhur, postal code 23732; no pin | Obhur | `nearby_marina` |
| Al Budai Marina, South Corniche (link 3) | Plus code; postal code 22612 | South Corniche (reference) | `exact_marina` |

The Obhur forecast is approximate for the other Obhur marinas, and conditions there, along the route and offshore can differ. Al Shuaibah Open Boat Harbour (link 7, south of Jeddah city) and Mastoorah Marina (link 5, whose plus code's longitude part x.81° E cannot lie on the Jeddah coast at about 39.1° E) are outside Jeddah and not registered. The showcase trips that used them, and the demo seed listings typed as "Jeddah Corniche Marina" and "Obhur Marina", were moved to Jeddah Municipality Marina, Jeddah Yacht Club & Marina and Samaco Marina. To add a marina, verify its location, then add it to the registry in a new migration with its zone (and its pin when verified).

English labels in the showcase seed are transliterations of the Arabic names returned by Google Maps (Google returned an English name only for Red Sea Marina). Link 6 points to a Border Guard centre and link 4's locality could not be placed, so neither is assigned to a trip.
