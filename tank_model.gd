class_name TankModel
extends Node3D
## Builds a detailed, realistic tank mesh from GameData definitions, entirely
## in code, batched for mobile: static geometry is merged into one MultiMesh
## per (parent, material) pair, so a full tank renders in ~20 draw calls.
## Anatomy modeled on WWII mediums: sloped glacis + nose, sponsons over the
## tracks, fenders with mudflaps, six two-tone road wheels per side, toothed
## drive sprocket, idler, return rollers, multi-link tracks, angled turret
## cheeks with external mantlet, commander cupola, loader hatch, ventilator,
## smoke dischargers, engine deck with grilles, exhausts, headlights, tools
## and spare track links.

const DEG := PI / 180.0

static var _unit_box: BoxMesh
static var _unit_cyl: CylinderMesh

var hull_mat: StandardMaterial3D
var turret_mat: StandardMaterial3D
var dark_mat: StandardMaterial3D
var track_mat: StandardMaterial3D
var wheel_mat: StandardMaterial3D
var rubber_mat: StandardMaterial3D
var accent_mat: StandardMaterial3D
var barrel_mat: StandardMaterial3D
var lens_mat: StandardMaterial3D
var grille_mat: StandardMaterial3D
var slit_mat: StandardMaterial3D

var _gun_pivot: Node3D
var _gun_base := Vector3.ZERO
var _turret_node: Node3D
var _muzzle: Node3D
var _recoil_tween: Tween
var data: Dictionary
var turret_pivot: Vector3

var _pend: Dictionary = {}
var _teeth_nodes: Array[Node3D] = []
var _teeth_pos: Array[Vector3] = []
var _teeth_ang: Array[float] = []

static func _unit_meshes() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 0.5
		_unit_cyl.bottom_radius = 0.5
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 12

static func make_mat(color: Color, rough: float = 0.78, metal: float = 0.12) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func build(tank_data: Dictionary) -> void:
	_unit_meshes()
	data = tank_data
	turret_pivot = data["turret"]["pivot"]
	var c: Dictionary = data["colors"]
	hull_mat = make_mat(c["hull"])
	turret_mat = make_mat(c["turret"])
	dark_mat = make_mat(c["hull_dark"], 0.85, 0.08)
	track_mat = make_mat(c["track"], 0.95, 0.2)
	wheel_mat = make_mat(c["wheel"], 0.7, 0.25)
	rubber_mat = make_mat(Color(0.07, 0.07, 0.07), 0.95, 0.0)
	accent_mat = make_mat(c["accent"], 0.7, 0.1)
	barrel_mat = make_mat(c["hull_dark"], 0.6, 0.3)
	lens_mat = make_mat(Color(0.9, 0.88, 0.7), 0.3, 0.0)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(0.95, 0.9, 0.65)
	lens_mat.emission_energy_multiplier = 0.6
	grille_mat = make_mat(Color(0.06, 0.06, 0.05), 1.0, 0.0)
	slit_mat = make_mat(Color(0.04, 0.04, 0.04), 1.0, 0.0)

	_build_hull()
	_build_running_gear()
	_build_details()
	_turret_node = _build_turret()
	_flush_batches()

# ------------------------------------------------------ geometry batching ---

func _add(parent: Node3D, mat: Material, kind: String, t: Transform3D) -> void:
	if not _pend.has(parent):
		_pend[parent] = {}
	if not _pend[parent].has(mat):
		_pend[parent][mat] = {"box": [], "cyl": []}
	_pend[parent][mat][kind].append(t)

func _pbox(parent: Node3D, pos: Vector3, size: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var b := Basis.from_euler(rot_deg * DEG) * Basis.from_scale(size)
	_add(parent, mat, "box", Transform3D(b, pos))

func _pcyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, axis := Vector3.RIGHT) -> void:
	var s := Basis.from_scale(Vector3(2.0 * radius, height, 2.0 * radius))
	var b: Basis
	if axis == Vector3.RIGHT:
		b = Basis(Vector3(0, 0, 1), -PI * 0.5) * s
	elif axis == Vector3.FORWARD:
		b = Basis(Vector3(1, 0, 0), PI * 0.5) * s
	else:
		b = s
	_add(parent, mat, "cyl", Transform3D(b, pos))

