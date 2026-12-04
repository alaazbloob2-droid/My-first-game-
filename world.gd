class_name GameWorld
extends Node3D
## world.gd - procedural low-poly map generator. Both peers in an online
## match build the identical map from the same seed.
##
## Also owns everything static in the scene: sky, sun, ground, streets,
## buildings, containers, bunkers, rubble, props, spawn points, bot nav
## points and domination flags. Minimap geometry is exported as simple
## rectangles for the HUD to draw.

var size := 210.0
var pal: Dictionary = {}
var spawns_a: Array = []
var spawns_b: Array = []
var spawns_ffa: Array = []
var nav_points: Array = []
var map_boxes: Array = []      # [x, z, w, d] for the minimap
var flag_defs: Array = []      # Vector3 positions of A, B, C
var flag_cloths: Array = []    # MeshInstance3D recolored by owner
var rng := RandomNumberGenerator.new()
var sun: DirectionalLight3D
var mat_cache: Dictionary = {}
var terrain_noise := FastNoiseLite.new()
var ground_tex := "sand"

const CONTAINER_COLS := [
	Color(0.62, 0.24, 0.18), Color(0.20, 0.38, 0.48), Color(0.55, 0.48, 0.28),
	Color(0.30, 0.34, 0.30), Color(0.45, 0.45, 0.46), Color(0.50, 0.30, 0.42),
]

func clear_map() -> void:
	for c in get_children():
		c.queue_free()
	spawns_a.clear()
	spawns_b.clear()
	spawns_ffa.clear()
	nav_points.clear()
	map_boxes.clear()
	flag_defs.clear()
	flag_cloths.clear()
	mat_cache.clear()
	sun = null

func build(seedv: int, map_id: String, mode_id: String) -> void:
	rng.seed = seedv
	var mdef: Dictionary = Data.MAPS[map_id]
	size = float(mdef["size"])
	pal = mdef["pal"]
	ground_tex = str(mdef.get("ground_tex", "sand"))
	terrain_noise.seed = seedv
	terrain_noise.frequency = 0.012
	terrain_noise.fractal_octaves = 4
	clear_map()
	_sky()
	_ground_and_roads()
	var blocks := int(mdef["blocks"])
	var cell := size / float(blocks)
	var half := size * 0.5
	for gx in blocks:
		for gz in blocks:
			var cx := -half + cell * (float(gx) + 0.5)
			var cz := -half + cell * (float(gz) + 0.5)
			var corner_a := Vector2(cx, cz).distance_to(Vector2(-half * 0.72, -half * 0.72))
			var corner_b := Vector2(cx, cz).distance_to(Vector2(half * 0.72, half * 0.72))
			if corner_a < cell * 1.4 or corner_b < cell * 1.4:
				_open_props(cx, cz, cell)
				continue
			_build_block(cx, cz, cell, map_id)
	_streets_props()
	_make_spawns(mode_id)
	_make_nav(mode_id)
	if mode_id == "dom":
		_make_flags()
	_perimeter()

func _mat(c: Color, rough: float = 0.95) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), rough]
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.35
	mat_cache[key] = m
	return m

func _tex_mat(tex: String, tint: Color = Color.WHITE, rough: float = 1.0, uv: float = 0.3) -> StandardMaterial3D:
	var key := "T%s|%s|%.2f|%.2f" % [tex, tint.to_html(), rough, uv]
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	var ap := "res://assets/textures/%s_albedo.png" % tex
	if ResourceLoader.exists(ap):
		m.albedo_texture = load(ap)
		var np := "res://assets/textures/%s_normal.png" % tex
		if ResourceLoader.exists(np):
			m.normal_enabled = true
			m.normal_texture = load(np)
		var rp := "res://assets/textures/%s_rough.png" % tex
		if ResourceLoader.exists(rp):
			m.roughness_texture = load(rp)
		m.roughness = 1.0
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(uv, uv, uv)
		m.normal_scale = 0.7
	else:
		m.albedo_color = tint if tint != Color.WHITE else Color(0.5, 0.5, 0.5)
	m.albedo_color = tint
	m.roughness = rough
	m.metallic_specular = 0.35
	mat_cache[key] = m
	return m

