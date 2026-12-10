extends CharacterBody3D
# player.gd - FRONTLINES first-person controller. PC (mouse/WASD) + phone (joystick/buttons).
# Gunfeel: recoil kick, camera shake, model kick, muzzle flash, casings, ricochets, ADS + scopes.

const GunModels := preload("res://scripts/gunmodels.gd")

var game: Node = null
var health := 100.0
var armor := 0.0
var pitch := 0.0
var shake := 0.0
var kick_pitch := 0.0
var model_kick := 0.0
var fire_cd := 0.0
var reload_t := 0.0
var aiming := false
var building := false
var touch_fire := false
var fire_prev := false
var step_dist := 0.0
var bob_t := 0.0
var grenades: Array = []
var gun_model: Node3D = null
var cur_gun_id := ""
var head: Node3D
var cam: Camera3D
var gun_holder: Node3D
var muzzle_light: OmniLight3D
var flash_t := 0.0
var scope_layer: CanvasLayer
var scope_draw: Control

func setup(g: Node) -> void:
	game = g
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	shape.shape = cap
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	head = Node3D.new()
	head.position = Vector3(0, 1.62, 0)
	add_child(head)
	cam = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = float(game.D.FOG_FAR) + 60.0
	cam.current = true
	head.add_child(cam)
	gun_holder = Node3D.new()
	gun_holder.position = Vector3(0.26, -0.22, -0.45)
	cam.add_child(gun_holder)
	muzzle_light = OmniLight3D.new()
	muzzle_light.omni_range = 9.0
	muzzle_light.light_energy = 0.0
	muzzle_light.light_color = Color(1.0, 0.85, 0.5)
	cam.add_child(muzzle_light)
	muzzle_light.position = Vector3(0.26, -0.15, -1.0)
	scope_layer = CanvasLayer.new()
	scope_layer.layer = 5
	scope_layer.visible = false
	add_child(scope_layer)
	scope_draw = Control.new()
	scope_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope_draw.draw.connect(_draw_scope)
	scope_layer.add_child(scope_draw)
	refresh_gun_model()

func refresh_gun_model() -> void:
	var it := sel_item()
	var gid := String(it["id"]) if (not it.is_empty() and it["kind"] == "gun") else ""
	if gid == cur_gun_id and gun_model != null:
		return
	cur_gun_id = gid
	if gun_model != null:
		gun_model.queue_free()
		gun_model = null
	if gid == "":
		return
	gun_model = GunModels.build(gid)
	gun_holder.add_child(gun_model)

func sel_item() -> Dictionary:
	var idx: int = int(game.hotbar[game.hot_sel])
	if idx < 0 or idx >= game.inventory.size():
		return {}
	return game.inventory[idx]

func holding_gun() -> bool:
	var it := sel_item()
	return (not it.is_empty()) and it["kind"] == "gun"

func apply_look(dx: float, dy: float) -> void:
	var sens := 0.0021 * (0.55 if aiming else 1.0)
	rotation.y -= dx * sens
	pitch = clampf(pitch - dy * sens, -1.45, 1.45)

func add_shake(f: float) -> void:
	shake = minf(shake + f, 1.2)

func touch_press(action: String, pressed: bool) -> void:
	match action:
		"fire":
			touch_fire = pressed
		"aim":
			if pressed:
				if building:
					game.cycle_build_type()
				else:
					aiming = not aiming
		"jump":
			if pressed and is_on_floor():
				velocity.y = 5.8
		"reload":
			if pressed:
				if building:
					game.rotate_build()
				else:
					start_reload()
		"interact":
			if pressed:
				game.try_interact()
		"build_mode":
			if pressed:
				set_building(not building)
		"inventory":
			if pressed:
				var on: bool = not game.hud.inv_panel.visible
				game.hud.open_panel("inv" if on else "")
		"hot_next":
			if pressed:
				game.hot_sel = (game.hot_sel + 1) % 9
				game.hud.refresh_hotbar()
				refresh_gun_model()
				aiming = false

func set_building(on: bool) -> void:
	building = on
	aiming = false
	game.hud.set_build_ui(on)
	if on:
		game.build_idx = 0
		game.update_build_ghost(true)
		game.audio.sfx("ui_open", -8.0)
	else:
		game.update_build_ghost(false)
	game.hud.toast("BUILD MODE " + ("ON" if on else "OFF"), Color(0.8, 0.9, 1.0))

