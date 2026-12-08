class_name Shell
extends Node3D
## Visual carrier for one ballistic shell. Flight logic and hit resolution
## are driven by main.gd; this node renders the tracer and trail.

var vel := Vector3.ZERO
var shell_def: Dictionary
var shooter: Tank
var traveled := 0.0
var life := 8.0
var tracer: MeshInstance3D
var trail: CPUParticles3D

func setup(def: Dictionary, pos: Vector3, velocity: Vector3, owner_tank: Tank) -> void:
	shell_def = def
	vel = velocity
	shooter = owner_tank
	global_position = pos

	var mat := StandardMaterial3D.new()
	mat.albedo_color = def["tracer"]
	mat.emission_enabled = true
	mat.emission = def["tracer"]
	mat.emission_energy_multiplier = 2.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.07, 1.5)
	tracer = MeshInstance3D.new()
	tracer.mesh = mesh
	tracer.material_override = mat
	add_child(tracer)

	trail = CPUParticles3D.new()
	trail.amount = 14
	trail.lifetime = 0.45
	var trail_mesh := BoxMesh.new()
	trail_mesh.size = Vector3(0.06, 0.06, 0.06)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.85, 0.83, 0.78, 0.5)
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mesh.material = tmat
	trail.mesh = trail_mesh
	trail.direction = Vector3.ZERO
	trail.spread = 2.0
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.2
	trail.scale_amount_min = 0.6
	trail.scale_amount_max = 1.4
	trail.emitting = true
	add_child(trail)

func step_visual() -> void:
	if vel.length() > 1.0:
		look_at(global_position + vel.normalized(), Vector3.UP)
	trail.emitting = vel.length() > 60.0
