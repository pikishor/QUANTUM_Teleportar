# Audio sources (open-source recordings)

Round 4: the weapon, impact, explosion, footstep, vehicle, UI and ambience sounds that used to be synthesised (and sounded like Tetris) are built from real CC0 recordings. Every pack was fetched from OpenGameArt.org with a plain, descriptive user agent; each page was checked to show the licence CC0 before the pack was used. Nothing else is used: no CC-BY, no NC, no sampling from games or sample libraries.

Pipeline: `tools/audio/real_clips.py` cuts the clips (kept in `art_sources/audio_<group>/clips/` with the pack's licence text in `LICENSE.txt` and a `SOURCE.md`) -> `tools/audio/make_real.py` builds `godot/assets/audio/*` (real transient + our own sub-bass / tail where useful, mastered to the peak and K-weighted loudness of the sound it replaces; `tools/audio/real_levels.py` holds the numbers of the synthesised originals, so the mix table of `Sfx` and `tools/audio/check_audio.py` stays as tuned) -> `tools/audio/shrink_audio.py`. `tools/build_assets.sh` runs it after all synthesising generators. `tools/audio/write_audio_sources.py` regenerates the provenance files and this table.

## What is real now

| Sound family | Made from |
|---|---|
| Rifle shots `shot`, `shot_1..3` | AR-15, AK-47, SKS and Savage .300 recordings (Free Firearm Sound Library), sub-bass thump and a crack boost on top |
| Pistols `shot_twin`, `_1`, `_2` | 1911, Walther PPQ, Bersa |
| Revolvers `shot_rev`, `_1`, `_2` | Smith & Wesson 642, Ruger Single Six, Marlin 336, pitched down with a heavy sub |
| Shotguns `shot_scatter`, `_1`, `_2` | Mossberg, Nova, Model 12 |
| Minigun `shot_mini`, `_1..3` and burst `shot_burst`, `_1..3` | single rounds cut from PPSh-41 and Carl Gustav M45 bursts (four different rounds, so a long burst does not machine-gun one sample) |
| Pulse classes `shot_flux`, `shot_arc`, `shot_rail`, `shot_lance`, `shot_gravity` | Kenney laser / force-field samples over real firearm transients and our own sub-bass |
| Suppressed `shot_supp_*` | the 'Hollywood silencer' recording |
| Overcharged `shot_oc_*` | real laser + black-powder boom + rocket over the synthesised sub fall and shimmer |
| Distant `shot_far_*`, `enemy_shot_far_*`, `distant_gunfire_*`, `distant_boom_*` | the library's mid-distance recordings and real far explosions, low-passed |
| Enemy fire `enemy_shot*` | SMG / pistol / rifle transients with a Kenney zap, pitched down so it reads as theirs |
| Reloads, dry fire, ricochets, whizz, melee | Joaken / starninjas / Brian MacIntosh reloads, equipment clicks, metal clinks with a falling pitch, qubodup swishes |
| Impacts `impact_*`, landings, hit markers | qubodup meat / stone / metal impacts and punches, 75 CC0 breaking sounds, glass and metal hits |
| Explosions `boom*`, `explosion_small_*` | real booms (Chunky, number99, Kenney, cannon / firework bangs) over a synthesised sub-bass fall |
| Car crashes and bumps | real metal / glass / rock breaking with a thump and a street tail |
| Footsteps (asphalt, metal, stairs, tile, carpet, roof) | Fantozzi stone and sand, metal-on-concrete, subway, wood and gravel steps |
| Engines `engine_*` | qubodup racing-car loops (whole cycles, seamless); bike and heavy variants re-pitched circularly |
| Engine start, horn, car door | car engine start recordings, car sound effects pack, MedicineStorm's car door |
| UI cues `ui_*` | Kenney Interface Sounds, gopherapps UI SFX, number99 terminal beeps |
| Beds `rain_*`, `traffic_far`, `wind`, `city_hum` | Snabisch rain and traffic, a windy ambience, the 2DPIXX sci-fi city loop, crossfaded to 24 s seamless loops |
| District beds `amb_market`, `amb_foundry`, `amb_slums`, `amb_towers` (wave 146) | No source: synthesised by `godot/tools/audio/make_w146.py` (numpy only), our own work, CC0 1.0 (`art_sources/audio_w146/LICENSE.txt`, `SOURCE.md`). 12 s seamless mono loops, 0.14 MB together |

Still synthesised (no suitable CC0 source found or fetched): tyre squeal (`tyre_squeal`), `engine_hover_*`, the quantum ability sounds (blink, link, superposition, collapse: these are the game's own identity), voices (troopers, aliens, hero, radio babble), stings, heartbeat and breath, sirens, pickups.

## Music: the full-length score (wave 150)

Nineteen tracks by OpenGameArt.org musicians, every page checked for the licence CC0 1.0 on 2027-01-01. `tools/audio/make_score_w150.py` cuts them to at most three minutes, fades them, brings them to -16 LUFS (two-pass loudnorm) and encodes OGG Vorbis q3.5; the numbers are measured on the encoded files. `scripts/audio/full_score.gd` plays them; the stems below stay as the fallback and their stings as the layer on top. No person of the team has listened to them: they were picked by title, tags, tempo, loudness and spectrum.

| Track | Original file | Source | Author | Licence | Length, loudness |
|---|---|---|---|---|---|
| `score/score_title.ogg` | throughtheuniverse_3.mp3 | https://opengameart.org/content/through-the-universe | vitalezzz | CC0 1.0 | 180s, -16.2 LUFS, peak -1.7 dBFS |
| `score/score_day_0.ogg` | Synth_Wave_0.mp3 | https://opengameart.org/content/synth-wave | Pro Sensory | CC0 1.0 | 180s, -16.0 LUFS, peak -1.6 dBFS |
| `score/score_day_1.ogg` | signal_pursuit_0.mp3 | https://opengameart.org/content/signal-pursuit | vitalezzz | CC0 1.0 | 175s, -16.0 LUFS, peak -3.7 dBFS |
| `score/score_night_0.ogg` | 002_Synthwave_15k.mp3 | https://opengameart.org/content/calm-ambient-2-synthwave-15k | cynicmusic | CC0 1.0 | 172s, -15.9 LUFS, peak -1.7 dBFS |
| `score/score_night_1.ogg` | 007_Synthwave_421k.mp3 | https://opengameart.org/content/calm-relax-1-synthwave-421k | cynicmusic | CC0 1.0 | 178s, -16.0 LUFS, peak -1.9 dBFS |
| `score/score_night_2.ogg` | Ruskerdax_-_Pondering_the_Cosmos_0.mp3 | https://opengameart.org/content/pondering-the-cosmos | Ruskerdax | CC0 1.0 | 178s, -16.0 LUFS, peak -1.6 dBFS |
| `score/score_market.ogg` | the_casino_120bpm.ogg | https://opengameart.org/content/t-t-free-cyberpunk-pack-2 | tricksntraps | CC0 1.0 | 178s, -16.0 LUFS, peak -4.4 dBFS |
| `score/score_foundry.ogg` | new_factory_129bpm_0.ogg | https://opengameart.org/content/t-t-free-cyberpunk-pack-2 | tricksntraps | CC0 1.0 | 130s, -16.1 LUFS, peak -4.6 dBFS |
| `score/score_slums.ogg` | through_the_sewers_1766bpm.ogg | https://opengameart.org/content/t-t-free-cyberpunk-pack-2 | tricksntraps | CC0 1.0 | 178s, -16.0 LUFS, peak -4.9 dBFS |
| `score/score_towers.ogg` | night_club_chill_100bpm.ogg | https://opengameart.org/content/t-t-free-cyberpunk-pack-2 | tricksntraps | CC0 1.0 | 178s, -16.0 LUFS, peak -5.9 dBFS |
| `score/score_drive_0.ogg` | midnight_drive.ogg | https://opengameart.org/content/midnight-drive | congusbongus | CC0 1.0 | 178s, -15.8 LUFS, peak -1.6 dBFS |
| `score/score_drive_1.ogg` | net_infiltration_0.mp3 | https://opengameart.org/content/net-infiltration | vitalezzz | CC0 1.0 | 178s, -16.1 LUFS, peak -1.6 dBFS |
| `score/score_fly_0.ogg` | 001_Synthwave_4k_0.mp3 | https://opengameart.org/content/calm-ambient-1-synthwave-4k | cynicmusic | CC0 1.0 | 158s, -15.9 LUFS, peak -1.4 dBFS |
| `score/score_fly_1.ogg` | space_elevator_0.mp3 | https://opengameart.org/content/space-elevator | vitalezzz | CC0 1.0 | 178s, -15.9 LUFS, peak -1.8 dBFS |
| `score/score_combat_0.ogg` | ai_fight_120bpm.ogg | https://opengameart.org/content/t-t-free-cyberpunk-pack-2 | tricksntraps | CC0 1.0 | 178s, -16.0 LUFS, peak -4.4 dBFS |
| `score/score_combat_1.ogg` | brute_force_0.mp3 | https://opengameart.org/content/brute-force | vitalezzz | CC0 1.0 | 157s, -16.0 LUFS, peak -1.8 dBFS |
| `score/score_boss.ogg` | hunter-class_lifeform_1.mp3 | https://opengameart.org/content/hunter-class-lifeform | vitalezzz | CC0 1.0 | 149s, -16.0 LUFS, peak -2.1 dBFS |
| `score/score_chase.ogg` | system_overload_154bpm.ogg | https://opengameart.org/content/t-t-free-cyberpunk-pack-2 | tricksntraps | CC0 1.0 | 178s, -16.0 LUFS, peak -6.4 dBFS |
| `score/score_sneak.ogg` | orbital_graveyard_0.mp3 | https://opengameart.org/content/orbital-graveyard | vitalezzz | CC0 1.0 | 178s, -16.0 LUFS, peak -1.9 dBFS |

## Music (composed as MIDI, rendered with a SoundFont)

The music is no longer synthesised: `godot/tools/music/compose.py` composes four original tracks (explore 96 BPM, menu 64, combat 144, chase 160) plus seven theme layers as MIDI (`godot/tools/music/midi/`) and renders them with FluidSynth and the **FluidR3 GM SoundFont by Frank Wen, MIT licence** (https://musescore.org/download/fluid-soundfont.tar.gz, installed from the Ubuntu package `fluid-soundfont-gm`; licence text and SOURCE.md in `art_sources/soundfont_fluidr3_gm/`; the 148 MB `.sf2` is not committed). Tracks, stems, loop method, mastering numbers, how to run it and what was blocked or not done: **docs/MUSIC.md**. Wave 148 adds nine tracks (four districts, five kinds of ride) made the same way by `godot/tools/music/compose_w148.py`: our own notes, the same MIT SoundFont, nothing sampled from other music.

Blocked or unusable: kenney.nl returns 403 to scripts, so Kenney's packs came through their CC0 re-uploads on OpenGameArt (their License.txt is kept); the 'SuperTuxKart sound effects' pack (OpenGameArt) is one 82 s unlabelled mp3 with no way to tell skids from crashes, so it was not used; 'Footsteps Leather, Cloth, Armor' is dual-licensed OGA-BY / CC0 and was skipped to keep the list strictly CC0.

Size: art_sources clips 3.6 MB (kept in the repo so the build is reproducible); assets/audio stays inside the 25 MB budget of test_audio_budget2 (24 MB until wave 113: the roster's 19 weapon sound sets, 0.7 MB, are the addition).

## Every clip

| Clip (committed) | Original file in the pack | Source URL | Author | License | Feeds |
|---|---|---|---|---|---|
| art_sources/audio_firearm_library/clips/fl_ar15_near.ogg | Prepared SFX Library/AR-15/D_32P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ar15_mid.ogg | Prepared SFX Library/AR-15/D_24P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ak_near.ogg | Prepared SFX Library/AK-47/C_28P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ak_near2.ogg | Prepared SFX Library/AK-47/C_28P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ak_mid.ogg | Prepared SFX Library/AK-47/C_31P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_sks_near.ogg | Prepared SFX Library/SKS/U_14P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_savage_near.ogg | Prepared SFX Library/Savage 10 .300 Blackout/T_27P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_1911_near.ogg | Prepared SFX Library/1911/A_42P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_1911_mid.ogg | Prepared SFX Library/1911/A_34P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ppq_near.ogg | Prepared SFX Library/Walther PPQ/X_39P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_bersa_near.ogg | Prepared SFX Library/Bersa/F_47P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_sw642_near.ogg | Prepared SFX Library/Smith & Wesson 642/V_27P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ruger6_near.ogg | Prepared SFX Library/Ruger Single Six/S_14P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_marlin_near.ogg | Prepared SFX Library/Marlin 336/I_22P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_mosin_near.ogg | Prepared SFX Library/Mosin Nagant/M_21P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_1917_near.ogg | Prepared SFX Library/1917/B_24P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_mossberg_near.ogg | Prepared SFX Library/Mossberg/N_30P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_mossberg_mid.ogg | Prepared SFX Library/Mossberg/N_26P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_nova_near.ogg | Prepared SFX Library/Nova/O_21P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_model12_near.ogg | Prepared SFX Library/Model 12/K_22P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ppsh_r0.ogg | Prepared SFX Library/PPSh/P_34P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ppsh_r1.ogg | Prepared SFX Library/PPSh/P_34P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ppsh_r2.ogg | Prepared SFX Library/PPSh/P_34P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ppsh_r3.ogg | Prepared SFX Library/PPSh/P_34P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_cg_r0.ogg | Prepared SFX Library/Carl Gustav M45/G_35P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_cg_r1.ogg | Prepared SFX Library/Carl Gustav M45/G_35P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_cg_r2.ogg | Prepared SFX Library/Carl Gustav M45/G_35P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_cg_r3.ogg | Prepared SFX Library/Carl Gustav M45/G_35P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_cg_single.ogg | Prepared SFX Library/Carl Gustav M45/G_31P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_firearm_library/clips/fl_ak_burst_mid.ogg | Prepared SFX Library/AK-47/C_36P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_firearm_library/clips/fl_ppsh_burst_mid.ogg | Prepared SFX Library/PPSh/P_22P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_firearm_library/clips/fl_ak_burst_mid2.ogg | Prepared SFX Library/AK-47/C_34P.wav | https://opengameart.org/content/the-free-firearm-sound-library | The Free Firearm Sound Library team (uploaded by Ylmir) | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_gunshot_singles/clips/lark_blackpowder.ogg | Black_Powder.wav | https://opengameart.org/content/gunshots | LarkPay | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_gunshot_singles/clips/silencer.ogg | silencer.wav | https://opengameart.org/content/hollywood-style-pistol-silencer-sound-effect | bart (uploader) | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_gunshot_singles/clips/reload_ar.ogg | assaultriflereload1_0.wav | https://opengameart.org/content/gun-reload-sounds | Joaken | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_gunshot_singles/clips/reload_pistol.ogg | gunreload1.wav | https://opengameart.org/content/gun-reload-sounds | Joaken | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_gunshot_singles/clips/reload_clip2.ogg | clipload2.wav | https://opengameart.org/content/gun-reload-sound-effects | Brian MacIntosh | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_gunshot_singles/clips/reload_starninjas.ogg | gun_reload.2.ogg | https://opengameart.org/content/2-gun-reloads | starninjas | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_gunshot_singles/clips/shotgun_cock.ogg | shotguncock_0.wav | https://opengameart.org/content/gun-reload-sounds | Joaken | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_gunshot_singles/clips/equip_click_a.ogg | equipmentclicks.wav | https://opengameart.org/content/equipment-clicks-ii | anonymous uploader | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_gunshot_singles/clips/equip_click_b.ogg | equipmentclicks.wav | https://opengameart.org/content/equipment-clicks-ii | anonymous uploader | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_kenney_scifi/clips/kn_laser_s0.ogg | Audio/laserSmall_000.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_s1.ogg | Audio/laserSmall_001.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_s2.ogg | Audio/laserSmall_002.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_s3.ogg | Audio/laserSmall_003.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_l0.ogg | Audio/laserLarge_000.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_l2.ogg | Audio/laserLarge_002.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_l3.ogg | Audio/laserLarge_003.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_r0.ogg | Audio/laserRetro_000.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_laser_r4.ogg | Audio/laserRetro_004.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_forcefield0.ogg | Audio/forceField_000.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_forcefield2.ogg | Audio/forceField_002.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_expl_crunch0.ogg | Audio/explosionCrunch_000.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_kenney_scifi/clips/kn_expl_crunch2.ogg | Audio/explosionCrunch_002.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_kenney_scifi/clips/kn_expl_crunch3.ogg | Audio/explosionCrunch_003.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_kenney_scifi/clips/kn_expl_crunch4.ogg | Audio/explosionCrunch_004.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_kenney_scifi/clips/kn_lowexpl0.ogg | Audio/lowFrequency_explosion_000.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_lowexpl1.ogg | Audio/lowFrequency_explosion_001.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_kenney_scifi/clips/kn_impact_metal4.ogg | Audio/impactMetal_004.ogg | https://opengameart.org/content/sci-fi-sounds | Kenney (kenney.nl), re-uploaded by FiveBrosStopMosYT | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_scifi_number99/clips/sf50_shoot1.ogg | shoot_01.ogg | https://opengameart.org/content/50-cc0-sci-fi-sfx | number99 | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_scifi_number99/clips/sf50_shoot2.ogg | shoot_02.ogg | https://opengameart.org/content/50-cc0-sci-fi-sfx | number99 | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_scifi_number99/clips/sf50_expl1.ogg | explosion_01.ogg | https://opengameart.org/content/50-cc0-sci-fi-sfx | number99 | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_scifi_number99/clips/sf50_rocket.ogg | rocket_01.ogg | https://opengameart.org/content/50-cc0-sci-fi-sfx | number99 | CC0 | explosions, distant booms and gunfire, car crashes and bumps; weapon shots (all classes), enemy fire, melee |
| art_sources/audio_scifi_number99/clips/sf50_retro_laser1.ogg | retro_laser_01.ogg | https://opengameart.org/content/50-cc0-sci-fi-sfx | number99 | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_scifi_number99/clips/sf60_21a.ogg | sfx_21a.ogg | https://opengameart.org/content/60-cc0-sci-fi-sfx | number99 | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_explosion_singles/clips/expl_n99.ogg | explosion.wav | https://opengameart.org/content/explosion-0 | number99 | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/expl_chunky.ogg | Chunky_Explosion.mp3 | https://opengameart.org/content/chunky-explosion | looneybits | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/expl_muffled.ogg | NenadSimic_-_Muffled_Distant_Explosion.wav | https://opengameart.org/content/muffled-distant-explosion | NenadSimic (uploaded by Cokabear) | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/expl_far.ogg | explosion_somewhere_far.mp3 | https://opengameart.org/content/explosion-somewhere-far | ripple182 | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/bang_01.ogg | bang_01.ogg | https://opengameart.org/content/25-cc0-bang-firework-sfx | Snabisch | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/bang_06.ogg | bang_06.ogg | https://opengameart.org/content/25-cc0-bang-firework-sfx | Snabisch | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/bang_cannon2.ogg | cannon_02.ogg | https://opengameart.org/content/25-cc0-bang-firework-sfx | Snabisch | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_explosion_singles/clips/bang_cannon4.ogg | cannon_04.ogg | https://opengameart.org/content/25-cc0-bang-firework-sfx | Snabisch | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_impact_punch/clips/qi_meat1.ogg | qubodupImpact/qubodupImpactMeat01.ogg | https://opengameart.org/content/impact | qubodup (pack uploaded as artificialintel...) | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/qi_meat2.ogg | qubodupImpact/qubodupImpactMeat02.ogg | https://opengameart.org/content/impact | qubodup (pack uploaded as artificialintel...) | CC0 | hit markers; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/qi_stone.ogg | qubodupImpact/qubodupImpactStone.ogg | https://opengameart.org/content/impact | qubodup (pack uploaded as artificialintel...) | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/qi_metal.ogg | qubodupImpact/qubodupImpactMetal.ogg | https://opengameart.org/content/impact | qubodup (pack uploaded as artificialintel...) | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/qp_punch1.ogg | qubodupPunch/qubodupPunch01.ogg | https://opengameart.org/content/punch | qubodup (pack uploaded by looneybits) | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/qp_punch3.ogg | qubodupPunch/qubodupPunch03.ogg | https://opengameart.org/content/punch | qubodup (pack uploaded by looneybits) | CC0 | hit markers |
| art_sources/audio_impact_punch/clips/qp_punch4.ogg | qubodupPunch/qubodupPunch04.ogg | https://opengameart.org/content/punch | qubodup (pack uploaded by looneybits) | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/qp_punch5.ogg | qubodupPunch/qubodupPunch05.ogg | https://opengameart.org/content/punch | qubodup (pack uploaded by looneybits) | CC0 | hit markers |
| art_sources/audio_impact_punch/clips/mi_bing.ogg | bing1.wav | https://opengameart.org/content/metal-impact-sounds | Brian MacIntosh (Hazmat Harry) | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_impact_punch/clips/mi_clink1.ogg | clink1_0.wav | https://opengameart.org/content/metal-impact-sounds | Brian MacIntosh (Hazmat Harry) | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_impact_punch/clips/mi_clink2.ogg | clink2.wav | https://opengameart.org/content/metal-impact-sounds | Brian MacIntosh (Hazmat Harry) | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_impact_punch/clips/mi_clink3.ogg | clink3.wav | https://opengameart.org/content/metal-impact-sounds | Brian MacIntosh (Hazmat Harry) | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings; reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_impact_punch/clips/mi_thud2.ogg | thud2.wav | https://opengameart.org/content/metal-impact-sounds | Brian MacIntosh (Hazmat Harry) | CC0 | explosions, distant booms and gunfire, car crashes and bumps; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/mi_thud3.ogg | thud3.wav | https://opengameart.org/content/metal-impact-sounds | Brian MacIntosh (Hazmat Harry) | CC0 | explosions, distant booms and gunfire, car crashes and bumps; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_impact_punch/clips/crash_qubodup.ogg | qubodup-crash.ogg | https://opengameart.org/content/crash-collision | Luca Pixel | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_impact_punch/clips/glass_break.ogg | glass_breaking.wav | https://opengameart.org/content/glass-break | anonymous uploader (made for Duckstruction) | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_hit12.ogg | bfh1_hit_12.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_glass_b01.ogg | bfh1_glass_breaking_01.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_glass_b02.ogg | bfh1_glass_breaking_02.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_breaking_falling_75/clips/br_glass_h02.ogg | bfh1_glass_hit_02.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_breaking_falling_75/clips/br_metal_h02.ogg | bfh1_metal_hit_02.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_metal_h03.ogg | bfh1_metal_hit_03.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_breaking_falling_75/clips/br_metal_h04.ogg | bfh1_metal_hit_04.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_metal_f01.ogg | bfh1_metal_falling_01.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_rock_h01.ogg | bfh1_rock_hit_01.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_breaking_falling_75/clips/br_rock_b01.ogg | bfh1_rock_breaking_01.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_breaking_falling_75/clips/br_rock_f09.ogg | bfh1_rock_falling_09.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_breaking_falling_75/clips/br_fall04.ogg | bfh1_falling_04.ogg | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | frances | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_cc0_100/clips/c2_stones1.ogg | sfx100v2_stones_01.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_cc0_100/clips/c2_stones2.ogg | sfx100v2_stones_02.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_cc0_100/clips/c2_stones3.ogg | sfx100v2_stones_03.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_cc0_100/clips/c2_metal_h1.ogg | sfx100v2_metal_hit_01.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_cc0_100/clips/c2_glass1.ogg | sfx100v2_glass_01.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_cc0_100/clips/c2_glass3.ogg | sfx100v2_glass_03.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_cc0_100/clips/c2_glass6.ogg | sfx100v2_glass_06.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_cc0_100/clips/c2_slam.ogg | slam_02.ogg | https://opengameart.org/content/100-cc0-sfx | aijikl | CC0 | explosions, distant booms and gunfire, car crashes and bumps |
| art_sources/audio_footsteps/clips/st_stone_l1.ogg | Fantozzi-footsteps/ogg/Fantozzi-StoneL1.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_footsteps/clips/st_stone_l2.ogg | Fantozzi-footsteps/ogg/Fantozzi-StoneL2.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_stone_l3.ogg | Fantozzi-footsteps/ogg/Fantozzi-StoneL3.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_stone_r1.ogg | Fantozzi-footsteps/ogg/Fantozzi-StoneR1.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_stone_r2.ogg | Fantozzi-footsteps/ogg/Fantozzi-StoneR2.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_footsteps/clips/st_stone_r3.ogg | Fantozzi-footsteps/ogg/Fantozzi-StoneR3.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sand_l1.ogg | Fantozzi-footsteps/ogg/Fantozzi-SandL1.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sand_l2.ogg | Fantozzi-footsteps/ogg/Fantozzi-SandL2.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sand_r1.ogg | Fantozzi-footsteps/ogg/Fantozzi-SandR1.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sand_r2.ogg | Fantozzi-footsteps/ogg/Fantozzi-SandR2.ogg | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (Freesound), uploaded by Raassh | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_01.ogg | metal_steps_01.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_03.ogg | metal_steps_03.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_05.ogg | metal_steps_05.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_07.ogg | metal_steps_07.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_09.ogg | metal_steps_09.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_footsteps/clips/st_metal_11.ogg | metal_steps_11.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_13.ogg | metal_steps_13.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_15.ogg | metal_steps_15.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_17.ogg | metal_steps_17.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_footsteps/clips/st_metal_21.ogg | metal_steps_21.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_metal_25.ogg | metal_steps_25.wav | https://opengameart.org/content/metal-footsteps-on-concrete | anonymous uploader | CC0 | footsteps per surface; impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_footsteps/clips/st_sub_1.ogg | 01-footstep_0.ogg | https://opengameart.org/content/footsteps-0 | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sub_2.ogg | 02-footstep.ogg | https://opengameart.org/content/footsteps-0 | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sub_3.ogg | 03-footstep.ogg | https://opengameart.org/content/footsteps-0 | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_sub_4.ogg | 04-footstep.ogg | https://opengameart.org/content/footsteps-0 | anonymous uploader | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_wood1.ogg | wood01.ogg | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | qubodup | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_wood2.ogg | wood02.ogg | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | qubodup | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_wood3.ogg | wood03.ogg | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | qubodup | CC0 | footsteps per surface |
| art_sources/audio_footsteps/clips/st_stone01.ogg | stone01.ogg | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | qubodup | CC0 | impacts (flesh, concrete, metal, glass, asphalt), landings |
| art_sources/audio_footsteps/clips/st_gravel.ogg | gravel.ogg | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | qubodup | CC0 | footsteps per surface |
| art_sources/audio_cc0_100/clips/st_c2_01.ogg | sfx100v2_footstep_01.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | footsteps per surface |
| art_sources/audio_cc0_100/clips/st_c2_02.ogg | sfx100v2_footstep_02.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | footsteps per surface |
| art_sources/audio_cc0_100/clips/st_c2_wood1.ogg | sfx100v2_footstep_wood_01.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | footsteps per surface |
| art_sources/audio_cc0_100/clips/st_c2_wood3.ogg | sfx100v2_footstep_wood_03.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | footsteps per surface |
| art_sources/audio_cc0_100/clips/st_c2_wood4.ogg | sfx100v2_footstep_wood_04.ogg | https://opengameart.org/content/100-cc0-sfx-2 | geekygnome | CC0 | footsteps per surface |
| art_sources/audio_vehicles/clips/veh_loop0.flac | loop_0.wav | https://opengameart.org/content/racing-car-engine-sound-loops | qubodup | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_loop1.flac | loop_1_0.wav | https://opengameart.org/content/racing-car-engine-sound-loops | qubodup | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_loop3.flac | loop_3_0.wav | https://opengameart.org/content/racing-car-engine-sound-loops | qubodup | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_loop5.flac | loop_5_0.wav | https://opengameart.org/content/racing-car-engine-sound-loops | qubodup | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_start1.ogg | generic_car_startengine.wav | https://opengameart.org/content/car-engine-start-01 | uploader not named on the page | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_start2.ogg | Car_Engine_Start_Up.ogg | https://opengameart.org/content/car-sound-effects-pack-low-quality | anonymous uploader | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_horn.ogg | Car_Horn.ogg | https://opengameart.org/content/car-sound-effects-pack-low-quality | anonymous uploader | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_door_close.ogg | door_closing.wav | https://opengameart.org/content/cardoorsfx | MedicineStorm | CC0 | engines, engine start, horn, car door |
| art_sources/audio_vehicles/clips/veh_door_close2.ogg | Car_Door_Close.ogg | https://opengameart.org/content/car-sound-effects-pack-low-quality | anonymous uploader | CC0 | engines, engine start, horn, car door |
| art_sources/audio_swishes/clips/sw_1.ogg | swishes/swish-3.wav | https://opengameart.org/content/swishes-sound-pack | qubodup | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_swishes/clips/sw_2.ogg | swishes/swish-4.wav | https://opengameart.org/content/swishes-sound-pack | qubodup | CC0 | weapon shots (all classes), enemy fire, melee; reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_swishes/clips/sw_3.ogg | swishes/swish-7.wav | https://opengameart.org/content/swishes-sound-pack | qubodup | CC0 | weapon shots (all classes), enemy fire, melee; reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_swishes/clips/sw_4.ogg | swishes/swish-9.wav | https://opengameart.org/content/swishes-sound-pack | qubodup | CC0 | weapon shots (all classes), enemy fire, melee |
| art_sources/audio_swishes/clips/sw_5.ogg | swishes/swish-12.wav | https://opengameart.org/content/swishes-sound-pack | qubodup | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_swishes/clips/sw_7.ogg | swishes/swish-1.wav | https://opengameart.org/content/swishes-sound-pack | qubodup | CC0 | reloads, dry fire, ricochets, bullet whizz |
| art_sources/audio_ui_sounds/clips/ui_click2.ogg | click2.wav | https://opengameart.org/content/51-ui-sound-effects-buttons-switches-and-clicks | gopherapps | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_click3.ogg | Audio/click_003.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_tick2.ogg | Audio/tick_002.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_tick4.ogg | Audio/tick_004.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | hit markers; UI cues |
| art_sources/audio_kenney_interface/clips/ki_select3.ogg | Audio/select_003.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_confirm3.ogg | Audio/confirmation_003.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_confirm4.ogg | Audio/confirmation_004.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | hit markers; UI cues |
| art_sources/audio_kenney_interface/clips/ki_back2.ogg | Audio/back_002.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_error2.ogg | Audio/error_002.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_error4.ogg | Audio/error_004.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_toggle3.ogg | Audio/toggle_003.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_scroll1.ogg | Audio/scroll_001.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_bong1.ogg | Audio/bong_001.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_question1.ogg | Audio/question_001.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_glass1.ogg | Audio/glass_001.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_drop4.ogg | Audio/drop_004.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_maximize5.ogg | Audio/maximize_005.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_kenney_interface/clips/ki_minimize6.ogg | Audio/minimize_006.ogg | https://opengameart.org/content/interface-sounds | Kenney (kenney.nl), uploaded by MedicineStorm | CC0 | UI cues |
| art_sources/audio_scifi_number99/clips/sf_term09.ogg | terminal_09.ogg | https://opengameart.org/content/50-cc0-sci-fi-sfx | number99 | CC0 | UI cues |
| art_sources/audio_ambience/clips/amb_rain_a.ogg | 1.ogg | https://opengameart.org/content/rain-loopable | Snabisch | CC0 | ambience beds (rain, traffic, wind, city hum) |
| art_sources/audio_ambience/clips/amb_rain_b.ogg | 2.ogg | https://opengameart.org/content/rain-loopable | Snabisch | CC0 | ambience beds (rain, traffic, wind, city hum) |
| art_sources/audio_ambience/clips/amb_rain_c.ogg | 4.ogg | https://opengameart.org/content/rain-loopable | Snabisch | CC0 | ambience beds (rain, traffic, wind, city hum) |
| art_sources/audio_ambience/clips/amb_traffic.ogg | gatve_Varniu_2.ogg | https://opengameart.org/content/high-traffic-road-sounds | Snabisch | CC0 | ambience beds (rain, traffic, wind, city hum) |
| art_sources/audio_ambience/clips/amb_wind.ogg | windy_ambiance_0.ogg | https://opengameart.org/content/windy-ambient-noise | anonymous uploader | CC0 | ambience beds (rain, traffic, wind, city hum) |
| art_sources/audio_ambience/clips/amb_city.ogg | busy_cyberworld.ogg | https://opengameart.org/content/scifi-city-ambient-loop | 2DPIXX | CC0 | ambience beds (rain, traffic, wind, city hum) |

## Water (wave 104, tools/audio/make_water.py)
| clip | original file | page | author | licence | feeds |
|---|---|---|---|---|---|
| art_sources/audio_water/clips/wsp_a.ogg | splash_02.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_splash_0 |
| art_sources/audio_water/clips/wsp_b.ogg | splash_04.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_splash_1 |
| art_sources/audio_water/clips/wsp_c.ogg | splash_05.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_splash_2 |
| art_sources/audio_water/clips/wsp_d.ogg | splash_08.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_splash_3 |
| art_sources/audio_water/clips/wbig_a.ogg | splash_01.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_splash_big_0 |
| art_sources/audio_water/clips/wbig_b.ogg | splash_07.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_splash_big_1 |
| art_sources/audio_water/clips/wwade_a.ogg | splash_09.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_wade_0 |
| art_sources/audio_water/clips/wwade_b.ogg | splash_10.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_wade_1 |
| art_sources/audio_water/clips/wwade_c.ogg | splash_15.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_wade_2 |
| art_sources/audio_water/clips/wstroke_a.ogg | splash_06.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_stroke_0 |
| art_sources/audio_water/clips/wstroke_b.ogg | splash_12.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_stroke_1 |
| art_sources/audio_water/clips/wstroke_c.ogg | splash_14.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_stroke_2 |
| art_sources/audio_water/clips/wbubble.ogg | bubble_01.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_bubble |
| art_sources/audio_water/clips/wriver_loop.ogg | loop_water_02.ogg | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | OpenGameArt uploader (see the page) | CC0 | water_river |
| art_sources/audio_water/clips/wsurf_loop.ogg | wave_01_cc0-18363__jasinski__alkaibeach.flac | https://opengameart.org/content/beach-ocean-waves | qubodup (upload), jasinski (recording) | CC0 | water_surf |

| art_sources/audio_animals/clips/*.ogg | see art_sources/audio_animals/SOURCE.md | https://opengameart.org/content/wolf-monster-sound (also bird-chirping-sounds, forest-bird-sounds, ambient-bird-sounds, sheep-baa, solo-seagull-sound-effects, sci-fi-aliens-and-cows-pack) | various OpenGameArt uploaders (see the pages) | CC0 | animal_wolf, animal_coyote, animal_gull, animal_bird, animal_sheep, animal_goat, animal_cow, animal_horse (eagle, dolphin, snort are synthesized) |
