GOAL: independent review of wave 134 (buildings, forest pop, air haze, energy weapons + damage) by finger in the real main scene at LOW and MED; fix what I find with a check that fails on the old code.
DONE
- (start 2026-12-01 01:25) read ROUND7, ROUND6 rules, HANDOFF wave 133/134 sections.
NEXT
1. Write tests/dev_w134_critic.gd: finger roam (buildings x5, floors, roofs, fight upstairs, car at door; forest foot/car/air with veg_pop_lib; air 50/150/400 frames; 4 energy weapons + 20 guns).
2. Run LOW and MED, look at frames, write docs/sprint/review_w134.md.
3. Fix findings, each with a check failing on the old code (tests/test_critic_w134.gd, switch W134C_OLD=1).
4. Perf gate once at the end.
DECISIONS
- switch W134C_OLD=1 = every critic fix off. Frames to docs/sprint/review_w134/critic_*.jpg
TESTS AND PERF
OPEN PROBLEMS
