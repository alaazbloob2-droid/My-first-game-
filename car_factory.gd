extends Node3D
class_name CarFactory

static func paint_color(spec: Dictionary, tuning: Dictionary) -> Color:
	var p := int(tuning.get("paint", -1))
	if p >= 1 and p < Data.PAINTS.size():
		var c: Color = Data.PAINTS[p]["color"]
		if c.r >= 0.0:
			return c
	return spec["color"]

static func rims_color(tuning: Dictionary) -> Color:
	var r := int(tuning.get("rims", 0))
	if r >= 0 and r < Data.RIMS.size():
		return Data.RIMS[r]["color"]
	return Color(0.35, 0.35, 0.38)

static func build_car(spec: Dictionary, tuning: Dictionary, is_player: bool) -> Node3D:
	var body: Dictionary = spec["body"]
	var L: float = body["L"]
	var W: float = body["W"]
	var bh: float = body["bh"]
	var rh: float = body["rh"]
	var rs: float = body["rs"]
	var wr: float = body["wheel"]
	var style: String = body["style"]
	var nose_len := L * clampf(rs * 0.6, 0.14, 0.3)
	var paint := paint_color(spec, tuning)
	var root := Node3D.new()
	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = paint
	paint_mat.metallic = 0.5
	paint_mat.roughness = 0.35
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.09, 0.09, 0.11)
	dark_mat.roughness = 0.7
	var glass_mat := StandardMaterial3D.new()
	var tint := int(tuning.get("tint", 0))
	var glass_col := Color(0.6, 0.7, 0.8).lerp(Color(0.05, 0.05, 0.08), clampf(tint / 3.0, 0.0, 1.0))
	glass_col.a = 0.9
	glass_mat.albedo_color = glass_col
	glass_mat.metallic = 0.6
	glass_mat.roughness = 0.15
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = rims_color(tuning)
	rim_mat.metallic = 0.7
	rim_mat.roughness = 0.3
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.06, 0.06, 0.07)
	tire_mat.roughness = 0.95

	var soft := not style in ["van", "pickup", "buggy"]
	var chassis: MeshInstance3D
	var hood: MeshInstance3D
	if soft:
		chassis = _ellipsoid(Vector3(W, bh * 1.22, L * 0.99), Vector3(0, wr + bh * 0.48, 0), paint_mat)
		nose_len = L * clampf(rs * 0.6, 0.14, 0.3)
		hood = _ellipsoid(Vector3(W * 0.88, bh * 0.62, nose_len * 1.35), Vector3(0, wr + bh * 0.92, -L * 0.5 + nose_len * 0.5), paint_mat, 20)
	else:
		chassis = _box(Vector3(W, bh, L), Vector3(0, wr + bh * 0.5 - 0.08, 0), paint_mat)
		hood = _box(Vector3(W * 0.92, bh * 0.55, nose_len), Vector3(0, wr + bh * 0.95, -L * 0.5 + nose_len * 0.5), paint_mat)
	root.add_child(chassis)
	root.set_meta("chassis", chassis)
	root.add_child(hood)
	root.set_meta("hood", hood)
	var cabin_len := L * (0.72 - rs)
	var cabin_z := -L * 0.5 + L * rs + cabin_len * 0.5
	if style == "van":
		cabin_len = L * 0.85
		cabin_z = -L * 0.5 + cabin_len * 0.5
	var glass_h := rh * 0.62
	var glass: MeshInstance3D
	var roof: MeshInstance3D
	if soft:
		glass = _ellipsoid(Vector3(W * 0.8, glass_h * 1.3, cabin_len * 1.04), Vector3(0, wr + bh + glass_h * 0.52, cabin_z), glass_mat, 20)
		roof = _ellipsoid(Vector3(W * 0.8, rh * 0.5, cabin_len * 0.82), Vector3(0, wr + bh + glass_h * 0.95, cabin_z), paint_mat, 18)
	else:
		glass = _box(Vector3(W * 0.86, glass_h, cabin_len), Vector3(0, wr + bh + glass_h * 0.5 - 0.02, cabin_z), glass_mat)
		roof = _box(Vector3(W * 0.84, rh * 0.24, cabin_len * 0.94), Vector3(0, wr + bh + glass_h + rh * 0.1, cabin_z), paint_mat)
	root.add_child(glass)
	root.set_meta("glass", glass)
	root.add_child(roof)
	root.set_meta("roof", roof)
	var bump_mat := dark_mat
	var front_bumper := _box(Vector3(W * 1.0, bh * 0.4, 0.3), Vector3(0, wr + bh * 0.18, -L * 0.5 - 0.08), bump_mat)
	root.add_child(front_bumper)
	var rear_bumper := _box(Vector3(W * 1.0, bh * 0.4, 0.3), Vector3(0, wr + bh * 0.18, L * 0.5 + 0.08), bump_mat)
	root.add_child(rear_bumper)
	var skirt_l := _box(Vector3(0.14, bh * 0.3, L * 0.55), Vector3(-W * 0.5 - 0.02, wr + bh * 0.22, 0), bump_mat)
	root.add_child(skirt_l)
	var skirt_r := _box(Vector3(0.14, bh * 0.3, L * 0.55), Vector3(W * 0.5 + 0.02, wr + bh * 0.22, 0), bump_mat)
	root.add_child(skirt_r)
	var grille := _box(Vector3(W * 0.45, bh * 0.22, 0.1), Vector3(0, wr + bh * 0.55, -L * 0.5 - 0.02), bump_mat)
	root.add_child(grille)
	for sx: float in [-1.0, 1.0]:
		var mirror := _box(Vector3(0.3, 0.12, 0.1), Vector3(sx * (W * 0.5 + 0.16), wr + bh + glass_h * 0.6, cabin_z - cabin_len * 0.5), bump_mat)
		root.add_child(mirror)
	var exhaust := _cylinder(Vector3(0.09, 0.09, 0.16), Vector3(W * 0.28, wr + bh * 0.15, L * 0.5 + 0.1), dark_mat)
	root.add_child(exhaust)
	var light_mat := StandardMaterial3D.new()
	light_mat.albedo_color = Color(1.0, 0.95, 0.75)
	light_mat.emission_enabled = true
	light_mat.emission = Color(1.0, 0.95, 0.75)
	light_mat.emission_energy_multiplier = 1.6
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.8, 0.05, 0.05)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(0.9, 0.05, 0.05)
	tail_mat.emission_energy_multiplier = 1.2
	for sx: float in [-1.0, 1.0]:
		var hl := _box(Vector3(W * 0.22, 0.12, 0.1), Vector3(sx * W * 0.32, wr + bh * 0.62, -L * 0.5 - 0.06), light_mat)
		root.add_child(hl)
		var tl := _box(Vector3(W * 0.22, 0.12, 0.1), Vector3(sx * W * 0.32, wr + bh * 0.62, L * 0.5 + 0.06), tail_mat)
		root.add_child(tl)
	root.set_meta("tail_mat", tail_mat)
	var wheels := []
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = wr
	wheel_mesh.bottom_radius = wr
	wheel_mesh.height = 0.26
	wheel_mesh.radial_segments = 16
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = wr * 0.55
	rim_mesh.bottom_radius = wr * 0.55
	rim_mesh.height = 0.28
	rim_mesh.radial_segments = 12
	for pos: Vector3 in [Vector3(W * 0.5 - 0.12, wr, -L * 0.33), Vector3(-W * 0.5 + 0.12, wr, -L * 0.33), Vector3(W * 0.5 - 0.12, wr, L * 0.33), Vector3(-W * 0.5 + 0.12, wr, L * 0.33)]:
		var pivot := Node3D.new()
		pivot.position = pos
		var tire := MeshInstance3D.new()
		tire.mesh = wheel_mesh
		tire.rotation.z = PI * 0.5
		tire.material_override = tire_mat
		pivot.add_child(tire)
		var rim := MeshInstance3D.new()
		rim.mesh = rim_mesh
		rim.rotation.z = PI * 0.5
		rim.material_override = rim_mat
		pivot.add_child(rim)
		root.add_child(pivot)
		wheels.append(pivot)
	root.set_meta("wheels", wheels)
	root.set_meta("dims", Vector3(W, bh, L))
	root.set_meta("wrad", wr)
	var spoiler := int(tuning.get("spoiler", -1))
	if spoiler < 0:
		spoiler = 1 if style in ["muscle", "sports", "super", "tuner", "rally"] else 0
		if style == "super":
			spoiler = 2
	if spoiler > 0:
		var wing_w := W * 0.9
		var wing_mat := dark_mat
		if spoiler == 1:
			root.add_child(_box(Vector3(wing_w, 0.08, 0.3), Vector3(0, wr + bh + 0.1, L * 0.5 - 0.15), wing_mat))
		elif spoiler == 2:
			root.add_child(_box(Vector3(0.1, 0.22, 0.1), Vector3(W * 0.32, wr + bh + 0.16, L * 0.42), wing_mat))
			root.add_child(_box(Vector3(0.1, 0.22, 0.1), Vector3(-W * 0.32, wr + bh + 0.16, L * 0.42), wing_mat))
			root.add_child(_box(Vector3(wing_w, 0.07, 0.42), Vector3(0, wr + bh + 0.3, L * 0.42), wing_mat))
		else:
			root.add_child(_box(Vector3(0.12, 0.3, 0.12), Vector3(W * 0.36, wr + bh + 0.2, L * 0.4), wing_mat))
			root.add_child(_box(Vector3(0.12, 0.3, 0.12), Vector3(-W * 0.36, wr + bh + 0.2, L * 0.4), wing_mat))
			root.add_child(_box(Vector3(wing_w * 1.05, 0.09, 0.55), Vector3(0, wr + bh + 0.38, L * 0.4), wing_mat))
	var ug := int(tuning.get("underglow", -1))
	if ug >= 1 and ug < Data.UNDERGLOW.size():
		var glow_plane := MeshInstance3D.new()
		var gpm := PlaneMesh.new()
		gpm.size = Vector2(W + 0.8, L + 0.6)
		glow_plane.mesh = gpm
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Data.UNDERGLOW[ug]["color"]
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.albedo_color.a = 0.4
		glow_plane.material_override = gmat
		glow_plane.position.y = 0.08
		glow_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(glow_plane)
		root.set_meta("underglow_mat", gmat)
	if bool(body.get("lightbar", false)):
		var bar_base := _box(Vector3(W * 0.5, 0.1, 0.22), Vector3(0, wr + bh + glass_h + rh * 0.22, cabin_z + L * 0.1), dark_mat)
		root.add_child(bar_base)
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(1, 0.05, 0.05)
		red.emission_enabled = true
		red.emission = Color(1, 0.05, 0.05)
		red.emission_energy_multiplier = 0.0
		var blue := StandardMaterial3D.new()
		blue.albedo_color = Color(0.1, 0.2, 1.0)
		blue.emission_enabled = true
		blue.emission = Color(0.1, 0.2, 1.0)
		blue.emission_energy_multiplier = 0.0
		var r1 := _box(Vector3(W * 0.22, 0.14, 0.2), Vector3(-W * 0.12, wr + bh + glass_h + rh * 0.34, cabin_z + L * 0.1), red)
		root.add_child(r1)
		var b1 := _box(Vector3(W * 0.22, 0.14, 0.2), Vector3(W * 0.12, wr + bh + glass_h + rh * 0.34, cabin_z + L * 0.1), blue)
		root.add_child(b1)
		root.set_meta("siren_red", red)
		root.set_meta("siren_blue", blue)
	if is_player:
		var head_mat_glow := StandardMaterial3D.new()
		head_mat_glow.albedo_color = Color(1.0, 0.95, 0.7, 0.09)
		head_mat_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		head_mat_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		head_mat_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		head_mat_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		var beam := MeshInstance3D.new()
		var bm := PlaneMesh.new()
		bm.size = Vector2(3.4, 11.0)
		beam.mesh = bm
		beam.rotation_degrees = Vector3(-90, 0, 0)
		beam.position = Vector3(0, 0.12, -L * 0.5 - 5.5)
		beam.material_override = head_mat_glow
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		root.add_child(beam)
		root.set_meta("head_beam", beam)
		var left := SpotLight3D.new()
		left.position = Vector3(-W * 0.3, wr + bh * 0.6, -L * 0.5)
		left.rotation_degrees = Vector3(-7, 0, 0)
		left.spot_range = 30.0
		left.spot_angle = 24.0
		left.light_energy = 0.0
		left.light_color = Color(1.0, 0.92, 0.78)
		root.add_child(left)
		var right := SpotLight3D.new()
		right.position = Vector3(W * 0.3, wr + bh * 0.6, -L * 0.5)
		right.rotation_degrees = Vector3(-7, 0, 0)
		right.spot_range = 30.0
		right.spot_angle = 24.0
		right.light_energy = 0.0
		right.light_color = Color(1.0, 0.92, 0.78)
		root.add_child(right)
		root.set_meta("headlights", [left, right])
		var shadow := MeshInstance3D.new()
		var sm := PlaneMesh.new()
		sm.size = Vector2(W + 0.6, L + 0.4)
		shadow.mesh = sm
		var shmat := StandardMaterial3D.new()
		shmat.albedo_color = Color(0, 0, 0, 0.35)
		shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shadow.material_override = shmat
		shadow.rotation_degrees = Vector3(-90, 0, 0)
		shadow.position.y = 0.05
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shadow)
	return root

