class_name Battlefield
extends Node3D
## The 4 x 4 km battle map: rolling terrain with grassy plains, hill clusters,
## one central town, scattered hamlets, dirt roads, destructible trees and
## rocks, plus weather and time-of-day variants.
##
## API superset of BattleWorld (ground_height / push_out_obstacles /
## try_break_props / spawn_decal / clear_decals / set_shadows / set_post_fx)
## so tank.gd keeps working unchanged, and adds:
##   los_blocked(a, b)          WT-style spotting line-of-sight
##   settlements / road POIs    AI navigation targets
##   random_land_point()        open-field position
##   nearest_cover(pos, threat) AI cover seeking
##   update_weather(cam_pos)    rain follows the camera

const SIZE := 4000.0
const HALF := SIZE * 0.5
const TERRAIN_RES := 168
const TREE_COUNT := 780
const ROCK_COUNT := 130
const GRID_CELL := 30.0
const TREE_CELL := 40.0

## Central town + hamlets (fixed so terrain flattening is deterministic).
const SETTLEMENTS := [
	{"name": "Kolomna", "pos": Vector2(0, 0), "radius": 170.0, "houses": 34},
	{"name": "Westfold", "pos": Vector2(-1350, -750), "radius": 95.0, "houses": 12},
	{"name": "Ostara", "pos": Vector2(1400, 620), "radius": 95.0, "houses": 12},
	{"name": "Sudwind", "pos": Vector2(760, -1520), "radius": 85.0, "houses": 10},
	{"name": "Nordheim", "pos": Vector2(-950, 1250), "radius": 85.0, "houses": 10},
	{"name": "Grasdorf", "pos": Vector2(1650, -1350), "radius": 85.0, "houses": 9},
	{"name": "Steinfeld", "pos": Vector2(-1750, 350), "radius": 85.0, "houses": 9},
]

const ROADS := [
	[Vector2(0, 0), Vector2(-1350, -750)],
	[Vector2(0, 0), Vector2(1400, 620)],
	[Vector2(0, 0), Vector2(760, -1520)],
	[Vector2(0, 0), Vector2(-950, 1250)],
	[Vector2(1400, 620), Vector2(1650, -1350)],
	[Vector2(-950, 1250), Vector2(-1750, 350)],
	[Vector2(-1350, -750), Vector2(-1750, 350)],
]

var bounds := HALF
var obstacles: Array = []
var breakables: Array = []
var ramps: Array = []
var settlements: Array = []
var houses: Array = []
var trees: Array = []
var broken_count := 0
var weather := "clear"
var time_of_day := "day"
var seed_value := 0
var _h_grid := PackedFloat32Array()
var _h_n := 0

var _ob_grid: Dictionary = {}
var _tree_grid: Dictionary = {}
var _decal_parent: Node3D
var _shadow_light: DirectionalLight3D
var _env: WorldEnvironment
var _ground_mat: StandardMaterial3D
var _rain: CPUParticles3D
var _tree_mm: MultiMesh
var _rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- terrain ----

static func _hash2(xi: int, yi: int) -> float:
	var n := (xi * 374761393 + yi * 668265263) & 0x7FFFFFFF
	n = (n ^ (n >> 13)) * 1274126177 & 0x7FFFFFFF
	n = n ^ (n >> 16)
	return float(n & 0x7FFFFFFF) / 2147483647.0

static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

static func _vnoise(x: float, y: float, freq: float, seed_off: int) -> float:
	var fx := x * freq + seed_off
	var fy := y * freq + seed_off
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := _smooth(fx - x0)
	var ty := _smooth(fy - y0)
	var a := _hash2(x0, y0)
	var b := _hash2(x0 + 1, y0)
	var c := _hash2(x0, y0 + 1)
	var d := _hash2(x0 + 1, y0 + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)

static func _road_dist(x: float, z: float) -> float:
	var best := 1e9
	var p := Vector2(x, z)
	for r in ROADS:
		var ab: Vector2 = r[1] - r[0]
		var t := clampf((p - r[0]).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(r[0] + ab * t))
	return best

static func _settle_flatten(x: float, z: float) -> float:
	var m := 0.0
	for s in SETTLEMENTS:
		var c: Vector2 = s["pos"]
		var rad: float = s["radius"]
		var d := Vector2(x, z).distance_to(c)
		if d < rad + 70.0:
			m = maxf(m, clampf(1.0 - (d - rad) / 70.0, 0.0, 1.0))
	return m

