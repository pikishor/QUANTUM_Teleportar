# w150-rooms progress (finished)
## Done
- Walk-in towers: textured, normal-mapped, lamp-lit shader; furniture models and bevelled joinery; skirting, cornice, pilasters, beams; toilets and kitchens behind doors that open; columns; contact shadows; lamps, screens, plants and bottles break.
- USE rooms: normal maps, angled corners, beams, hall galleries, toilet / kitchen rooms, doors that open, street seen by day or night.
- Street shops: plaster grain, beams and cornice.
- Indoor HUD: cores line off, room status plate goes after 7 s.
- Frames: docs/sprint/w150_rooms/ (before, after LOW, after HIGH).
## Open
- USE rooms have no walkable upper floor, stairs or roof exit (the gallery is scenery).
- No new hospital theatre or police armoury; people do not use furniture differently; tower screens are still pictures; breakables only in towers.
- test_w149_rooms "nobody is drawn against the lens" fails, also with W150R_OLD=1.
- Walk-in street shops have no new capture.

## Checker section (supersedes "Open" above where it differs)
Done by the checker:
- Walk-in towers: every floor is laid out (tower_rooms.gd): corridors, flats / suites / offices with doorways and doors, room uses that differ per building, wallpaper, wainscot, pictures, pendants; lobbies with a reception, slat wall, raised lounge (two steps up), runners; shops with shelf rows, bottle fridges and a checkout; warehouses with racks on both halves; books on bookcases.
- Floors are made on a worker thread: asking for a new floor no longer holds the game.
- Skinned people sit, phone, read and work; the hero stops at people who stand; they do not swallow bullets (they stand on the layer only the hero walks against).
- USE rooms: bank and club halls with a stair one can walk up to a gallery; police armoury; clean lit public rooms, stone mouldings in place of brass lines, scanned marble, true furniture colours (the scanned leather tinted every cloth, cistern and beam brown).
- Bugs found and fixed: lobby column on the customer's BUY spot; CHANGE CLOTHES taking LEAVE's place at a door; checkpoint hack unreachable with an extra room; cargo bay stair against a guard's place.
- Frames: checker_towers_high.jpg, checker_towers_low.jpg, checker_use_rooms.jpg.
Still weak:
- Only bank and club USE rooms (and tall enough halls) have an upper level; the others have one floor and no roof exit. No hospital theatre.
- USE rooms share one set of furniture models; breakables only in towers; windows of USE rooms are a picture.
- The on-screen buttons are as many as before; only the cores line and the status plate went.
- Very tall alien bystanders (a street body) look out of scale under a 3.4 m ceiling.
- test_critic_w134_b now looks along the hall before its cases: the floor it used was one open room and has walls now. Its checks are unchanged.
