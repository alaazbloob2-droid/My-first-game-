extends RefCounted
# story.gd - the campaign: radio, missions, cutscenes, side quests, characters.

var game: Node = null
var story_idx := 0
var act := 1
var mission_active := false
var cutscene := false
var choice_pending := -1
var side_state := {}
var side_active := {}
var kills_this_wave := 0
var radio_cd := 90.0
var field_targets: Array = []
var field_total := 0

func _init(g: Node) -> void:
	game = g

func current_mission() -> Dictionary:
	if story_idx < game.D.STORY.size():
		return game.D.STORY[story_idx]
	return {}

func start() -> void:
	advance()

func advance() -> void:
	if story_idx >= game.D.STORY.size():
		return
	var m: Dictionary = game.D.STORY[story_idx]
	match m["kind"]:
		"cutscene":
			play_cutscene(m)
		"wave":
			brief_mission(m)
		"field":
			brief_mission(m)
			start_field(m)

func brief_mission(m: Dictionary) -> void:
	for line in m.get("brief", []):
		game.hud.radio_line(line)
	mission_active = true
	if m["kind"] == "wave":
		var w: Dictionary = m.get("wave", {})
		game.set_night(bool(w.get("night", false)))
		var t := game.get_tree().create_timer(18.0)
		t.timeout.connect(func():
			if mission_active:
				game.units.start_wave(w))
	game.audio.play_music("music_calm", 3.0)

func start_field(m: Dictionary) -> void:
	var f: Dictionary = m.get("field", {})
	field_targets.clear()
	field_total = int(f.get("salvage_targets", 1))
	for i in field_total:
		var p: Vector3 = game.units.spawn_pos(90.0, 150.0)
		var node: Node3D = game.world.box(game.world.city_root, p + Vector3(0, game.world.ground_height(p) + 0.5, 0), Vector3(1.0, 1.0, 1.0), Color(0.7, 0.75, 0.3))
		field_targets.append({"pos": p, "node": node, "got": false})
	var guards: int = int(f.get("guards", 4))
	for i in guards:
		game.units._spawn_enemy("rifleman" if i % 3 != 0 else "sniper")
	game.set_night(bool(f.get("night", false)))
	game.hud.big_alert("MISSION: " + m["title"], Color(0.8, 0.9, 1.0))

func interact_field_target() -> bool:
	var pp: Vector3 = game.player.position
	for ft in field_targets:
		if not ft["got"] and (ft["pos"] - pp).length() < 3.0:
			ft["got"] = true
			if ft["node"]:
				ft["node"].queue_free()
			game.audio.sfx("coin", -4.0)
			game.hud.toast("SALVAGE RECOVERED (%d/%d)" % [_field_got(), field_total], Color(0.9, 1, 0.6))
			game.story.on_salvage()
			if _field_got() >= field_total:
				on_field_done()
			return true
	return false

func _field_got() -> int:
	var n := 0
	for ft in field_targets:
		if ft["got"]:
			n += 1
	return n

func on_wave_cleared() -> void:
	kills_this_wave = 0
	if not mission_active:
		return
	mission_active = false
	var m: Dictionary = game.D.STORY[story_idx]
	game.set_night(false)
	if m["kind"] == "wave":
		grant_reward(m)
	story_idx += 1
	game.save_game.checkpoint()
	game.get_tree().create_timer(4.0).timeout.connect(advance)

func on_field_done() -> void:
	mission_active = false
	var m: Dictionary = game.D.STORY[story_idx]
	grant_reward(m)
	game.set_night(false)
	story_idx += 1
	game.save_game.checkpoint()
	game.get_tree().create_timer(3.0).timeout.connect(advance)

