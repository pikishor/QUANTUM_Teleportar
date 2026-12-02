# verify:controls (done)

agent id ace978ffea04cbb38, 37 events, first activity 2026-12-02T07:44:03.725Z, last activity 2026-12-02T07:45:33.289Z

## Final report

All 15 controls findings in the list held up when I checked them against the code, so none were dropped, and I found nothing new worth adding. I ran no tests, so each one is checked by reading the code at the cited lines. Finding #9 (the phantom gamepad switching off touch) is not reproduced on a device, and #15 (PAUSE press not consumed) cannot hit anything yet. broken: 5 — fast-travel list can't be scrolled by finger and hidden rows fire from taps outside it; LEFT HAND puts MORE on the minimap so it opens the map; no AIM on foot outdoors, so scoped weapons can't be aimed; QUANTUM TELEPORT hold-to-aim can't be reached through the wheel; holding FLY opens the debug FPS box, which then eats presses and changes graphics quality. poor: 6 — BUTTONS size overlap (wrong action fires); AIM is hold-only and can't turn the camera; hints name buttons the phone doesn't have; a phantom gamepad can switch touch off; OPTIONS > CONTROLS offers no touch editing; ~120 menu targets under 44 px. polish: 4 — fingers dropped on a state change; HUD SIZE 0.8 shrinks buttons under 44 px; ULT/GADGET hit areas overlap; PAUSE press not consumed (latent). Written: /home/user/QUANTUM_Teleportar/docs/sprint/audit_w137/controls.md (table with severity, file:line, evidence, fix plan and a test that fails today, most severe first). Nothing else was edited.

## Last notes of the agent

- (none)

## Recent steps (last 40)

- 07:44:06 cd /home/user/QUANTUM_Teleportar/godot; wc -l scripts/ui/touch_controls.gd scripts/ui/touch_buttons.gd scripts/roam/roam_travel.gd; sed -n 25,140p scripts/ui/touch_con...
- 07:44:09 cd /home/user/QUANTUM_Teleportar/godot; grep -n "Scroll\|clip" scripts/ui/touch_buttons.gd; sed -n 210,235p scripts/ui/touch_controls.gd; sed -n 296,320p scripts/ui/to...
- 07:44:11 cd /home/user/QUANTUM_Teleportar/godot; sed -n 690,705p scripts/ui/touch_controls.gd; sed -n 875,895p scripts/ui/touch_controls.gd; sed -n 985,1000p scripts/ui/touch_c...
- 07:44:18 cd /home/user/QUANTUM_Teleportar/godot; grep -n "perf_on\b*:\?=\|var perf_on\|perf_on =" scripts/ui/touch_controls.gd | head -5; sed -n 618,628p scripts/player/player....
- 07:44:21 cd /home/user/QUANTUM_Teleportar/godot; sed -n 735,742p scripts/ui/touch_controls.gd; grep -n "\"ENTER\"\|\"EXIT\"" scripts/ui/touch_controls.gd | head; sed -n 50,60p ...
- 07:44:27 cd /home/user/QUANTUM_Teleportar/godot; sed -n 298,308p scripts/ui/hud.gd; sed -n 400,412p scripts/ui/hud.gd; sed -n 444,454p scripts/ui/hud.gd; sed -n 50,95p scripts/...
- 07:45:27 mkdir -p /home/user/QUANTUM_Teleportar/docs/sprint/audit_w137; cat > /home/user/QUANTUM_Teleportar/docs/sprint/audit_w137/controls.md <<'EOF' # Audit wave 137: control...
- 07:45:33 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