## Pure, deterministic height field. Both the terrain mesh and the runtime
## ground_height() query use exactly this, so wheels always match visuals.
static func terrain_height(x: float, z: float, rd: float = -1.0, sm: float = -1.0) -> float:
	var base := _vnoise(x, z, 1.0 / 260.0, 11)
	var plains := (base - 0.5) * 4.0 \
		+ (_vnoise(x, z, 1.0 / 90.0, 23) - 0.5) * 1.6
	var hill_mask := _vnoise(x, z, 1.0 / 950.0, 37)
	hill_mask = clampf((hill_mask - 0.52) / 0.30, 0.0, 1.0)
	var hills := (_vnoise(x, z, 1.0 / 170.0, 51) - 0.35) * 46.0 * hill_mask \
		+ (_vnoise(x, z, 1.0 / 70.0, 67) - 0.5) * 5.0 * hill_mask
	var h := plains + maxf(hills, -3.0 * hill_mask)

	if rd < 0.0:
		rd = _road_dist(x, z)
	if rd < 26.0:
		var low_freq := (base - 0.5) * 4.0
		var road_blend := clampf(1.0 - rd / 26.0, 0.0, 1.0)
		road_blend = road_blend * road_blend * (3.0 - 2.0 * road_blend)
		h = lerpf(h, low_freq, road_blend * 0.85)

	if sm < 0.0:
		sm = _settle_flatten(x, z)
	if sm > 0.0:
		var local := (_vnoise(x, z, 1.0 / 130.0, 11) - 0.5) * 2.2
		h = lerpf(h, local, sm)
	return h

func ground_height(x: float, z: float) -> float:
	if _h_n <= 1 or _h_grid.is_empty():
		return terrain_height(x, z)
	var fx := (x + HALF) / (SIZE / float(_h_n - 1))
	var fz := (z + HALF) / (SIZE / float(_h_n - 1))
	var xi := clampi(floori(fx), 0, _h_n - 2)
	var zi := clampi(floori(fz), 0, _h_n - 2)
	var tx := clampf(fx - float(xi), 0.0, 1.0)
	var tz := clampf(fz - float(zi), 0.0, 1.0)
	var row := _h_n
	var i00 := zi * row + xi
	var h00 := _h_grid[i00]
	var h10 := _h_grid[i00 + 1]
	var h01 := _h_grid[i00 + row]
	var h11 := _h_grid[i00 + row + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

# ------------------------------------------------------------------ setup ----

func build(match_seed: int = -1) -> void:
	_rng.seed = match_seed if match_seed >= 0 else int(Time.get_unix_time_from_system())
	seed_value = _rng.seed
	_build_environment()
	_build_ground()
	_build_settlements()
	_build_trees_and_rocks()
	_build_grass_tufts()
	_build_grid()
	_decal_parent = Node3D.new()
	_decal_parent.name = "Decals"
	add_child(_decal_parent)

func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.45, 0.66)
	sky_mat.sky_horizon_color = Color(0.66, 0.72, 0.78)
	sky_mat.ground_bottom_color = Color(0.28, 0.29, 0.27)
	sky_mat.ground_horizon_color = Color(0.58, 0.61, 0.60)
	sky_mat.sun_angle_max = 25.0
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = 1.15
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.fog_enabled = true
	e.fog_light_color = Color(0.64, 0.68, 0.72)
	e.fog_density = 0.00035
	e.fog_sky_affect = 0.35
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.06
	e.glow_hdr_threshold = 1.05
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.06
	e.adjustment_contrast = 1.05
	_env.environment = e
	add_child(_env)

	_shadow_light = DirectionalLight3D.new()
	_shadow_light.shadow_enabled = false
	_shadow_light.directional_shadow_max_distance = 120.0
	_shadow_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(_shadow_light)

	var pool := ["clear", "clear", "clear", "clear", "overcast", "rain"]
	weather = pool[_rng.randi_range(0, pool.size() - 1)]
	var tod_pool := ["day", "day", "day", "day", "dusk"]
	time_of_day = tod_pool[_rng.randi_range(0, tod_pool.size() - 1)]

	_ground_mat = StandardMaterial3D.new()
	_ground_mat.vertex_color_use_as_albedo = true
	_ground_mat.roughness = 0.95
	_ground_mat.albedo_texture = _ground_detail_tex()
	_ground_mat.uv1_triplanar = true
	_ground_mat.uv1_world_triplanar = true
	_ground_mat.uv1_scale = Vector3(0.14, 0.14, 0.14)
	_ground_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_apply_atmosphere()

static var _detail_tex: ImageTexture

static func _ground_detail_tex() -> ImageTexture:
	if _detail_tex != null:
		return _detail_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in sz:
		for x in sz:
			var fx := float(x) / float(sz)
			var fy := float(y) / float(sz)
			var a := sin(fx * 31.7 + fy * 17.3) * sin(fy * 23.1 + fx * 12.9)
			var b := sin(fx * 57.1 - fy * 41.7 + 2.0) * 0.5 + 0.5
			var v := 0.78 + 0.16 * a + 0.10 * b
			var g := 1.0 + 0.06 * a
			img.set_pixel(x, y, Color(clampf(v * 0.96, 0.0, 1.0), clampf(v * g, 0.0, 1.0), clampf(v * 0.9, 0.0, 1.0)))
	_detail_tex = ImageTexture.create_from_image(img)
	return _detail_tex

