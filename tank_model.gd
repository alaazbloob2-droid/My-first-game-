class_name TankModel
extends Node3D
## Builds a medium-detail tank mesh from GameData definitions, entirely in code.
## Groups: hull surfaces from armor plates, running gear (roadwheels, sprockets,
## tracks), turret with gun and details (cupola, hatches, exhaust, fenders, MG).

const DEG := PI / 180.0

var hull_mat: StandardMaterial3D
var turret_mat: StandardMaterial3D
var dark_mat: StandardMaterial3D
var track_mat: StandardMaterial3D
var wheel_mat: StandardMaterial3D
var accent_mat: StandardMaterial3D
var barrel_mat: StandardMaterial3D

var _wheels: Array[Node3D] = []
var _gun_pivot: Node3D
var _gun_base := Vector3.ZERO
var _turret_node: Node3D
var _muzzle: Node3D
var _recoil_tween: Tween
var data: Dictionary
var turret_pivot: Vector3

static func make_mat(color: Color, rough: float = 0.9, metal: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func build(tank_data: Dictionary) -> void:
	data = tank_data
	turret_pivot = data["turret"]["pivot"]
	var c: Dictionary = data["colors"]
	hull_mat = make_mat(c["hull"])
	turret_mat = make_mat(c["turret"])
	dark_mat = make_mat(c["hull_dark"])
	track_mat = make_mat(c["track"], 0.95, 0.1)
	wheel_mat = make_mat(c["wheel"], 0.9, 0.08)
	accent_mat = make_mat(c["accent"], 0.75, 0.05)
	barrel_mat = make_mat(c["hull_dark"], 0.8, 0.1)

	_build_hull_plates()
	_build_running_gear()
	_build_details()
	_turret_node = _build_turret()

func _box(parent: Node3D, pos: Vector3, size: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, axis := Vector3.RIGHT) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if axis == Vector3.RIGHT:
		mi.rotation_degrees = Vector3(0, 0, 90)
	elif axis == Vector3.FORWARD:
		mi.rotation_degrees = Vector3(90, 0, 0)
	parent.add_child(mi)
	return mi

func _build_hull_plates() -> void:
	var hull0: Dictionary = data["hull"]
	var core_h: float = hull0["top"] - hull0["bottom"]
	_box(self, Vector3(0, (hull0["top"] + hull0["bottom"]) * 0.5, 0),
		Vector3(hull0["width"] - 0.3, core_h, hull0["length"] - 0.25), Vector3.ZERO, hull_mat)
	for p in data["plates"]:
		var mi := _box(self, p["pos"], p["size"], p.get("rot", Vector3.ZERO), hull_mat)
		mi.set_meta("plate_id", p["id"])
	var hull: Dictionary = data["hull"]
	var sponson_h: float = hull["top"] - hull["bottom"]
	var sponson_y: float = (hull["top"] + hull["bottom"]) * 0.5
	for sgn in [-1.0, 1.0]:
		_box(self, Vector3(sgn * 1.35, sponson_y + sponson_h * 0.5 + 0.03, 0.1), Vector3(0.75, 0.06, hull["length"] - 0.6), Vector3.ZERO, dark_mat)
		_box(self, Vector3(sgn * 1.62, hull["bottom"] + 0.02, -hull["length"] * 0.5 + 0.5), Vector3(0.7, 0.08, 0.9), Vector3.ZERO, dark_mat)

func _build_running_gear() -> void:
	var hull: Dictionary = data["hull"]
	var tw: float = data["track_width"]
	var roadwheels := 5
	var wheel_r := 0.34
	var spacing: float = (float(hull["length"]) - 1.6) / float(roadwheels - 1)
	var start_z: float = float(hull["length"]) * 0.5 - 1.0
	for side in [-1.0, 1.0]:
		var sgn := signf(side)
		for i in roadwheels:
			var w := _cyl(self, Vector3(sgn * tw * 0.5, wheel_r, start_z - i * spacing), wheel_r, 0.24, wheel_mat)
			_wheels.append(w)
		var sprocket := _cyl(self, Vector3(sgn * tw * 0.5, wheel_r + 0.06, hull["length"] * 0.5 - 0.55), 0.4, 0.22, wheel_mat)
		_wheels.append(sprocket)
		var idler := _cyl(self, Vector3(sgn * tw * 0.5, wheel_r + 0.1, -hull["length"] * 0.5 + 0.75), 0.3, 0.2, wheel_mat)
		_wheels.append(idler)
		var track := _box(self, Vector3(sgn * tw * 0.5, 0.34, 0.1), Vector3(0.4, 0.62, hull["length"] - 0.2), Vector3.ZERO, track_mat)
		track.set_meta("plate_id", "track_l" if sgn < 0.0 else "track_r")

func _build_details() -> void:
	var hull: Dictionary = data["hull"]
	var top: float = hull["top"]
	var rear_z: float = -float(hull["length"]) * 0.5 + 0.1
	_cyl(self, Vector3(-0.85, top + 0.09, rear_z + 0.5), 0.09, 0.22, dark_mat)
	_box(self, Vector3(-0.85, top + 0.18, rear_z + 1.1), Vector3(0.2, 0.14, 1.0), Vector3.ZERO, dark_mat)
	_box(self, Vector3(0.75, top + 0.06, rear_z + 0.7), Vector3(0.5, 0.1, 0.7), Vector3.ZERO, dark_mat)
	_box(self, Vector3(-0.4, top + 0.08, rear_z + 0.35), Vector3(1.0, 0.14, 0.55), Vector3(0, 0, 4), dark_mat)
	var front_z: float = float(hull["length"]) * 0.5 - 0.05
	_box(self, Vector3(-1.1, hull["bottom"] + 0.15, front_z), Vector3(0.14, 0.1, 0.5), Vector3.ZERO, accent_mat)
	_box(self, Vector3(1.1, hull["bottom"] + 0.15, front_z), Vector3(0.14, 0.1, 0.5), Vector3.ZERO, accent_mat)

func _build_turret() -> Node3D:
	var tur := Node3D.new()
	tur.name = "Turret"
	tur.position = data["turret"]["pivot"]
	add_child(tur)
	for p in data["turret_plates"]:
		var mi := _box(tur, p["pos"], p["size"], p.get("rot", Vector3.ZERO), turret_mat)
		mi.set_meta("plate_id", p["id"])
	var cupola := _cyl(tur, Vector3(-0.45, 0.82, -0.25), 0.26, 0.2, turret_mat, Vector3.UP)
	_cyl(tur, Vector3(0.5, 0.79, -0.3), 0.16, 0.1, dark_mat, Vector3.UP)
	_cyl(tur, Vector3(0.9, 1.5, -0.7), 0.015, 1.6, dark_mat, Vector3.UP)
	_cyl(tur, Vector3(0.55, 0.88, 0.35), 0.045, 0.7, dark_mat, Vector3.FORWARD)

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
	_cyl(gun, Vector3(0, 0, g["length"] * 0.5), g["barrel_d"], g["length"], barrel_mat, Vector3.FORWARD)
	_cyl(gun, Vector3(0, 0, g["length"] - 0.35), g["barrel_d"] * 1.5, 0.35, barrel_mat, Vector3.FORWARD)
	_box(gun, Vector3(0, -0.02, -0.25), Vector3(0.34, 0.36, 0.8), Vector3.ZERO, barrel_mat)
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

func wheels() -> Array[Node3D]:
	return _wheels

## Muzzle flash + barrel recoil. `power` 0..1.
func fire_feedback(power: float) -> void:
	if _recoil_tween and _recoil_tween.is_valid():
		_recoil_tween.kill()
	_gun_pivot.position = _gun_base - Vector3(0, 0, 0.22 * power)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(_gun_pivot, "position", _gun_base, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func spin_wheels(speed: float, dt: float) -> void:
	if absf(speed) < 0.01:
		return
	for w in _wheels:
		w.rotate_object_local(Vector3(1, 0, 0), speed * dt / maxf(0.1, w.position.y))
