extends RefCounted
## w138 integration: since w138-vehicles #4 the BULWARK's shield can be SHOT down (it has an integrity, COLLAPSE still breaks it at once), and the boss bar says
## "SHOOT IT DOWN OR COLLAPSE". But when the shield came back, ORACLE still said "Shield is back. Wait for the next COLLAPSE." (w138-vehicles checker), telling a touch player who
## stands and shoots to stop shooting. Here the shield is shot down by carbine-sized shots, the break window runs out, and the line ORACLE says on the reform must tell him he
## can shoot it down again (and never to wait for COLLAPSE), in English and Spanish. Run: tools/test.sh tests/test_w138_integration_radio.gd

const Env := preload("res://tests/player_env.gd")
const Fixture := preload("res://tests/player_fixture.gd")
const DT := 1.0 / 60.0

class FakeStory extends Node:
	var chapter := 2
	var lines: Array = []

	func say(speaker: String, text: String, id := "", _wait := 0.0, _prio := 0) -> bool:
		lines.append({"s": speaker, "t": text, "id": id})
		return true

	func line(id: String) -> String:
		for l: Dictionary in lines:
			if l["id"] == id:
				return str(l["t"])
		return ""


var e := Env.new()


func run(host: Node) -> void:
	seed(3)
	await e.setup(host)
	Fixture.add_floor(e.root, 600.0)
	e.p.max_hp = 1.0e6
	e.p.hp = e.p.max_hp
	var story := FakeStory.new()
	e.root.add_child(story)
	Game.story = story
	var em := (load("res://scenes/enemy_manager.tscn") as PackedScene).instantiate() as EnemyManager
	e.root.add_child(em)
	em.patrol_groups().clear()
	await e.frames(4)
	await e.prep(Vector3.ZERO)
	var b := em.spawn(&"bulwark", Vector3(30.0, 0.0, 0.0), true) as VerbBoss
	await e.frames(2)
	b.set_physics_process(false)
	var shots := 0
	while b.shield_is_up and shots < 400:
		b.damage(18.0)                                         # a carbine round
		shots += 1
	TestLib.check(not b.shield_is_up and b.shield_cracks == 1, "shots alone bring the BULWARK's shield down (%d shots)" % shots)
	for i in int((VerbBoss.BREAK_TIME[0] + 0.5) / DT):
		b._tick_boss(DT)
	var said := story.line("vboss.shield.reform")
	TestLib.check(b.shield_is_up and said != "", "the shield reforms and ORACLE says so: '%s'" % said)
	TestLib.check(not said.to_lower().contains("wait"), "the reform line does not tell him to wait for COLLAPSE: '%s' [old fails]" % said)
	TestLib.check(said.to_lower().contains("shoot") and said.contains("COLLAPSE"), "the reform line names both answers, shooting it down and COLLAPSE: '%s' [old fails]" % said)
	var ok_es := true
	for k: String in ["intro", "break", "reform"]:
		for l: Dictionary in StoryData.VERB_BOSS_RADIO["shield"][k]:
			ok_es = ok_es and Tr.has_tr("es", str(l["t"])) and str(l["t"]).length() <= StoryData.LINE_MAX
	TestLib.check(ok_es, "every BULWARK shield line has its Spanish text and fits the line limit")
	Game.story = null
	Sfx.boss_active = false
	em.clear()
	await e.teardown()