func _apply_atmosphere() -> void:
	var e := _env.environment
	var sky_mat: ProceduralSkyMaterial = e.sky.sky_material
	var elev := 52.0
	var azi := 35.0
	var sun_col := Color(1.0, 0.96, 0.88)
	var energy := 1.25
	var amb := 1.15
	match time_of_day:
		"dawn":
			elev = 12.0
			azi = 95.0
			sun_col = Color(1.0, 0.72, 0.5)
			energy = 0.9
			amb = 0.85
			sky_mat.sky_top_color = Color(0.25, 0.33, 0.5)
			sky_mat.sky_horizon_color = Color(0.85, 0.6, 0.45)
		"dusk":
			elev = 10.0
			azi = 265.0
			sun_col = Color(1.0, 0.62, 0.4)
			energy = 0.85
			amb = 0.8
			sky_mat.sky_top_color = Color(0.2, 0.25, 0.42)
			sky_mat.sky_horizon_color = Color(0.9, 0.55, 0.38)
		_:
			pass
	match weather:
		"overcast":
			energy *= 0.45
			amb = maxf(amb, 1.0)
			sky_mat.sky_top_color = Color(0.45, 0.48, 0.52)
			sky_mat.sky_horizon_color = Color(0.62, 0.64, 0.66)
			e.fog_density = maxf(e.fog_density, 0.0008)
			sun_col = sun_col.lerp(Color(0.8, 0.82, 0.85), 0.6)
		"fog":
			energy *= 0.5
			e.fog_density = 0.0045
			e.fog_sky_affect = 0.75
			sky_mat.sky_top_color = Color(0.55, 0.58, 0.6)
			sky_mat.sky_horizon_color = Color(0.7, 0.72, 0.73)
		"rain":
			energy *= 0.4
			amb = maxf(amb, 0.95)
			e.fog_density = maxf(e.fog_density, 0.0016)
			sky_mat.sky_top_color = Color(0.34, 0.38, 0.44)
			sky_mat.sky_horizon_color = Color(0.52, 0.55, 0.58)
			sun_col = sun_col.lerp(Color(0.7, 0.74, 0.8), 0.7)
	e.sky.sky_material = sky_mat
	_shadow_light.rotation_degrees = Vector3(-elev, azi, 0)
	_shadow_light.light_energy = energy
	_shadow_light.light_color = sun_col
	e.ambient_light_energy = amb

	if weather == "rain":
		_ground_mat.albedo_color = Color(0.62, 0.64, 0.6)
		_ground_mat.roughness = 0.3
		_ground_mat.metallic = 0.1

func set_shadows(on: bool) -> void:
	_shadow_light.shadow_enabled = on

func set_post_fx(on: bool) -> void:
	_env.environment.glow_enabled = on

# ------------------------------------------------------------------ ground ---

func _build_ground() -> void:
	var n := TERRAIN_RES
	var step := SIZE / float(n)
	var count := (n + 1) * (n + 1)
	var heights := PackedFloat32Array()
	heights.resize(count)
	var roads := PackedFloat32Array()
	roads.resize(count)
	var settles := PackedFloat32Array()
	settles.resize(count)
	for zi in n + 1:
		var z := -HALF + step * zi
		for xi in n + 1:
			var x := -HALF + step * xi
			var idx := zi * (n + 1) + xi
			heights[idx] = terrain_height(x, z, -1.0, -1.0)
			roads[idx] = _road_dist(x, z)
			settles[idx] = _settle_flatten(x, z)

	var verts := PackedVector3Array()
	verts.resize(count)
	var norms := PackedVector3Array()
	norms.resize(count)
	var cols := PackedColorArray()
	cols.resize(count)
	for zi in n + 1:
		for xi in n + 1:
			var idx := zi * (n + 1) + xi
			var h := heights[idx]
			var x := -HALF + step * xi
			var z := -HALF + step * zi
			verts[idx] = Vector3(x, h, z)
			var hl := heights[idx - 1] if xi > 0 else h + (h - heights[idx + 1])
			var hr := heights[idx + 1] if xi < n else h + (h - heights[idx - 1])
			var hu := heights[idx - (n + 1)] if zi > 0 else h + (h - heights[idx + (n + 1)])
			var hd := heights[idx + (n + 1)] if zi < n else h + (h - heights[idx - (n + 1)])
			norms[idx] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
			cols[idx] = _ground_color(x, z, h, (hl - hr) / (2.0 * step), (hu - hd) / (2.0 * step), roads[idx], settles[idx])

	var idxs := PackedInt32Array()
	idxs.resize(n * n * 6)
	var ii := 0
	for zi in n:
		for xi in n:
			var a := zi * (n + 1) + xi
			var b := a + 1
			var c := a + (n + 1)
			var d := c + 1
			idxs[ii] = a; idxs[ii + 1] = c; idxs[ii + 2] = b
			idxs[ii + 3] = b; idxs[ii + 4] = c; idxs[ii + 5] = d
			ii += 6

	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	_h_grid = heights
	_h_n = n + 1

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _ground_mat
	mi.name = "Ground"
	add_child(mi)

