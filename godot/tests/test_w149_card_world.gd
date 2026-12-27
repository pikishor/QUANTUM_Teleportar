extends RefCounted
## w149 integration: the result card stands on an opaque plate, so the 3D city behind it is not drawn while it is up (it cost about 77 draws and 125,000 triangles a frame
## behind a screen that hid them), and it is drawn again the moment the card closes, however it closes.
## Run: tools/test.sh tests/test_w149_card_world.gd
const TIMEOUT_SECONDS := 60


func run(host: Node) -> void:
	var vp := host.get_viewport()
	var card := ResultCard.new()
	host.add_child(card)
	card.enabled = true
	await host.get_tree().process_frame
	var state := Game.state
	Game.state = &"play"
	TestLib.check(card.open({"title": "TEST", "n": 1, "credits": 100}), "a card opens")
	await host.get_tree().process_frame
	TestLib.check(vp.disable_3d, "[old fails] the city behind the opaque card is not drawn")
	card.press_next()
	TestLib.check(not card.is_open and not vp.disable_3d, "NEXT: the city is drawn again")
	Game.state = &"play"
	card.open({"title": "TEST", "n": 2, "credits": 100})
	Game.state = &"menu"                                  # something else takes the game
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	TestLib.check(not card.is_open and not vp.disable_3d, "the game taken by something else: drawn again")
	Game.state = &"play"
	card.open({"title": "TEST", "n": 3, "credits": 100})
	card.queue_free()
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	TestLib.check(not vp.disable_3d, "the card freed while open: drawn again")
	Game.state = state
