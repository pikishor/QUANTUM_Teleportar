# w147 integrator

Base origin/main 02857b3d. All three branches squash-merged locally onto main, no conflicts. Details and numbers: docs/HANDOFF.md, "Wave 147 integration".

Fail-first of the integration fixes: test_character_motion failed on the models-anim branch (passes with W147_OLD=1); test_reach_w120 fails with W147T_OLD=1; test_w147_chase_room fails with W147A_OLD=1.

Not done: the single squash commit and the push to origin main. The command doing them (with removal of the integrator's own temporary `base` worktree) was blocked by the session's auto mode classifier.
