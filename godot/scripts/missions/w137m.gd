class_name W137M
extends RefCounted
## Wave 137 missions audit (docs/sprint/audit_w137/missions.md): one switch for every fix of the wave, so the checks can prove they fail on the old behaviour.
## W137M_OLD=1 in the environment (or `old = true` in a test) gives back the wave 136 behaviour. Checks: tests/test_missions_w137.gd, tests/test_missions_w137_b.gd, tests/test_missions_w137_c.gd.

static var old := OS.get_environment("W137M_OLD") == "1"
