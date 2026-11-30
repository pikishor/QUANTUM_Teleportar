extends Node3D
## The nearest citizens as real skinned actors (HumanoidVariants "citizen" on the Superhero base meshes): the NpcLife promotes up to 12 people, this pool draws them in 3D (near mesh
## <= HumanoidVariants.NEAR_CITIZEN triangles, the mid mesh beyond MID_RANGE) and the crowd MultiMesh skips them (Crowd.set_hidden), so nobody is drawn twice. Walk cycle: CharacterRig +
## Locomotion (shared with the hero). The actors never cast shadows (a draw each) and the pool is capped per tier: LOW 0, MED 6, HIGH 12 (every actor is one draw call).
## Without the hero files nothing is built and the crowd keeps drawing everybody.

const CAPS: Array[int] = [0, 2, 4]            ## wave 89: was 6 / 12; the street core is full of people now so the slots are always taken (+9 draws on MED, +20 on HIGH)
const SHOW_RADIUS := 22.0                       ## only people this close become actors (the rest of the promoted 12 stay MultiMesh people)

var crowd: RefCounted
var npc: RefCounted
var cap := 12
var slots: Array[Dictionary] = []               ## {person, root, body, rig, loco, variant, prev}
var steps := 0
var assigned_total := 0
var enabled := true

var _free: Array[Dictionary] = []
var _clock := 0.0
var _lod_t := 0.0


func setup(crowd_ref: RefCounted, npc_ref: RefCounted) -> void:
	name = "CitizenActors"
	crowd = crowd_ref
	npc = npc_ref


func set_tier(level: int) -> void:
	cap = CAPS[clampi(level, 0, 2)]
	while slots.size() > cap:
		_release(slots.size() - 1)


func active_count() -> int:
	return slots.size()


func reset() -> void:
	while not slots.is_empty():
		_release(slots.size() - 1)


func _exit_tree() -> void:
	for s in _free:
		if is_instance_valid(s["root"]) and not (s["root"] as Node).is_inside_tree():
			(s["root"] as Node).free()
	_free.clear()


func step(delta: float, center: Vector3) -> void:
	if not enabled or crowd == null or cap <= 0 or not HumanoidVariants.available():
		if not slots.is_empty():
			reset()
		return
	steps += 1
	_clock += delta
	var want: Array[int] = []
	if VehicleSpecs.identity_on and crowd.get(&"life") != null:
		want = _want_w133(center)
	else:
		for i: int in npc.actors:
			if want.size() >= cap:
				break
			var p: Vector3 = crowd.person_position(i)
			if crowd.is_alive(i) and not (crowd.has_method(&"is_sitting") and crowd.is_sitting(i)) and (p.x - center.x) * (p.x - center.x) + (p.z - center.z) * (p.z - center.z) < SHOW_RADIUS * SHOW_RADIUS:
				want.append(i)
	for k in range(slots.size() - 1, -1, -1):                 # release the ones that left the nearest set
		if not (int(slots[k]["person"]) in want) or not crowd.is_alive(int(slots[k]["person"])):
			_release(k)
	for i in want:
		var has := false
		for s in slots:
			if int(s["person"]) == i:
				has = true
				break
		if not has and not _acquire(i):
			break
	_lod_t -= delta
	var do_lod := _lod_t <= 0.0
	if do_lod:
		_lod_t = 0.25
	for s in slots:
		_drive(s, delta, center, do_lod)


## w133-identity (owner round 8: "suddenly a [thing] should not become something else"): an actor and a crowd person are different models, so a person keeps the one he was
## first SEEN as for his whole life (AmbientCrowd.life): a person becomes an actor only before the hero has seen him (near, out of view), and an actor stays one until his life
## ends (he leaves the crowd's ring, dies away, is pinned elsewhere). W133_OLD=1: the nearest promoted people swapped mesh at 22 m in front of the hero.
var _seen_life := PackedInt32Array()            ## crowd slot -> the life in which the hero saw it as a crowd person (-1 never)
var _actor_life := {}                           ## crowd slot -> the life it became an actor in


