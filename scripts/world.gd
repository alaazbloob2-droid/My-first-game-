extends Node3D
# world.gd - terrain (hill), ruined city chunks with streaming, wrecks, shared builders.

var game: Node = null
var ground_root: Node3D
var city_root: Node3D
var stream_root: Node3D
var chunks := {}
var mat_cache := {}

const CITY_SIZE := 40.0
const HALF := 18.0

func build(g: Node) -> void:
	game = g
	ground_root = Node3D.new(); add_child(ground_root)
	city_root = Node3D.new(); add_child(city_root)
	stream_root = Node3D.new(); add_child(stream_root)
	_build_ground()
	_build_hill()
	_build_static_city()
	_place_wrecks()

func _mat(albedo: Color, rough := 0.95) -> StandardMaterial3D:
	var key := str(albedo) + str(rough)
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	mat_cache[key] = m
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rough := 0.95, col_shape := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col, rough)
	mi.position = pos
	parent.add_child(mi)
	if col_shape:
		var body := StaticBody3D.new()
		body.position = pos
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		parent.add_child(body)
	return mi

func ground_height(p: Vector3) -> float:
	var d: float = Vector2(p.x, p.z).length()
	if d < 55.0:
		return 12.0
	if d < 150.0:
		var k := (d - 55.0) / 95.0
		k = k * k * (3.0 - 2.0 * k)
		return 12.0 * (1.0 - k)
	return 0.0

func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	mi.mesh = pm
	mi.material_override = _mat(Color(0.36, 0.34, 0.30), 1.0)
	ground_root.add_child(mi)
	var body := StaticBody3D.new()
	ground_root.add_child(body)
	var cs := CollisionShape3D.new()
	var sh := WorldBoundaryShape3D.new()
	cs.shape = sh
	body.add_child(cs)

func _build_hill() -> void:
	var levels := [[55.0, 12.0], [70.0, 10.0], [90.0, 7.0], [115.0, 3.5]]
	for lv in levels:
		var r: float = lv[0]
		var h: float = lv[1]
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r + 22.0
		cm.height = h * 2.0 + 1.0
		cm.radial_segments = 14
		cyl.mesh = cm
		cyl.material_override = _mat(Color(0.33, 0.31, 0.27), 1.0)
		cyl.position = Vector3(0, -0.5, 0)
		cyl.rotation.y = randf() * TAU
		ground_root.add_child(cyl)
		var body := StaticBody3D.new()
		body.position = cyl.position
		ground_root.add_child(body)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h * 2.0 + 1.0
		cs.shape = sh
		body.add_child(cs)
	for i in 10:
		var k := float(i) / 10.0
		var ang := deg_to_rad(35.0)
		var d := 55.0 + k * 95.0
		var h := ground_height(Vector3(sin(ang) * d, 0, cos(ang) * d))
		var seg := box(ground_root, Vector3(sin(ang) * d, h + 0.05, cos(ang) * d), Vector3(13, 0.4, 10), Color(0.30, 0.28, 0.26))
		seg.rotation.y = ang

func _build_static_city() -> void:
	for i in range(-HALF, HALF + 1):
		box(city_root, Vector3(i * CITY_SIZE + 20.0, 0.06, 0), Vector3(10, 0.12, 1500), Color(0.24, 0.24, 0.25), 0.98, false)
		box(city_root, Vector3(0, 0.06, i * CITY_SIZE + 20.0), Vector3(1500, 0.12, 10), Color(0.24, 0.24, 0.25), 0.98, false)

func _place_wrecks() -> void:
	var wrecks := [
		{"m": "res://assets/models/vehicles/leopard_2a6.glb", "p": Vector3(95, 0, 140), "r": 0.6},
		{"m": "res://assets/models/vehicles/leopard_2a4.glb", "p": Vector3(-140, 0, 95), "r": 2.2},
		{"m": "res://assets/models/vehicles/leopard_1.glb", "p": Vector3(-90, 0, -150), "r": 4.0},
	]
	for w in wrecks:
		var p: Vector3 = w["p"]
		p.y = ground_height(p)
		if ResourceLoader.exists(w["m"]):
			var inst: Node3D = load(w["m"]).instantiate()
			inst.position = p
			inst.rotation.y = w["r"]
			inst.rotation.z = deg_to_rad(6.0)
			city_root.add_child(inst)
		var sc := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = Vector2(14, 14)
		sc.mesh = pm
		sc.material_override = _mat(Color(0.08, 0.07, 0.07), 1.0)
		sc.position = p + Vector3(0, 0.12, 0)
		city_root.add_child(sc)