func _terrain_h(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var f := clampf((r - size * 0.53) / (size * 0.45), 0.0, 1.0)
	f = f * f * (3.0 - 2.0 * f)
	var n := 0.5 + 0.5 * terrain_noise.get_noise_2d(x, z)
	return f * (2.0 + 5.5 * n)

func _box(parent: Node3D, s: Vector3, pos: Vector3, m: Material, rot_y: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box_solid(s: Vector3, pos: Vector3, m: Material, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := _box(self, s, pos, m, rot_y)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)
	body.position = Vector3.ZERO
	return mi

# ------------------------------------------------------------------ scene

func _sky() -> void:
	var sky_m := ProceduralSkyMaterial.new()
	sky_m.sky_top_color = pal["sky_hi"]
	sky_m.sky_horizon_color = pal["sky_lo"]
	sky_m.ground_bottom_color = pal["fog"]
	sky_m.ground_horizon_color = pal["sky_lo"]
	sky_m.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_m
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.15
	env.ambient_light_sky_contribution = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = pal["fog"]
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	var sd: Vector3 = pal["sun_dir"]
	sun.rotation = Vector3(atan2(-sd.y, Vector2(sd.x, sd.z).length()), atan2(-sd.x, -sd.z), 0)
	sun.light_color = pal["sun"]
	sun.light_energy = float(pal["energy"])
	sun.shadow_enabled = bool(Settings.getv("shadows"))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_fade_start = 0.8
	sun.shadow_blur = 1.4
	add_child(sun)

func apply_quality() -> void:
	if sun != null:
		sun.shadow_enabled = bool(Settings.getv("shadows"))

func _ground_and_roads() -> void:
	var gm := _tex_mat(ground_tex, Color.WHITE, 0.96, 0.22)
	_box_solid(Vector3(size * 2.2, 1.0, size * 2.2), Vector3(0, -0.5, 0), gm)
	var rm := _tex_mat("asphalt", Color.WHITE, 0.95, 0.5)
	_box_solid(Vector3(size * 2.0, 0.07, 11.0), Vector3(0, 0.035, 0), rm)
	_box_solid(Vector3(11.0, 0.07, size * 2.0), Vector3(0, 0.035, 0), rm)
	# cross streets
	var off := size * 0.25
	_box_solid(Vector3(size * 2.0, 0.07, 8.0), Vector3(0, 0.035, off), rm)
	_box_solid(Vector3(size * 2.0, 0.07, 8.0), Vector3(0, 0.035, -off), rm)
	_box_solid(Vector3(8.0, 0.07, size * 2.0), Vector3(off, 0.035, 0), rm)
	_box_solid(Vector3(8.0, 0.07, size * 2.0), Vector3(-off, 0.035, 0), rm)
	_terrain_ring()
	_scatter_detail()

func _terrain_ring() -> void:
	var seg := 48
	var rings := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings + 1:
		var f := float(i) / float(rings)
		var rr := lerpf(size * 0.52, size * 1.05, f)
		for j in seg:
			var a := TAU * float(j) / float(seg)
			var x := cos(a) * rr
			var z := sin(a) * rr
			st.set_normal(Vector3(0, 1, 0))
			st.set_uv(Vector2(f * 8.0, float(j) / float(seg) * 30.0))
			st.add_vertex(Vector3(x, _terrain_h(x, z), z))
	for i in rings:
		for j in seg:
			var j2 := (j + 1) % seg
			var a := i * seg + j
			var b := i * seg + j2
			var c := (i + 1) * seg + j
			var d := (i + 1) * seg + j2
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var tm := _tex_mat(ground_tex, Color.WHITE, 0.97, 0.22)
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _scatter_detail() -> void:
	# low-poly rocks between blocks (one MultiMesh draw call)
	var rocks := MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	var rmesh := SphereMesh.new()
	rmesh.radius = 0.4
	rmesh.height = 0.8
	rmesh.radial_segments = 6
	rmesh.rings = 3
	rocks.mesh = rmesh
	rocks.instance_count = 80
	for i in 80:
		var a := rng.randf() * TAU
		var r := size * rng.randf_range(0.06, 0.47)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var s := rng.randf_range(0.3, 1.1)
		rocks.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), p + Vector3(0, 0.05, 0)))
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rocks
	rmi.material_override = _tex_mat("rock", Color.WHITE, 0.92, 0.8)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rmi)
	if ground_tex == "asphalt":
		return
	# dry grass tufts: crossed quads, alpha-scissor
	var tufts := MultiMesh.new()
	tufts.transform_format = MultiMesh.TRANSFORM_3D
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad_x in [-0.35, 0.0, 0.35]:
		var w := 0.5
		var h := 0.55
		var rot: float = deg_to_rad(60.0) * (float(quad_x) + 1.0)
		var dir := Vector2(cos(rot), sin(rot))
		var c := [Vector3(-dir.x * w * 0.5, 0, -dir.y * w * 0.5), Vector3(dir.x * w * 0.5, 0, dir.y * w * 0.5)]
		var quad := [c[0], c[1], c[1] + Vector3(0, h, 0), c[0] + Vector3(0, h, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[k])
			st.set_normal(Vector3(0, 1, 0))
			st.add_vertex(quad[k])
	var tuft_mesh := st.commit()
	tufts.mesh = tuft_mesh
	tufts.instance_count = 220
	for i in 220:
		var a := rng.randf() * TAU
		var r := size * rng.randf_range(0.05, 0.48)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var s := rng.randf_range(0.6, 1.4)
		tufts.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tufts
	var gm := StandardMaterial3D.new()
	var gp := "res://assets/textures/grass_albedo.png"
	if ResourceLoader.exists(gp):
		gm.albedo_texture = load(gp)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		gm.alpha_scissor_threshold = 0.55
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.roughness = 1.0
	tmi.material_override = gm
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tmi)