func _flush_batches() -> void:
	for parent in _pend:
		var per_mat: Dictionary = _pend[parent]
		for mat in per_mat:
			for kind in ["box", "cyl"]:
				var list: Array = per_mat[mat][kind]
				if list.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = _unit_box if kind == "box" else _unit_cyl
				mm.instance_count = list.size()
				for i in list.size():
					mm.set_instance_transform(i, list[i])
				var node := MultiMeshInstance3D.new()
				node.multimesh = mm
				node.material_override = mat
				parent.add_child(node)
	_pend.clear()

func _multi_boxes(parent: Node3D, size: Vector3, mat: Material, points: PackedVector3Array) -> void:
	if points.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = size
	mm.mesh = bm
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	parent.add_child(node)

# ------------------------------------------------------------------- hull ---

func _build_hull() -> void:
	var hull: Dictionary = data["hull"]
	var W: float = hull["width"]
	var L: float = hull["length"]
	var B: float = hull["bottom"]
	var T: float = hull["top"]

	_pbox(self, Vector3(0, (T + B) * 0.5, 0), Vector3(W - 0.32, T - B, L - 0.28), Vector3.ZERO, hull_mat)
	for p in data["plates"]:
		_pbox(self, p["pos"], p["size"], p.get("rot", Vector3.ZERO), hull_mat)

	_pbox(self, Vector3(0, B + 0.10, L * 0.5 - 0.22), Vector3(W - 0.7, 0.22, 0.44), Vector3.ZERO, dark_mat)
	_pbox(self, Vector3(0, B + 0.02, L * 0.5 - 0.55), Vector3(W - 0.5, 0.14, 0.3), Vector3.ZERO, dark_mat)

	var tw: float = data["track_width"]
	for sgn in [-1.0, 1.0]:
		var fx: float = sgn * tw * 0.5
		_pbox(self, Vector3(fx, T + 0.03, 0.0), Vector3(0.62, 0.05, L - 0.5), Vector3.ZERO, dark_mat)
		_pbox(self, Vector3(fx, T - 0.22, L * 0.5 - 0.18), Vector3(0.6, 0.46, 0.05), Vector3(24, 0, 0), dark_mat)
		_pbox(self, Vector3(fx, T - 0.22, -L * 0.5 + 0.18), Vector3(0.6, 0.46, 0.05), Vector3(-24, 0, 0), dark_mat)
		_pbox(self, Vector3(sgn * (W * 0.5 + 0.01), 1.42, 0.1), Vector3(0.03, 0.05, L - 1.3), Vector3.ZERO, dark_mat)

	_pbox(self, Vector3(0, T + 0.06, -L * 0.5 + 1.45), Vector3(W - 0.75, 0.09, 1.95), Vector3.ZERO, hull_mat)

# ----------------------------------------------------------- running gear ---