func _ground_color(x: float, z: float, h: float, slope_x: float, slope_z: float, rd: float = -1.0, sm: float = -1.0) -> Color:
	var n := _vnoise(x, z, 1.0 / 45.0, 91)
	var n2 := _vnoise(x, z, 1.0 / 9.0, 113)
	var grass := Color(0.30, 0.42, 0.19).lerp(Color(0.38, 0.48, 0.22), n)
	grass = grass.lerp(Color(0.44, 0.47, 0.25), n2 * 0.25)
	var dry := Color(0.52, 0.5, 0.3)
	grass = grass.lerp(dry, clampf((h - 24.0) / 30.0, 0.0, 0.5))
	var slope := Vector2(slope_x, slope_z).length()
	var rock := Color(0.42, 0.4, 0.37)
	grass = grass.lerp(rock, clampf((slope - 0.65) * 2.0, 0.0, 0.7))
	if rd < 0.0:
		rd = _road_dist(x, z)
	if rd < 9.0:
		grass = Color(0.42, 0.36, 0.27).lerp(grass, clampf((rd - 5.0) / 4.0, 0.0, 1.0))
	if sm < 0.0:
		sm = _settle_flatten(x, z)
	if sm > 0.35:
		grass = grass.lerp(Color(0.47, 0.42, 0.32), clampf((sm - 0.35) / 0.65, 0.0, 0.55))
	return grass

# ------------------------------------------------------------- settlements ---

const BUILDING_SCENES := [
	"res://assets/buildings/building-small-a.glb",
	"res://assets/buildings/building-small-b.glb",
	"res://assets/buildings/building-small-c.glb",
	"res://assets/buildings/building-small-d.glb",
	"res://assets/buildings/building-garage.glb",
]

func _building_scenes() -> Array:
	var out: Array = []
	for path in BUILDING_SCENES:
		if ResourceLoader.exists(path):
			out.append(load(path))
	return out

func _building_aabb(node: Node) -> AABB:
	var acc := AABB()
	var first := true
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var xf: Transform3D = mi.global_transform * node.global_transform.affine_inverse()
			var ab: AABB = xf * mi.get_aabb()
			if first:
				acc = ab
				first = false
			else:
				acc = acc.merge(ab)
		for c in n.get_children():
			stack.append(c)
	return acc

func _build_settlements() -> void:
	for s in SETTLEMENTS:
		settlements.append({
			"name": s["name"],
			"pos": Vector3(s["pos"].x, terrain_height(s["pos"].x, s["pos"].y), s["pos"].y),
			"radius": s["radius"],
		})

	var scenes := _building_scenes()
	if scenes.is_empty():
		_build_settlement_boxes()
		return
	var tree_scene: PackedScene = load("res://assets/buildings/grass-trees.glb") if ResourceLoader.exists("res://assets/buildings/grass-trees.glb") else null
	for s in SETTLEMENTS:
		var c: Vector2 = s["pos"]
		var rad: float = s["radius"]
		var n := int(s["houses"])
		for i in n:
			var ang := TAU * i / n + _rng.randf_range(-0.2, 0.2)
			var dist := _rng.randf_range(rad * 0.15, rad * 0.8)
			var hx := c.x + cos(ang) * dist
			var hz := c.y + sin(ang) * dist
			var hy := terrain_height(hx, hz)
			var rot := _rng.randf_range(0.0, TAU)
			var scene: PackedScene = scenes[_rng.randi() % scenes.size()]
			var inst: Node3D = scene.instantiate()
			inst.position = Vector3(hx, hy, hz)
			inst.rotation.y = rot
			add_child(inst)
			var ab := _building_aabb(inst)
			var hsize := ab.size
			var ht: float = maxf(6.0, hsize.y)
			var rad_xz: float = maxf(hsize.x, hsize.z) * 0.5 + 1.5
			var half := Vector3(rad_xz, ht * 0.5 + ab.position.y, rad_xz)
			var base_y := hy
			houses.append({"pos": Vector3(hx, base_y, hz), "aabb": AABB(Vector3(hx, base_y, hz) - half, half * 2.0)})
		if tree_scene != null:
			for k in 3:
				var ang := _rng.randf_range(0.0, TAU)
				var dist := _rng.randf_range(rad * 0.5, rad * 1.1)
				var tx := c.x + cos(ang) * dist
				var tz := c.y + sin(ang) * dist
				var ty := terrain_height(tx, tz)
				var tinst: Node3D = tree_scene.instantiate()
				tinst.position = Vector3(tx, ty, tz)
				tinst.rotation.y = _rng.randf_range(0.0, TAU)
				tinst.scale = Vector3.ONE * _rng.randf_range(1.0, 1.6)
				add_child(tinst)

