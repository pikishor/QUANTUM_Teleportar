# w133-fixes progress log
GOAL: owner round 8 items 3 (reload), 5 (cars inside interior room), 6 (railway track consistency). Tests test_reload_w133.gd, test_interior_seal_w133.gd, rail checks.
STATUS: started (restart notice said earlier start, but no log/files existed: starting fresh 2026-11-30).
DONE:
- godot/tests/dev_w133_reload.gd: logic probe of all 229 weapons (tick level): logic reload is sound; only gap = auto reload needs FIRE held.
- godot/tests/test_reload_w133.gd written (parts RL_PART=1 roster, 2 situations, 3 demo). First run on old code: hero died under own launchers (now god + view up).
NEXT:
1. (a) reload audit: read player_weapon reload paths, probe every weapon by touch.
2. (b) interior seal probe + fix.
3. (c) rail audit + unify.
DECISIONS:
TESTS AND PERF:
OPEN PROBLEMS:
