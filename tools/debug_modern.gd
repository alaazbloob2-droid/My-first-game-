extends SceneTree
## Modern-warfare mechanics test rig. Registers a runtime-only test tank
## (never part of the shipped roster) and verifies:
##   - KE (APFSDS), CE (HEAT) and HE resolution
##   - ERA one-shot vs CE, KE pen reduction, skirt CE penalty
##   - add-on gap pass-through
##   - module damage popup transitions (from/to)
##   - ammo blowout panels vs catastrophic detonation
##   - coax MG fire + cooldown
##   - per-side track spin call path
## Run: godot --headless --path . --script tools/debug_modern.gd


func _init() -> void:
	call_deferred("_run")


func _mk_tank() -> void:
	var modules := [
		{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 30.0, "repair": 0.0,
			"turret": false, "pos": Vector3(0, 0.7, -1.2), "size": Vector3(1.6, 0.6, 2.0), "blowout": true},
		{"id": "engine", "name": "Engine", "short": "ENG", "hp": 24.0, "repair": 12.0,
			"turret": false, "pos": Vector3(0, 0.8, 1.8), "size": Vector3(1.4, 0.8, 1.6)},
		{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
			"turret": true, "pos": Vector3(0, 0.1, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
		{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
			"turret": true, "pos": Vector3(0.4, 0.35, 0.5), "size": Vector3(0.3, 0.25, 0.3)},
	]
	var crew := [
		{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
			"pos": Vector3(-0.45, 0.55, -0.2), "size": Vector3(0.5, 0.6, 0.5)},
		{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
			"pos": Vector3(0.45, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
		{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
			"pos": Vector3(0, 0.85, 2.3), "size": Vector3(0.5, 0.6, 0.5)},
	]
	var plates := [
		{"id": "glacis", "label": "Upper front", "thick": 62.0, "normalize": 2.0,
			"pos": Vector3(0, 1.1, 2.9), "size": Vector3(3.4, 1.1, 0.3), "rot": Vector3(-24, 0, 0)},
		{"id": "upperfront", "label": "Upper front", "thick": 62.0, "normalize": 2.0,
			"pos": Vector3(0, 1.0, 3.05), "size": Vector3(3.4, 1.2, 0.3)},
		{"id": "side_l", "label": "Left side", "thick": 40.0, "normalize": 0.0,
			"pos": Vector3(-1.75, 1.0, 0), "size": Vector3(0.25, 1.2, 6.2)},
		{"id": "side_r", "label": "Right side", "thick": 40.0, "normalize": 0.0,
			"pos": Vector3(1.75, 1.0, 0), "size": Vector3(0.25, 1.2, 6.2)},
		{"id": "rear", "label": "Rear", "thick": 30.0, "normalize": 0.0,
			"pos": Vector3(0, 1.0, -3.1), "size": Vector3(3.2, 1.2, 0.25)},
	]
	var turret_plates := [
		{"id": "tfront", "label": "Turret front", "thick": 550.0, "normalize": 0.0,
			"pos": Vector3(0, 0.35, 1.35), "size": Vector3(2.4, 0.7, 0.35)},
		{"id": "tside_l", "label": "Turret side", "thick": 90.0, "normalize": 0.0,
			"pos": Vector3(-1.15, 0.3, 0), "size": Vector3(0.25, 0.7, 2.6)},
		{"id": "tside_r", "label": "Turret side", "thick": 90.0, "normalize": 0.0,
			"pos": Vector3(1.15, 0.3, 0), "size": Vector3(0.25, 0.7, 2.6)},
	]
	var addon := [
		{"id": "era_turret", "type": "era", "label": "Turret ERA", "thick": 40.0,
			"pos": Vector3(0, 0.35, 1.62), "size": Vector3(2.4, 0.7, 0.22), "turret": true, "ke_mult": 0.88},
		{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 12.0,
			"pos": Vector3(-1.98, 0.9, 0), "size": Vector3(0.14, 0.9, 5.6), "ce_mult": 0.7},
		{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 12.0,
			"pos": Vector3(1.98, 0.9, 0), "size": Vector3(0.14, 0.9, 5.6), "ce_mult": 0.7},
		{"id": "slat_rear", "type": "slat", "label": "Rear slat cage", "thick": 6.0,
			"pos": Vector3(0, 1.0, -3.45), "size": Vector3(3.2, 1.2, 0.12), "fuse_chance": 0.6},
	]
	GameData.register_test_tank("t_test", {
		"name": "MBT Test Rig", "role": "Main battle tank", "tier": 5, "level": 5,
		"nation": "Germany",
		"desc": "Runtime-only test vehicle.",
		"stats": {"firepower": 0.9, "armor": 0.8, "mobility": 0.7},
		"model": "", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.6, "length": 6.4, "bottom": 0.15, "top": 1.7},
		"turret": {"pivot": Vector3(0, 2.15, -0.2), "offset": Vector3.ZERO},
		"track_width": 3.0,
		"max_speed": 18.0, "accel": 3.4, "brake": 6.0,
		"colors": {"hull": Color(0.4, 0.42, 0.36), "turret": Color(0.42, 0.44, 0.38), "hull_dark": Color(0.3, 0.32, 0.27), "track": Color(0.25, 0.25, 0.25), "wheel": Color(0.2, 0.2, 0.2), "accent": Color(0.5, 0.48, 0.4)},
		"gun": "rh120",
		"mg": {"gun": "mg3"},
		"plates": plates, "turret_plates": turret_plates,
		"addon_armor": addon,
		"modules": modules, "crew": crew,
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.5, 0.45, 0), "size": Vector3(0.9, 0.9, 6.0)},
			{"id": "track_r", "pos": Vector3(1.5, 0.45, 0), "size": Vector3(0.9, 0.9, 6.0)},
		],
	})


