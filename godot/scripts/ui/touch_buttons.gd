class_name TouchButtons
extends Node
## Makes every plain Button answer a finger. `emulate_mouse_from_touch` is off in this project (the sticks and the look pad need real touches), and a Godot Button only answers the
## mouse: so on a phone the map's CLOSE / MISSIONS / ZOOM / filter chips, the garage, the fast-travel list and even the watchdog's rescue BACK never fired (owner rounds 4 to 7:
## "opening the map, no back button works"). The desktop tests clicked them with a mouse and passed. This node sits last under the root, so it sees a touch before anything else:
## a press on a visible, enabled button is taken, and the lift on the same button presses it (a toggle flips first). Nothing else gets that touch.
## Wave 137 (the QUANTUM PAD list of 17 pads: six rows hidden, no way to reach them, and a tap BELOW the panel teleported the hero 2.9 km):
##   a button answers only where it is SEEN: a point outside a ScrollContainer or a clipping parent of the button is not on it (clipped_out);
##   a finger that goes down inside a ScrollContainer (on a row or between rows) and travels SCROLL_START px scrolls the list and presses nothing; a still finger presses on the lift.

static var presses := 0                       ## buttons pressed by a finger (tests)
var _held := {}                               ## finger index -> BaseButton
const SCROLL_START := 16.0                    ## canvas px a finger travels inside a list before the press becomes a scroll
static var scrolls := 0                       ## fingers that scrolled a list (tests)
var _scroll := {}                             ## finger index -> [ScrollContainer, press position, scrolling]


static func ensure(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("TouchButtons") == null:
		var n := TouchButtons.new()
		n.name = "TouchButtons"
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(n)


static func _layer_of(c: Node) -> int:
	var n := c
	while n != null:
		if n is CanvasLayer:
			return (n as CanvasLayer).layer
		n = n.get_parent()
	return 0


## The top-most visible, enabled button under `pos` (the highest canvas layer, then the last in tree order).
func button_at(pos: Vector2) -> BaseButton:
	var best: BaseButton = null
	var best_layer: int = -1000000
	for n in get_tree().root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b == null or b.disabled or not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not b.get_global_rect().has_point(pos) or clipped_out(b, pos):
			continue
		var l := _layer_of(b)
		if l >= best_layer:
			best = b
			best_layer = l
	return best


## True when `pos` is outside a ScrollContainer or a clip_contents parent of `c`: that part of the control is not drawn, so a finger there is not on it.
static func clipped_out(c: Control, pos: Vector2) -> bool:
	var n := c.get_parent()
	while n != null:
		var pc := n as Control
		if pc != null and (pc is ScrollContainer or pc.clip_contents) and not pc.get_global_rect().has_point(pos):
			return true
		n = n.get_parent()
	return false


## The part of `c` that is drawn (its rectangle cut by every ScrollContainer and clipping parent above it); no area when it is scrolled out of sight.
static func seen_rect(c: Control) -> Rect2:
	var r := c.get_global_rect()
	var n := c.get_parent()
	while n != null:
		var pc := n as Control
		if pc != null and (pc is ScrollContainer or pc.clip_contents):
			r = r.intersection(pc.get_global_rect())
		n = n.get_parent()
	return r


## The top-most visible list (ScrollContainer that can scroll) under `pos`, null for none.
func scroll_at(pos: Vector2) -> ScrollContainer:
	var best: ScrollContainer = null
	var best_layer: int = -1000000
	for n in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if sc == null or not sc.is_visible_in_tree() or not sc.get_global_rect().has_point(pos) or clipped_out(sc, pos):
			continue
		var bar := sc.get_v_scroll_bar()
		var hbar := sc.get_h_scroll_bar()
		if (bar == null or bar.max_value <= bar.page) and (hbar == null or hbar.max_value <= hbar.page):
			continue                                   # everything fits: nothing to scroll
		var l := _layer_of(sc)
		if l >= best_layer:
			best = sc
			best_layer = l
	return best


func _input(event: InputEvent) -> void:
	var dg := event as InputEventScreenDrag
	if dg != null and _scroll.has(dg.index) and not OS.has_environment("TB_OFF"):
		var st: Array = _scroll[dg.index]
		var sc := st[0] as ScrollContainer
		if not is_instance_valid(sc):
			_scroll.erase(dg.index)
			return
		if not bool(st[2]) and dg.position.distance_to(st[1]) >= SCROLL_START:
			st[2] = true                                # the press is a scroll now: the row under the finger will not fire
			scrolls += 1
		if bool(st[2]):
			if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				sc.scroll_vertical = sc.scroll_vertical - int(round(dg.relative.y))
			if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				sc.scroll_horizontal = sc.scroll_horizontal - int(round(dg.relative.x))
		get_viewport().set_input_as_handled()
		return
	var t := event as InputEventScreenTouch
	if t == null:
		return
	if OS.has_environment("TB_OFF"):                    # A/B switch for the test: the old behaviour (buttons deaf to a finger)
		return
	if t.pressed:
		var b := button_at(t.position)
		var sc := scroll_at(t.position)
		if sc != null and (b == null or sc.is_ancestor_of(b)):
			_scroll[t.index] = [sc, t.position, false]
			_held[t.index] = b                           # null between two rows: the finger is the list's, it presses nothing
			get_viewport().set_input_as_handled()
		elif b != null:
			_held[t.index] = b
			get_viewport().set_input_as_handled()
		elif shield_at(t.position):                       # w131-testarea: a finger on a panel between its buttons is the panel's, not the FIRE / JUMP / look pad under it
			_held[t.index] = null
			get_viewport().set_input_as_handled()
	elif _held.has(t.index):
		var b: BaseButton = _held[t.index]
		_held.erase(t.index)
		get_viewport().set_input_as_handled()
		var scrolled: bool = _scroll.has(t.index) and bool((_scroll[t.index] as Array)[2])
		_scroll.erase(t.index)
		if scrolled:
			return
		if b != null and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().grow(24.0).has_point(t.position):
			press(b)


## A visible panel in the group `touch_shield` (a Button panel drawn over the game: the test grounds' station panel) under `pos`. W131TS_OLD=1: none (the old behaviour).
static var shield_on := OS.get_environment("W131TS_OLD") != "1"

func shield_at(pos: Vector2) -> bool:
	if not shield_on:
		return false
	for n in get_tree().get_nodes_in_group(&"touch_shield"):
		var c := n as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


static func press(b: BaseButton) -> void:
	presses += 1
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed          # emits toggled
	b.pressed.emit()


## Stay the last child of the root: input goes to the last node first, and scenes are added after this node.
func _process(_dt: float) -> void:
	var p := get_parent()
	if p != null and get_index() != p.get_child_count() - 1:
		p.move_child(self, -1)
