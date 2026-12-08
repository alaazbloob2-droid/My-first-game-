extends SceneTree
## Diagnostic: build each tank from its GLB and print turret/gun/muzzle
## transforms, barrel direction, muzzle world position, muzzle distance,
## rendered AABBs and a synthetic segment_hit against armor boxes.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if GameData.TANK_ORDER.is_empty():
		print("GUN: empty roster")
		quit(0)
		return
	for key in GameData.TANK_ORDER:
		await _probe(key)
	quit(0)


func _probe(key: String) -> void:
	var tank := Tank.new()
	get_root().add_child(tank)
	tank.global_position = Vector3.ZERO
	tank.rotation.y = 0.0
	tank.setup(key, false)
	await process_frame
	var model := tank.model
	print("==== ", key)
	print("  turret_pivot(model)=", model.turret_pivot, "  data=", tank.data["turret"]["pivot"])
	print("  turret xf=", model.turret().transform)
	print("  gun xf=", model.gun_pivot().transform)
	var muz := model.muzzle()
	print("  muzzle local=", muz.position, "  global=", muz.global_position)
	var fwd: Vector3 = (muz.global_transform.basis * Vector3(0, 0, 1)).normalized()
	print("  barrel dir=", fwd)
	var g := model.gun_pivot().global_position
	print("  gun pivot global=", g)
	var hit := tank.segment_hit(g, g + fwd * 150.0)
	if hit.is_empty():
		print("  SELF-HIT: none")
	else:
		print("  SELF-HIT: ", hit["id"], " at t=", snap(hit["t"]))
	var tgt_center := g + fwd * 60.0
	hit = tank.segment_hit(g, tgt_center + Vector3(0, 0, 0.01) + Vector3(0, 0.5, 0))
	# overall rendered bounds
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := -Vector3(1e9, 1e9, 1e9)
	for mi: MeshInstance3D in _meshes(model):
		var aabb := mi.global_transform * mi.get_aabb()
		mn = mn.min(aabb.position)
		mx = mx.max(aabb.position + aabb.size)
	print("  visual AABB min=", mn, " max=", mx)
	tank.queue_free()
	await process_frame


func snap(v: float) -> float:
	return snappedf(v, 0.01)


func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out
