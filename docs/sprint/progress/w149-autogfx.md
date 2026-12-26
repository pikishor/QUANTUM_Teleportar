# w149-autogfx: graphics AUTO follows the phone

Owner: "Yes, strong phones should start on High automatically". Before, every touchscreen started on LOW or LOW+.
- `scripts/common/gpu_class.gd`: start tier from the chip's name and the memory. Unknown chips stay on LOW; Android under about 6 GB never starts on HIGH. A picked tier wins; the governor still steps down.
- `main.gd` picks the texture size for the start tier (HIGH textures on a strong phone).
- `test_w149_auto_graphics` passes and fails with `W149G_OLD=1` (6 checks). `test_stability`, `test_low_plus`, `test_phone_readiness` pass.
- Not proven: no run on a real phone. The chip lists follow public performance classes. HIGH on phones makes the HIGH frame budget matter more.
- Now that phones start on MED and HIGH, look at those tiers' memory and first-start time at the merge.

## Sunny start (owner: "Ok" to starting a new game in late-afternoon sun)
- `scripts/world/first_light.gd`: a real player's NEW GAME begins at 15:24 under a clear sky; the clock runs slowly for 300 s of play (to 16:54), then the usual day. CONTINUE, demo, chapter select, tools and tests keep their hour.
- The first prologue card (English, Spanish) now says that the rain has stopped.
- `test_w149_first_light` passes (9 checks) and fails with `W149F_OLD=1` (4 checks). day_night, world_w137_c, w149_look, auto_graphics, progress, save x2, story x2 and weather_states pass.
- For the integrator: tools start at 21:00 as before, so take before / after frames of the real start (15:24, clear, LOW / MED / HIGH) and check the frame budget there. FREE ROAM on w149-freedom should start in the same light.
