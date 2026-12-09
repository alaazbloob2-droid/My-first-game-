class_name BattleWorld
extends Node3D
## The proving ground: flat grid floor, ramps, target boards, concrete blocks,
## fences and a watchtower. Also owns ground height queries and obstacle push-out.

const HALF := 380.0

var obstacles: Array = []
var breakables: Array = []
var ramps: Array = []
var _decal_parent: Node3D
var _shadow_light: DirectionalLight3D
var _env: WorldEnvironment
var broken_count := 0

func build() -> void:
	_build_environment()
	_build_ground()
	_build_props()
	_decal_parent = Node3D.new()
	_decal_parent.name = "Decals"
	add_child(_decal_parent)

func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.44, 0.55)
	sky_mat.sky_horizon_color = Color(0.68, 0.71, 0.74)
	sky_mat.ground_bottom_color = Color(0.3, 0.31, 0.3)
	sky_mat.ground_horizon_color = Color(0.6, 0.62, 0.63)
	sky_mat.sun_angle_max = 20.0
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = 1.12
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.06
	e.fog_enabled = true
	e.fog_light_color = Color(0.64, 0.68, 0.72)
	e.fog_density = 0.0013
	e.fog_sky_affect = 0.42
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.05
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.04
	e.adjustment_contrast = 1.06
	_env.environment = e
	add_child(_env)

	_shadow_light = DirectionalLight3D.new()
	_shadow_light.rotation_degrees = Vector3(-52, 32, 0)
	_shadow_light.light_energy = 1.2
	_shadow_light.light_color = Color(1.0, 0.96, 0.88)
	_shadow_light.shadow_enabled = false
	_shadow_light.directional_shadow_max_distance = 90.0
	_shadow_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(_shadow_light)

func set_shadows(on: bool) -> void:
	_shadow_light.shadow_enabled = on

func set_post_fx(on: bool) -> void:
	_env.environment.glow_enabled = on

func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF * 2.0, HALF * 2.0)
	var mat := ShaderMaterial.new()
	var sh := load("res://grid.gdshader") as Shader
	mat.shader = sh
	plane.material = mat
	mi.mesh = plane
	mi.name = "Ground"
	add_child(mi)

func _mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _block(pos: Vector3, size: Vector3, mat: Material, rot_y := 0.0, breakable := false, name_tag := "prop") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.name = name_tag
	add_child(mi)
	var half := size * 0.5
	var aabb := AABB(pos - half, size)
	if breakable:
		breakables.append({"node": mi, "aabb": aabb})
	else:
		obstacles.append({"node": mi, "aabb": aabb})
	return mi

func _ramp(x: float, z: float, rot_y: float, len: float, w: float, h: float) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(w, 0.4, len)
	mi.mesh = mesh
	mi.material_override = _mat(Color(0.62, 0.62, 0.6))
	mi.position = Vector3(x, h * 0.5 - 0.2, z)
	mi.rotation.y = rot_y
	mi.rotation.x = atan2(h, len)
	add_child(mi)
	ramps.append({"x": x, "z": z, "rot": rot_y, "len": len, "w": w, "h": h, "node": mi})

func _target_board(x: float, z: float, rot_y: float) -> void:
	var post := _block(Vector3(x, 1.0, z), Vector3(0.14, 2.0, 0.14), _mat(Color(0.45, 0.38, 0.3)), rot_y)
	post.name = "post"
	var board := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.6, 2.6)
	quad.material = _board_material()
	board.mesh = quad
	board.position = Vector3(x, 2.0, z)
	board.rotation.y = rot_y + PI
	add_child(board)

func _board_material() -> StandardMaterial3D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var dx := (x - 64.0) / 64.0
			var dy := (y - 64.0) / 64.0
			var r := sqrt(dx * dx + dy * dy)
			var col := Color(0.9, 0.88, 0.82)
			if r < 0.85:
				col = Color(0.12, 0.12, 0.12)
			if r < 0.68:
				col = Color(0.9, 0.88, 0.82)
			if r < 0.5:
				col = Color(0.12, 0.12, 0.12)
			if r < 0.32:
				col = Color(0.9, 0.88, 0.82)
			if r < 0.15:
				col = Color(0.75, 0.2, 0.15)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.85
	return m

