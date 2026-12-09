class_name Effects
## Static helpers that build all particle / decal / shadow effects in code.

static func _flat_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	return m

static func make_smoke(scale_f: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(14 * scale_f)
	p.lifetime = 2.4
	p.preprocess = 0.5
	var smoke_mesh := BoxMesh.new()
	smoke_mesh.size = Vector3(0.5, 0.5, 0.5) * scale_f
	smoke_mesh.material = _flat_mat(Color(0.12, 0.12, 0.12, 0.55))
	p.mesh = smoke_mesh
	p.direction = Vector3(0, 1, 0)
	p.spread = 14.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.8 * scale_f
	return p

static func make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.lifetime = 1.8
	p.preprocess = 0.0
	var dust_mesh := BoxMesh.new()
	dust_mesh.size = Vector3(0.55, 0.35, 0.55)
	dust_mesh.material = _flat_mat(Color(0.52, 0.46, 0.34, 0.4))
	p.mesh = dust_mesh
	p.direction = Vector3(0, 1, 0)
	p.spread = 24.0
	p.gravity = Vector3(0, 0.9, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.3
	return p

static func make_fire(scale_f: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(12 * scale_f)
	p.lifetime = 0.7
	var fire_mesh := BoxMesh.new()
	fire_mesh.size = Vector3(0.22, 0.35, 0.22) * scale_f
	var m := _flat_mat(Color(1.0, 0.45, 0.1, 0.85))
	m.emission_enabled = true
	m.emission = Color(1.0, 0.4, 0.05)
	m.emission_energy_multiplier = 1.4
	fire_mesh.material = m
	p.mesh = fire_mesh
	p.direction = Vector3(0, 1, 0)
	p.spread = 22.0
	p.gravity = Vector3(0, 2.2, 0)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7 * scale_f
	return p

static func one_shot_burst(parent: Node3D, pos: Vector3, color: Color, count: int, speed: float, life: float, size: Vector3, gravity: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	var burst_mesh := BoxMesh.new()
	burst_mesh.size = size
	burst_mesh.material = _flat_mat(color)
	p.mesh = burst_mesh
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = gravity
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

static func flash_light(parent: Node3D, pos: Vector3, color: Color, energy: float, duration: float, dist: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = dist
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, duration).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)

static func muzzle_flash(parent: Node3D, pos: Vector3, dir: Vector3, power: float) -> void:
	one_shot_burst(parent, pos + dir * 0.4, Color(1.0, 0.85, 0.4, 0.9), int(12 * power), 11.0 * power, 0.16, Vector3(0.18, 0.18, 0.18), Vector3.ZERO)
	one_shot_burst(parent, pos + dir * 1.1, Color(1.0, 0.6, 0.2, 0.8), int(6 * power), 5.0 * power, 0.3, Vector3(0.3, 0.3, 0.3), Vector3.ZERO)
	one_shot_burst(parent, pos + dir * 1.4, Color(0.78, 0.75, 0.70, 0.55), int(8 * power), 3.2, 1.6, Vector3(0.5, 0.5, 0.5), Vector3(0, 1.0, 0))
	flash_light(parent, pos + dir * 1.2, Color(1.0, 0.75, 0.4), 3.2 * power, 0.22, 16.0)

static func impact_sparks(parent: Node3D, pos: Vector3, normal: Vector3) -> void:
	one_shot_burst(parent, pos + normal * 0.05, Color(1.0, 0.8, 0.35, 0.95), 10, 14.0, 0.35, Vector3(0.07, 0.07, 0.07), Vector3(0, -9.0, 0))

static func armor_chips(parent: Node3D, pos: Vector3, normal: Vector3) -> void:
	one_shot_burst(parent, pos + normal * 0.05, Color(0.75, 0.72, 0.65, 0.9), 8, 7.0, 0.5, Vector3(0.1, 0.08, 0.08), Vector3(0, -9.0, 0))

static func dirt_puff(parent: Node3D, pos: Vector3) -> void:
	one_shot_burst(parent, pos + Vector3(0, 0.2, 0), Color(0.5, 0.48, 0.42, 0.75), 10, 6.0, 0.9, Vector3(0.28, 0.28, 0.28), Vector3(0, -2.0, 0))

static func explosion(parent: Node3D, pos: Vector3, power: float) -> void:
	one_shot_burst(parent, pos, Color(1.0, 0.7, 0.25, 0.95), int(16 * power), 11.0 * power, 0.55, Vector3(0.34, 0.34, 0.34), Vector3(0, 2.0, 0))
	one_shot_burst(parent, pos + Vector3(0, 0.6, 0), Color(0.16, 0.15, 0.14, 0.7), int(14 * power), 4.5 * power, 2.1, Vector3(0.8, 0.8, 0.8) * power, Vector3(0, 2.8, 0))
	one_shot_burst(parent, pos, Color(1.0, 0.95, 0.7, 0.9), int(8 * power), 17.0 * power, 0.22, Vector3(0.12, 0.12, 0.12), Vector3.ZERO)
	one_shot_burst(parent, pos + Vector3(0, 0.2, 0), Color(0.45, 0.40, 0.32, 0.8), int(8 * power), 7.0, 1.1, Vector3(0.25, 0.25, 0.25), Vector3(0, -4.0, 0))
	flash_light(parent, pos + Vector3(0, 0.8, 0), Color(1.0, 0.6, 0.25), 2.6 * power, 0.35, 14.0 * power)

static func big_detonation(parent: Node3D, pos: Vector3) -> void:
	explosion(parent, pos, 2.4)
	one_shot_burst(parent, pos + Vector3(0, 1.5, 0), Color(0.9, 0.35, 0.1, 0.8), 20, 13.0, 1.3, Vector3(0.45, 0.45, 0.45), Vector3(0, 6.5, 0))
	one_shot_burst(parent, pos + Vector3(0, 2.5, 0), Color(0.12, 0.11, 0.10, 0.75), 14, 5.0, 3.2, Vector3(1.6, 1.6, 1.6), Vector3(0, 3.0, 0))
	flash_light(parent, pos + Vector3(0, 1.2, 0), Color(1.0, 0.55, 0.2), 6.0, 0.6, 26.0)

static func debris_puff(parent: Node3D, pos: Vector3) -> void:
	one_shot_burst(parent, pos, Color(0.55, 0.5, 0.42, 0.9), 8, 5.0, 0.7, Vector3(0.2, 0.2, 0.2), Vector3(0, -7.0, 0))

static func _blob_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx := (x - 32.0) / 32.0
			var dy := (y - 32.0) / 32.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, a * a * 0.55))
	return ImageTexture.create_from_image(img)

static var _blob_tex: ImageTexture

static func make_blob_shadow(w: float, l: float) -> MeshInstance3D:
	if _blob_tex == null:
		_blob_tex = _blob_texture()
	var mi := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(w, l)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _blob_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	quad.material = m
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func make_decal(parent: Node3D, pos: Vector3, normal: Vector3, size: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = m
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos + normal * 0.02
	mi.global_transform.basis = _decal_basis(normal)
	return mi

static func _decal_basis(normal: Vector3) -> Basis:
	var n := normal.normalized()
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var x := up.cross(n).normalized()
	var y := n.cross(x).normalized()
	return Basis(x, n, y)