func _build_settlement_boxes() -> void:
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.62, 0.57, 0.48)
	wall_mat.roughness = 0.92
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.42, 0.23, 0.17)
	roof_mat.roughness = 0.9

	var wall_mm := MultiMesh.new()
	wall_mm.transform_format = MultiMesh.TRANSFORM_3D
	wall_mm.mesh = BoxMesh.new()
	var roof_mm := MultiMesh.new()
	roof_mm.transform_format = MultiMesh.TRANSFORM_3D
	roof_mm.mesh = BoxMesh.new()

	var wall_list: Array[Transform3D] = []
	var roof_list: Array[Transform3D] = []
	for s in SETTLEMENTS:
		var c: Vector2 = s["pos"]
		var rad: float = s["radius"]
		var n := int(s["houses"])
		for i in n:
			var ang := TAU * i / n + _rng.randf_range(-0.2, 0.2)
			var dist := _rng.randf_range(rad * 0.15, rad * 0.8)
			var hx := c.x + cos(ang) * dist
			var hz := c.y + sin(ang) * dist
			var hy := terrain_height(hx, hz)
			var w := _rng.randf_range(7.0, 14.0)
			var d := _rng.randf_range(7.0, 14.0)
			var ht := _rng.randf_range(4.5, 8.5)
			var rot := _rng.randf_range(0.0, PI)
			var basis := Basis(Vector3.UP, rot)
			wall_list.append(Transform3D(basis * Basis.from_scale(Vector3(w, ht, d)), Vector3(hx, hy + ht * 0.5, hz)))
			var roof_h := _rng.randf_range(1.8, 3.0)
			roof_list.append(Transform3D(basis * Basis.from_scale(Vector3(w * 1.08, roof_h, d * 1.08)), Vector3(hx, hy + ht + roof_h * 0.5, hz)))
			var half := Vector3(maxf(w, d) * 0.62, ht + roof_h, maxf(w, d) * 0.62) * 0.5
			houses.append({"pos": Vector3(hx, hy, hz), "aabb": AABB(Vector3(hx, hy, hz) - half, half * 2.0)})

	wall_mm.instance_count = wall_list.size()
	for i in wall_list.size():
		wall_mm.set_instance_transform(i, wall_list[i])
	var wall_mmi := MultiMeshInstance3D.new()
	wall_mmi.multimesh = wall_mm
	wall_mmi.material_override = wall_mat
	add_child(wall_mmi)

	roof_mm.instance_count = roof_list.size()
	for i in roof_list.size():
		roof_mm.set_instance_transform(i, roof_list[i])
	var roof_mmi := MultiMeshInstance3D.new()
	roof_mmi.multimesh = roof_mm
	roof_mmi.material_override = roof_mat
	add_child(roof_mmi)

	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.albedo_color = Color(0.5, 0.49, 0.46)
	rubble_mat.roughness = 0.95
	var rubble_mm := MultiMesh.new()
	rubble_mm.transform_format = MultiMesh.TRANSFORM_3D
	rubble_mm.mesh = BoxMesh.new()
	var rubble_list: Array[Transform3D] = []
	for i in 40:
		var s: Dictionary = settlements[_rng.randi_range(0, settlements.size() - 1)]
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(s["radius"] * 0.1, s["radius"] * 0.9)
		var bx: float = s["pos"].x + cos(ang) * dist
		var bz: float = s["pos"].z + sin(ang) * dist
		var by := terrain_height(bx, bz)
		var sz := Vector3(_rng.randf_range(1.5, 3.0), _rng.randf_range(1.0, 2.2), _rng.randf_range(1.5, 3.0))
		rubble_list.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, PI)) * Basis.from_scale(sz), Vector3(bx, by + sz.y * 0.5, bz)))
		obstacles.append({"node": null, "aabb": AABB(Vector3(bx, by, bz) - sz * 0.5, sz)})
	rubble_mm.instance_count = rubble_list.size()
	for i in rubble_list.size():
		rubble_mm.set_instance_transform(i, rubble_list[i])
	var rubble_mmi := MultiMeshInstance3D.new()
	rubble_mmi.multimesh = rubble_mm
	rubble_mmi.material_override = rubble_mat
	add_child(rubble_mmi)

# ------------------------------------------------------------ grass tufts ---

var _grass_mm: MultiMesh

func _build_grass_tufts() -> void:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for blade in 5:
		var bx := 3.0 + float(blade) * 6.0 + _hash2(blade * 13 + 17, 3) * 3.0
		var lean := (_hash2(blade * 11 + 29, 5) - 0.5) * 10.0
		var shade := 0.75 + _hash2(blade * 7 + 41, 7) * 0.5
		for yy in range(31, 5, -1):
			var t := float(31 - yy) / 26.0
			var cx := bx + lean * t * t
			var halfw := maxf(1.0, 2.0 * (1.0 - t))
			var col := Color(0.24 * shade, 0.36 * shade, 0.14 * shade, 1.0)
			col = col.lightened(0.25 * t)
			for xx in range(int(cx - halfw), int(cx + halfw) + 1):
				if xx >= 0 and xx < 32:
					img.set_pixel(xx, yy, col)
		for xx in range(int(bx - 1.0), int(bx + 2.0)):
			if xx >= 0 and xx < 32:
				img.set_pixel(xx, 31, Color(0.2, 0.3, 0.12, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_grass_mm = MultiMesh.new()
	_grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 1.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	quad.material = mat
	_grass_mm.mesh = quad
	var spots: Array[Transform3D] = []
	var tries := 0
	while spots.size() < 1600 and tries < 9000:
		tries += 1
		var x := _rng.randf_range(-950.0, 950.0)
		var z := _rng.randf_range(-950.0, 950.0)
		var rd := _road_dist(x, z)
		var sm := _settle_flatten(x, z)
		if rd < 30.0 or sm > 0.15:
			continue
		var slope := absf(terrain_height(x + 2.0, z) - terrain_height(x - 2.0, z)) \
			+ absf(terrain_height(x, z + 2.0) - terrain_height(x, z - 2.0))
		if slope > 1.4:
			continue
		var h := terrain_height(x, z)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.5)), Vector3(x, h, z))
		spots.append(xf)
	_grass_mm.instance_count = spots.size()
	for i in spots.size():
		_grass_mm.set_instance_transform(i, spots[i])
	var gmi := MultiMeshInstance3D.new()
	gmi.multimesh = _grass_mm
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gmi)