func grant_reward(m: Dictionary) -> void:
	var r: Dictionary = m.get("reward", {})
	var parts := []
	if r.has("coins"):
		game.add_coins(int(r["coins"]))
		parts.append("%d coins" % int(r["coins"]))
	if r.has("materials"):
		game.resources["materials"] += int(r["materials"])
		game.story.on_materials_gained(int(r["materials"]))
		parts.append("%d materials" % int(r["materials"]))
	if r.has("fuel"):
		game.resources["fuel"] += int(r["fuel"])
		parts.append("%d fuel" % int(r["fuel"]))
	if r.has("ammo"):
		game.resources["ammo"] += int(r["ammo"])
		parts.append("%d ammo" % int(r["ammo"]))
	game.hud.big_alert("MISSION COMPLETE — " + ", ".join(parts), Color(0.6, 1, 0.6))
	for u in m.get("unlock", []):
		game.story_unlocks.append(u)
		if game.D.WEAPONS.has(u):
			game.hud.radio_line("Braun: New stock on the shelf — the %s is yours to buy." % game.D.WEAPONS[u]["name"])
		elif game.D.VEHICLES.has(u):
			game.hud.radio_line("Braun: Vehicle board update — the %s is cleared for order." % game.D.VEHICLES[u]["name"])
		else:
			game.hud.radio_line("Wexler: Research done. %s blueprints ready to build." % game.D.STRUCTURES[u]["name"])

func play_cutscene(m: Dictionary) -> void:
	cutscene = true
	game.hud.cutscene_start(m["title"], m["text"])
	if m["cam"] == "evac":
		choice_pending = 0
		game.hud.show_choice(["Board now with the maps", "Go back for Wexler"])
	else:
		var dur: float = 4.0 + float(m["text"].size()) * 3.0
		game.get_tree().create_timer(dur).timeout.connect(func():
			if not cutscene:
				return
			cutscene = false
			game.hud.cutscene_end()
			story_idx += 1
			game.save_game.checkpoint()
			advance())

func make_choice(idx: int) -> void:
	if choice_pending < 0:
		return
	choice_pending = -1
	game.hud.cutscene_end()
	cutscene = false
	story_idx += 1
	if story_idx < game.D.STORY.size():
		var nxt: Dictionary = game.D.STORY[story_idx]
		if nxt["id"] == "end_maps" and idx == 1:
			story_idx += 1
	game.save_game.checkpoint()
	advance()

func on_kill(_kind: String) -> void:
	kills_this_wave += 1
	if side_active.has("sq_danny"):
		side_active["sq_danny"]["prog"] = int(side_active["sq_danny"].get("prog", 0)) + 1
		_check_side("sq_danny")

func on_salvage() -> void:
	if side_active.has("sq_reyes"):
		side_active["sq_reyes"]["prog"] = int(side_active["sq_reyes"].get("prog", 0)) + 1
		_check_side("sq_reyes")

func on_materials_gained(n: int) -> void:
	if side_active.has("sq_wexler"):
		side_active["sq_wexler"]["prog"] = int(side_active["sq_wexler"].get("prog", 0)) + n
		_check_side("sq_wexler")

func _check_side(id: String) -> void:
	var sq: Dictionary = {}
	for s in game.D.SIDE_QUESTS:
		if s["id"] == id:
			sq = s
			break
	if sq.is_empty():
		return
	var st: Dictionary = side_active[id]
	if int(st.get("prog", 0)) >= int(sq["n"]):
		var r: Dictionary = sq["reward"]
		if r.has("coins"):
			game.add_coins(int(r["coins"]))
		if r.has("materials"):
			game.resources["materials"] += int(r["materials"])
		game.hud.big_alert("SIDE QUEST DONE: " + sq["title"], Color(0.8, 1, 0.8))
		side_active.erase(id)

func offer_side_quest() -> void:
	for sq in game.D.SIDE_QUESTS:
		if not side_active.has(sq["id"]) and not side_state.get(sq["id"], false):
			side_active[sq["id"]] = {"prog": 0}
			game.hud.radio_line(sq["giver"] + ": " + sq["text"])
			game.hud.radio_line("(Side quest accepted — " + sq["title"] + ". Progress tracked.)")
			side_state[sq["id"]] = true
			return

func tick(delta: float) -> void:
	if cutscene or mission_active:
		return
	radio_cd -= delta
	if radio_cd <= 0.0:
		radio_cd = randf_range(120.0, 240.0)
		game.hud.radio_line(game.D.RADIO_TIPS[randi() % game.D.RADIO_TIPS.size()])
		if randf() < 0.35:
			offer_side_quest()
