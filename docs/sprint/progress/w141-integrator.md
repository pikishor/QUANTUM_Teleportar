# w141 integrator
Merged worktree-wf_ce1e1a45-271-1 (weapons) and -271-2 (vehicle arms), squashed in one commit. See the Wave 141 integration section of docs/HANDOFF.md.
Perf: LOW 96/100 draws, MED 278,177/280,000 triangles, HIGH 143 draws. Visual QA 27/27. Suite: all failures fixed except the environment-bound S7 of test_w138_store and the flaky test_hunters_w130_c.
Fixes at the cause: amped aim rings, Specialist shield scaling, machine_puff pool starvation; tests scaled to the amp.