# ------------------------------------------------------- trees & obstacles ---

var _tree_trunk_mesh: Mesh
var _tree_canopy_mesh: Mesh
var _falling: Array = []

func _make_tree_meshes() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.34
	trunk.height = 5.2
	trunk.radial_segments = 5
	trunk.rings = 1
	_tree_trunk_mesh = trunk
	var canopy := SphereMesh.new()
	canopy.radius = 3.1
	canopy.height = 6.4
	canopy.radial_segments = 7
	canopy.rings = 4
	_tree_canopy_mesh = canopy

func _build_trees_and_rocks() -> void:
	_make_tree_meshes()
	_tree_mm = MultiMesh.new()
	_tree_mm.transform_format = MultiMesh.TRANSFORM_3D
	_tree_mm.mesh = _tree_trunk_mesh

	var canopy_mm := MultiMesh.new()
	canopy_mm.transform_format = MultiMesh.TRANSFORM_3D
	canopy_mm.mesh = _tree_canopy_mesh

	var trunks: Array[Transform3D] = []
	var canopies: Array[Transform3D] = []
	var tries := 0
	while trees.size() < TREE_COUNT and tries < TREE_COUNT * 8:
		tries += 1
		var x := _rng.randf_range(-HALF + 40.0, HALF - 40.0)
		var z := _rng.randf_range(-HALF + 40.0, HALF - 40.0)
		if _settle_flatten(x, z) > 0.25 or _road_dist(x, z) < 16.0:
			continue
		var hill := _vnoise(x, z, 1.0 / 950.0, 37)
		if hill < 0.45 and _rng.randf() < 0.55:
			continue
		var h := terrain_height(x, z)
		var sc := _rng.randf_range(0.75, 1.5)
		trunks.append(Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(x, h + 2.6 * sc, z)))
		canopies.append(Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(x, h + 6.4 * sc, z)))
		var idx := trees.size()
		trees.append({"pos": Vector3(x, h, z), "alive": true})
		var key := Vector2i(floori(x / TREE_CELL), floori(z / TREE_CELL))
		if not _tree_grid.has(key):
			_tree_grid[key] = PackedInt32Array()
		_tree_grid[key].append(idx)

	_tree_mm.instance_count = trunks.size()
	for i in trunks.size():
		_tree_mm.set_instance_transform(i, trunks[i])
	var tmmi := MultiMeshInstance3D.new()
	tmmi.multimesh = _tree_mm
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.3, 0.22, 0.14)
	trunk_mat.roughness = 0.95
	tmmi.material_override = trunk_mat
	add_child(tmmi)

	canopy_mm.instance_count = canopies.size()
	for i in canopies.size():
		canopy_mm.set_instance_transform(i, canopies[i])
	var cmmi := MultiMeshInstance3D.new()
	cmmi.multimesh = canopy_mm
	var canopy_mat := StandardMaterial3D.new()
	canopy_mat.albedo_color = Color(0.16, 0.3, 0.1)
	canopy_mat.roughness = 0.95
	cmmi.material_override = canopy_mat
	add_child(cmmi)

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	var rock_mesh := BoxMesh.new()
	rock_mesh.size = Vector3.ONE
	rock_mm.mesh = rock_mesh
	var rocks: Array[Transform3D] = []
	for i in ROCK_COUNT:
		var x := _rng.randf_range(-HALF + 30.0, HALF - 30.0)
		var z := _rng.randf_range(-HALF + 30.0, HALF - 30.0)
		if _settle_flatten(x, z) > 0.2 or _road_dist(x, z) < 14.0:
			continue
		var h := terrain_height(x, z)
		var sc := _rng.randf_range(1.2, 4.5)
		rocks.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, PI)) * Basis.from_scale(Vector3(sc, sc * 0.7, sc)), Vector3(x, h + sc * 0.25, z)))
		if sc > 2.2:
			var aabb := AABB(Vector3(x, h, z) - Vector3(sc, sc, sc) * 0.6, Vector3(sc, sc, sc) * 1.2)
			obstacles.append({"node": null, "aabb": aabb})
	rock_mm.instance_count = rocks.size()
	for i in rocks.size():
		rock_mm.set_instance_transform(i, rocks[i])
	var rmmi := MultiMeshInstance3D.new()
	rmmi.multimesh = rock_mm
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.44, 0.43, 0.41)
	rock_mat.roughness = 0.95
	rmmi.material_override = rock_mat
	add_child(rmmi)

