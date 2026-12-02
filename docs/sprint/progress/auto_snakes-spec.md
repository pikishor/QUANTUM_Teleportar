# snakes-spec (done)

agent id a0b64412f5c3bf7c4, 146 events, first activity 2026-12-02T07:51:50.798Z, last activity 2026-12-02T07:57:02.498Z

## Final report

1. I wrote the snakes audit and wave 138 design to /home/user/QUANTUM_Teleportar/docs/sprint/audit_w137/snakes_spec.md. It covers what exists, 12 findings (2 broken, 7 poor, 2 polish, 1 note) and the full design. It rests on code reading and the existing review frames only; I ran no tests and edited nothing else. 2. Broken: on MED and HIGH, every free snake after the 16th is drawn as a rope strand on another snake's path, with the wrong colour. The cause is that `snake_swarm.gd:521` writes rows up to 43, but `snake_tendril.gdshader:60` reads every row from 16 up as a braid strand. Also broken: `reset_flags()` in `snake_missions.gd` and `snake_war_missions.gd` is never called, so NEW GAME and RESET PROGRESS keep the snake hints switched off, and DEMO writes those flags into the real profile. 3. Poor: the free snake slides like a stiff stick (no follow-the-leader body, it hovers over kerbs and hops). It looks like a swollen tube with dot eyes, no jaw, and no shading under city light. Snake powers have no cast animation, the 28 powers come through 4 entry points with 4 duplicate pairs, and changing the species takes 3 taps. The snake course gate is hard to find and has no par time, the snakes make machine sounds rather than creature sounds, and nothing about snakes exists out in the world. 4. Wave 138 design: an original snake look (glassy body with a light line down the spine, crown fins, a jaw, a tongue). There are 6 species, each with its own way of moving and 3 forms (throw, summon, trap), and the bodies move on a recorded head path with ground contact and IK. Touch controls become 3 thumbs: species changes with one swipe on BLAST, and a new context HAND button casts without putting the gun away. Players meet snakes at QUANTUM RIFTS that unlock species, and the SNAKE GATES become coiled snakes with an arrow to the next gate, par times and medals. There is also an original snake sound set. 5. Budget: ropes and free snakes merge into ONE draw call (saves 1), with lighter meshes and distance LOD. That brings snake triangles at MED from about 18k to about 9k, which helps pull MED back under its 280k limit (the last gate measured 282k). It adds no draw at death against LOW 115, MED 150 and HIGH 170. The spec lists 8 new tests, each failing on the old code through `W138_OLD=1`, and an agent split of 3 Opus and 3 Fable. The "snake gate" wording should be confirmed with the owner.

## Last notes of the agent

- (none)

## Recent steps (last 40)

