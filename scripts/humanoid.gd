extends RefCounted
# humanoid.gd - shared PS2-style soldier builder with procedural walk/aim animation.

static func build(faction: String, gun_kind := "rifle") -> Node3D:
	var root := Node3D.new()
	root.name = "humanoid"
	var uniform := Color(0.28, 0.30, 0.24)
	var vest := Color(0.22, 0.24, 0.19)
	var skin := Color(0.65, 0.52, 0.42)
	var helmet := Color(0.26, 0.28, 0.23)
	if faction == "ru":
		uniform = Color(0.35, 0.32, 0.26)
		vest = Color(0.26, 0.22, 0.18)
		helmet = Color(0.22, 0.24, 0.20)
	elif faction == "medic":
		vest = Color(0.75, 0.2, 0.2)
		helmet = Color(0.5, 0.5, 0.5)
	var torso := _box(root, Vector3(0, 1.05, 0), Vector3(0.42, 0.55, 0.24), uniform)
	torso.name = "Torso"
	_box(root, Vector3(0, 1.12, 0.02), Vector3(0.46, 0.34, 0.30), vest)
	var head := _box(root, Vector3(0, 1.5, 0), Vector3(0.24, 0.26, 0.24), skin)
	head.name = "Head"
	_box(root, Vector3(0, 1.62, 0), Vector3(0.28, 0.16, 0.30), helmet)
	var arm_l := _box(root, Vector3(-0.28, 1.08, 0.10), Vector3(0.12, 0.42, 0.13), uniform)
	arm_l.name = "ArmL"
	var arm_r := _box(root, Vector3(0.28, 1.08, 0.10), Vector3(0.12, 0.42, 0.13), uniform)
	arm_r.name = "ArmR"
	var leg_l := _box(root, Vector3(-0.12, 0.38, 0), Vector3(0.16, 0.75, 0.17), uniform)
	leg_l.name = "LegL"
	var leg_r := _box(root, Vector3(0.12, 0.38, 0), Vector3(0.16, 0.75, 0.17), uniform)
	leg_r.name = "LegR"
	if gun_kind != "":
		var gun := Node3D.new()
		gun.name = "Gun"
		var col := Color(0.15, 0.15, 0.16)
		_box(gun, Vector3(0, 0, 0.2), Vector3(0.05, 0.08, 0.5), col)
		_box(gun, Vector3(0, -0.06, 0.1), Vector3(0.04, 0.1, 0.05), col)
		gun.position = Vector3(0.12, 1.12, 0.25)
		root.add_child(gun)
	var muz := Marker3D.new()
	muz.name = "MuzzlePt"
	muz.position = Vector3(0.12, 1.12, 0.75)
	root.add_child(muz)
	return root

static func build_dog() -> Node3D:
	var root := Node3D.new()
	root.name = "dog"
	var fur := Color(0.45, 0.32, 0.2)
	var body := _box(root, Vector3(0, 0.42, 0), Vector3(0.3, 0.28, 0.62), fur)
	body.name = "Body"
	_box(root, Vector3(0, 0.62, 0.3), Vector3(0.24, 0.22, 0.26), fur)
	_box(root, Vector3(0, 0.70, 0.42), Vector3(0.1, 0.08, 0.08), Color(0.2, 0.15, 0.1))
	var tail := _box(root, Vector3(0, 0.52, -0.36), Vector3(0.06, 0.06, 0.24), fur)
	tail.name = "Tail"
	tail.rotation.x = 0.6
	for i in 4:
		var lx := -0.1 if i % 2 == 0 else 0.1
		var lz := 0.2 if i < 2 else -0.2
		var leg := _box(root, Vector3(lx, 0.14, lz), Vector3(0.08, 0.28, 0.08), fur)
		leg.name = "DogLeg%d" % i
	return root

static func animate_walk(root: Node3D, t: float, speed_scale: float, aiming: bool) -> void:
	var ll := root.get_node_or_null("LegL") as MeshInstance3D
	var lr := root.get_node_or_null("LegR") as MeshInstance3D
	var al := root.get_node_or_null("ArmL") as MeshInstance3D
	var ar := root.get_node_or_null("ArmR") as MeshInstance3D
	var s := sin(t * 9.0 * speed_scale)
	if ll: ll.rotation.x = s * 0.6
	if lr: lr.rotation.x = -s * 0.6
	if aiming:
		if al: al.rotation.x = -1.2
		if ar: ar.rotation.x = -1.2
	else:
		if al: al.rotation.x = -s * 0.4 - 0.3
		if ar: ar.rotation.x = s * 0.4 - 0.3
	var bd := root.get_node_or_null("Torso") as MeshInstance3D
	if bd:
		bd.rotation.z = sin(t * 4.5 * speed_scale) * 0.04

static func _box(parent: Node3D, pos: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mi.material_override = mat
	parent.add_child(mi)
	return mi