func start_reload() -> void:
	if reload_t > 0.0 or not holding_gun():
		return
	var it := sel_item()
	var d: Dictionary = game.D.WEAPONS[it["id"]]
	if it["kind"] == "gun" and int(it["mag"]) >= int(d["mag"]):
		return
	if int(game.ammo_pouch.get(d["ammo_type"], 0)) <= 0:
		game.hud.toast("NO %s AMMO" % String(game.D.AMMO_NAMES[d["ammo_type"]]).to_upper(), Color(1, 0.6, 0.4))
		game.audio.sfx("dry_fire", -6.0)
		return
	reload_t = float(d["reload"])
	game.audio.sfx("reload", -4.0)

func take_damage(dmg: float, _from: Vector3) -> bool:
	if health <= 0.0:
		return false
	var absorbed: float = minf(armor, dmg * 0.6)
	armor = maxf(0.0, armor - absorbed)
	health -= (dmg - absorbed)
	game.hud.damage_flash()
	add_shake(0.25)
	game.audio.sfx("hurt", -4.0, randf_range(0.9, 1.1))
	if health <= 0.0:
		health = 0.0
		game.on_player_death()
		return false
	return true

func _physics_process(delta: float) -> void:
	if game == null or get_tree().paused:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			_finish_reload()
	_shake_decay(delta)
	_update_gun_vis(delta)
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if game.hud.joy_vec.length() > 0.1:
		move = Vector2(game.hud.joy_vec.x, game.hud.joy_vec.y)
	var sprint := Input.is_action_pressed("sprint") and not aiming
	var speed := 2.8 if aiming else (8.2 if sprint else 5.2)
	var dir := (transform.basis * Vector3(move.x, 0, move.y))
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = lerpf(velocity.x, dir.x * speed, delta * 10.0)
	velocity.z = lerpf(velocity.z, dir.z * speed, delta * 10.0)
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = 5.8
	move_and_slide()
	if position.y < game.world.ground_height(position) - 25.0:
		position.y = game.world.ground_height(position) + 1.0
		velocity = Vector3.ZERO
		game.hud.toast("RECOVERED — fell out of the world", Color(1, 0.6, 0.4))
	var flat := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and flat > 1.0:
		step_dist += flat * delta
		bob_t += delta * flat * 1.6
		if step_dist > 2.4:
			step_dist = 0.0
			game.audio.sfx("step-%d" % (randi() % 4 + 1), -14.0, randf_range(0.9, 1.1))
	_handle_fire()
	_tick_grenades(delta)
	_update_fov(delta)
	refresh_gun_model()

func _finish_reload() -> void:
	if not holding_gun():
		return
	var it := sel_item()
	var d: Dictionary = game.D.WEAPONS[it["id"]]
	var need: int = int(d["mag"]) - int(it["mag"])
	var take: int = mini(need, int(game.ammo_pouch.get(d["ammo_type"], 0)))
	it["mag"] = int(it["mag"]) + take
	game.ammo_pouch[d["ammo_type"]] = int(game.ammo_pouch.get(d["ammo_type"], 0)) - take
	game.audio.sfx("casing", -8.0)
	game.hud.refresh_hotbar()

func _handle_fire() -> void:
	var pressed := Input.is_action_pressed("fire") or touch_fire
	var just := pressed and not fire_prev
	fire_prev = pressed
	if game.hud.cut_box.visible or game.hud.pause_box.visible:
		return
	if building:
		if just:
			game.try_place_build()
		return
	var it := sel_item()
	if it.is_empty():
		return
	match it.get("kind", ""):
		"gun":
			_shoot(it, just, pressed)
		"rocket":
			_shoot(it, just, pressed)
		"medkit":
			if just:
				health = minf(100.0, health + 50.0)
				game.audio.sfx("heal", -4.0)
				game.hud.toast("+50 HP", Color(0.6, 1, 0.6))
				_consume_item()
		"armor":
			if just:
				armor = minf(100.0, armor + 50.0)
				game.audio.sfx("build_place", -6.0)
				game.hud.toast("+50 ARMOR", Color(0.7, 0.9, 1))
				_consume_item()
		"ammo_box":
			if just:
				var ok: bool = game.deliver_ammo_box(it)
				if ok:
					_consume_item()
		"vehicle":
			if just:
				game.deploy_vehicle(String(it["id"]))
				_consume_item()