func _build_running_gear() -> void:
	var hull: Dictionary = data["hull"]
	var tw: float = data["track_width"]
	var L: float = hull["length"]
	var roadwheels := 6
	var wheel_r := 0.32
	var z_start: float = L * 0.5 - 1.05
	var z_end: float = -L * 0.5 + 1.05
	var spacing: float = (z_start - z_end) / float(roadwheels - 1)
	for side in [-1.0, 1.0]:
		var sgn := signf(side)
		var tx: float = sgn * tw * 0.5
		for i in roadwheels:
			var wz := z_start - i * spacing
			_pcyl(self, Vector3(tx, wheel_r, wz), wheel_r, 0.22, rubber_mat)
			_pcyl(self, Vector3(tx, wheel_r, wz), wheel_r * 0.58, 0.24, wheel_mat)
		var spr_z: float = L * 0.5 - 0.55
		_pcyl(self, Vector3(tx, 0.40, spr_z), 0.36, 0.20, wheel_mat)
		_pcyl(self, Vector3(tx, 0.42, -L * 0.5 + 0.75), 0.28, 0.18, rubber_mat)
		_pcyl(self, Vector3(tx, 0.42, -L * 0.5 + 0.75), 0.15, 0.20, wheel_mat)
		for rr in 3:
			var rz := L * 0.5 - 1.3 - rr * (L - 2.6) * 0.5
			_pcyl(self, Vector3(tx, 0.90, rz), 0.10, 0.12, wheel_mat)

		var teeth_root := Node3D.new()
		var tpos := Vector3(tx, 0.40, spr_z)
		teeth_root.position = tpos
		add_child(teeth_root)
		var teeth := PackedVector3Array()
		for k in 10:
			var a := TAU * float(k) / 10.0
			teeth.append(Vector3(0, cos(a) * 0.375, sin(a) * 0.375))
		_multi_boxes(teeth_root, Vector3(0.22, 0.05, 0.09), track_mat, teeth)
		_teeth_nodes.append(teeth_root)
		_teeth_pos.append(tpos)
		_teeth_ang.append(0.0)

		_pbox(self, Vector3(tx, 0.33, 0.1), Vector3(0.40, 0.66, L - 0.1), Vector3.ZERO, track_mat)
		_pbox(self, Vector3(tx, 0.88, 0.0), Vector3(0.40, 0.09, L - 1.35), Vector3.ZERO, track_mat)
		_pbox(self, Vector3(tx, 0.60, L * 0.5 - 0.52), Vector3(0.40, 0.09, 1.15), Vector3(38, 0, 0), track_mat)
		_pbox(self, Vector3(tx, 0.62, -L * 0.5 + 0.55), Vector3(0.40, 0.09, 1.1), Vector3(-34, 0, 0), track_mat)

		var links := PackedVector3Array()
		var n_lower := int((L - 1.0) / 0.34)
		for i in n_lower:
			links.append(Vector3(tx, 0.335, L * 0.5 - 0.5 - i * 0.34))
		var n_upper := int((L - 1.4) / 0.34)
		for i in n_upper:
			links.append(Vector3(tx, 0.885, L * 0.5 - 0.75 - i * 0.34))
		_multi_boxes(self, Vector3(0.46, 0.05, 0.17), track_mat, links)

# ---------------------------------------------------------------- details ---