# ---------------- CHUNK STREAMING ----------------
func chunk_key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / D2_CHUNK()), floori(p.z / D2_CHUNK()))

func D2_CHUNK() -> float:
	return 40.0

func update_streaming(center: Vector3) -> void:
	var ck := chunk_key(center)
	var keep := int(160.0 / 40.0)
	var need := {}
	for dx in range(-keep, keep + 1):
		for dz in range(-keep, keep + 1):
			var k := ck + Vector2i(dx, dz)
			var cd := Vector2(k.x - ck.x, k.y - ck.y).length() * 40.0
			if cd <= 190.0:
				need[k] = true
				if not chunks.has(k):
					chunks[k] = _build_chunk(k)
	for k in chunks.keys():
		if not need.has(k):
			chunks[k].queue_free()
			chunks.erase(k)

func _build_chunk(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	stream_root.add_child(root)
	root.position = Vector3(k.x * 40.0, 0, k.y * 40.0)
	var sd := absi(k.x * 73856093 ^ k.y * 19349663)
	var n_buildings := 2 + (sd % 3)
	var d := CITY_SIZE
	for i in n_buildings:
		var px := fposmod(float((sd * (i + 3) * 2654435761) % 1000) / 1000.0 * d, d)
		var pz := fposmod(float((sd * (i + 7) * 40503) % 997) / 997.0 * d, d)
		var wpos := Vector3(k.x * 40.0 + px, 0, k.y * 40.0 + pz)
		if Vector2(wpos.x, wpos.z).length() < 150.0:
			continue
		_ruined_building(root, wpos, sd + i)
	for i in 4:
		var cx := fposmod(float((sd * (i + 11) * 7919) % 991) / 991.0 * d, d) - d * 0.5
		var cz := fposmod(float((sd * (i + 13) * 104729) % 983) / 983.0 * d, d) - d * 0.5
		var pos := Vector3(k.x * 40.0 + d * 0.5 + cx * 0.5, 0, k.y * 40.0 + d * 0.5 + cz * 0.5)
		if Vector2(pos.x, pos.z).length() < 150.0:
			continue
		var h := ground_height(pos)
		var kind := (sd * (i + 5)) % 3
		if kind == 0:
			box(root, pos + Vector3(0, h + 0.5, 0), Vector3(1.2, 1.0, 0.8), Color(0.42, 0.36, 0.30))
		elif kind == 1:
			box(root, pos + Vector3(0, h + 0.35, 0), Vector3(0.5, 0.7, 0.5), Color(0.30, 0.32, 0.30))
		else:
			var pole := box(root, pos + Vector3(0, h + 1.8, 0), Vector3(0.16, 3.6, 0.16), Color(0.45, 0.43, 0.40))
			pole.rotation.z = deg_to_rad(8.0)
	return root

func _ruined_building(parent: Node3D, pos: Vector3, seedv: int) -> void:
	var w := 8.0 + float(seedv % 7) * 2.0
	var dep := 8.0 + float((seedv * 3) % 5) * 2.0
	var floors := 1 + (seedv % 3)
	var col: Color = [Color(0.52, 0.48, 0.44), Color(0.48, 0.45, 0.42), Color(0.55, 0.50, 0.45)][seedv % 3]
	var h := ground_height(pos)
	var body := box(parent, pos + Vector3(0, h + floors * 1.6, 0), Vector3(w, floors * 3.2, dep), col)
	body.rotation.y = float(seedv % 4) * (PI * 0.25)
	for i in 3:
		var dx := (fposmod(float((seedv * (i + 2)) % 100), 100.0) / 100.0 - 0.5) * w * 0.8
		var dz := (fposmod(float((seedv * (i + 5)) % 100), 100.0) / 100.0 - 0.5) * dep * 0.8
		var hh := 0.8 + fposmod(float((seedv * (i + 9)) % 30), 30.0) / 10.0
		box(parent, pos + Vector3(dx, h + floors * 3.2 + hh * 0.5, dz), Vector3(1.0, hh, 1.0), col.darkened(0.08))
	for i in 5:
		var a := TAU * float(i) / 5.0 + float(seedv % 10) * 0.3
		var rr: float = max(w, dep) * 0.62
		var rp := pos + Vector3(cos(a) * rr, 0, sin(a) * rr)
		var rh := 0.3 + fposmod(float((seedv * (i + 4)) % 20), 20.0) / 20.0 * 0.8
		box(parent, rp + Vector3(0, h + rh * 0.5, 0), Vector3(1.4, rh, 1.2), col.darkened(0.15))