func _mk_content() -> void:
	var guns := {
		"rh120": {
			"name": "12 cm Glattrohrkanone 120", "kind": "cannon", "length": 5.3,
			"barrel_d": 0.09, "mantlet": true, "traverse_speed": 32.0, "traverse_accel": 120.0,
			"elev_min": -9.0, "elev_max": 20.0, "elev_speed": 24.0,
			"reload": 6.5, "shells": ["dm53", "dm12", "he120"],
		},
		"mg3": {
			"name": "7.62 mm MG3 (coax)", "kind": "mg", "length": 0.9, "barrel_d": 0.02,
			"mantlet": false, "traverse_speed": 32.0, "traverse_accel": 120.0,
			"elev_min": -9.0, "elev_max": 20.0, "elev_speed": 24.0,
			"reload": 0.12, "shell": "mg762",
		},
	}
	var shells := {
		"dm53": {
		"name": "120 mm APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 680.0, "pen_500m": 660.0, "pen_range_scale": 3000.0,
		"normalize": 2.0, "roll": 0.03, "damage": 520.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1750.0,
	},
	"dm12": {
		"name": "120 mm HEAT-MP", "short": "HEAT", "type": "heat", "mechanic": "ce",
		"caliber": 120.0, "pen": 620.0, "roll": 0.03, "damage": 430.0, "spall_factor": 0.5,
		"blast_radius": 4.0, "tracer": Color(1, 0.7, 0.4), "vel": 1140.0,
	},
	"he120": {
		"name": "120 mm HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 120.0, "pen": 40.0, "damage": 480.0, "blast_radius": 7.5,
		"roll": 0.0, "tracer": Color(1, 0.6, 0.3), "vel": 950.0,
	},
	"mg762": {
		"name": "7.62 mm AP", "short": "MG", "type": "ap", "mechanic": "ke",
		"caliber": 7.62, "pen_10m": 12.0, "pen_500m": 8.0, "pen_range_scale": 900.0,
		"normalize": 0.0, "roll": 0.2, "damage": 5.0, "spall_factor": 0.3,
		"tracer": Color(1, 0.9, 0.5), "vel": 860.0,
	},
	}
	GameData.register_test_content(guns, shells)


var _fails := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		print("  OK   ", label)
	else:
		_fails += 1
		print("  FAIL ", label)