func _build_details() -> void:
	var hull: Dictionary = data["hull"]
	var L: float = hull["length"]
	var T: float = hull["top"]
	var tw: float = data["track_width"]
	var front_z: float = L * 0.5

	_pbox(self, Vector3(-0.55, 1.60, front_z - 0.30), Vector3(0.4, 0.16, 0.07), Vector3(26, 0, 0), dark_mat)
	_pcyl(self, Vector3(0.55, 1.08, front_z - 0.12), 0.09, 0.10, dark_mat, Vector3.FORWARD)
	_pcyl(self, Vector3(0.55, 1.08, front_z - 0.02), 0.035, 0.34, dark_mat, Vector3.FORWARD)

	for sgn in [-1.0, 1.0]:
		var fx: float = sgn * (tw * 0.5 - 0.05)
		_pcyl(self, Vector3(fx, T + 0.10, front_z - 0.16), 0.095, 0.09, dark_mat, Vector3.FORWARD)
		_pcyl(self, Vector3(fx, T + 0.10, front_z - 0.11), 0.06, 0.02, lens_mat, Vector3.FORWARD)
		_pbox(self, Vector3(sgn * 0.7, 0.78, front_z - 0.05), Vector3(0.16, 0.12, 0.14), Vector3.ZERO, accent_mat)
		_pbox(self, Vector3(sgn * 0.7, hull["bottom"] + 0.16, front_z + 0.02), Vector3(0.10, 0.07, 0.2), Vector3.ZERO, accent_mat)

	for i in 3:
		_pbox(self, Vector3(0.15 + i * 0.2, 1.66, front_z - 0.52), Vector3(0.17, 0.045, 0.5), Vector3(26, 0, 0), track_mat)
	_pbox(self, Vector3(-0.55, 1.66, front_z - 0.52), Vector3(0.4, 0.05, 0.45), Vector3(26, 0, 0), dark_mat)

	_pbox(self, Vector3(tw * 0.5 - 0.05, T + 0.10, -L * 0.5 + 2.6), Vector3(0.3, 0.12, 0.5), Vector3.ZERO, dark_mat)
	_pbox(self, Vector3(-tw * 0.5 + 0.05, T + 0.11, -L * 0.5 + 3.1), Vector3(0.05, 0.05, 0.7), Vector3.ZERO, dark_mat)
	_pbox(self, Vector3(-tw * 0.5 + 0.05, T + 0.11, -L * 0.5 + 2.55), Vector3(0.07, 0.14, 0.05), Vector3.ZERO, dark_mat)

	var rear_z: float = -L * 0.5
	for sgn in [-1.0, 1.0]:
		_pcyl(self, Vector3(sgn * 0.55, T - 0.25, rear_z - 0.06), 0.08, 0.55, dark_mat, Vector3.UP)
		_pbox(self, Vector3(sgn * 0.55, T - 0.45, rear_z - 0.04), Vector3(0.24, 0.3, 0.06), Vector3.ZERO, dark_mat)
	_pbox(self, Vector3(0, T - 0.30, rear_z - 0.10), Vector3(1.3, 0.34, 0.22), Vector3.ZERO, dark_mat)

	var deck_z: float = -L * 0.5 + 1.45
	for sgn in [-1.0, 1.0]:
		_pbox(self, Vector3(sgn * 0.45, T + 0.115, deck_z), Vector3(0.55, 0.02, 1.3), Vector3.ZERO, grille_mat)
		_pcyl(self, Vector3(sgn * 0.45, T + 0.12, deck_z + 0.75), 0.2, 0.03, dark_mat, Vector3.UP)
	_pcyl(self, Vector3(-0.95, T + 0.75, deck_z - 0.3), 0.012, 1.5, dark_mat, Vector3.UP)
	_pcyl(self, Vector3(1.05, 1.05, rear_z + 0.3), 0.06, 0.3, accent_mat, Vector3.RIGHT)

# ----------------------------------------------------------------- turret ---