func _consume_item() -> void:
	var idx: int = int(game.hotbar[game.hot_sel])
	if idx < 0 or idx >= game.inventory.size():
		return
	var it: Dictionary = game.inventory[idx]
	if it.get("kind", "") in ["medkit", "armor"]:
		it["n"] = int(it.get("n", 1)) - 1
		if int(it["n"]) <= 0:
			game.inventory.remove_at(idx)
			game.hotbar[game.hot_sel] = -1
	elif it.get("kind", "") == "ammo_box":
		it["n"] = int(it.get("n", 30)) - 30
		if int(it["n"]) <= 0:
			game.inventory.remove_at(idx)
			game.hotbar[game.hot_sel] = -1
	game.hud.refresh_hotbar()
	refresh_gun_model()

func _shoot(it: Dictionary, just: bool, held: bool) -> void:
	var d: Dictionary = game.D.WEAPONS[it["id"]]
	if fire_cd > 0.0 or reload_t > 0.0:
		return
	if not bool(d["auto"]) and not just:
		return
	if it["kind"] == "gun" and int(it["mag"]) <= 0:
		if just:
			game.audio.sfx("dry_fire", -6.0)
			start_reload()
		return
	if it["id"] == "frag":
		if int(game.ammo_pouch.get("grenade", 0)) <= 0:
			if just:
				game.audio.sfx("dry_fire", -6.0)
			return
		game.ammo_pouch["grenade"] = int(game.ammo_pouch["grenade"]) - 1
		_throw_grenade()
		fire_cd = 1.0 / float(d["rpm"])
		return
	if it["kind"] == "gun":
		it["mag"] = int(it["mag"]) - 1
	var feel: Dictionary = d["feel"]
	var spread_deg: float = float(d["ads_spread"]) if aiming else float(d["spread"])
	var origin: Vector3 = cam.global_position
	var base_dir: Vector3 = -cam.global_transform.basis.z
	var dir := base_dir
	if spread_deg > 0.0:
		var a := randf() * TAU
		var r := randf() * deg_to_rad(spread_deg)
		var up := Vector3.UP if absf(base_dir.y) < 0.99 else Vector3.RIGHT
		var right := base_dir.cross(up).normalized()
		var upv := right.cross(base_dir).normalized()
		dir = (base_dir + right * cos(a) * r + upv * sin(a) * r).normalized()
	var range_f: float = float(d["range"])
	var hit_e: Dictionary = {}
	var hit_t := range_f
	for e in game.units.enemies:
		if not e.get("alive", false):
			continue
		var to: Vector3 = Vector3(e["pos"].x, e["pos"].y + 1.0, e["pos"].z) - origin
		var t := to.dot(dir)
		if t < 0.5 or t > hit_t:
			continue
		var perp := (to - dir * t).length()
		var rad := 1.3 if e.get("vehicle", false) else 0.55
		if perp < rad:
			hit_t = t
			hit_e = e
	if dir.y < -0.02:
		var tg: float = (origin.y - game.world.ground_height(origin + dir * 200.0)) / -dir.y
		if tg > 0.0 and tg < hit_t:
			hit_t = tg
			hit_e = {}
	var end := origin + dir * hit_t
	var mfrom := origin + base_dir * 0.8 + Vector3(0, -0.12, 0)
	game.units.tracer(mfrom, end)
	var muzzle: Node3D = gun_model.get_node_or_null("Muzzle") if gun_model != null else null
	if muzzle != null:
		mfrom = muzzle.global_position
	if d["kind"] == "rocket":
		game.units.explosion(end, float(d["dmg"]), float(d.get("blast", 6.0)), "us")
		game.audio.sfx("launch", -2.0)
		game.audio.sfx_3d("boom-1", end, 160.0)
		add_shake(0.5)
	else:
		if not hit_e.is_empty():
			game.units.damage_enemy(hit_e, float(d["dmg"]) * (2.0 if bool(d.get("pierce", false)) else 1.0), "us")
			game.audio.sfx_3d("impact_flesh", end, 60.0, -8.0)
		else:
			if randf() < 0.3:
				game.audio.sfx_3d("ricochet", end, 70.0, -6.0, randf_range(0.85, 1.2))
			else:
				game.audio.sfx_3d("impact_concrete", end, 60.0, -10.0)
		var bank := ["shot-1", "shot-2", "shot-3", "shot-4"]
		var sname: String = "pistol-%d" % (randi() % 3 + 1) if d["ammo_type"] == "pistol" else bank[randi() % 4]
		if it["id"] == "m249":
			sname = "smg-%d" % (randi() % 3 + 1)
		game.audio.sfx(sname, -2.0, randf_range(0.92, 1.08))
		game.audio.sfx("casing", -14.0, randf_range(1.1, 1.3))
	kick_pitch += deg_to_rad(float(feel["kick"])) * (0.6 if aiming else 1.0)
	add_shake(float(feel["shake"]))
	model_kick = float(feel["model_kick"])
	flash_t = 0.06
	fire_cd = 60.0 / float(d["rpm"])
	game.hud.refresh_hotbar()