static func _ellipsoid(size: Vector3, pos: Vector3, mat: Material, segments := 26) -> MeshInstance3D:
	var prim := SphereMesh.new()
	prim.radius = 0.5
	prim.height = 1.0
	prim.radial_segments = segments
	prim.rings = maxi(6, segments / 2)
	var arrays := prim.get_mesh_arrays()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.scale = size
	mi.position = pos
	mi.material_override = mat
	return mi

static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	return mi

static func _cylinder(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.x
	mesh.bottom_radius = size.y
	mesh.height = size.z
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.rotation_degrees = Vector3(90, 0, 0)
	mi.position = pos
	mi.material_override = mat
	return mi

static func apply_damage_visual(root: Node3D, damage: float) -> void:
	if not root.has_meta("chassis"):
		return
	var chassis: MeshInstance3D = root.get_meta("chassis")
	var d := clampf(damage, 0.0, 1.0)
	var mat := chassis.material_override as StandardMaterial3D
	if mat:
		var base: Color = mat.get_meta("base_color", mat.albedo_color)
		if not mat.has_meta("base_color"):
			mat.set_meta("base_color", mat.albedo_color)
		mat.albedo_color = base.lerp(Color(0.12, 0.1, 0.09), d * 0.6)
	if root.has_meta("glass"):
		var glass: MeshInstance3D = root.get_meta("glass")
		var gmat := glass.material_override as StandardMaterial3D
		if gmat:
			gmat.albedo_color = gmat.albedo_color.lerp(Color(0.02, 0.02, 0.03), d * 0.7)
	if not root.has_meta("dims"):
		chassis.scale = Vector3(1.0 + d * 0.03, 1.0 - d * 0.06, 1.0 - d * 0.02)
		return
	var dims: Vector3 = root.get_meta("dims")
	var wr := float(root.get_meta("wrad", dims.y * 0.5))
	var zones := [
		{"p": Vector3(0, wr + dims.y * 0.25, -dims.z * 0.52), "r": dims.x * 0.62, "depth": dims.y * 0.3},
		{"p": Vector3(0, wr + dims.y * 0.25, dims.z * 0.52), "r": dims.x * 0.62, "depth": dims.y * 0.3},
		{"p": Vector3(-dims.x * 0.52, wr + dims.y * 0.35, -dims.z * 0.1), "r": dims.z * 0.3, "depth": dims.y * 0.22},
		{"p": Vector3(dims.x * 0.52, wr + dims.y * 0.35, dims.z * 0.05), "r": dims.z * 0.3, "depth": dims.y * 0.22},
		{"p": Vector3(0, wr + dims.y * 1.2, -dims.z * 0.18), "r": dims.x * 0.5, "depth": dims.y * 0.26},
		{"p": Vector3(dims.x * 0.3, wr + dims.y * 0.85, dims.z * 0.28), "r": dims.x * 0.45, "depth": dims.y * 0.2},
	]
	if d < 0.05:
		if root.has_meta("dents"):
			root.set_meta("dents", [])
			for key2: String in ["chassis", "hood", "roof"]:
				if root.has_meta(key2):
					_restore_mesh(root.get_meta(key2))
		return
	var zone_count := int(clampf(d * 1.4, 0.0, 1.0) * float(zones.size()))
	var done: Array = root.get_meta("dents", [])
	for zi in range(zone_count):
		if zi in done:
			continue
		done.append(zi)
		var z: Dictionary = zones[zi]
		for key: String in ["chassis", "hood", "roof"]:
			if root.has_meta(key):
				_dent_mesh(root.get_meta(key), z["p"], z["r"], z["depth"])
	root.set_meta("dents", done)

static func _restore_mesh(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or not mi.has_meta("base_arrays"):
		return
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.get_meta("base_arrays"))

static func _dent_mesh(mi: MeshInstance3D, center: Vector3, radius: float, depth: float) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return
	if not mi.has_meta("base_arrays"):
		mi.set_meta("base_arrays", mesh.surface_get_arrays(0))
	var arrays: Array = mi.get_meta("base_arrays")
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var scale_v := mi.scale
	if scale_v.length_squared() < 0.0001:
		return
	var cm := Vector3((center.x - mi.position.x) / scale_v.x, (center.y - mi.position.y) / scale_v.y, (center.z - mi.position.z) / scale_v.z)
	var inv_scale := Vector3(1.0 / scale_v.x, 1.0 / scale_v.y, 1.0 / scale_v.z)
	var cr := Vector3(radius / scale_v.x, radius / scale_v.y, radius / scale_v.z)
	var cr_mean := (cr.x + cr.y + cr.z) / 3.0
	var pushed := false
	for i in range(verts.size()):
		var delta := (verts[i] - cm) * inv_scale
		var dist := delta.length()
		if dist < cr_mean:
			var fall := 1.0 - dist / cr_mean
			var dir := (cm - verts[i]).normalized()
			verts[i] += Vector3(dir.x / scale_v.x, dir.y / scale_v.y, dir.z / scale_v.z) * depth * fall * fall
			pushed = true
	if not pushed:
		return
	arrays[Mesh.ARRAY_VERTEX] = verts
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

static func set_night_lights(root: Node3D, night: float) -> void:
	if root.has_meta("tail_mat"):
		var tm: StandardMaterial3D = root.get_meta("tail_mat")
		tm.emission_energy_multiplier = 0.8 + night * 0.9
	if root.has_meta("headlights"):
		var lights: Array = root.get_meta("headlights")
		for l in lights:
			l.light_energy = night * 1.3
	if root.has_meta("head_beam"):
		var beam: MeshInstance3D = root.get_meta("head_beam")
		beam.visible = night > 0.45

static func set_siren(root: Node3D, t: float, active: bool) -> void:
	if not root.has_meta("siren_red"):
		return
	var red: StandardMaterial3D = root.get_meta("siren_red")
	var blue: StandardMaterial3D = root.get_meta("siren_blue")
	if active:
		var phase := sin(t * 12.0)
		red.emission_energy_multiplier = 3.0 if phase > 0.0 else 0.2
		blue.emission_energy_multiplier = 3.0 if phase <= 0.0 else 0.2
	else:
		red.emission_energy_multiplier = 0.0
		blue.emission_energy_multiplier = 0.0

static func make_smoke(dark: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 24
	p.lifetime = 1.4
	p.mesh = QuadMesh.new()
	p.mesh.size = Vector2(0.7, 0.7)
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.25, 0.25, 0.5) if dark else Color(0.75, 0.75, 0.78, 0.45)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	p.material_override = mat
	return p
