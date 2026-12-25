# w149-autogfx: graphics AUTO follows the phone

Owner: "Yes, strong phones should start on High automatically". Before, every touchscreen started on LOW or LOW+.
- `scripts/common/gpu_class.gd`: start tier from the chip's name and the memory. Unknown chips stay on LOW; Android under about 6 GB never starts on HIGH. A picked tier wins; the governor still steps down.
- `main.gd` picks the texture size for the start tier (HIGH textures on a strong phone).
- `test_w149_auto_graphics` passes and fails with `W149G_OLD=1` (6 checks). `test_stability`, `test_low_plus`, `test_phone_readiness` pass.
- Not proven: no run on a real phone. The chip lists follow public performance classes. HIGH on phones makes the HIGH frame budget matter more.
- Now that phones start on MED and HIGH, look at those tiers' memory and first-start time at the merge.
