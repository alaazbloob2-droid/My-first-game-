extends RefCounted
# gunmodels.gd - procedural PS2-style 3D gun models with scopes, built from primitives.

static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var dark := Color(0.13, 0.13, 0.14)
	var dark2 := Color(0.18, 0.18, 0.19)
	var tan := Color(0.45, 0.40, 0.30)
	var green := Color(0.24, 0.28, 0.22)
	var wood := Color(0.32, 0.22, 0.14)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	match id:
		"m9":
			_pistol(root, dark, muzzle)
		"m4":
			_rifle(root, dark, dark2, tan, muzzle, 0.62, true)
		"mp5":
			_rifle(root, dark, dark2, Color(0.2, 0.2, 0.22), muzzle, 0.45, false, true)
		"m249":
			_lmg(root, green, muzzle)
		"m110":
			_sniper(root, dark, muzzle, 0.85, false)
		"barrett":
			_sniper(root, Color(0.20, 0.21, 0.23), muzzle, 1.25, true)
		"at4":
			_tube(root, green, muzzle, 1.1, false)
		"rpg7":
			_tube(root, wood, muzzle, 1.0, true)
		"frag":
			_grenade(root, Color(0.35, 0.40, 0.24), muzzle)
	root.add_child(muzzle)
	return root

static func _part(parent: Node3D, pos: Vector3, size: Vector3, col: Color, cyl := false, radius := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if cyl:
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = size.z
		cm.radial_segments = 8
		mi.mesh = cm
		mi.rotation.x = PI * 0.5
	else:
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.75
	mat.metallic = 0.35
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _scope(parent: Node3D, pos: Vector3, big := false) -> void:
	var len := 0.22 if big else 0.16
	var r := 0.035 if big else 0.026
	_part(parent, pos, Vector3(0, 0, len), Color(0.10, 0.10, 0.11), true, r)
	_part(parent, pos + Vector3(0, 0.045, 0.02), Vector3(0.02, 0.05, 0.03), Color(0.10, 0.10, 0.11))
	_part(parent, pos + Vector3(0, 0, len * 0.5 + 0.004), Vector3(0, 0, 0.004), Color(0.15, 0.3, 0.5), true, r * 0.9)

static func _hands(root: Node3D, grip: Vector3, fore: Vector3) -> void:
	var glove := Color(0.20, 0.17, 0.14)
	var sleeve := Color(0.30, 0.32, 0.26)
	_part(root, grip, Vector3(0.06, 0.08, 0.08), glove)
	_part(root, grip + Vector3(0.0, -0.06, -0.11), Vector3(0.075, 0.075, 0.17), sleeve)
	if fore.z > -900.0:
		_part(root, fore, Vector3(0.06, 0.075, 0.09), glove)
		_part(root, fore + Vector3(0.0, -0.05, -0.13), Vector3(0.075, 0.075, 0.19), sleeve)

static func _pistol(root: Node3D, col: Color, muzzle: Marker3D) -> void:
	_part(root, Vector3(0, 0.02, 0.10), Vector3(0.045, 0.07, 0.30), col)
	_part(root, Vector3(0, -0.05, 0.02), Vector3(0.04, 0.12, 0.07), col)
	_part(root, Vector3(0, -0.01, -0.02), Vector3(0.035, 0.05, 0.06), col.darkened(0.2))
	_part(root, Vector3(0, 0.045, 0.24), Vector3(0.012, 0.012, 0.02), Color(0.8, 0.8, 0.8))
	_hands(root, Vector3(0, -0.06, 0.02), Vector3(0, 0, -999))
	muzzle.position = Vector3(0, 0.025, 0.27)

static func _rifle(root: Node3D, col: Color, col2: Color, stock_col: Color, muzzle: Marker3D, scale_f: float, rail: bool, smg := false) -> void:
	_part(root, Vector3(0, 0, 0.05), Vector3(0.05, 0.09, 0.34 * scale_f + 0.10), col)
	_part(root, Vector3(0, 0.005, 0.30 * scale_f + 0.12), Vector3(0.03, 0.03, 0.22 * scale_f), col2, true, 0.015)
	_part(root, Vector3(0, -0.08, -0.04), Vector3(0.04, 0.10, 0.06), col2)
	_part(root, Vector3(0, -0.05, 0.16), Vector3(0.035, 0.07, 0.05), col2)
	if smg:
		_part(root, Vector3(0, -0.09, 0.02), Vector3(0.035, 0.16, 0.05), col.darkened(0.1))
	else:
		_part(root, Vector3(0, -0.10, 0.05), Vector3(0.04, 0.18, 0.07), col.darkened(0.1))
	_part(root, Vector3(0, 0.005, -0.16), Vector3(0.045, 0.08, 0.14), stock_col)
	if rail:
		_part(root, Vector3(0, 0.06, 0.06), Vector3(0.03, 0.015, 0.30), col2)
		_scope(root, Vector3(0, 0.10, 0.02))
	else:
		_part(root, Vector3(0, 0.055, 0.20), Vector3(0.012, 0.03, 0.012), Color(0.7, 0.7, 0.7))
	_hands(root, Vector3(0, -0.09, -0.04), Vector3(0, -0.05, 0.22 * scale_f))
	muzzle.position = Vector3(0, 0.005, 0.30 * scale_f + 0.24)

static func _lmg(root: Node3D, col: Color, muzzle: Marker3D) -> void:
	_part(root, Vector3(0, 0, 0.10), Vector3(0.06, 0.10, 0.50), col)
	_part(root, Vector3(0, 0.01, 0.42), Vector3(0.03, 0.03, 0.30), col.darkened(0.15), true, 0.016)
	_part(root, Vector3(0, -0.10, 0.10), Vector3(0.08, 0.10, 0.14), Color(0.30, 0.33, 0.26))
	_part(root, Vector3(0, -0.08, -0.05), Vector3(0.04, 0.11, 0.06), col.darkened(0.2))
	_part(root, Vector3(0, 0.005, -0.22), Vector3(0.05, 0.09, 0.16), Color(0.30, 0.33, 0.26))
	_part(root, Vector3(0, 0.065, 0.10), Vector3(0.03, 0.02, 0.30), col.darkened(0.15))
	_scope(root, Vector3(0, 0.11, 0.05))
	_hands(root, Vector3(0, -0.09, -0.05), Vector3(0, -0.05, 0.34))
	muzzle.position = Vector3(0, 0.01, 0.58)

static func _sniper(root: Node3D, col: Color, muzzle: Marker3D, scale_f: float, big := false) -> void:
	_part(root, Vector3(0, 0, 0.15), Vector3(0.05, 0.09, 0.70 * scale_f), col)
	_part(root, Vector3(0, 0.01, 0.55 * scale_f + 0.2), Vector3(0.03, 0.03, 0.35 * scale_f), col.darkened(0.2), true, 0.017)
	_part(root, Vector3(0, -0.08, -0.02), Vector3(0.04, 0.10, 0.06), col.darkened(0.2))
	_part(root, Vector3(0, -0.06, 0.12), Vector3(0.035, 0.06, 0.14), col.darkened(0.1))
	_part(root, Vector3(0, -0.02, -0.28 * scale_f), Vector3(0.045, 0.10, 0.20), col.darkened(0.25))
	_scope(root, Vector3(0, 0.11, 0.10), true)
	if big:
		_part(root, Vector3(0, -0.09, 0.30), Vector3(0.09, 0.05, 0.12), col.darkened(0.3))
		_part(root, Vector3(0, 0.01, 0.72 * scale_f + 0.1), Vector3(0.05, 0.05, 0.08), col.darkened(0.4), true, 0.026)
	_hands(root, Vector3(0, -0.09, -0.02), Vector3(0, -0.05, 0.35 * scale_f))
	muzzle.position = Vector3(0, 0.01, 0.72 * scale_f + 0.38)

static func _tube(root: Node3D, col: Color, muzzle: Marker3D, scale_f: float, rpg := false) -> void:
	_part(root, Vector3(0, 0, 0.2), Vector3(0, 0, 0.9 * scale_f), col, true, 0.055)
	_part(root, Vector3(0, 0, 0.62 * scale_f + 0.1), Vector3(0, 0, 0.14), col.darkened(0.2), true, 0.075)
	_part(root, Vector3(0, -0.07, 0.28), Vector3(0.04, 0.09, 0.05), Color(0.15, 0.15, 0.16))
	_part(root, Vector3(0, -0.05, 0.05), Vector3(0.035, 0.06, 0.05), Color(0.15, 0.15, 0.16))
	if rpg:
		_part(root, Vector3(0, 0, 0.66 * scale_f + 0.16), Vector3(0, 0, 0.2), Color(0.5, 0.2, 0.15), true, 0.04)
	else:
		_scope(root, Vector3(0, 0.09, 0.12))
	_hands(root, Vector3(0, -0.10, 0.05), Vector3(0, -0.11, 0.30))
	muzzle.position = Vector3(0, 0, 0.55 * scale_f + 0.3)

static func _grenade(root: Node3D, col: Color, muzzle: Marker3D) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.11
	mi.mesh = sm
	mi.position = Vector3(0, -0.02, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.6
	mat.metallic = 0.3
	mi.material_override = mat
	root.add_child(mi)
	_part(root, Vector3(0, 0.045, 0.05), Vector3(0.02, 0.03, 0.02), Color(0.2, 0.2, 0.2))
	_hands(root, Vector3(0, -0.07, 0.02), Vector3(0, 0, -999))
	muzzle.position = Vector3(0, -0.02, 0.1)