func _throw_grenade() -> void:
	var g := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.09
	m.height = 0.18
	g.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.35, 0.15)
	g.mesh.material = mat
	get_parent().add_child(g)
	g.global_position = cam.global_position - cam.global_transform.basis.z * 0.5
	var dir: Vector3 = -cam.global_transform.basis.z
	grenades.append({"node": g, "vel": dir * 16.0 + Vector3(0, 4.5, 0), "t": 2.4})
	game.audio.sfx("pump", -8.0)

func _tick_grenades(delta: float) -> void:
	for i in range(grenades.size() - 1, -1, -1):
		var gr: Dictionary = grenades[i]
		var n: Node3D = gr["node"]
		gr["vel"] = Vector3(gr["vel"]) + Vector3(0, -14.0 * delta, 0)
		n.position += Vector3(gr["vel"]) * delta
		gr["t"] = float(gr["t"]) - delta
		var gh: float = game.world.ground_height(n.position)
		if n.position.y <= gh + 0.1 or float(gr["t"]) <= 0.0:
			game.units.explosion(n.position, 130.0, 7.0, "us")
			game.audio.sfx_3d("boom-2", n.position, 160.0)
			n.queue_free()
			grenades.remove_at(i)

func _update_fov(delta: float) -> void:
	var target_fov := 75.0
	var scoped := false
	if holding_gun() and aiming:
		var d: Dictionary = game.D.WEAPONS[sel_item()["id"]]
		target_fov = 75.0 / float(d["ads_zoom"])
		scoped = bool(d["scope"])
	cam.fov = lerpf(cam.fov, target_fov, delta * 10.0)
	scope_layer.visible = scoped and aiming and cam.fov < target_fov + 3.0
	if gun_model != null:
		var tgt := Vector3(0.0, -0.16, -0.35) if aiming else Vector3(0.26, -0.22, -0.45)
		gun_holder.position = gun_holder.position.lerp(tgt, delta * 10.0)

func _draw_scope() -> void:
	var c := scope_draw.size * 0.5
	var r := minf(scope_draw.size.x, scope_draw.size.y) * 0.42
	scope_draw.draw_rect(Rect2(Vector2.ZERO, scope_draw.size), Color(0, 0, 0, 0.97))
	scope_draw.draw_circle(c, r, Color(0, 0, 0, 0))
	scope_draw.draw_arc(c, r, 0, TAU, 64, Color(0.1, 0.1, 0.1), 6.0)
	scope_draw.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(0, 0, 0, 0.9), 1.5)
	scope_draw.draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(0, 0, 0, 0.9), 1.5)
	scope_draw.draw_circle(c, 2.5, Color(1, 0.2, 0.1, 0.95))

func _shake_decay(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 2.5)
	kick_pitch = lerpf(kick_pitch, 0.0, delta * 9.0)
	model_kick = lerpf(model_kick, 0.0, delta * 11.0)
	flash_t = maxf(0.0, flash_t - delta)
	muzzle_light.light_energy = 3.5 if flash_t > 0.0 else 0.0

func _update_gun_vis(delta: float) -> void:
	var bob := sin(bob_t * 2.0) * 0.008
	var sway := Vector3(0, bob, model_kick * 0.5)
	if gun_model != null:
		gun_model.position = gun_model.position.lerp(sway, delta * 14.0)
		gun_model.rotation.x = model_kick * 2.2
	var sh := shake * 0.012
	cam.rotation = Vector3(pitch + kick_pitch + randf_range(-sh, sh), randf_range(-sh, sh), randf_range(-sh, sh) * 0.5)