func _build_turret() -> Node3D:
	var tur := Node3D.new()
	tur.name = "Turret"
	tur.position = data["turret"]["pivot"]
	add_child(tur)

	var tw: Dictionary = data["turret"]
	var tr: float = tw["radius"]
	_pcyl(tur, Vector3(0, 0.04, 0), tr * 0.97, 0.12, dark_mat, Vector3.UP)
	_pbox(tur, Vector3(0, 0.31, 0.0), Vector3(tr * 1.62, 0.64, 1.72), Vector3.ZERO, turret_mat)
	for p in data["turret_plates"]:
		_pbox(tur, p["pos"], p["size"], p.get("rot", Vector3.ZERO), turret_mat)

	for sgn in [-1.0, 1.0]:
		_pbox(tur, Vector3(sgn * 0.62, 0.35, 0.86), Vector3(0.62, 0.72, 0.16), Vector3(0, sgn * 20, 0), turret_mat)
		_pbox(tur, Vector3(sgn * 0.62, 0.12, 0.95), Vector3(0.5, 0.3, 0.14), Vector3(0, sgn * 20, 0), turret_mat)
	_pbox(tur, Vector3(0, 0.36, -1.02), Vector3(1.35, 0.62, 0.42), Vector3.ZERO, turret_mat)

	_pcyl(tur, Vector3(-0.45, 0.93, -0.25), 0.27, 0.24, turret_mat, Vector3.UP)
	_pbox(tur, Vector3(-0.45, 1.06, -0.25), Vector3(0.5, 0.03, 0.24), Vector3.ZERO, dark_mat)
	for k in 5:
		var a := TAU * float(k) / 5.0
		var px := -0.45 + cos(a) * 0.27
		var pz := -0.25 + sin(a) * 0.27
		_pbox(tur, Vector3(px, 0.97, pz), Vector3(0.1, 0.05, 0.02), Vector3(0, rad_to_deg(-a) + 90.0, 0), slit_mat)
	_pcyl(tur, Vector3(0.42, 0.93, -0.35), 0.19, 0.05, dark_mat, Vector3.UP)
	_pcyl(tur, Vector3(0.05, 0.93, 0.30), 0.10, 0.09, dark_mat, Vector3.UP)

	for sgn in [-1.0, 1.0]:
		for k in 3:
			var sld_pos := Vector3(sgn * (tr * 0.72), 0.52, 0.62 - k * 0.17)
			_pcyl(tur, sld_pos, 0.045, 0.17, dark_mat, Vector3.RIGHT)
		_pbox(tur, Vector3(sgn * (tr * 0.62), 0.5, -0.55), Vector3(0.06, 0.2, 0.45), Vector3.ZERO, track_mat)
	_pbox(tur, Vector3(0, 0.72, -0.75), Vector3(0.06, 0.1, 0.06), Vector3.ZERO, dark_mat)
	_pbox(tur, Vector3(0, 0.72, 0.6), Vector3(0.06, 0.1, 0.06), Vector3.ZERO, dark_mat)

	var gun := Node3D.new()
	gun.name = "GunPivot"
	tur.add_child(gun)
	var mantlet_pos := Vector3(0, 0.3, 0.9)
	for p in data["turret_plates"]:
		if p["id"] == "mantlet":
			mantlet_pos = p["pos"]
			break
	_gun_base = Vector3(0, mantlet_pos.y, mantlet_pos.z - 0.35)
	gun.position = _gun_base
	var g: Dictionary = GameData.GUNS[data["gun"]]
	var bd: float = g["barrel_d"]
	_pbox(gun, Vector3(0, 0, 0.36), Vector3(0.98, 0.60, 0.34), Vector3.ZERO, turret_mat)
	_pbox(gun, Vector3(0, -0.02, -0.05), Vector3(0.42, 0.44, 0.72), Vector3.ZERO, dark_mat)
	_pcyl(gun, Vector3(0, 0, 0.55), bd * 1.9, 0.5, barrel_mat, Vector3.FORWARD)
	_pcyl(gun, Vector3(0, 0, 1.05), bd * 1.18, 1.05, barrel_mat, Vector3.FORWARD)
	_pcyl(gun, Vector3(0, 0, 1.72), bd * 1.28, 0.42, barrel_mat, Vector3.FORWARD)
	_pcyl(gun, Vector3(0, 0, 2.45), bd, 1.35, barrel_mat, Vector3.FORWARD)
	_pcyl(gun, Vector3(0, 0, g["length"] - 0.30), bd * 1.55, 0.32, barrel_mat, Vector3.FORWARD)
	_pcyl(gun, Vector3(0, 0, g["length"] - 0.10), bd * 1.3, 0.12, dark_mat, Vector3.FORWARD)
	_pcyl(gun, Vector3(0.28, 0.06, 0.75), 0.03, 0.5, dark_mat, Vector3.FORWARD)
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0, 0, g["length"] + g["muzzle_offset"])
	gun.add_child(_muzzle)
	_gun_pivot = gun
	return tur

func turret() -> Node3D:
	return _turret_node

func gun_pivot() -> Node3D:
	return _gun_pivot

func muzzle() -> Node3D:
	return _muzzle

## Muzzle flash + barrel recoil. `power` 0..1.
func fire_feedback(power: float) -> void:
	if _recoil_tween and _recoil_tween.is_valid():
		_recoil_tween.kill()
	_gun_pivot.position = _gun_base - Vector3(0, 0, 0.24 * power)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(_gun_pivot, "position", _gun_base, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

## Only the visible spinning parts (sprocket teeth) are animated; tires and
## hubs are smooth cylinders whose rotation is not visible, so they stay
## static inside their batches.
func spin_wheels(speed: float, dt: float) -> void:
	if absf(speed) < 0.01:
		return
	for i in _teeth_nodes.size():
		_teeth_ang[i] += speed * dt / 0.40
		_teeth_nodes[i].transform = Transform3D(Basis(Vector3(1, 0, 0), _teeth_ang[i]), _teeth_pos[i])
