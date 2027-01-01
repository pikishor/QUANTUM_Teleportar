# Wave 150: the owner's orders after playing Wave 149 (owner's rating: 5/10)

The independent score said 7.2; the owner, who played it, says **5/10**. The owner's rating counts. "Definitely some improvement", but "many many things missing or wrong".

Owner's words:
- "train is not detailed. Buildings are not detailed."
- "what are the total capabilities of hero moving and accessing it in blink of an eye like easiness"
- "Also background music."
- "add more vibration which can be turned off but should feel like game"
- "going in a building I still see just a box. It should be full detailed like a building."
- "different portions of game like fire being more realistic etc."
- "damage etc on buildings and cars and places etc don't come back" (read as: damage must STAY)
- "I can't be reviewing each details use sonnet low 5.6 and opus low 5.6 to make it 8/10 at least"

So: no samples for the owner to approve; the team judges its own pictures strictly, from the player's camera, and redoes what still looks like a box.

## Causes found in the code
| Complaint | Cause |
|---|---|
| Train | `rail/train_kit.gd`: box cars in flat vertex paint, no textures |
| Buildings | `world/building_meshes.gd`: one to three stacked boxes, windows painted by the shader; 3D kit parts only within 48 m |
| Rooms | most USE doors open into one or a few plain box rooms (`interiors/`); tall "block" towers have floors and stairs (`tower_floors.gd`) but plain rooms |
| Hero moves | 15+ moves behind small chips, flicks and MORE; TELEPORT is a 42 px chip |
| Music | every track is an 11 to 30 s loop rendered from General MIDI; nobody has listened |
| Vibration | ordinary shots and hits are 5 to 6 ms, lifted to the 18 ms minimum at 15 % strength: not felt |
| Fire | flat billboards from one flipbook |
| Damage | bullet marks 18 s, props 40 s, cars 25 to 40 s, wall damage forgotten after 150 s; 8 / 16 / 24 marks live |

## Parts
1. **hero**: moves in the blink of an eye, HERO POWERS screen, vibration, music, camera and collision faults.
2. **city**: building exteriors, trains and stations, ULTRA graphics tier.
3. **rooms**: whole buildings inside.
4. **fire**: fire, smoke and explosions; damage that stays and is saved; REPAIR CITY.

## Rules that stand
Nothing is deleted or made smaller. LOW, MED and HIGH limits in `perf_probe.gd` are not raised. Sound folder limit: 27 MB becomes 100 MB (in the plan shown to the owner). ULTRA is a NEW tier with its own budget, chosen by the player, never picked automatically until a real phone has run it.
