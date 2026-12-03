# w137-integrator progress
GOAL: merge 9 w137 branches, full suite, perf, visual QA, squash, push.
Base: origin/main 0c8c8f20. Do NOT commit: docs/sprint/progress/auto_*.md, AUTO_INDEX.md, docs/sprint/audit_w137/, w136-integrator.md, auto_w135-integrator.md
- started merging
- merged 1-7 (conflicts: touch editor unified on TouchLayout; NEW GAME arm one flag; ProfileFiles union; PlayTimer one impl)
- merged 8, 9; fix commits: one respawn (Player), tests on the one TouchLayout editor, PlayTimer deferred add (ui_rules #9), opt_controls hint translated, road crash sound (audio A10), BACK on death / win one arm, touch hints show/btn, door word GO IN
- ui_touch #4: the editor now holds a dropped button to TouchControls.layout_problems; the panel stands on the minimap + SKIP chip, so a drop there is refused (NO ROOM THERE) and the button never hides under the panel: check rewritten to that (fails on the ui branch code, where the drop hid JUMP)
- import clean; full suite started (430 files, 3 jobs, clean XDG, 1 retry)
