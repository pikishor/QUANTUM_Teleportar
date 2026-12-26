# w149-integ: Wave 149 integration (main)

## Log
- Start: origin/main d13d3060. Branches: look 3c554ce5, autogfx 7fe7df98 (has look), speed 68adff35, play 58d63feb, freedom 6d313b7a (has look).
- Disk at start: 2.9 GB free. Godot only under flock /tmp/w137_godot.lock.
- Merged all five (442fac08). No deleted files. Audio folder 4,359 bytes under 27 MB. No WorldBake source changed (no rebake).
- test_w149: 25/26 at first. view_window failed: roof culling (look) against the lens wedge (speed). Fixed: update_streaming and late_view give roof clutter back; flat camera = no roof test; the test excuses a hidden roof piece only with its own line of sight. SnakeVerbs freed-target script error fixed (test_w149_zip_kick_freed).
- Start scene (15:24, clear, NEW GAME and FREE ROAM, new profile, real finger; tests/dev_w149_start.gd): LOW 80-99 draws / 111-126k tris; MED 105-136 / 207-251k; HIGH 110-125 / 261-290k. Memory: static +3 MB, video LOW 306 / MED 360 / HIGH 478 MB; title time about the same on all tiers (software renderer).
- Found there: MED/HIGH street stood navy (real shadow at 0.9 in a canyon) -> lighter shadow by day (test_w149_day_shade). ARSENAL paid twice at NEW GAME with a false "LEVEL 2" toast -> fixed (test_w149_new_game_payout).
- Views after merge (rendered tests): LOW ch3 eye 98, dome 136, dome broken 151, tower fall 96-134, arena 88-95, result card 249 -> city no longer drawn behind it (test_w149_card_world); MED street robbery/gang/crash 199-235k tris (was 281-290k).
- First ten minutes by finger (tests/dev_w149_owner.gd, owner2): title, EXTRAS > DEMO, CAPABILITIES, all 8 snake types + web shot, free roam, map, missions, driving. All work. First-launch notice moved off the toasts (test_w149_notice_lane).
- Next: import, perf gate (air), full suite, visual QA, docs.
