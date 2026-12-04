class_name PlayTimer
extends Node
## WAVE 137 (ui #9, stability row 7): delays in PLAY time. The tree is never paused (pause is only Game.state, scripts/ui/hud.gd), so SceneTree.create_timer kept ticking
## under the pause menu and while the phone sat in a pocket (going to the background pauses): a howitzer shell or a flush grenade went off and hurt cars and enemies with
## nobody playing. `after(tree, seconds, fn)` counts physics time only while Game.is_playing() and then calls `fn` once; a NEW game drops what is still pending (a shell of
## the last run never lands in the next one). One node under the root, made on first use. `on` = false (W137S_OLD=1): the old SceneTree timer.

static var on := OS.get_environment("W137S_OLD") != "1"
static var fired := 0                       ## timers that ran out (tests)
static var _node: PlayTimer

var _items: Array = []                      ## [left seconds, Callable]


## Calls `fn` after `seconds` of play. `tree` is any SceneTree (the fallback for the old timer).
static func after(tree: SceneTree, seconds: float, fn: Callable) -> void:
	if tree == null:
		return
	if not on:
		tree.create_timer(seconds, false).timeout.connect(fn)
		return
	if not is_instance_valid(_node):
		_node = PlayTimer.new()
		_node.name = "PlayTimer"
		_node.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_node)          # deferred: a call while the root sets up its children (a scene's _ready) must not lose the node
	_node._items.append([maxf(seconds, 0.0), fn])


static func pending() -> int:
	return _node._items.size() if is_instance_valid(_node) else 0


func _ready() -> void:
	if not Game.new_game.is_connected(_on_new_game):
		Game.new_game.connect(_on_new_game)


func _exit_tree() -> void:
	if _node == self:
		_node = null


func _on_new_game() -> void:
	_items.clear()


func _physics_process(delta: float) -> void:
	if _items.is_empty() or not Game.is_playing():
		return
	var due: Array[Callable] = []
	var i := 0
	while i < _items.size():
		var it: Array = _items[i]
		it[0] = float(it[0]) - delta
		if float(it[0]) <= 0.0:
			due.append(it[1])
			_items.remove_at(i)
		else:
			i += 1
	for fn in due:
		fired += 1
		if fn.is_valid():
			fn.call()