func _perimeter() -> void:
	var wm := _mat(pal["trim"])
	var h := 6.0
	var t := 2.0
	var s := size + t * 2.0
	_box_solid(Vector3(s, h, t), Vector3(0, h * 0.5, -size * 0.5 - 1.0), wm)
	_box_solid(Vector3(s, h, t), Vector3(0, h * 0.5, size * 0.5 + 1.0), wm)
	_box_solid(Vector3(t, h, s), Vector3(-size * 0.5 - 1.0, h * 0.5, 0), wm)
	_box_solid(Vector3(t, h, s), Vector3(size * 0.5 + 1.0, h * 0.5, 0), wm)

# ------------------------------------------------------------------ blocks

func _build_block(cx: float, cz: float, cell: float, map_id: String) -> void:
	var v := rng.randi() % 5
	match v:
		0:
			_building(cx, cz, cell)
		1:
			_building(cx, cz, cell)
		2:
			_containers(cx, cz, cell)
		3:
			_bunker(cx, cz, cell)
		4:
			_rubble(cx, cz, cell)
	if map_id == "rubble" and rng.randf() < 0.4:
		_rubble(cx + rng.randf_range(-6, 6), cz + rng.randf_range(-6, 6), cell * 0.5)

func _building(cx: float, cz: float, cell: float) -> void:
	var w := cell * rng.randf_range(0.58, 0.82)
	var d := cell * rng.randf_range(0.58, 0.82)
	var floors := rng.randi_range(1, 3)
	var h := float(floors) * 3.6
	var use_brick := rng.randf() < 0.35
	var bm := _tex_mat("brick" if use_brick else "concrete", Color.WHITE, 0.92, 0.3)
	var tm := _mat(pal["trim"])
	var win := _mat(Color(0.25, 0.32, 0.38), 0.35)
	var px := cx + rng.randf_range(-2, 2)
	var pz := cz + rng.randf_range(-2, 2)
	_box_solid(Vector3(w, h, d), Vector3(px, h * 0.5, pz), bm)
	# floor trims + window bands
	for f in floors:
		var y := float(f) * 3.6
		_box(self, Vector3(w + 0.3, 0.35, d + 0.3), Vector3(px, y + 0.2, pz), tm)
		_box(self, Vector3(w + 0.12, 1.1, d + 0.12), Vector3(px, y + 2.0, pz), win)
	# roof parapet + AC boxes (no shadow casting - small decor)
	_box(self, Vector3(w + 0.3, 0.6, 0.4), Vector3(px, h + 0.3, pz - d * 0.5), tm, 0.0, false)
	_box(self, Vector3(w + 0.3, 0.6, 0.4), Vector3(px, h + 0.3, pz + d * 0.5), tm, 0.0, false)
	_box(self, Vector3(0.4, 0.6, d + 0.3), Vector3(px - w * 0.5, h + 0.3, pz), tm, 0.0, false)
	_box(self, Vector3(0.4, 0.6, d + 0.3), Vector3(px + w * 0.5, h + 0.3, pz), tm, 0.0, false)
	if rng.randf() < 0.7:
		var ac := _box_solid(Vector3(1.6, 1.0, 1.2), Vector3(px + rng.randf_range(-w * 0.25, w * 0.25), h + 0.5, pz + rng.randf_range(-d * 0.25, d * 0.25)), tm)
		ac.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_boxes.append([px, pz, w, d])