func _build_props() -> void:
	var concrete := _mat(Color(0.6, 0.6, 0.58))
	var red_white := _mat(Color(0.78, 0.35, 0.25))

	_ramp(-24.0, -20.0, 0.0, 10.0, 6.0, 1.6)
	_ramp(-24.0, -6.0, PI, 10.0, 6.0, 1.6)
	_ramp(30.0, 40.0, PI * 0.5, 12.0, 5.0, 2.2)

	_block(Vector3(-18.0, 0.9, 18.0), Vector3(2.4, 1.8, 2.4), concrete)
	_block(Vector3(-15.2, 0.9, 18.0), Vector3(2.4, 1.8, 2.4), concrete)
	_block(Vector3(-16.6, 2.7, 18.0), Vector3(2.4, 1.8, 2.4), concrete)
	_block(Vector3(22.0, 0.75, -28.0), Vector3(3.0, 1.5, 3.0), concrete, 0.4)
	_block(Vector3(26.0, 0.75, -24.0), Vector3(3.0, 1.5, 3.0), concrete, 0.9)

	_block(Vector3(-40.0, 1.4, -34.0), Vector3(0.3, 2.8, 12.0), _mat(Color(0.72, 0.72, 0.7)))
	_block(Vector3(-34.0, 1.4, -40.0), Vector3(12.0, 2.8, 0.3), _mat(Color(0.72, 0.72, 0.7)))

	_target_board(0.0, -60.0, 0.0)
	_target_board(-20.0, -60.0, 0.0)
	_target_board(20.0, -60.0, 0.0)
	_target_board(60.0, 10.0, PI * 0.5)

	var wood := _mat(Color(0.5, 0.4, 0.28))
	for i in 6:
		var bx := -50.0 + i * 20.0
		_block(Vector3(bx, 0.6, -80.0), Vector3(3.2, 1.2, 0.3), wood, 0.0, true)

	_block(Vector3(55.0, 3.0, -55.0), Vector3(4.0, 6.0, 4.0), _mat(Color(0.55, 0.5, 0.42)))
	_block(Vector3(55.0, 6.6, -55.0), Vector3(5.0, 0.6, 5.0), _mat(Color(0.4, 0.32, 0.24)))

	for i in 8:
		var ang := PI * 2.0 * i / 8.0
		var px := cos(ang) * 160.0
		var pz := sin(ang) * 160.0
		_block(Vector3(px, 2.0, pz), Vector3(0.25, 4.0, 0.25), red_white)

func ground_height(x: float, z: float) -> float:
	var h := 0.0
	for r in ramps:
		var local := Vector2(x - r["x"], z - r["z"]).rotated(-r["rot"])
		if absf(local.x) <= r["w"] * 0.5 and absf(local.y) <= r["len"] * 0.5:
			var along: float = local.y + float(r["len"]) * 0.5
			var rh: float = float(r["h"]) * along / float(r["len"])
			h = maxf(h, rh)
	return h

func push_out_obstacles(tank: Tank, new_pos: Vector3) -> Vector3:
	var radius: float = tank.data["hull"]["length"] * 0.36
	for ob in obstacles:
		var a: AABB = ob["aabb"]
		var cx := clampf(new_pos.x, a.position.x, a.end.x)
		var cz := clampf(new_pos.z, a.position.z, a.end.z)
		var dx := new_pos.x - cx
		var dz := new_pos.z - cz
		var d2 := dx * dx + dz * dz
		if d2 < radius * radius:
			var top_y := a.position.y + a.size.y
			if new_pos.y >= top_y - 0.35:
				continue
			var d := sqrt(maxf(d2, 0.0001))
			if d < 0.001:
				new_pos.x += radius
			else:
				var push := (radius - d)
				new_pos.x += dx / d * push
				new_pos.z += dz / d * push
			var speed := absf(tank.forward_speed)
			if speed > 2.0 and tank.alive:
				tank.vel_l *= 0.4
				tank.vel_r *= 0.4
	return new_pos

func try_break_props(tank: Tank) -> void:
	if not tank.alive or absf(tank.forward_speed) < 2.5:
		return
	var p := tank.global_position
	for b in breakables:
		if b.has("gone"):
			continue
		var a: AABB = b["aabb"]
		if p.x > a.position.x - 1.8 and p.x < a.end.x + 1.8 and p.z > a.position.z - 1.8 and p.z < a.end.z + 1.8:
			b["gone"] = true
			b["node"].visible = false
			broken_count += 1
			Effects.debris_puff(self, b["node"].position + Vector3(0, 0.5, 0))

func spawn_decal(pos: Vector3, normal: Vector3, size: float, color: Color) -> void:
	if _decal_parent.get_child_count() > 48:
		var oldest := _decal_parent.get_child(0)
		_decal_parent.remove_child(oldest)
		oldest.queue_free()
	Effects.make_decal(_decal_parent, pos, normal, size, color)

func clear_decals() -> void:
	for c in _decal_parent.get_children():
		c.queue_free()