func _run() -> void:
	_mk_content()
	_mk_tank()
	if GameData.TANK_ORDER.is_empty():
		print("MODERN: shipped roster still empty (correct)")
	var tank := Tank.new()
	get_root().add_child(tank)
	tank.global_position = Vector3.ZERO
	tank.rotation.y = 0.0
	tank.setup("t_test", false)
	await process_frame
	await process_frame
	print("MODERN: tank=", tank.display_name, " gun_kind=", tank.gun.get("kind", "cannon"), " addon_boxes=", tank.data["addon_armor"].size())

	print("-- mechanics routing")
	_check(GameData.mechanic(GameData.shell_entry("dm53")) == "ke", "APFSDS routes ke")
	_check(GameData.mechanic(GameData.shell_entry("dm12")) == "ce", "HEAT routes ce")
	_check(GameData.mechanic(GameData.shell_entry("he120")) == "he", "HE routes he")
	_check(GameData.mechanic({"type": "ap"}) == "ke", "legacy ap routes ke")

	print("-- KE vs turret front through ERA")
	var ke: Dictionary = GameData.shell_entry("dm53")
	var hit := tank.segment_hit(Vector3(0, 2.5, 60), Vector3(0, 2.5, -60))
	_check(not hit.is_empty(), "segment hit found: " + str(hit.get("id", "?")))
	if not hit.is_empty() and hit.get("is_addon", false):
		var dummy := {}
		var mod := tank._addon_engage(hit, ke, dummy)
		_check(not mod["stop"], "KE vs ERA not stopped")
		var probe := GameData.probe_ap(mod["shell"], {"thick": 550.0}, 0.0, 100.0)
		_check(probe["result"] == "pen", "KE after ERA still pens 550mm turret: pen=" + str(mod["shell"]["pen_10m"]))
	print("-- CE vs turret ERA")
	var ce: Dictionary = GameData.shell_entry("dm12")
	if not hit.is_empty() and hit.get("is_addon", false):
		var dummy2 := {}
		var mod2 := tank._addon_engage(hit, ce, dummy2)
		_check(mod2["stop"] and mod2["stop_result"] == "era", "first CE stopped by ERA")
		_check(tank.addon_state["era_turret"]["used"], "ERA block consumed")
		var mod3 := tank._addon_engage(hit, ce, {})
		_check(not mod3["stop"], "second CE passes spent ERA")
	print("-- skirt vs CE")
	var skirt_hit := tank.segment_hit(Vector3(-40, 1.0, 0), Vector3(40, 1.0, 0))
	_check(not skirt_hit.is_empty() and skirt_hit.get("is_addon", false) and skirt_hit["addon"]["type"] == "skirt",
		"side ray hits skirt first: " + str(skirt_hit.get("id", "?")))
	if not skirt_hit.is_empty() and skirt_hit.get("is_addon", false):
		var dummy3 := {}
		var mod4 := tank._addon_engage(skirt_hit, ce, dummy3)
		_check(absf(GameData.ce_pen(mod4["shell"]) - 620.0 * 0.7) < 1.0, "skirt cuts CE pen to 70%")
		var mod5 := tank._addon_engage(skirt_hit, ke, {})
		_check(absf(mod5["shell"]["pen_10m"] - 680.0 * 0.97) < 1.0, "skirt barely affects KE")
		var exit_d: float = tank._box_exit_t(skirt_hit, skirt_hit["point"], Vector3(1, 0, 0))
		var behind := tank.segment_hit_ex(skirt_hit["point"] + Vector3(1, 0, 0) * (exit_d + 0.08), skirt_hit["point"] + Vector3(40, 0, 0), true)
		_check(not behind.is_empty() and not behind.get("is_addon", false), "base side armor found behind skirt: " + str(behind.get("id", "?")))

	print("-- resolve_impact CE into ERA")
	tank.addon_state["era_turret"]["used"] = false
	var shot_dir := Vector3(0, 0, -1)
	var addon_hit := tank.segment_hit(Vector3(0, 2.5, 60), Vector3(0, 2.5, -60))
	if not addon_hit.is_empty() and addon_hit.get("is_addon", false):
		var rep: Dictionary = tank.resolve_impact(ce, addon_hit, shot_dir)
		_check(rep["result"] == "era", "resolve_impact reports era (got " + str(rep["result"]) + ")")
		_check(tank.addon_state["era_turret"]["used"], "resolve_impact consumed ERA")
	print("-- resolve_impact KE into turret front")
	if not addon_hit.is_empty():
		var rep2: Dictionary = tank.resolve_impact(ke, addon_hit, shot_dir)
		_check(rep2["result"] == "pen", "KE penetrates turret front (got " + str(rep2["result"]) + ")")
		_check(rep2["modules"].size() > 0, "interior modules damaged: " + str(rep2["modules"].size()))
		var transitions := 0
		for m in rep2["modules"]:
			if m.get("from", "ok") != m.get("to", "damaged"):
				transitions += 1
		_check(transitions > 0, "module state transitions recorded")

	print("-- blowout panels")
	tank.repair_all()
	tank.modules["ammo"]["hp"] = 0.0
	var info := {"modules": [], "crew": [], "fire": false, "detonation": false}
	tank._maybe_detonate(info)
	_check(info.get("blowout", false) and not info["detonation"], "blowout ammo vents instead of detonating")
	_check(tank.alive, "tank survives blowout")
	tank.repair_all()

	print("-- coax MG")
	var mg_shot: Dictionary = tank.try_fire_mg()
	_check(not mg_shot.is_empty(), "MG fires")
	var mg_shot2: Dictionary = tank.try_fire_mg()
	_check(mg_shot2.is_empty(), "MG cooldown blocks immediate second shot")
	_check(not tank.mg_gun().is_empty(), "mg_gun resolves")

	print("-- per-side track spin")
	tank.vel_l = 5.0
	tank.vel_r = -3.0
	tank.model.spin_wheels(1.0, 0.016, tank.vel_l, tank.vel_r)
	_check(true, "per-side spin_wheels call ok")

	print("-- autoloader reload (no loader crew)")
	var t := tank.reload_time()
	_check(t > 0.0 and not is_inf(t), "reload_time ok without loader: " + str(t))

	tank.queue_free()
	if _fails == 0:
		print("MODERN: PASS")
		quit(0)
	else:
		print("MODERN: FAIL (", _fails, ")")
		quit(1)
