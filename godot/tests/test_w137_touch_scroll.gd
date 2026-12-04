extends RefCounted
## WAVE 137 controls audit, finding 1 (broken): THE QUANTUM PAD LIST CANNOT BE SCROLLED WITH A FINGER, AND ROWS THAT ARE NOT ON SCREEN FIRE.
## The real main scene as an 844x390 phone, every pad found (17: the list is longer than its panel), a REAL finger (InputEventScreenTouch / InputEventScreenDrag).
##   a row the list has scrolled out of sight is not under a finger: TouchButtons.button_at at its place answers with another control or nothing, a tap there teleports nobody;
##   a drag of 200 px inside the list scrolls it and presses nothing;
##   the last row can be reached by scrolling and a still tap on it teleports there (the buttons still work).
## On the code before wave 137 the first two fail: the hidden row was returned (a tap under the panel moved the hero 2.9 km) and scroll_vertical stayed 0.
## Run: tools/test.sh tests/test_w137_touch_scroll.gd

const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
var a: Audit


func _scroll_of(rt: RoamTravel) -> ScrollContainer:
	var l := rt._root.find_children("*", "ScrollContainer", true, false)
	return l[0] as ScrollContainer if not l.is_empty() else null


func run(h: Node) -> void:
	a = Audit.new()
	a.quiet = true
	var ok := await a.boot(h, "w137scroll")
	TestLib.check(ok, "main.tscn boots as a phone")
	if not ok:
		return
	(Game.progress as Progress).new_campaign()
	Game.state = &"play"
	await a.frames(20)
	var rw := RoamWorld.instance
	var p := Game.player as Player
	TestLib.check(rw != null and rw.travel != null, "the roam world and its fast travel exist")
	if rw == null or rw.travel == null:
		await a.shutdown()
		return
	rw.events.enabled = false
	for pd in RoamData.pads():
		rw.pads_found[pd["id"]] = true
	var rt := rw.travel
	var hub: Vector3 = RoamData.pad(&"hub")["pos"]
	rt._quiet = &""
	p.teleport_to(hub + Vector3(0.5, 1.0, 0.0))
	var opened := await a.until(func() -> bool: return rt.panel_open, 600)
	await a.frames(6)
	TestLib.check(opened and rt.button_ids().size() == RoamData.PAD_DEFS.size() - 1, "on the hub pad the panel lists every other pad (%d rows)" % rt.button_ids().size())
	if not opened:
		await a.shutdown()
		return
	var tb := a.root.get_node_or_null("TouchButtons") as TouchButtons
	var sc := _scroll_of(rt)
	TestLib.check(tb != null and sc != null, "the finger layer and the list are there")
	var view := sc.get_global_rect()
	var hidden: Array[Button] = []
	var shown: Array[Button] = []
	for id: StringName in rt.button_ids():
		var b: Button = rt._buttons[id]
		if view.has_point(b.get_global_rect().get_center()):
			shown.append(b)
		elif not view.intersects(b.get_global_rect()):
			hidden.append(b)
	TestLib.check(hidden.size() >= 2 and shown.size() >= 2, "the list is longer than its panel: %d rows in view, %d scrolled out of sight" % [shown.size(), hidden.size()])
	# (a) a row that is not drawn is not under a finger
	var leaks := 0
	var under := Vector2.INF                                    # a point of a hidden row that lies below the whole panel
	for b in hidden:
		var c := b.get_global_rect().get_center()
		var got := tb.button_at(c)
		if got == b:
			leaks += 1
		if c.y > rt.panel_rect().end.y + 4.0 and c.y < a.vp().y - 4.0:
			under = c
	TestLib.check(leaks == 0, "a row scrolled out of sight is not the button under a finger at its place (%d of %d hidden rows answered there)" % [leaks, hidden.size()])
	var pos0 := p.global_position
	if under != Vector2.INF:
		TestLib.check(tb.button_at(under) == null, "under the panel, where a hidden row would stand, there is no button (%s)" % str(under))
		a.tc.controls_on = false                                # the tap is about the list alone: no stick, no look
		await a.tap(under)
		a.tc.controls_on = true
	else:
		var hc := hidden[hidden.size() - 1].get_global_rect().get_center()
		await a.tap(Vector2(hc.x, minf(hc.y, a.vp().y - 6.0)))
	await a.frames(6)
	TestLib.check(rt.trips == 0 and p.global_position.distance_to(pos0) < 5.0, "a tap where a hidden row would stand teleports nobody (trips %d, moved %.0f m)" % [rt.trips, p.global_position.distance_to(pos0)])
	if not rt.panel_open:                                       # the old code: the hero is gone; bring the panel back for the rest
		rt._quiet = &""
		rt._cool = 0.0
		rt.trips = 0
		p.teleport_to(hub + Vector3(0.5, 1.0, 0.0))
		await a.until(func() -> bool: return rt.panel_open, 600)
		await a.frames(6)
		sc = _scroll_of(rt)
		view = sc.get_global_rect()
	# (b) a drag inside the list scrolls it and presses nothing
	var from := Vector2(view.get_center().x, view.end.y - 20.0)
	var to := Vector2(from.x, maxf(view.position.y + 10.0, from.y - 200.0))
	var presses0 := TouchButtons.presses
	await a.drag(from, to, 8)
	await a.frames(4)
	TestLib.check(rt.panel_open and sc.scroll_vertical > 0, "a finger dragged %d px up the list scrolls it (scroll_vertical %d)" % [int(from.y - to.y), sc.scroll_vertical if is_instance_valid(sc) else -1])
	TestLib.check(rt.trips == 0 and TouchButtons.presses == presses0, "the drag presses no row (trips %d, presses %d -> %d)" % [rt.trips, presses0, TouchButtons.presses])
	# (c) the last row is reached by scrolling and a still tap on it teleports
	if rt.panel_open:
		var last: Button = null
		for id: StringName in rt.button_ids():
			var b: Button = rt._buttons[id]
			if last == null or b.get_global_rect().position.y > last.get_global_rect().position.y:
				last = b
		var last_id: StringName = rt._buttons.find_key(last)
		for i in 8:
			if view.encloses(last.get_global_rect()):
				break
			await a.drag(from, to, 6)
			await a.frames(2)
		TestLib.check(view.grow(1.0).encloses(last.get_global_rect()), "scrolling brings the last row (%s) into the panel" % last.text)
		var went: Array = []
		rt.travelled.connect(func(_f: StringName, t: StringName) -> void: went.append(t))
		await a.tap(last.get_global_rect().get_center())
		await a.frames(6)
		TestLib.check(went == [last_id], "a still tap on that row teleports to it (%s, asked %s)" % [str(went), last_id])
	rw.pads_found.clear()
	await a.shutdown()