func _want_w133(center: Vector3) -> Array[int]:
	var n: int = crowd.count
	if _seen_life.size() < n:
		var old := _seen_life.size()
		_seen_life.resize(n)
		for j in range(old, n):
			_seen_life[j] = -1
	var lives: PackedInt32Array = crowd.life
	var cam: Camera3D = Game.camera if is_instance_valid(Game.camera) and Game.camera.is_inside_tree() else null
	var mine := {}
	for s in slots:
		mine[int(s["person"])] = true
	if cam != null:
		for i in n:
			if not mine.has(i) and crowd.is_alive(i) and not crowd.is_hidden(i) and crowd.seen(cam, i):
				_seen_life[i] = lives[i]
	var want: Array[int] = []
	for s in slots:                                                     # the actors keep their people while that life lasts
		var i := int(s["person"])
		if not crowd.is_alive(i) or int(_actor_life.get(i, -1)) != lives[i]:
			continue
		want.append(i)                                                  # (the mid mesh draws him beyond MID_RANGE; the ring of the crowd ends his life)
	for i: int in npc.actors:
		if want.size() >= cap:
			break
		if i in want or i >= n or _seen_life[i] == lives[i]:
			continue
		var p: Vector3 = crowd.person_position(i)
		if crowd.is_alive(i) and not crowd.is_hidden(i) and not (crowd.has_method(&"is_sitting") and crowd.is_sitting(i)) and (p.x - center.x) * (p.x - center.x) + (p.z - center.z) * (p.z - center.z) < SHOW_RADIUS * SHOW_RADIUS:
			if cam == null or not crowd.seen(cam, i):
				want.append(i)
				_actor_life[i] = lives[i]
	return want


func _acquire(person: int) -> bool:
	var s: Dictionary
	if not _free.is_empty():
		s = _free.pop_back()
	else:
		var r := HumanoidVariants.build(&"citizen", person * 7 + slots.size() + assigned_total)
		if r["root"] == null or not bool(r["ok"]):
			if r["root"] != null:
				(r["root"] as Node).free()
			enabled = false
			return false
		var root := r["root"] as Node3D
		var rig := CharacterRig.find(root)
		if rig == null:
			root.free()
			enabled = false
			return false
		var loco := Locomotion.new(rig)
		loco.scale_amp = 0.95
		rig.ready = 0.0
		rig.set_shadow(false)
		s = {"root": root, "body": r["body"], "rig": rig, "loco": loco, "variant": r["variant"]}
	s["person"] = person
	s["prev"] = Vector3.INF
	var root_n := s["root"] as Node3D
	if root_n.get_parent() != self:
		add_child(root_n)
	root_n.visible = true
	slots.append(s)
	crowd.set_hidden(person, true)
	assigned_total += 1
	return true


func _release(k: int) -> void:
	var s: Dictionary = slots[k]
	slots.remove_at(k)
	if crowd != null:
		crowd.set_hidden(int(s["person"]), false)
	var root := s["root"] as Node3D
	if is_instance_valid(root):
		root.visible = false
		(s["loco"] as Locomotion).reset()
		_free.append(s)


func _drive(s: Dictionary, delta: float, center: Vector3, do_lod: bool) -> void:
	var i := int(s["person"])
	var root := s["root"] as Node3D
	var p: Vector3 = crowd.person_position(i)
	var yaw: float = crowd.person_yaw(i)
	var prev: Vector3 = s["prev"]
	var disp := Vector3.ZERO if prev == Vector3.INF else p - prev
	s["prev"] = p
	root.position = p
	root.rotation.y = yaw
	var sp: float = crowd.person_speed(i)
	var loco := s["loco"] as Locomotion
	var rig := s["rig"] as CharacterRig
	# Locomotion takes the displacement in the world, the yaw of the body and whether the person wants to move
	loco.update(maxf(delta, 0.001), disp, yaw, true, 0.0, 1.0 if sp > 0.1 else 0.0, sp > 3.5, false)
	rig.ready = 0.0
	HumanoidAnim.relax_arms(rig)                     # unarmed: arms hang at the sides and swing against the legs (no rifle pose)
	rig.apply()
	if do_lod:
		HumanoidVariants.set_lod(s["body"], s["variant"], center.distance_to(p))