func _containers(cx: float, cz: float, cell: float) -> void:
	var n := rng.randi_range(3, 6)
	for i in n:
		var ox := rng.randf_range(-cell * 0.34, cell * 0.34)
		var oz := rng.randf_range(-cell * 0.34, cell * 0.34)
		var rot := 0.0 if rng.randf() > 0.4 else 1.5708
		var col: Color = CONTAINER_COLS[rng.randi() % CONTAINER_COLS.size()]
		var texs := ["painted_metal", "painted_metal_blue", "painted_metal_green"]
		var m := _tex_mat(texs[rng.randi() % texs.size()], Color.WHITE, 0.75, 0.4)
		var lvl := 0
		if rng.randf() < 0.35:
			lvl = 1
		var w := 2.6
		var hgt := 2.6
		var len := 6.2
		var s := Vector3(w, hgt, len) if rot == 0.0 else Vector3(len, hgt, w)
		var pos := Vector3(cx + ox, hgt * 0.5 + float(lvl) * hgt, cz + oz)
		_box_solid(s, pos, m, rot)
		_box(self, Vector3(0.2, hgt * 0.7, 0.2), pos, _mat(col.darkened(0.3)), rot, false)
		map_boxes.append([pos.x, pos.z, s.x, s.z])

func _bunker(cx: float, cz: float, cell: float) -> void:
	var m := _tex_mat("concrete", Color.WHITE, 0.9, 0.35)
	var tm := _mat(pal["trim"])
	var w := cell * 0.72
	var d := cell * 0.72
	var th := 0.6
	var h := 3.4
	# U-shaped walls with a doorway
	_box_solid(Vector3(w, h, th), Vector3(cx, h * 0.5, cz - d * 0.5), m)
	_box_solid(Vector3(th, h, d), Vector3(cx - w * 0.5, h * 0.5, cz), m)
	_box_solid(Vector3(th, h, d), Vector3(cx + w * 0.5, h * 0.5, cz), m)
	# front wall with gap
	_box_solid(Vector3(w * 0.3, h, th), Vector3(cx - w * 0.35, h * 0.5, cz + d * 0.5), m)
	_box_solid(Vector3(w * 0.3, h, th), Vector3(cx + w * 0.35, h * 0.5, cz + d * 0.5), m)
	_box_solid(Vector3(w * 0.4, 1.0, th), Vector3(cx, h - 0.5, cz + d * 0.5), m)
	# roof
	_box_solid(Vector3(w + 0.4, 0.4, d + 0.4), Vector3(cx, h + 0.2, cz), tm)
	map_boxes.append([cx, cz, w, d])
	# crates inside
	for i in rng.randi_range(1, 3):
		var s := rng.randf_range(0.8, 1.4)
		_box_solid(Vector3(s, s, s), Vector3(cx + rng.randf_range(-w * 0.3, w * 0.3), s * 0.5, cz + rng.randf_range(-d * 0.3, d * 0.3)), tm)

