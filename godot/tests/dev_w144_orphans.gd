extends "res://tests/dev_w136_critic.gd"
## w144-polish DEV PROBE (not a suite test): the wave 136 critic probe, but the veh phase runs one kind at a time and every orphan node is listed after each kind
## (class, name, script, owner chain), so the 126 orphans the w143 scorer saw after the veh phase can be traced to the system that made them.
##   C_FPS=7 C_PHASES=veh tools/test.sh-like headless run: godot --headless --path . res://tests/runner.tscn -- --test=res://tests/dev_w144_orphans.gd --timeout=3000



func _veh() -> void:
	var kinds := (OS.get_environment("C_VEH") if OS.get_environment("C_VEH") != "" else "sedan,sport,van,bike,quad,scooter,skiff,rover,tank,apc,heli,p_cub").split(",", false)
	_dump("before veh")
	for k in kinds:
		OS.set_environment("C_VEH", k)
		await super._veh()
		await L.f(10)
		_dump("after " + k)
	OS.set_environment("C_VEH", ",".join(kinds))


var _last_orphans := -1


func note(s: String) -> void:
	super.note(s)
	if s.begins_with("foe "):
		var n := Node.get_orphan_node_ids().size()
		if n != _last_orphans:
			_dump(s.substr(0, 30))
			_last_orphans = n


func _dump(what: String) -> void:
	var ids := Node.get_orphan_node_ids()
	var counts := {}
	for id in ids:
		var o := instance_from_id(id) as Node
		if o == null:
			continue
		var top := o
		var kid := o.get_child(0) if o.get_child_count() > 0 else null
		var key := "%s '%s' %s kids %d first kid %s meta %s" % [o.get_class(), o.name, (o.get_script().resource_path.get_file() if o.get_script() else "-"), o.get_child_count(), (kid.get_class() + ":" + kid.name) if kid else "-", o.get_meta_list()]
		counts[key] = int(counts.get(key, 0)) + 1
	print("ORPHANS %s: %d" % [what, ids.size()])
	for k in counts:
		print("   x%d %s" % [counts[k], k])