## Trees fall when shot or driven over: instance collapses in the MultiMesh
## and a visible falling mesh animates to the ground.
func break_tree(idx: int, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if idx < 0 or idx >= trees.size():
		return
	var t: Dictionary = trees[idx]
	if not t["alive"]:
		return
	t["alive"] = false
	broken_count += 1
	var p: Vector3 = t["pos"]
	var sc := 1.0
	_tree_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), p))
	var root := Node3D.new()
	root.position = p
	root.rotation.y = _rng.randf_range(0.0, TAU)
	add_child(root)
	var trunk_mi := MeshInstance3D.new()
	trunk_mi.mesh = _tree_trunk_mesh
	trunk_mi.position = Vector3(0, 2.6, 0)
	root.add_child(trunk_mi)
	var canopy_mi := MeshInstance3D.new()
	canopy_mi.mesh = _tree_canopy_mesh
	canopy_mi.position = Vector3(0, 6.4, 0)
	root.add_child(canopy_mi)
	var dir := hit_dir
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	var axis := dir.normalized().cross(Vector3.UP)
	var tw := create_tween()
	tw.tween_property(root, "rotation:", root.rotation + Basis(axis, 1.45).get_euler(), 1.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(14.0)
	tw.tween_property(root, "scale", Vector3.ONE * 0.01, 1.5)
	tw.tween_callback(root.queue_free)
	Effects.debris_puff(self, p + Vector3(0, 1.5, 0))
	_falling.append(root)

func try_break_props(tank: Tank) -> void:
	if not tank.alive or absf(tank.forward_speed) < 2.5:
		return
	var p := tank.global_position
	var cx := floori(p.x / TREE_CELL)
	var cz := floori(p.z / TREE_CELL)
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var key := Vector2i(gx, gz)
			if not _tree_grid.has(key):
				continue
			for idx in _tree_grid[key]:
				if idx >= trees.size() or not trees[idx]["alive"]:
					continue
				var tp: Vector3 = trees[idx]["pos"]
				var dx := p.x - tp.x
				var dz := p.z - tp.z
				if dx * dx + dz * dz < 3.6:
					break_tree(idx, Vector3(dx, 0, dz) * -1.0)

## Shell / explosion impact breaks nearby trees.
func blast_trees(pos: Vector3, radius: float) -> void:
	var cx := floori(pos.x / TREE_CELL)
	var cz := floori(pos.z / TREE_CELL)
	var cells := int(ceil(radius / TREE_CELL))
	for gx in range(cx - cells, cx + cells + 1):
		for gz in range(cz - cells, cz + cells + 1):
			var key := Vector2i(gx, gz)
			if not _tree_grid.has(key):
				continue
			for idx in _tree_grid[key]:
				if idx < trees.size() and trees[idx]["alive"]:
					var tp: Vector3 = trees[idx]["pos"]
					if pos.distance_to(tp + Vector3(0, 2, 0)) < radius + 2.0:
						break_tree(idx, tp - pos)

# ------------------------------------------------------------------- grid ----

func _build_grid() -> void:
	_ob_grid.clear()
	for i in obstacles.size():
		_add_ob_index(i)

func _add_ob_index(i: int) -> void:
	var a: AABB = obstacles[i]["aabb"]
	var x0 := floori(a.position.x / GRID_CELL)
	var x1 := floori(a.end.x / GRID_CELL)
	var z0 := floori(a.position.z / GRID_CELL)
	var z1 := floori(a.end.z / GRID_CELL)
	for gx in range(x0, x1 + 1):
		for gz in range(z0, z1 + 1):
			var key := Vector2i(gx, gz)
			if not _ob_grid.has(key):
				_ob_grid[key] = PackedInt32Array()
			_ob_grid[key].append(i)

func push_out_obstacles(tank: Tank, new_pos: Vector3) -> Vector3:
	var radius: float = tank.data["hull"]["length"] * 0.36
	var cx := floori(new_pos.x / GRID_CELL)
	var cz := floori(new_pos.z / GRID_CELL)
	var seen := {}
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var key := Vector2i(gx, gz)
			if not _ob_grid.has(key):
				continue
			for i in _ob_grid[key]:
				if seen.has(i):
					continue
				seen[i] = true
				var a: AABB = obstacles[i]["aabb"]
				var px := clampf(new_pos.x, a.position.x, a.end.x)
				var pz := clampf(new_pos.z, a.position.z, a.end.z)
				var dx := new_pos.x - px
				var dz := new_pos.z - pz
				var d2 := dx * dx + dz * dz
				if d2 < radius * radius:
					if new_pos.y >= a.end.y - 0.35:
						continue
					var d := sqrt(maxf(d2, 0.0001))
					if d < 0.001:
						new_pos.x += radius
					else:
						var push := radius - d
						new_pos.x += dx / d * push
						new_pos.z += dz / d * push
					var speed := absf(tank.forward_speed)
					if speed > 2.0 and tank.alive:
						tank.vel_l *= 0.4
						tank.vel_r *= 0.4
	return new_pos

# -------------------------------------------------------------------- LOS ----

## Terrain + building line-of-sight for WT-style spotting and AI fire.
func los_blocked(from: Vector3, to: Vector3) -> bool:
	var delta := to - from
	var dist := delta.length()
	if dist < 1.0:
		return false
	var dir := delta / dist
	var step := 14.0
	var steps := int(dist / step)
	for i in range(1, steps):
		var p := from + dir * (step * i)
		var frac := float(i) / float(steps)
		var eye_line := from.y + delta.y * frac
		if ground_height(p.x, p.z) > eye_line + 0.4:
			return true
		if _building_blocks(p, eye_line):
			return true
	return false

func _building_blocks(p: Vector3, eye_y: float) -> bool:
	var cx := floori(p.x / GRID_CELL)
	var cz := floori(p.z / GRID_CELL)
	for gx in [cx - 1, cx, cx + 1]:
		for gz in [cz - 1, cz, cz + 1]:
			var key := Vector2i(gx, gz)
			if not _ob_grid.has(key):
				continue
			for i in _ob_grid[key]:
				var a: AABB = obstacles[i]["aabb"]
				if p.x > a.position.x - 0.5 and p.x < a.end.x + 0.5 \
						and p.z > a.position.z - 0.5 and p.z < a.end.z + 0.5 \
						and eye_y < a.end.y:
					return true
	return false

## Artillery arcs only care about terrain between gun and target.
func los_clear_artillery(from: Vector3, to: Vector3, arc_height: float) -> bool:
	var delta := to - from
	var dist := delta.length()
	if dist < 1.0:
		return true
	var steps := int(dist / 30.0) + 1
	for i in range(1, steps):
		var f := float(i) / float(steps)
		var p := from + delta * f
		var parab := arc_height * 4.0 * f * (1.0 - f)
		if terrain_height(p.x, p.z) > p.y + parab + 1.0:
			return false
	return true

# ------------------------------------------------------------------ decals ---

func spawn_decal(pos: Vector3, normal: Vector3, size: float, color: Color) -> void:
	if _decal_parent.get_child_count() > 48:
		var oldest := _decal_parent.get_child(0)
		_decal_parent.remove_child(oldest)
		oldest.queue_free()
	Effects.make_decal(_decal_parent, pos, normal, size, color)

func clear_decals() -> void:
	for c in _decal_parent.get_children():
		c.queue_free()

# ----------------------------------------------------------------- weather ---

func ensure_rain(camera: Camera3D) -> void:
	if weather != "rain" or _rain != null:
		return
	_rain = CPUParticles3D.new()
	_rain.amount = 700
	_rain.lifetime = 1.1
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(30, 1, 30)
	_rain.direction = Vector3(0.06, -1, 0.02)
	_rain.spread = 2.0
	_rain.gravity = Vector3(0, -32, 0)
	_rain.initial_velocity_min = 12.0
	_rain.initial_velocity_max = 16.0
	_rain.scale_amount_min = 0.4
	_rain.scale_amount_max = 0.8
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.65, 0.7, 0.78, 0.45)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	_rain.mesh = BoxMesh.new()
	(_rain.mesh as BoxMesh).size = Vector3(0.02, 0.55, 0.02)
	_rain.material_override = m
	_rain.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	add_child(_rain)
	_rain.global_position = camera.global_position + Vector3(0, 22, 0)