func _rubble(cx: float, cz: float, cell: float) -> void:
	var m := _tex_mat("concrete", Color.WHITE, 0.9, 0.4)
	var m2 := _tex_mat("rock", Color.WHITE, 0.92, 0.5)
	var n := rng.randi_range(4, 8)
	for i in n:
		var s := Vector3(rng.randf_range(0.6, 2.6), rng.randf_range(0.4, 1.6), rng.randf_range(0.6, 2.6))
		var pos := Vector3(cx + rng.randf_range(-cell * 0.4, cell * 0.4), s.y * 0.5, cz + rng.randf_range(-cell * 0.4, cell * 0.4))
		_box_solid(s, pos, m if rng.randf() > 0.5 else m2, rng.randf_range(0.0, 3.14))

func _open_props(cx: float, cz: float, cell: float) -> void:
	var n := rng.randi_range(2, 5)
	for i in n:
		var kind := rng.randi() % 3
		var pos := Vector3(cx + rng.randf_range(-cell * 0.4, cell * 0.4), 0, cz + rng.randf_range(-cell * 0.4, cell * 0.4))
		if kind == 0:
			var s := rng.randf_range(0.9, 1.6)
			_box_solid(Vector3(s, s, s), pos + Vector3(0, s * 0.5, 0), _tex_mat("wood", Color.WHITE, 0.85, 0.8), rng.randf_range(0, 1.5))
		elif kind == 1:
			_barrel(pos)
		else:
			_sandbags(pos, rng.randf_range(0, 3.14))

func _streets_props() -> void:
	var n := int(size / 9.0)
	for i in n:
		var x := rng.randf_range(-size * 0.48, size * 0.48)
		var z := rng.randf_range(-size * 0.48, size * 0.48)
		if absf(x) < 7.0 or absf(z) < 7.0:
			continue
		var kind := rng.randi() % 3
		if kind == 0:
			_barrel(Vector3(x, 0, z))
		elif kind == 1:
			_sandbags(Vector3(x, 0, z), rng.randf_range(0, 3.14))
		else:
			var s := rng.randf_range(0.8, 1.5)
			_box_solid(Vector3(s, s, s), Vector3(x, s * 0.5, z), _tex_mat("wood", Color.WHITE, 0.85, 0.8), rng.randf_range(0, 1.5))

func _barrel(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.42
	mesh.bottom_radius = 0.42
	mesh.height = 1.1
	mi.mesh = mesh
	mi.material_override = _tex_mat("rust_metal", Color.WHITE, 0.7, 1.0)
	mi.position = pos + Vector3(0, 0.55, 0)
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.42
	sh.height = 1.1
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)

func _sandbags(pos: Vector3, rot: float) -> void:
	var m := _tex_mat("sand", Color(0.75, 0.7, 0.6), 0.95, 1.2)
	var len := rng.randf_range(2.5, 4.5)
	_box_solid(Vector3(len, 0.85, 0.8), pos + Vector3(0, 0.42, 0), m, rot)
	_box_solid(Vector3(len * 0.8, 0.5, 0.7), pos + Vector3(0, 1.1, 0), m, rot)

