# w149-freedom progress (part 1: snake types, demo mode)

Owner words: demo mode where everything works and can be set, unlimited ammo; snakes as different types for different kinds of weapons and webs.

1. Snake types: `scripts/quantum/snake_species.gd` (bite, rounds, save), `scripts/quantum/snake_webs.gd` + `assets/shaders/snake_web.gdshader` (the eight webs), two new types VENOM and VOID, WEB SHOT (`sv_web`), all verbs and ropes recoloured and biting by type, silhouettes per type in `snake_tendril.gdshader`, flick LEFT on BLAST = ring of all types, flick RIGHT = web shot. Switch off: `W149S_OLD=1`.
2. Demo: `scripts/demo/demo_caps.gd` (CAPABILITIES page), new catalogue groups. In work.