func update_weather(camera: Camera3D) -> void:
	if _rain != null and camera != null:
		_rain.global_position = camera.global_position + Vector3(0, 22, 0)

# --------------------------------------------------------------- AI helpers --

func random_land_point(margin := 120.0) -> Vector3:
	for i in 30:
		var x := _rng.randf_range(-HALF + margin, HALF - margin)
		var z := _rng.randf_range(-HALF + margin, HALF - margin)
		if _settle_flatten(x, z) < 0.3 and _road_dist(x, z) > 25.0:
			return Vector3(x, terrain_height(x, z), z)
	return Vector3(0, terrain_height(0, 0), 0)

## Settlement-area waypoint used by AI patrol / objective logic.
func random_settlement_point() -> Vector3:
	var s: Dictionary = settlements[_rng.randi_range(0, settlements.size() - 1)]
	var ang := _rng.randf_range(0.0, TAU)
	var dist := _rng.randf_range(s["radius"] * 0.2, s["radius"] * 1.4)
	var x: float = s["pos"].x + cos(ang) * dist
	var z: float = s["pos"].z + sin(ang) * dist
	return Vector3(x, terrain_height(x, z), z)

## Nearest cover position: behind a building or large rock relative to threat.
func nearest_cover(pos: Vector3, threat: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := 1e18
	for h in houses:
		var hp: Vector3 = h["pos"]
		var d := pos.distance_to(hp)
		if d > 260.0:
			continue
		var away: Vector3 = (hp - threat).normalized()
		var cand: Vector3 = hp + away * (float(h["aabb"].size.x) * 0.6 + 6.0)
		cand.y = terrain_height(cand.x, cand.z)
		var score := d + pos.distance_to(cand) * 0.5
		if score < best_d:
			best_d = score
			best = cand
	if best == Vector3.INF:
		return random_settlement_point()
	return best

## Team spawn strips on opposite map edges, offset to avoid overlap.
func spawn_point(team: int, index: int, total: int) -> Vector3:
	var z_edge := 360.0 if team == 0 else -360.0
	var col := index % 8
	var row := index / 8
	var x := -420.0 + col * 120.0 + float(row) * 55.0
	var z := z_edge - float(row) * 70.0 * (1.0 if team == 0 else -1.0)
	x = clampf(x + float(index % 3) * 13.0 - 13.0, -bounds + 40.0, bounds - 40.0)
	return Vector3(x, terrain_height(x, z), z)

