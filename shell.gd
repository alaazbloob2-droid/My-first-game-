class_name Shell
extends Node3D
## Visual carrier for one ballistic shell. Flight logic and hit resolution
## are driven by main.gd; this node renders the tracer and trail.

var vel := Vector3.ZERO
var shell_def: Dictionary
var shooter: Tank
var origin := Vector3.ZERO
var traveled := 0.0
var life := 8.0
var tracer: MeshInstance3D
var trail: CPUParticles3D

func setup(def: Dictionary, pos: Vector3, velocity: Vector3, owner_tank: Tank) -> void:
	shell_def = def
	vel = velocity
	shooter = owner_tank
	origin = pos
	global_position = pos

	var hot := Color(1.0, 0.97, 0.88)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = hot
	mat.emission_enabled = true
	mat.emission = hot
	mat.emission_energy_multiplier = 5.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.13, 0.13, 3.4)
	tracer = MeshInstance3D.new()
	tracer.mesh = mesh
	tracer.material_override = mat
	add_child(tracer)

	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.92, 0.7, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.9, 0.65)
	glow.emission_energy_multiplier = 3.0
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.disable_receive_shadows = true
	var glow_mesh := BoxMesh.new()
	glow_mesh.size = Vector3(0.42, 0.42, 4.2)
	var glow_mi := MeshInstance3D.new()
	glow_mi.mesh = glow_mesh
	glow_mi.material_override = glow
	add_child(glow_mi)

	trail = CPUParticles3D.new()
	trail.amount = 34
	trail.lifetime = 3.4
	var trail_mesh := BoxMesh.new()
	trail_mesh.size = Vector3(0.12, 0.12, 0.12)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.84, 0.82, 0.78, 0.38)
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	trail_mesh.material = tmat
	trail.mesh = trail_mesh
	trail.direction = Vector3.ZERO
	trail.spread = 2.0
	trail.gravity = Vector3(0, 0.55, 0)
	trail.initial_velocity_min = 0.05
	trail.initial_velocity_max = 0.35
	trail.scale_amount_min = 0.8
	trail.scale_amount_max = 4.5
	trail.emitting = true
	add_child(trail)

	var dark := CPUParticles3D.new()
	dark.amount = 14
	dark.lifetime = 2.6
	var dark_mesh := BoxMesh.new()
	dark_mesh.size = Vector3(0.16, 0.16, 0.16)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.25, 0.24, 0.22, 0.32)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mesh.material = dmat
	dark.mesh = dark_mesh
	dark.direction = Vector3.ZERO
	dark.spread = 6.0
	dark.gravity = Vector3(0, 0.7, 0)
	dark.initial_velocity_min = 0.05
	dark.initial_velocity_max = 0.4
	dark.scale_amount_min = 1.0
	dark.scale_amount_max = 3.2
	dark.emitting = true
	add_child(dark)

func step_visual() -> void:
	if vel.length() > 1.0:
		look_at(global_position + vel.normalized(), Vector3.UP)
	trail.emitting = vel.length() > 60.0