# ------------------------------------------------------------------ spawns / nav / flags

func _make_spawns(mode_id: String) -> void:
	var half := size * 0.36
	for i in 8:
		spawns_a.append(Vector3(-half + rng.randf_range(-8, 8), 1.0, -half + rng.randf_range(-8, 8)))
		spawns_b.append(Vector3(half + rng.randf_range(-8, 8), 1.0, half + rng.randf_range(-8, 8)))
	for i in 16:
		var a := float(i) / 16.0 * TAU
		var r := size * rng.randf_range(0.2, 0.44)
		spawns_ffa.append(Vector3(cos(a) * r, 1.0, sin(a) * r))

func _make_nav(mode_id: String) -> void:
	var half := size * 0.5
	var step := size / 8.0
	for i in 8:
		for j in 8:
			var x := -half + step * (float(i) + 0.5)
			var z := -half + step * (float(j) + 0.5)
			if absf(x) < 8.0 or absf(z) < 8.0 or absf(absf(x) - size * 0.25) < 5.0 or absf(absf(z) - size * 0.25) < 5.0:
				nav_points.append(Vector3(x, 0.1, z))
	for i in 24:
		nav_points.append(Vector3(rng.randf_range(-half * 0.9, half * 0.9), 0.1, rng.randf_range(-half * 0.9, half * 0.9)))

func random_nav(r: RandomNumberGenerator) -> Vector3:
	if nav_points.is_empty():
		return Vector3.ZERO
	return nav_points[r.randi() % nav_points.size()]

func _make_flags() -> void:
	var half := size * 0.28
	var positions := [
		Vector3(-half, 0, 0),
		Vector3(0, 0, 0),
		Vector3(half, 0, 0),
	]
	for p in positions:
		flag_defs.append(p)
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.07
		cyl.bottom_radius = 0.07
		cyl.height = 5.0
		pole.mesh = cyl
		pole.material_override = _mat(Color(0.75, 0.75, 0.78), 0.4)
		pole.position = p + Vector3(0, 2.5, 0)
		add_child(pole)
		var base := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.15
		sh.height = 5.0
		cs.shape = sh
		base.add_child(cs)
		pole.add_child(base)
		var cloth := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.6, 1.0)
		cloth.mesh = qm
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.7, 0.7, 0.7)
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.material_override = cm
		cloth.position = p + Vector3(0.85, 4.2, 0)
		cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cloth)
		flag_cloths.append(cloth)
		# capture pad
		var pad := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 3.2
		pm.bottom_radius = 3.2
		pm.height = 0.08
		pad.mesh = pm
		pad.material_override = _mat(Color(0.9, 0.9, 0.9, 0.7), 0.8)
		pad.position = p + Vector3(0, 0.05, 0)
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pad)

func set_flag_owner(idx: int, owner_team: int) -> void:
	if idx < 0 or idx >= flag_cloths.size():
		return
	var cm: StandardMaterial3D = flag_cloths[idx].material_override
	if owner_team == 0:
		cm.albedo_color = Color(0.35, 0.55, 0.95)
	elif owner_team == 1:
		cm.albedo_color = Color(0.95, 0.4, 0.3)
	else:
		cm.albedo_color = Color(0.75, 0.75, 0.75)

func spawn_for(team: int, mode_id: String, r: RandomNumberGenerator) -> Vector3:
	var arr: Array
	if mode_id == "ffa" or not Data.MODES[str(mode_id)]["teams"]:
		arr = spawns_ffa
	else:
		arr = spawns_a if team == 0 else spawns_b
	if arr.is_empty():
		return Vector3(0, 1.0, 0)
	return arr[r.randi() % arr.size()] + Vector3(r.randf_range(-2, 2), 0, r.randf_range(-2, 2))