- 07:51:52 grep -rli snake --include=*.gd --include=*.tscn --include=*.md . | grep -v '^./.godot' | head -80; ls docs/sprint | tail -20
- 07:51:54 ls docs/sprint/audit_w137 docs/OWNER_ROUND* ; wc -l godot/scripts/quantum/snake*.gd | sort -n | tail -40; grep -n -i -A3 "snake" docs/OWNER_ROUND9*.md | head -60
- 07:51:56 cat docs/OWNER_ROUND9.md; grep -n -i snake docs/HANDOFF.md | head -60; head -40 docs/sprint/audit_w137/combat.md
- 07:51:57 sed -n 1,60p docs/OWNER_ROUND9.md; echo ----; grep -n -i snake docs/HANDOFF.md | head -80
- 07:52:00 wc -l docs/OWNER_ROUND9.md docs/HANDOFF.md; sed -n 1,30p docs/OWNER_ROUND9.md | cut -c1-400; grep -n -i "snake" docs/OWNER_ROUND9.md | cut -c1-300 | head -40
- 07:52:02 grep -n -i "snake" docs/HANDOFF.md | cut -c1-260 | head -100
- 07:52:05 grep -n -i "snake" docs/sprint/audit_w137/*.md | cut -c1-300 | head -40; grep -n -i "snake" docs/sprint/review_w13*.md | cut -c1-300 | head -40; ls docs/sprint/review_...
- 07:52:07 sed -n 1,10p docs/sprint/audit_w137/combat.md | cut -c1-400; grep -rn -i "snake.\?gate\|snake_gate\|snake course\|snake_course" godot/scripts godot/autoload | cut -c1-...
- 07:52:10 wc -l godot/ARCHITECTURE.md; grep -n "^#" godot/ARCHITECTURE.md | grep -i -n "snake\|rope\|swing\|blast\|quantum" | head -30
- 07:52:11 sed -n 1289,1373p godot/ARCHITECTURE.md | cut -c1-1500
- 07:52:14 /root/.claude/projects/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/tool-results/bo6qfm5sh.txt
- 07:52:18 sed -n 41,90p /root/.claude/projects/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/tool-results/bo6qfm5sh.txt | cut -c1-1800; grep -n "w119\|Snake...
- 07:52:20 sed -n 1552,1566p docs/HANDOFF.md | cut -c1-2500
- 07:52:24 cd /home/user/QUANTUM_Teleportar/godot && grep -n -i snake scripts/enemies/enemy_types.gd scripts/enemies/enemy_manager.gd scripts/ambient/*.gd scripts/settlements/set...
- 07:52:26 cd /home/user/QUANTUM_Teleportar/godot && cat assets/shaders/snake_tendril.gdshader
- 07:52:29 cd /home/user/QUANTUM_Teleportar/godot && sed -n 1,140p scripts/quantum/snake_swarm.gd
- 07:52:31 cd /home/user/QUANTUM_Teleportar/godot && grep -n "INSTANCE_CUSTOM\|set_instance_custom_data\|Color(float(i)\|custom" scripts/quantum/snake_swarm.gd scripts/quantum/sn...
- 07:52:37 cd /home/user/QUANTUM_Teleportar/godot && grep -rn -i "cast" scripts/quantum/snake_pose.gd scripts/quantum/snake_war.gd | cut -c1-200 | head -15; grep -rln "HeroCast" ...
- 07:52:38 cd /home/user/QUANTUM_Teleportar/godot && sed -n 1,80p scripts/quantum/snake_war.gd | cut -c1-260
- 07:52:42 cd /home/user/QUANTUM_Teleportar/godot && sed -n 225,260p scripts/testarea/test_area_data.gd; grep -n "_tick_gates" -A40 scripts/testarea/test_area.gd | sed -n 1,60p |...
- 07:52:46 ls docs/shots/round6/ | grep -i snake | head -40; ls docs/shots/round7 | grep -i -E "snake|rope|blast" | head
- 07:52:47 /home/user/QUANTUM_Teleportar/docs/shots/round7/w119_snake_species_lineup.jpg
- 07:52:48 /home/user/QUANTUM_Teleportar/docs/shots/round6/snake_combat_verbs_a_med.jpg
- 07:52:54 cd /home/user/QUANTUM_Teleportar/godot && sed -n 1,40p scripts/quantum/snake_blasts.gd | cut -c1-300; grep -n "snake_blast\|snake_type\|SNAKE TYPE" scripts/ui/touch_co...
- 07:52:59 cd /home/user/QUANTUM_Teleportar/godot && sed -n 170,200p scripts/quantum/snake_swarm.gd; sed -n 480,541p scripts/quantum/snake_swarm.gd
- 07:53:03 cd /home/user/QUANTUM_Teleportar/godot && grep -n '&"crawl":' -A45 scripts/quantum/snake_swarm.gd | sed -n 1,60p | cut -c1-220
- 07:53:09 cd /home/user/QUANTUM_Teleportar/godot && sed -n 1,25p scripts/characters/hero_cast.gd | cut -c1-250; grep -rn "HeroCast\." scripts/quantum | cut -c1-160 | head
- 07:53:12 cd /home/user/QUANTUM_Teleportar/godot && grep -n -i "snake" scripts/characters/hero_cast.gd scripts/player/player_body.gd | cut -c1-200 | head; ls tests | grep -i -E ...
- 07:53:13 cd /home/user/QUANTUM_Teleportar/godot && ls tests | grep -i snake; ls tests | grep -iE "rope|swing|blasts|w119"
- 07:53:22 grep -n -i "death" docs/HANDOFF.md | tail -6 | cut -c1-400
- 07:53:30 grep -rn -i "snake gate\|snakegate\|gate of\|quantum gate" docs/*.md godot/scripts | cut -c1-200 | head; ls docs | head -50
- 07:53:32 grep -n -i "snake" docs/ROUND6.md docs/ROUND7.md docs/PLAN_116_150.md docs/DESIGN.md | cut -c1-300 | head -30; ls docs/owner_shots | tail
- 07:53:36 grep -n "menu_cut\|FROST\|white quads\|species pick\|swarm rows" docs/HANDOFF.md | cut -c1-260 | tail -12; ls docs/sprint/progress | grep -i -E "snake|w119|rope|swing|...
- 07:53:38 grep -n -i "snake" docs/sprint/progress/w128-anim.md docs/sprint/progress/w119-critic.md | cut -c1-300 | head -20
- 07:53:43 cd /home/user/QUANTUM_Teleportar/godot && grep -rn "reset_flags\|const SAVE\|snake_traversal.cfg\|snake_war.cfg" scripts | cut -c1-180; grep -n "func spawn" -A30 scrip...
- 07:53:49 cd /home/user/QUANTUM_Teleportar/godot && grep -n "int strand = rowx / 16\|b_r = texelFetch\|float pat = floor" assets/shaders/snake_tendril.gdshader; grep -n "func _t...
- 07:53:52 cd /home/user/QUANTUM_Teleportar/godot && grep -n "_rq\|_ground\|_gy" scripts/quantum/snake_swarm.gd | head -20
- 07:53:55 ls godot/assets/audio | grep -E "^snk_|^snw_" | sed 's/\.ogg.*//' | sort -u | tr '\n' ' '
- 07:56:53 /home/user/QUANTUM_Teleportar/docs/sprint/audit_w137/snakes_spec.md
- 07:57:02 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- docs/sprint/audit_w137/snakes_spec.md
