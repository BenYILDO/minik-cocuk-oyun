# Audio credits

All current sound files are **original, procedurally generated** sounds (CC0 / public domain),
created by `make_sfx.py` (pure-Python synthesis; sine/triangle/square tones, filtered noise, AM bubbles).
They live in `sfx/gen/*.wav` (22.05 kHz mono 16-bit).

No third-party audio is bundled yet. The download of the Kenney.nl CC0 packs (Interface Sounds, UI Audio,
Impact Sounds, Casino Audio, Music Jingles, RPG Audio, Digital Audio) was blocked (kenney.nl returned 403 to
the automated client), so nothing from Kenney is in the repo.

To upgrade a sound with a Kenney file: drop `<file>.ogg` into `sfx/` (or `jingles/`); `Sfx` prefers
`sfx/<file>.ogg` over `sfx/gen/<file>.wav` automatically (names in the table below, column "file").
When you do, list it here as: file -> original pack/file name, Kenney, CC0 (https://creativecommons.org/publicdomain/zero/1.0/).

| file | sound | origin |
|------|-------|--------|
| bark | sfx/gen/bark.wav | generated (original, CC0) |
| birds_loop | sfx/gen/birds_loop.wav | generated (original, CC0) |
| buy | sfx/gen/buy.wav | generated (original, CC0) |
| car_land | sfx/gen/car_land.wav | generated (original, CC0) |
| celebrate | sfx/gen/celebrate.wav | generated (original, CC0) |
| coin | sfx/gen/coin.wav | generated (original, CC0) |
| coin_spend | sfx/gen/coin_spend.wav | generated (original, CC0) |
| door | sfx/gen/door.wav | generated (original, CC0) |
| engine_loop | sfx/gen/engine_loop.wav | generated (original, CC0) |
| error | sfx/gen/error.wav | generated (original, CC0) |
| harvest | sfx/gen/harvest.wav | generated (original, CC0) |
| horn | sfx/gen/horn.wav | generated (original, CC0) |
| jump | sfx/gen/jump.wav | generated (original, CC0) |
| land | sfx/gen/land.wav | generated (original, CC0) |
| level_up | sfx/gen/level_up.wav | generated (original, CC0) |
| plant | sfx/gen/plant.wav | generated (original, CC0) |
| pop | sfx/gen/pop.wav | generated (original, CC0) |
| quest | sfx/gen/quest.wav | generated (original, CC0) |
| sell | sfx/gen/sell.wav | generated (original, CC0) |
| splash | sfx/gen/splash.wav | generated (original, CC0) |
| step_grass_1 | sfx/gen/step_grass_1.wav | generated (original, CC0) |
| step_grass_2 | sfx/gen/step_grass_2.wav | generated (original, CC0) |
| step_grass_3 | sfx/gen/step_grass_3.wav | generated (original, CC0) |
| step_grass_4 | sfx/gen/step_grass_4.wav | generated (original, CC0) |
| thud | sfx/gen/thud.wav | generated (original, CC0) |
| ui_click | sfx/gen/ui_click.wav | generated (original, CC0) |
| ui_close | sfx/gen/ui_close.wav | generated (original, CC0) |
| ui_open | sfx/gen/ui_open.wav | generated (original, CC0) |
| unlock | sfx/gen/unlock.wav | generated (original, CC0) |
| water | sfx/gen/water.wav | generated (original, CC0) |
| whistle | sfx/gen/whistle.wav | generated (original, CC0) |


## Pırpır – Türkçe deneme sesleri

`pirpir/` içindeki replikler Microsoft Edge tr-TR-EmelNeural ile sentezlendi.
FFmpeg ile ses düzeyi dengelendi ve çevrimdışı oynatmak için Ogg Vorbis biçimine dönüştürüldü.
Mağaza dağıtımı öncesinde ticari kullanım izinlerini doğrulayın veya lisanslı kayıtlarla değiştirin.
