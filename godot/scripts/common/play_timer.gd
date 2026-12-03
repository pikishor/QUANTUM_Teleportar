class_name PlayTimer
extends Node
## w137: a one-shot timer in PLAY time. The game pauses by Game.state (the scene tree keeps running, the menus live in it), so SceneTree.create_timer went on counting
## behind the pause menu: a howitzer shell fired before PAUSE landed and exploded while the menu was up. PlayTimer.after(tree, seconds, fn) counts physics time only
## while Game.is_playing() and then calls `fn` once.

static var fired := 0                ## timers that ran out (tests)

var left := 0.0
var fn: Callable


static func after(tree: SceneTree, seconds: float, call: Callable) -> PlayTimer:
	if tree == null:
		return null
	var t := PlayTimer.new()
	t.left = maxf(seconds, 0.0)
	t.fn = call
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(t)
	return t


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	left -= delta
	if left > 0.0:
		return
	set_physics_process(false)
	fired += 1
	if fn.is_valid():
		fn.call()
	queue_free()
