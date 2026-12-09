extends SceneTree
## Ground-truth probe: prints TRUE rendered AABBs of the imported tank GLB
## scenes (skinning evaluated on CPU like the renderer does) plus node
## origins. Run: godot --headless --path . --script tools/probe_models.gd

## Models to probe; empty means derive from the current roster.
const MODELS := []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var models: Array = MODELS.duplicate()
	if models.is_empty():
		for id in GameData.TANK_ORDER:
			var m: String = GameData.TANKS[id].get("model", "")
			if m.begins_with("res://models/"):
				m = m.get_file().trim_suffix(".glb")
			elif m != "" and not m.contains("/"):
				m = m.trim_suffix(".glb")
			if m != "" and not models.has(m):
				models.append(m)
	if models.is_empty():
		print("PROBE: empty roster")
		quit(0)
		return
	for key in models:
		await _probe(key)
	quit(0)


func _probe(key: String) -> void:
	var scene := load("res://models/%s.glb" % key) as PackedScene
	if scene == null:
		print("PROBE %s: LOAD FAILED" % key)
		return
	var root: Node3D = scene.instantiate()
	get_root().add_child(root)
	await process_frame
	print("==== PROBE ", key)
	for mi in _all_meshes(root):
		var mm := _true_aabb(mi)
		print("PROBE %s %-14s min=%s max=%s" % [key, mi.name, mm[0], mm[1]])
	var turret := _find(root, "Tank_Turret")
	var gun := _find(root, "Tank_Gun")
	if turret:
		print("PROBE %s turret_origin=%s" % [key, _rel(turret, root).origin])
	if gun:
		print("PROBE %s gun_origin=%s" % [key, _rel(gun, root).origin])
	root.queue_free()
	await process_frame


func _all_meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_meshes(c))
	return out


## Evaluates the rendered AABB of mi (with skinning) into mmn/mmx,
## relative to the glb scene root.
func _true_aabb(mi: MeshInstance3D) -> Array:
	var mm := [Vector3(1e9, 1e9, 1e9), -Vector3(1e9, 1e9, 1e9)]
	var top := _top_node(mi)
	var skeleton := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if skeleton == null:
		var xf := _rel(mi, top)
		for s in mi.mesh.get_surface_count():
			var vs: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in vs:
				_acc(xf * v, mm)
		return mm
	var skin := mi.skin
	if skin == null and mi.get_skin_reference() != null:
		skin = mi.get_skin_reference().skin
	var bones := PackedInt32Array()
	var binds: Array[Transform3D] = []
	if skin != null:
		for i in skin.get_bind_count():
			bones.append(skeleton.find_bone(skin.get_bind_name(i)))
			binds.append(skin.get_bind_pose(i))
	var skel_rel := _rel(skeleton, top)
	var mi_rel := mi.transform
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bn: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var wt: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if bn.is_empty():
			for v in verts:
				_acc(skel_rel * (mi_rel * v), mm)
			continue
		var comp := 4
		for vi in verts.size():
			var p := Vector3.ZERO
			for k in comp:
				var w := wt[vi * comp + k]
				if w <= 0.0:
					continue
				var b := bn[vi * comp + k]
				if b < 0 or b >= bones.size() or bones[b] < 0:
					continue
				p += w * (skeleton.get_bone_global_pose(bones[b]) * binds[b] * verts[vi])
			_acc(skel_rel * (mi_rel * p), mm)


	return mm
func _acc(p: Vector3, mm: Array) -> void:
	mm[0] = mm[0].min(p)
	mm[1] = mm[1].max(p)


func _top_node(n: Node) -> Node3D:
	var top := n as Node3D
	while top.get_parent() is Node3D:
		top = top.get_parent()
	return top


func _rel(node: Node3D, stop: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node3D = node
	while n != null and n != stop:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func _find(n: Node, suffix: String) -> Node:
	if String(n.name).ends_with(suffix):
		return n
	for c in n.get_children():
		var r := _find(c, suffix)
		if r:
			return r
	return null
