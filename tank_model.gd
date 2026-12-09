class_name TankModel
extends Node3D
## Tank visual model. Primary path: real imported GLB assets (Quaternius CC0
## tank pack, faction-recolored) with working turret / gun pivots, skinned
## track animations and per-instance materials. Fallback path: dedicated
## procedural builders (Panther / T-34) batched into MultiMeshes, used only
## when a GLB fails to load.

const DEG := PI / 180.0

static var _unit_box: BoxMesh
static var _unit_cyl: CylinderMesh
static var _unit_sph: SphereMesh

## Rescued albedo data for GLBs authored with the legacy
## KHR_materials_pbrSpecularGlossiness extension, which Godot 4 imports as
## flat untextured white. Keyed by model path -> material name -> entry.
static var _gloss_cache: Dictionary = {}
## Merged LOD proxy meshes shared per model: identical geometry for every
## instance of the same tank, so only the first build pays SurfaceTool cost.
static var _proxy_cache: Dictionary = {}
## Procedural camo textures per palette key: two- and three-tone blotch
## patterns painted onto the model's own UVs, replacing the texture data
## that was stripped from the shipped GLB files.
static var _camo_cache: Dictionary = {}
var _mat_avg := Color(0.26, 0.28, 0.21)
var _mat_avg_n := 0

var hull_mat: StandardMaterial3D
var hull_dark_mat: StandardMaterial3D
var turret_mat: StandardMaterial3D
var track_mat: StandardMaterial3D
var wheel_mat: StandardMaterial3D
var rubber_mat: StandardMaterial3D
var accent_mat: StandardMaterial3D
var barrel_mat: StandardMaterial3D
var lens_mat: StandardMaterial3D
var grille_mat: StandardMaterial3D
var slit_mat: StandardMaterial3D
var skirt_mat: StandardMaterial3D
var camo_g_mat: StandardMaterial3D
var camo_b_mat: StandardMaterial3D

var _gun_pivot: Node3D
var _gun_base := Vector3.ZERO
var _turret_node: Node3D
var _muzzle: Node3D
var _recoil_tween: Tween
var data: Dictionary
var turret_pivot: Vector3
var style := "panther"

var _glb_root: Node3D
var turret_rest := Transform3D.IDENTITY
var gun_rest := Transform3D.IDENTITY
var _mesh_mats: Array = []
var _mat_colors: Array = []
var _anim: AnimationPlayer
var _anim_fwd := ""
var _anim_bwd := ""

var _pend: Dictionary = {}
var _teeth_nodes: Array[Node3D] = []
var _teeth_pos: Array[Vector3] = []
var _teeth_ang: Array[float] = []

## GLB driving gear: track meshes get their material UV-scrolled per side,
## wheel meshes rotate around their axle.
var _track_mats: Array = []
var _wheels: Array = []
var _scroll_l := 0.0
var _scroll_r := 0.0

static func _unit_meshes() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 0.5
		_unit_cyl.bottom_radius = 0.5
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 16
		_unit_sph = SphereMesh.new()
		_unit_sph.radius = 0.5
		_unit_sph.height = 1.0
		_unit_sph.radial_segments = 16
		_unit_sph.rings = 8

static func make_mat(color: Color, rough: float = 0.78, metal: float = 0.12) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func build(tank_data: Dictionary) -> void:
	_unit_meshes()
	data = tank_data
	style = data.get("style", "panther")
	turret_pivot = data["turret"]["pivot"]
	if _build_from_glb():
		return
	_make_materials()
	turret_rest = Transform3D(Basis.IDENTITY, data["turret"]["pivot"])
	if style == "t34":
		_t34_hull()
		_t34_gear()
		_t34_details()
		_turret_node = _t34_turret()
	else:
		_panther_hull()
		_panther_gear()
		_panther_details()
		_turret_node = _panther_turret()
	_flush_batches()

# -------------------------------------------------------------- GLB path ---

## Builds the tank from an imported GLB asset. Rewires the model's turret and
## gun nodes under clean tank-space pivots so aiming, camera sight, armor
## boxes and muzzle position all work unchanged, without touching skinning.
func _model_path() -> String:
	var key: String = data.get("model", "")
	return key if key.begins_with("res://") else "res://models/%s.glb" % key

func _build_from_glb() -> bool:
	var key: String = data.get("model", "")
	var path := _model_path()
	if key == "" or not ResourceLoader.exists(path):
		print("PW_MODEL: GLB missing ", path)
		return false
	var ps := load(path) as PackedScene
	if ps == null:
		return false
	var scene := ps.instantiate()
	if scene == null:
		return false
	var s: float = data.get("model_scale", 0.4)
	var mb := Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(s, s, s))
	_glb_root = Node3D.new()
	_glb_root.name = "GLBRoot"
	add_child(_glb_root)
	_glb_root.transform = Transform3D(mb, Vector3.ZERO)
	_glb_root.add_child(scene)

	var turret_src := _find_suffix(_glb_root, "Tank_Turret") as Node3D
	var gun_src := _find_suffix(_glb_root, "Tank_Gun") as Node3D
	if turret_src == null or gun_src == null:
		print("PW_MODEL: GLB pivot nodes missing in ", path, " (need Tank_Turret + Tank_Gun)")
		_glb_root.queue_free()
		_glb_root = null
		return false
	var t_meshes := _meshes_under(turret_src, gun_src)
	var g_meshes := _meshes_under(gun_src, null)
	if t_meshes.is_empty() or g_meshes.is_empty():
		print("PW_MODEL: GLB has no turret/gun meshes in ", path)
		_glb_root.queue_free()
		_glb_root = null
		return false

	var rel_t := _rel(turret_src, _glb_root)
	var pivot_t: Vector3 = mb * rel_t.origin
	turret_pivot = pivot_t
	var axis := Node3D.new()
	axis.name = "TurretAxis"
	_glb_root.add_child(axis)
	axis.transform = Transform3D(mb.inverse(), rel_t.origin)
	_turret_node = Node3D.new()
	_turret_node.name = "Turret"
	axis.add_child(_turret_node)
	turret_rest = _turret_node.transform

	for m in t_meshes:
		var rel_m := _rel(m, _glb_root)
		m.get_parent().remove_child(m)
		_turret_node.add_child(m)
		m.transform = Transform3D(mb * rel_m.basis, mb * rel_m.origin - pivot_t)

	var rel_g := _rel(gun_src, _glb_root)
	var g_tank: Vector3 = mb * rel_g.origin
	var p := g_tank - pivot_t
	var bd := _barrel_dir(g_meshes, mb, g_tank)
	if bd == Vector3.ZERO:
		bd = (mb * (rel_g.basis * Vector3(-1.0, 0.0, 0.0)))
		bd.y = 0.0
		bd = bd.normalized()
	var rb := Basis.IDENTITY
	if absf(bd.dot(Vector3.UP)) < 0.99:
		var zz := bd.normalized()
		var xx := Vector3.UP.cross(zz).normalized()
		var yy := zz.cross(xx)
		rb = Basis(xx, yy, zz)
	_gun_pivot = Node3D.new()
	_gun_pivot.name = "GunPivot"
	_turret_node.add_child(_gun_pivot)
	_gun_pivot.transform = Transform3D(rb, p)
	gun_rest = _gun_pivot.transform
	_gun_base = p

	var gp_global := Transform3D(Basis.IDENTITY, pivot_t) * _gun_pivot.transform
	for m in g_meshes:
		var rel_m := _rel(m, _glb_root)
		m.get_parent().remove_child(m)
		_gun_pivot.add_child(m)
		var target := Transform3D(mb * rel_m.basis, mb * rel_m.origin)
		m.transform = gp_global.affine_inverse() * target

	var dist := _muzzle_from_meshes(g_meshes, gp_global, g_tank, rb)
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0, 0, dist)
	_gun_pivot.add_child(_muzzle)

	_setup_glb_materials()
	_setup_glb_anim()
	_collect_tracks_and_wheels()
	_build_lod_proxy(t_meshes, g_meshes)
	return true

# -------------------------------------------------------------- LOD proxy ----

## Distant tanks render through two merged proxy meshes (hull + turret) instead
## of the full GLB node tree: ~2 draw calls instead of ~35, silhouettes kept.
var _lod_hull: MeshInstance3D
var _lod_turret: MeshInstance3D
var _lod_mode := 0

func _build_lod_proxy(t_meshes: Array, g_meshes: Array) -> void:
	if _glb_root == null:
		return
	var path := _model_path()
	if not _proxy_cache.has(path):
		_proxy_cache[path] = _build_proxy_meshes(t_meshes, g_meshes)
	var cache: Dictionary = _proxy_cache[path]
	var hull_mesh: Mesh = cache["hull"]
	var turret_mesh: Mesh = cache["turret"]
	if hull_mesh != null and hull_mesh.get_surface_count() > 0:
		_lod_hull = MeshInstance3D.new()
		_lod_hull.mesh = hull_mesh
		_lod_hull.material_override = cache["mat"]
		_lod_hull.visible = false
		_glb_root.add_child(_lod_hull)
	if turret_mesh != null and turret_mesh.get_surface_count() > 0:
		_lod_turret = MeshInstance3D.new()
		_lod_turret.mesh = turret_mesh
		_lod_turret.material_override = cache["mat"]
		_lod_turret.visible = false
		_turret_node.add_child(_lod_turret)

## Merged hull + turret meshes in tank space, tinted with the average albedo
## of the surfaces actually merged (texture average when rescued).
func _build_proxy_meshes(t_meshes: Array, g_meshes: Array) -> Dictionary:
	var turret_set := {}
	for m in t_meshes:
		turret_set[m] = true
	for m in g_meshes:
		turret_set[m] = true
	var hull_st := SurfaceTool.new()
	hull_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turret_st := SurfaceTool.new()
	turret_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(0.26, 0.28, 0.21)
	var tint_acc := Color(0, 0, 0)
	var tint_n := 0
	var gmap: Dictionary = _gloss_map(_model_path())
	var inst_avg := _mat_avg
	var inst_n := _mat_avg_n
	for mi in _all_meshes(_glb_root):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var sm: Material = mi.get_active_material(s)
			var c := Color(0.26, 0.28, 0.21)
			if sm is StandardMaterial3D:
				var sms := sm as StandardMaterial3D
				var entry: Dictionary = gmap.get(String(sms.resource_name), {})
				if entry.has("avg"):
					c = entry["avg"]
				elif sms.albedo_texture != null or sms.albedo_color.r < 0.9:
					c = sms.albedo_color
			tint_acc += c
			tint_n += 1
		if turret_set.has(mi):
			_append_lod_mesh(turret_st, mi, _turret_node)
		else:
			_append_lod_mesh(hull_st, mi, _glb_root)
	if inst_n > 0:
		tint = (inst_avg / float(inst_n)).darkened(0.18)
	elif tint_n > 0:
		tint = (tint_acc / float(tint_n)).darkened(0.18)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.92
	var hull_mesh := hull_st.commit()
	var turret_mesh := turret_st.commit()
	return {"hull": hull_mesh, "turret": turret_mesh, "mat": mat}

func _append_lod_mesh(st: SurfaceTool, mi: MeshInstance3D, root: Node3D) -> void:
	var t := Transform3D.IDENTITY
	var n: Node = mi
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	for s in mi.mesh.get_surface_count():
		st.append_from(mi.mesh, s, t)

func set_lod(mode: int) -> void:
	if _lod_hull == null or _glb_root == null:
		return
	var proxy := mode >= 1
	if mode == _lod_mode:
		return
	_lod_mode = mode
	for mi in _all_meshes(_glb_root):
		if mi == _lod_hull or mi == _lod_turret:
			continue
		mi.visible = not proxy
	_lod_hull.visible = proxy
	if _lod_turret != null:
		_lod_turret.visible = proxy

## Finds track and wheel meshes in the baked GLB by node name. Side is
## guessed from left/right tokens in the name; unknown sides follow the
## average track speed.
func _collect_tracks_and_wheels() -> void:
	_track_mats.clear()
	_wheels.clear()
	for mi: MeshInstance3D in _all_meshes(_glb_root):
		var low := String(mi.name).to_lower()
		var side := 0
		for tok in low.replace("-", "_").replace(" ", "_").split("_", false):
			if tok == "l" or tok == "left":
				side = -1
			elif tok == "r" or tok == "right":
				side = 1
		if low.contains("track") or low.contains("pedrail") or low.contains("caterpillar") or low.contains("chain"):
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(i)
				if m is StandardMaterial3D:
					_track_mats.append({"mat": m, "side": side})
		elif low.contains("wheel") or low.contains("roller"):
			_wheels.append({"node": mi, "rest": mi.transform, "ang": 0.0, "side": side})

## Collects MeshInstance3D descendants of a pivot container, optionally
## skipping a whole subtree (the gun lives inside the turret container).
func _meshes_under(node: Node3D, exclude: Node3D) -> Array:
	var out: Array = []
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		if exclude != null and c == exclude:
			continue
		out.append_array(_meshes_under(c, null))
	return out

## Barrel direction in tank space: the gun mesh vertex band farthest from the
## gun pivot (muzzle tip and brake) averages onto the bore axis, projected
## horizontal. Robust against pivot containers whose local axes are rotated in
## the baked asset and against asymmetric muzzle geometry.
func _barrel_dir(meshes: Array, mb: Basis, g_origin: Vector3) -> Vector3:
	var best := 0.0
	for mi in meshes:
		if mi.mesh == null:
			continue
		var rel_m := _rel(mi, _glb_root)
		var xf := Transform3D(mb * rel_m.basis, mb * rel_m.origin)
		for sidx in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(sidx)
			if arrays == null or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in vs:
				var d: Vector3 = xf * v - g_origin
				best = maxf(best, Vector3(d.x, 0.0, d.z).length())
	if best <= 0.01:
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for mi in meshes:
		if mi.mesh == null:
			continue
		var rel_m := _rel(mi, _glb_root)
		var xf := Transform3D(mb * rel_m.basis, mb * rel_m.origin)
		for sidx in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(sidx)
			if arrays == null or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in vs:
				var d: Vector3 = xf * v - g_origin
				var h := Vector3(d.x, 0.0, d.z)
				if h.length() >= best * 0.8:
					sum += h
	return sum.normalized() if sum.length() > 0.01 else Vector3.ZERO

## Barrel tip distance along the gun axis, measured from the gun pivot using
## the actual barrel vertices of every gun mesh (max projection on +Z, tight
## radial filter).
func _muzzle_from_meshes(meshes: Array, gp_global: Transform3D, g_origin: Vector3, rb: Basis) -> float:
	var best := -1.0
	var rb_inv := rb.inverse()
	for mi in meshes:
		if mi.mesh == null:
			continue
		for sidx in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(sidx)
			if arrays == null or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in vs:
				var w: Vector3 = gp_global * (mi.transform * v)
				var d: Vector3 = rb_inv * (w - g_origin)
				if d.z < 0.4:
					continue
				if Vector2(d.x, d.y).length() > 0.45:
					continue
				best = maxf(best, d.z)
	return best if best > 0.0 else 2.2

## Per-instance material overrides: tame the glb metallic/roughness so tanks
## read as painted steel on GL Compatibility, and cache for wreck tinting.
## Surfaces whose albedo was dropped by the importer (specular-glossiness
## legacy materials import as flat white with no texture) get their diffuse
## texture and color re-wired from the model's own embedded glTF data. If the
## embedded image bytes are invalid (upload-processed files), the surface
## falls back to a role tint from the tank's nation palette, keyed by mesh
## node name, so no tank renders as flat white plastic.
func _setup_glb_materials() -> void:
	_mesh_mats.clear()
	_mat_colors.clear()
	var gmap: Dictionary = _gloss_map(_model_path())
	var palette: Dictionary = data.get("colors", {})
	var hull_c: Color = palette.get("hull", Color(0.3, 0.32, 0.26))
	var turret_c: Color = palette.get("turret", hull_c)
	var track_c: Color = palette.get("track", Color(0.15, 0.15, 0.16))
	var wheel_c: Color = palette.get("wheel", Color(0.2, 0.2, 0.21))
	var dark_c: Color = palette.get("hull_dark", Color(0.13, 0.14, 0.15))
	for mi: MeshInstance3D in _all_meshes(_glb_root):
		if mi.mesh == null:
			continue
		var dups: Array[Material] = []
		var cols: Array[Color] = []
		for i in mi.mesh.get_surface_count():
			var base: Material = mi.get_active_material(i)
			if base == null:
				dups.append(null)
				cols.append(Color.WHITE)
				continue
			var std := base as StandardMaterial3D
			if std == null:
				dups.append(null)
				cols.append(Color.WHITE)
				continue
			var dup := std.duplicate() as StandardMaterial3D
			dup.metallic = 0.15
			dup.roughness = 0.85
			dup.metallic_specular = 0.5
			if dup.albedo_texture == null and gmap.has(String(std.resource_name)):
				var e: Dictionary = gmap[String(std.resource_name)]
				var tex: Texture2D = e["tex"]
				var col: Color = e["col"]
				if tex != null:
					dup.albedo_texture = tex
					dup.albedo_color = col
			if dup.albedo_texture == null:
				var c := dup.albedo_color
				var low := String(mi.name).to_lower()
				if c.a < 0.98:
					dup.albedo_color = Color(0.05, 0.06, 0.06, c.a)
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
				elif c.r > 0.85 and c.g > 0.85 and c.b > 0.85:
					var role := "hull"
					var role_c := hull_c
					if low.contains("track") or low.contains("pedrail") or low.contains("caterpillar") or low.contains("chain"):
						role = "track"
						role_c = track_c
					elif low.contains("wheel") or low.contains("roller"):
						role = "wheel"
						role_c = wheel_c
					elif low.contains("gun") or low.contains("barrel") or low.contains("mg_") or low.contains("machine"):
						role = "gun"
						role_c = dark_c
					elif low.contains("turret"):
						role = "turret"
						role_c = turret_c
					var palette_key: String = String(data.get("name", style))
					var mult := Color.WHITE
					if role == "hull" or role == "turret":
						var camo_key := "%s_%s" % [palette_key, role]
						var camo := _camo_tex(camo_key, role_c)
						if camo != null:
							dup.albedo_texture = camo
							mult = Color.WHITE
					elif role == "track" or role == "wheel":
						var wear_key := "_wear_%s" % role
						var wear := _camo_tex(wear_key, role_c)
						if wear != null:
							dup.albedo_texture = wear
							mult = Color.WHITE
					var jitter := 0.94 + 0.12 * float(absi(hash(String(std.resource_name))) % 100) / 99.0
					dup.albedo_color = Color(mult.r * jitter, mult.g * jitter, mult.b * jitter)
					_mat_avg += role_c
					_mat_avg_n += 1
			mi.set_surface_override_material(i, dup)
			dups.append(dup)
			cols.append(dup.albedo_color)
		_mesh_mats.append([mi, dups])
		_mat_colors.append(cols)

# ------------------------------------------------------- procedural camo ----

## Paints a small seamless blotch-camo texture seeded per palette key so
## every hull reads as painted steel with two-tone camouflage instead of a
## flat single color. Deterministic: same key -> same pattern.
static func _camo_tex(key: String, base: Color) -> Texture2D:
	if _camo_cache.has(key):
		return _camo_cache[key]
	var size := 128
	var im := Image.create(size, size, false, Image.FORMAT_RGBA8)
	im.fill(base)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) & 0x7FFFFFFF
	var worn := key.begins_with("_wear")
	var tones: Array[Color] = []
	if worn:
		tones = [base.darkened(0.25), base.darkened(0.45), base.lightened(0.18)]
	else:
		tones = [base.darkened(0.30), base.darkened(0.14), base.lightened(0.12)]
	var blobs := 10 if worn else 16
	for i in blobs:
		var col: Color = tones[i % tones.size()]
		var cx := rng.randf_range(0.0, float(size))
		var cy := rng.randf_range(0.0, float(size))
		var rx := rng.randf_range(9.0, 30.0) if not worn else rng.randf_range(6.0, 18.0)
		var ry := rx * rng.randf_range(0.55, 0.95)
		var rot := rng.randf_range(0.0, PI)
		var cosr := cos(rot)
		var sinr := sin(rot)
		var reach := int(ceil(maxf(rx, ry))) + 1
		for py in range(maxi(0, int(cy) - reach), mini(size, int(cy) + reach + 1)):
			for px in range(maxi(0, int(cx) - reach), mini(size, int(cx) + reach + 1)):
				var dx := float(px) - cx
				var dy := float(py) - cy
				var ux := (dx * cosr + dy * sinr) / rx
				var uy := (-dx * sinr + dy * cosr) / ry
				if ux * ux + uy * uy <= 1.0:
					im.set_pixel(px, py, col)
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	_camo_cache[key] = tex
	return tex

# -------------------------------------------------- legacy glTF material fix --

## Reads the .glb file itself (never modifies it) and extracts the diffuse
## texture + factor of every KHR_materials_pbrSpecularGlossiness material,
## the pre-PBR extension Godot 4 cannot import. Decoded textures are cached
## per model so 64 tanks in a match decode each model's images only once.
static func _gloss_map(path: String) -> Dictionary:
	if _gloss_cache.has(path):
		return _gloss_cache[path]
	var out: Dictionary = {}
	_gloss_cache[path] = out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	if f.get_32() != 0x46546C67:
		return out
	f.get_32()
	f.get_32()
	var clen := f.get_32()
	if f.get_32() != 0x4E4F534A:
		return out
	var parsed: Variant = JSON.parse_string(f.get_buffer(clen).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var root: Dictionary = parsed
	var bin := PackedByteArray()
	while f.get_position() + 8 <= f.get_length():
		var blen := f.get_32()
		var btype := f.get_32()
		if btype == 0x004E4942:
			bin = f.get_buffer(blen)
			break
		f.seek(f.get_position() + blen)
	f.close()
	var texs: Array = root.get("textures", [])
	var imgs: Array = root.get("images", [])
	var views: Array = root.get("bufferViews", [])
	var decoded: Dictionary = {}
	var any := false
	var decode_ok := true
	for m in root.get("materials", []):
		var ext: Dictionary = m.get("extensions", {}).get("KHR_materials_pbrSpecularGlossiness", {})
		if ext.is_empty():
			continue
		any = true
		var factor: Array = ext.get("diffuseFactor", [1.0, 1.0, 1.0, 1.0])
		var col := Color(factor[0], factor[1], factor[2], factor[3])
		var tex: Texture2D = null
		var avg := col
		var dtex: Dictionary = ext.get("diffuseTexture", {})
		if decode_ok and not dtex.is_empty():
			var ti := int(dtex.get("index", -1))
			if ti >= 0 and ti < texs.size():
				var si := int(texs[ti].get("source", -1))
				if si >= 0 and si < imgs.size():
					var pair: Dictionary = _gloss_image(imgs[si], views, bin, decoded)
					tex = pair["tex"]
					avg = pair["avg"]
					if tex == null:
						decode_ok = false
		var key := String(m.get("name", ""))
		if key != "":
			out[key] = {"tex": tex, "col": col, "avg": avg}
	if any and out.is_empty():
		print("PW_MODEL: spec-gloss materials present but unnamed in ", path)
	return out

## Decodes one embedded image to an ImageTexture plus an average color
## sampled over a coarse grid (cheap tint source for LOD proxies).
static func _gloss_image(img: Dictionary, views: Array, bin: PackedByteArray, decoded: Dictionary) -> Dictionary:
	var vi := int(img.get("bufferView", -1))
	if decoded.has(vi):
		return decoded[vi]
	var fail := {"tex": null, "avg": Color(0.26, 0.28, 0.21)}
	if vi < 0 or vi >= views.size():
		return fail
	var v: Dictionary = views[vi]
	var start := int(v.get("byteOffset", 0))
	var length := int(v.get("byteLength", 0))
	if length <= 8 or start + length > bin.size():
		return fail
	var bytes := bin.slice(start, start + length)
	var mime := String(img.get("mimeType", "image/png"))
	var im := Image.new()
	var err := Error.OK
	if mime.contains("png"):
		err = im.load_png_from_buffer(bytes)
	elif mime.contains("jpg") or mime.contains("jpeg"):
		err = im.load_jpg_from_buffer(bytes)
	else:
		err = Error.ERR_FILE_UNRECOGNIZED
	if err != Error.OK or im.is_empty():
		decoded[vi] = fail
		return fail
	while maxi(im.get_width(), im.get_height()) > 1024:
		im.resize(maxi(1, im.get_width() / 2), maxi(1, im.get_height() / 2), Image.INTERPOLATE_BILINEAR)
	var avg := Color(0, 0, 0)
	var samples := 0
	for gy in 8:
		for gx in 8:
			var px := int((float(gx) + 0.5) / 8.0 * float(im.get_width()))
			var py := int((float(gy) + 0.5) / 8.0 * float(im.get_height()))
			var c := im.get_pixel(mini(px, im.get_width() - 1), mini(py, im.get_height() - 1))
			avg += c * c.a
			samples += 1
	if samples > 0 and avg.a > 0.001:
		avg = Color(avg.r / avg.a, avg.g / avg.a, avg.b / avg.a)
	else:
		avg = Color(0.26, 0.28, 0.21)
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var out := {"tex": tex, "avg": avg}
	decoded[vi] = out
	return out

func _setup_glb_anim() -> void:
	_anim = _find_class(_glb_root, "AnimationPlayer") as AnimationPlayer
	if _anim == null:
		return
	for anim_name in _anim.get_animation_list():
		var lower := String(anim_name).to_lower()
		var res := _anim.get_animation(anim_name)
		if lower.contains("forward"):
			_anim_fwd = anim_name
			res.loop_mode = Animation.LOOP_LINEAR
		elif lower.contains("back"):
			_anim_bwd = anim_name
			res.loop_mode = Animation.LOOP_LINEAR

## Darken every material of the model (wreck) or restore the original colors.
func apply_wreck(on: bool) -> void:
	if on and _mesh_mats.is_empty() and hull_mat != null:
		hull_mat.albedo_color = hull_mat.albedo_color.darkened(0.62)
		turret_mat.albedo_color = turret_mat.albedo_color.darkened(0.62)
		hull_dark_mat.albedo_color = hull_dark_mat.albedo_color.darkened(0.5)
		return
	if not on and _mesh_mats.is_empty() and hull_mat != null:
		var c: Dictionary = data["colors"]
		hull_mat.albedo_color = c["hull"]
		turret_mat.albedo_color = c["turret"]
		hull_dark_mat.albedo_color = c["hull_dark"]
		return
	for i in _mesh_mats.size():
		var dups: Array = _mesh_mats[i][1]
		var cols: Array = _mat_colors[i]
		for k in dups.size():
			var m := dups[k] as StandardMaterial3D
			if m == null:
				continue
			if on:
				m.albedo_color = (cols[k] as Color).darkened(0.62)
			else:
				m.albedo_color = cols[k]

func reset_turret() -> void:
	if _turret_node:
		_turret_node.transform = turret_rest
	if _gun_pivot:
		_gun_pivot.transform = gun_rest

func _find_suffix(n: Node, suffix: String) -> Node:
	if String(n.name).ends_with(suffix):
		return n
	for c in n.get_children():
		var r := _find_suffix(c, suffix)
		if r:
			return r
	return null

func _find_class(n: Node, klass: String) -> Node:
	if n.get_class() == klass:
		return n
	for c in n.get_children():
		var r := _find_class(c, klass)
		if r:
			return r
	return null

func _all_meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_meshes(c))
	return out

## Transform of `node` relative to `stop`, walking up the parent chain.
func _rel(node: Node3D, stop: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node3D = node
	while n != null and n != stop:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t

func _make_materials() -> void:
	var c: Dictionary = data["colors"]
	hull_mat = make_mat(c["hull"])
	hull_dark_mat = make_mat(c["hull_dark"], 0.85, 0.08)
	turret_mat = make_mat(c["turret"])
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
	skirt_mat = make_mat(c["hull"].darkened(0.08), 0.82, 0.1)
	if style == "t34":
		camo_g_mat = skirt_mat
		camo_b_mat = skirt_mat
	else:
		camo_g_mat = make_mat(Color(0.33, 0.38, 0.26), 0.8, 0.1)
		camo_b_mat = make_mat(Color(0.42, 0.31, 0.20), 0.8, 0.1)

# ------------------------------------------------------ geometry batching ---

func _add(parent: Node3D, mat: Material, kind: String, t: Transform3D) -> void:
	if not _pend.has(parent):
		_pend[parent] = {}
	if not _pend[parent].has(mat):
		_pend[parent][mat] = {"box": [], "cyl": [], "sph": []}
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

func _psph(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	_add(parent, mat, "sph", Transform3D(Basis.from_scale(size), pos))

func _flush_batches() -> void:
	for parent in _pend:
		var per_mat: Dictionary = _pend[parent]
		for mat in per_mat:
			for kind in ["box", "cyl", "sph"]:
				var list: Array = per_mat[mat][kind]
				if list.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = _unit_box if kind == "box" else (_unit_cyl if kind == "cyl" else _unit_sph)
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

## Tapered tube (turret shell): unique CylinderMesh, axis along Z, front at +Z.
## y_squash flattens the cross-section vertically (turrets are wider than tall).
func _turret_shell(parent: Node3D, pos: Vector3, r_front: float, r_rear: float, length: float, sides: int, squash: float, mat: Material, spin := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_front
	cm.bottom_radius = r_rear
	cm.height = length
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	mi.position = pos
	mi.scale = Vector3(1.0, 1.0, squash)
	if spin != 0.0:
		mi.rotate_object_local(Vector3(0, 1, 0), spin)
	parent.add_child(mi)
	return mi

# -------------------------------------------------------------- Panther ----

func _panther_hull() -> void:
	var hull: Dictionary = data["hull"]
	var tw: float = data["track_width"]
	# Center tub + sponsons over the tracks.
	_pbox(self, Vector3(0, 1.00, 0), Vector3(1.95, 1.45, 6.4), Vector3.ZERO, hull_dark_mat)
	for sgn in [-1.0, 1.0]:
		_pbox(self, Vector3(sgn * 1.30, 1.44, 0), Vector3(0.90, 0.56, 6.4), Vector3.ZERO, hull_mat)
	# Full-width deck.
	_pbox(self, Vector3(0, 1.74, -0.15), Vector3(3.28, 0.08, 6.3), Vector3.ZERO, hull_mat)
	# Long 55-degree glacis down to the small nose plate, then lower front.
	_pbox(self, Vector3(0, 1.28, 2.90), Vector3(3.28, 1.42, 0.12), Vector3(55, 0, 0), hull_mat)
	_pbox(self, Vector3(0, 0.62, 3.28), Vector3(3.28, 0.52, 0.12), Vector3(10, 0, 0), hull_mat)
	_pbox(self, Vector3(0, 0.38, 3.36), Vector3(3.28, 0.34, 0.10), Vector3.ZERO, hull_dark_mat)
	# Rear plate with slight slope.
	_pbox(self, Vector3(0, 1.10, -3.30), Vector3(3.28, 1.24, 0.12), Vector3(25, 0, 0), hull_mat)
	# Glacis machine-gun ball cover + driver periscope wedge.
	_psph(self, Vector3(-0.55, 1.05, 3.30), Vector3(0.22, 0.18, 0.16), hull_dark_mat)
	_pbox(self, Vector3(0.55, 1.62, 2.42), Vector3(0.5, 0.06, 0.4), Vector3(55, 0, 0), hull_dark_mat)

func _panther_gear() -> void:
	var tw: float = data["track_width"]
	var L: float = data["hull"]["length"]
	for sgn: float in [-1.0, 1.0]:
		var tx := sgn * tw * 0.5
		# Interleaved Schachtellaufwerk: seven big overlapping wheels.
		for i in 7:
			var wz := 2.42 - float(i) * 0.78
			if i % 2 == 1:
				wz += 0.14
			_pcyl(self, Vector3(tx, 0.42, wz), 0.42, 0.23, rubber_mat)
			_pcyl(self, Vector3(tx, 0.42, wz), 0.30, 0.25, wheel_mat)
			_pcyl(self, Vector3(tx, 0.42, wz), 0.10, 0.27, hull_dark_mat)
		# Idler front, drive sprocket rear (rear-engine tank).
		_pcyl(self, Vector3(tx, 0.46, 2.85), 0.33, 0.20, rubber_mat)
		_pcyl(self, Vector3(tx, 0.46, 2.85), 0.20, 0.22, wheel_mat)
		var spr_z := -2.80
		_pcyl(self, Vector3(tx, 0.52, spr_z), 0.34, 0.20, wheel_mat)
		var teeth := PackedVector3Array()
		for k in 11:
			var a := TAU * float(k) / 11.0
			teeth.append(Vector3(0, cos(a) * 0.355, sin(a) * 0.355))
		var teeth_root := Node3D.new()
		var tpos := Vector3(tx, 0.52, spr_z)
		teeth_root.position = tpos
		add_child(teeth_root)
		_multi_boxes(teeth_root, Vector3(0.20, 0.05, 0.09), track_mat, teeth)
		_teeth_nodes.append(teeth_root)
		_teeth_pos.append(tpos)
		_teeth_ang.append(0.0)
		# Tracks: bottom run, top run, angled front/rear runs.
		var links := PackedVector3Array()
		var n_low := int(5.6 / 0.36)
		for i in n_low:
			links.append(Vector3(tx, 0.24, 2.6 - float(i) * 0.36))
		var n_top := int(4.9 / 0.36)
		for i in n_top:
			links.append(Vector3(tx, 0.90, 2.35 - float(i) * 0.36))
		_multi_boxes(self, Vector3(0.46, 0.05, 0.18), track_mat, links)
		_pbox(self, Vector3(tx, 0.62, 2.62), Vector3(0.46, 0.08, 0.62), Vector3(52, 0, 0), track_mat)
		_pbox(self, Vector3(tx, 0.64, -2.62), Vector3(0.46, 0.08, 0.55), Vector3(-55, 0, 0), track_mat)
		# Hanging Schuerzen side skirts in five segments.
		for i in 5:
			_pbox(self, Vector3(sgn * (tw * 0.5 + 0.30), 1.00, 2.30 - float(i) * 1.18), Vector3(0.02, 0.58, 1.10), Vector3.ZERO, skirt_mat)
		# Fenders over the tracks + mudflaps.
		_pbox(self, Vector3(sgn * 1.28, 0.94, 0), Vector3(0.80, 0.04, 6.2), Vector3.ZERO, hull_dark_mat)
		_pbox(self, Vector3(sgn * 1.28, 0.82, 3.22), Vector3(0.72, 0.34, 0.05), Vector3(28, 0, 0), hull_dark_mat)
		_pbox(self, Vector3(sgn * 1.28, 0.82, -3.22), Vector3(0.72, 0.34, 0.05), Vector3(-28, 0, 0), hull_dark_mat)

func _panther_details() -> void:
	var T := 1.78
	# Engine deck: two circular radiator fans + central grille.
	_pcyl(self, Vector3(-0.72, T + 0.02, -1.55), 0.42, 0.03, grille_mat, Vector3.UP)
	_pcyl(self, Vector3(0.72, T + 0.02, -1.55), 0.42, 0.03, grille_mat, Vector3.UP)
	_pbox(self, Vector3(0, T + 0.02, -2.55), Vector3(1.6, 0.03, 0.9), Vector3.ZERO, grille_mat)
	# Twin masked exhausts at the rear plate.
	for sgn in [-1.0, 1.0]:
		_pcyl(self, Vector3(sgn * 0.55, 1.30, -3.42), 0.10, 0.55, hull_dark_mat, Vector3.UP)
		_pbox(self, Vector3(sgn * 0.55, 1.42, -3.44), Vector3(0.34, 0.62, 0.10), Vector3(25, 0, 0), hull_dark_mat)
		_pcyl(self, Vector3(sgn * 0.55, 1.02, -3.48), 0.11, 0.08, accent_mat, Vector3(0, 1, 0))
	# Single headlight on the glacis + Notek lamp.
	_pcyl(self, Vector3(0.62, 1.62, 2.45), 0.10, 0.08, hull_dark_mat, Vector3.FORWARD)
	_pcyl(self, Vector3(0.62, 1.62, 2.52), 0.06, 0.02, lens_mat, Vector3.FORWARD)
	_pbox(self, Vector3(-0.70, 1.58, 2.35), Vector3(0.18, 0.10, 0.08), Vector3(55, 0, 0), hull_dark_mat)
	# Spare track links + jack on the glacis and deck.
	for i in 3:
		_pbox(self, Vector3(-0.35 + float(i) * 0.24, 1.60, 2.62), Vector3(0.20, 0.05, 0.5), Vector3(55, 0, 0), track_mat)
	_pbox(self, Vector3(-0.95, T + 0.10, -0.6), Vector3(0.12, 0.10, 1.1), Vector3.ZERO, accent_mat)
	_pbox(self, Vector3(0.95, T + 0.08, 0.4), Vector3(0.22, 0.12, 0.35), Vector3.ZERO, accent_mat)
	# Camo patches (hard-edged 1944 pattern) on hull sides and deck.
	for p in [
		[Vector3(-1.76, 1.44, 1.6), Vector3(0.02, 0.50, 1.5), Vector3(0, 0, 8)],
		[Vector3(1.76, 1.50, -1.2), Vector3(0.02, 0.44, 1.2), Vector3(0, 0, -12)],
		[Vector3(-1.76, 1.30, -2.2), Vector3(0.02, 0.55, 1.0), Vector3(0, 0, 14)],
		[Vector3(1.76, 1.30, 2.3), Vector3(0.02, 0.50, 1.1), Vector3(0, 0, -6)],
		[Vector3(-0.4, T + 0.045, -0.7), Vector3(1.0, 0.02, 0.8), Vector3.ZERO],
		[Vector3(0.6, T + 0.045, 1.4), Vector3(0.9, 0.02, 0.7), Vector3.ZERO],
	]:
		_pbox(self, p[0], p[1], p[2], camo_g_mat)
	for p in [
		[Vector3(-1.76, 1.55, -0.4), Vector3(0.02, 0.30, 0.9), Vector3(0, 0, 20)],
		[Vector3(1.76, 1.60, 1.0), Vector3(0.02, 0.26, 0.8), Vector3(0, 0, -18)],
		[Vector3(0.3, T + 0.045, -2.2), Vector3(1.2, 0.02, 0.6), Vector3.ZERO],
	]:
		_pbox(self, p[0], p[1], p[2], camo_b_mat)

func _panther_turret() -> Node3D:
	var tur := Node3D.new()
	tur.name = "Turret"
	tur.position = turret_pivot
	add_child(tur)
	_turret_node = tur
	# Conical turret shell (narrower to the rear), flattened vertically.
	_turret_shell(tur, Vector3(0, 0.52, -0.02), 1.04, 0.84, 2.25, 16, 0.46, turret_mat)
	# Turret ring.
	_pcyl(tur, Vector3(0, 0.03, -0.02), 1.10, 0.10, hull_dark_mat, Vector3.UP)
	# Saukopf (cast pig-shaped) mantlet.
	_psph(tur, Vector3(0, 0.34, 1.06), Vector3(0.84, 0.56, 0.66), turret_mat)
	# Cupola with ring of vision slits and hatch.
	_pcyl(tur, Vector3(-0.48, 1.00, -0.62), 0.30, 0.24, turret_mat, Vector3.UP)
	_pcyl(tur, Vector3(-0.48, 1.13, -0.62), 0.33, 0.05, turret_mat, Vector3.UP)
	_pcyl(tur, Vector3(-0.48, 1.16, -0.62), 0.26, 0.03, dark_slit_mat(), Vector3.UP)
	for k in 6:
		var a := TAU * float(k) / 6.0
		var px := -0.48 + cos(a) * 0.30
		var pz := -0.62 + sin(a) * 0.30
		_pbox(tur, Vector3(px, 1.05, pz), Vector3(0.09, 0.06, 0.03), Vector3(0, rad_to_deg(-a) + 90.0, 0), slit_mat)
	# Loader's round hatch + ventilator dome.
	_pcyl(tur, Vector3(0.42, 0.98, -0.55), 0.24, 0.04, hull_dark_mat, Vector3.UP)
	_psph(tur, Vector3(0.38, 0.98, 0.35), Vector3(0.26, 0.15, 0.26), hull_dark_mat)
	# Rear stowage bin + pistol ports.
	_pbox(tur, Vector3(0, 0.42, -1.32), Vector3(1.10, 0.44, 0.42), Vector3.ZERO, turret_mat)
	_pbox(tur, Vector3(0, 0.42, -1.52), Vector3(1.00, 0.30, 0.06), Vector3.ZERO, hull_dark_mat)
	for sgn in [-1.0, 1.0]:
		_pbox(tur, Vector3(sgn * 1.00, 0.55, 0.15), Vector3(0.05, 0.16, 0.24), Vector3.ZERO, hull_dark_mat)
	# Antenna base.
	_pcyl(tur, Vector3(-0.85, 0.96, 0.55), 0.03, 0.10, hull_dark_mat, Vector3.UP)
	# Turret camo patches.
	for p in [
		[Vector3(-0.98, 0.62, 0.35), Vector3(0.03, 0.40, 0.75), Vector3(0, 0, 0)],
		[Vector3(0.98, 0.55, -0.35), Vector3(0.03, 0.34, 0.65), Vector3(0, 0, 0)],
		[Vector3(0.30, 0.98, 0.55), Vector3(0.60, 0.03, 0.45), Vector3.ZERO],
		[Vector3(-0.45, 0.98, -0.10), Vector3(0.55, 0.03, 0.40), Vector3.ZERO],
	]:
		_pbox(tur, p[0], p[1], p[2], camo_g_mat)
	_pbox(tur, Vector3(-0.90, 0.75, -0.55), Vector3(0.03, 0.30, 0.55), Vector3.ZERO, camo_b_mat)
	_pbox(tur, Vector3(0.55, 0.95, -0.85), Vector3(0.45, 0.03, 0.35), Vector3.ZERO, camo_b_mat)
	_build_gun(Vector3(0, 0.34, 1.00), 0.0)
	return tur

func dark_slit_mat() -> StandardMaterial3D:
	return slit_mat

# --------------------------------------------------------------- T-34 ------

func _t34_hull() -> void:
	var tw: float = data["track_width"]
	# Center tub + sponsons.
	_pbox(self, Vector3(0, 0.98, 0), Vector3(2.15, 1.35, 5.9), Vector3.ZERO, hull_dark_mat)
	for sgn in [-1.0, 1.0]:
		_pbox(self, Vector3(sgn * 1.22, 1.38, 0), Vector3(0.85, 0.52, 5.9), Vector3.ZERO, hull_mat)
	# Full-width deck.
	_pbox(self, Vector3(0, 1.66, -0.1), Vector3(3.0, 0.08, 5.9), Vector3.ZERO, hull_mat)
	# Single 60-degree glacis with driver hatch and bow MG ball.
	_pbox(self, Vector3(0, 1.14, 2.62), Vector3(3.0, 1.55, 0.12), Vector3(60, 0, 0), hull_mat)
	_pbox(self, Vector3(0, 0.42, 3.10), Vector3(3.0, 0.55, 0.12), Vector3(12, 0, 0), hull_mat)
	_pbox(self, Vector3(-0.72, 1.32, 2.45), Vector3(0.55, 0.06, 0.5), Vector3(60, 0, 0), hull_dark_mat)
	_psph(self, Vector3(0.65, 1.05, 2.95), Vector3(0.24, 0.20, 0.18), hull_dark_mat)
	# Sloped rear plate.
	_pbox(self, Vector3(0, 1.02, -3.02), Vector3(3.0, 1.30, 0.12), Vector3(45, 0, 0), hull_mat)

func _t34_gear() -> void:
	var tw: float = data["track_width"]
	for sgn: float in [-1.0, 1.0]:
		var tx := sgn * tw * 0.5
		# Five big road wheels.
		for i in 5:
			var wz := 1.95 - float(i) * 0.95
			_pcyl(self, Vector3(tx, 0.46, wz), 0.46, 0.22, rubber_mat)
			_pcyl(self, Vector3(tx, 0.46, wz), 0.36, 0.24, wheel_mat)
			_pcyl(self, Vector3(tx, 0.46, wz), 0.22, 0.26, hull_dark_mat)
			_pcyl(self, Vector3(tx, 0.46, wz), 0.08, 0.28, rubber_mat)
		# Raised idler front, sprocket rear.
		_pcyl(self, Vector3(tx, 0.58, 2.62), 0.30, 0.18, rubber_mat)
		_pcyl(self, Vector3(tx, 0.58, 2.62), 0.18, 0.20, wheel_mat)
		var spr_z := -2.55
		_pcyl(self, Vector3(tx, 0.58, spr_z), 0.31, 0.18, wheel_mat)
		var teeth := PackedVector3Array()
		for k in 10:
			var a := TAU * float(k) / 10.0
			teeth.append(Vector3(0, cos(a) * 0.325, sin(a) * 0.325))
		var teeth_root := Node3D.new()
		var tpos := Vector3(tx, 0.58, spr_z)
		teeth_root.position = tpos
		add_child(teeth_root)
		_multi_boxes(teeth_root, Vector3(0.20, 0.05, 0.09), track_mat, teeth)
		_teeth_nodes.append(teeth_root)
		_teeth_pos.append(tpos)
		_teeth_ang.append(0.0)
		# Tracks: bottom run, top run (rides on wheels, no return rollers).
		var links := PackedVector3Array()
		var n_low := int(5.2 / 0.36)
		for i in n_low:
			links.append(Vector3(tx, 0.24, 2.45 - float(i) * 0.36))
		var n_top := int(4.4 / 0.36)
		for i in n_top:
			links.append(Vector3(tx, 0.96, 2.15 - float(i) * 0.36))
		_multi_boxes(self, Vector3(0.46, 0.05, 0.18), track_mat, links)
		_pbox(self, Vector3(tx, 0.66, 2.55), Vector3(0.46, 0.08, 0.70), Vector3(58, 0, 0), track_mat)
		_pbox(self, Vector3(tx, 0.66, -2.48), Vector3(0.46, 0.08, 0.62), Vector3(-58, 0, 0), track_mat)
		# Fenders + mudflaps.
		_pbox(self, Vector3(sgn * 1.22, 0.94, 0), Vector3(0.80, 0.04, 5.7), Vector3.ZERO, hull_dark_mat)
		_pbox(self, Vector3(sgn * 1.22, 0.80, 3.05), Vector3(0.72, 0.30, 0.05), Vector3(30, 0, 0), hull_dark_mat)
		_pbox(self, Vector3(sgn * 1.22, 0.80, -3.0), Vector3(0.72, 0.30, 0.05), Vector3(-30, 0, 0), hull_dark_mat)

func _t34_details() -> void:
	var T := 1.70
	# Two-piece engine deck hatches + mushroom vents.
	for sgn in [-1.0, 1.0]:
		_pbox(self, Vector3(sgn * 0.62, T + 0.03, -1.55), Vector3(0.95, 0.05, 0.95), Vector3.ZERO, hull_dark_mat)
		_pcyl(self, Vector3(sgn * 0.95, T + 0.05, -0.45), 0.14, 0.10, hull_dark_mat, Vector3.UP)
		_psph(self, Vector3(sgn * 0.95, T + 0.10, -0.45), Vector3(0.28, 0.16, 0.28), hull_dark_mat)
	# Rear external cylindrical fuel tanks.
	for sgn in [-1.0, 1.0]:
		_pcyl(self, Vector3(sgn * 1.42, 1.22, -2.30), 0.24, 1.15, accent_mat, Vector3.FORWARD)
		_pcyl(self, Vector3(sgn * 1.42, 1.22, -2.88), 0.25, 0.05, hull_dark_mat, Vector3.FORWARD)
		_pbox(self, Vector3(sgn * 1.42, 1.22, -1.68), Vector3(0.06, 0.30, 0.06), Vector3.ZERO, hull_dark_mat)
	# Headlight + horn on the glacis.
	_pcyl(self, Vector3(-0.95, 1.55, 2.30), 0.10, 0.08, hull_dark_mat, Vector3.FORWARD)
	_pcyl(self, Vector3(-0.95, 1.55, 2.37), 0.06, 0.02, lens_mat, Vector3.FORWARD)
	_psph(self, Vector3(0.95, 1.58, 2.25), Vector3(0.16, 0.14, 0.14), hull_dark_mat)
	# Spare track links on the glacis, tow hooks front.
	for i in 3:
		_pbox(self, Vector3(0.3 + float(i) * 0.24, 1.52, 2.55), Vector3(0.20, 0.05, 0.5), Vector3(60, 0, 0), track_mat)
	for sgn in [-1.0, 1.0]:
		_pbox(self, Vector3(sgn * 0.85, 0.60, 3.20), Vector3(0.14, 0.12, 0.16), Vector3.ZERO, accent_mat)
	# Exhausts on the lower rear.
	for sgn in [-1.0, 1.0]:
		_pbox(self, Vector3(sgn * 0.55, 0.55, -3.16), Vector3(0.30, 0.22, 0.10), Vector3.ZERO, hull_dark_mat)

func _t34_turret() -> Node3D:
	var tur := Node3D.new()
	tur.name = "Turret"
	tur.position = turret_pivot
	add_child(tur)
	_turret_node = tur
	# Hexagonal cast turret, wider at the rear with the characteristic overhang.
	_turret_shell(tur, Vector3(0, 0.50, -0.12), 0.94, 1.14, 2.05, 6, 0.44, turret_mat, PI / 6.0)
	_pcyl(tur, Vector3(0, 0.03, -0.12), 1.18, 0.10, hull_dark_mat, Vector3.UP)
	# Rounded cylindrical mantlet.
	_pcyl(tur, Vector3(0, 0.32, 0.98), 0.40, 0.45, turret_mat, Vector3.FORWARD)
	_pcyl(tur, Vector3(0, 0.32, 1.16), 0.30, 0.10, hull_dark_mat, Vector3.FORWARD)
	# Commander's cupola with hatch, loader's two-piece hatch lids.
	_pcyl(tur, Vector3(-0.42, 0.94, -0.60), 0.29, 0.22, turret_mat, Vector3.UP)
	_pcyl(tur, Vector3(-0.42, 1.06, -0.60), 0.32, 0.04, turret_mat, Vector3.UP)
	_psph(tur, Vector3(-0.42, 1.08, -0.60), Vector3(0.20, 0.12, 0.20), hull_dark_mat)
	for k in 5:
		var a := TAU * float(k) / 5.0
		var px := -0.42 + cos(a) * 0.29
		var pz := -0.60 + sin(a) * 0.29
		_pbox(tur, Vector3(px, 0.98, pz), Vector3(0.09, 0.05, 0.03), Vector3(0, rad_to_deg(-a) + 90.0, 0), slit_mat)
	_pcyl(tur, Vector3(0.40, 0.90, -0.55), 0.25, 0.03, hull_dark_mat, Vector3.UP)
	_pcyl(tur, Vector3(0.40, 0.92, -0.12), 0.25, 0.03, hull_dark_mat, Vector3.UP)
	# Ventilator dome, rear MG port, pistol ports.
	_psph(tur, Vector3(0.42, 0.90, 0.45), Vector3(0.24, 0.14, 0.24), hull_dark_mat)
	_pbox(tur, Vector3(0, 0.35, -1.20), Vector3(0.30, 0.24, 0.10), Vector3.ZERO, hull_dark_mat)
	for sgn in [-1.0, 1.0]:
		_pbox(tur, Vector3(sgn * 0.95, 0.50, 0.30), Vector3(0.05, 0.15, 0.22), Vector3.ZERO, hull_dark_mat)
	_build_gun(Vector3(0, 0.32, 0.95), 0.0)
	return tur

# ------------------------------------------------------------------ gun ----

func _build_gun(base: Vector3, _unused: float) -> void:
	var gun := Node3D.new()
	gun.name = "GunPivot"
	_turret_node.add_child(gun)
	_gun_base = base
	gun.position = base
	var g: Dictionary = GameData.gun_entry(data["gun"])
	var bd: float = g["barrel_d"]
	var barrel_l: float = g["length"]
	_pbox(gun, Vector3(0, 0, 0.20), Vector3(0.55, 0.42, 0.55), Vector3.ZERO, hull_dark_mat)
	_pcyl(gun, Vector3(0, 0, 0.42), bd * 1.8, 0.45, barrel_mat, Vector3.FORWARD)
	var mid_a := 0.62
	var mid_b := barrel_l - 0.30
	var mid_len := mid_b - mid_a
	if mid_len > 0.02:
		_pcyl(gun, Vector3(0, 0, mid_a + mid_len * 0.5), bd * 1.05, mid_len, barrel_mat, Vector3.FORWARD)
	if style == "panther":
		# Double-baffle muzzle brake.
		_pcyl(gun, Vector3(0, 0, barrel_l - 0.22), bd * 1.6, 0.16, barrel_mat, Vector3.FORWARD)
		_pcyl(gun, Vector3(0, 0, barrel_l - 0.06), bd * 1.4, 0.10, barrel_mat, Vector3.FORWARD)
	else:
		_pcyl(gun, Vector3(0, 0, barrel_l - 0.10), bd * 1.35, 0.18, barrel_mat, Vector3.FORWARD)
		_pcyl(gun, Vector3(0, 0, barrel_l - 0.02), bd * 1.2, 0.08, hull_dark_mat, Vector3.FORWARD)
	# Coaxial machine gun.
	_pcyl(gun, Vector3(0.24, 0.04, 0.55), 0.035, 0.55, hull_dark_mat, Vector3.FORWARD)
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0, 0, barrel_l + g.get("muzzle_offset", 0.3))
	gun.add_child(_muzzle)
	_gun_pivot = gun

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

## GLB path: drive the imported skinned track animations. Fallback path:
## spin the visible sprocket teeth (wheels are smooth discs, not worth it).
## Drives the visual gear. `speed` is the hull speed; `speed_l`/`speed_r`
## the per-side track speeds (so pivot turns and a destroyed track read
## correctly). Defaults keep the old single-speed call working.
func spin_wheels(speed: float, dt: float, speed_l := INF, speed_r := INF) -> void:
	if speed_l == INF:
		speed_l = speed
	if speed_r == INF:
		speed_r = speed
	if _anim != null and _anim_fwd != "":
		if absf(speed) < 0.3:
			if _anim.is_playing():
				_anim.stop()
			return
		var clip := _anim_fwd if speed >= 0.0 else _anim_bwd
		if clip == "":
			clip = _anim_fwd
		if _anim.current_animation != clip:
			_anim.play(clip)
		_anim.speed_scale = clampf(absf(speed) / 2.2, 0.4, 2.5)
		return
	if not _track_mats.is_empty():
		_scroll_l = wrapf(_scroll_l + speed_l * dt, -64.0, 64.0)
		_scroll_r = wrapf(_scroll_r + speed_r * dt, -64.0, 64.0)
		for e in _track_mats:
			var m: StandardMaterial3D = e["mat"]
			var s: float = _scroll_l if e["side"] <= 0 else _scroll_r
			m.uv1_offset.x = s / 0.16
	for w in _wheels:
		var side_speed: float = speed_l if w["side"] <= 0 else speed_r
		w["ang"] += side_speed * dt / 0.34
		w["node"].transform = w["rest"] * Transform3D(Basis(Vector3(1, 0, 0), w["ang"]), Vector3.ZERO)
	var avg := (speed_l + speed_r) * 0.5
	if absf(avg) < 0.01:
		return
	for i in _teeth_nodes.size():
		_teeth_ang[i] += avg * dt / 0.42
		_teeth_nodes[i].transform = Transform3D(Basis(Vector3(1, 0, 0), _teeth_ang[i]), _teeth_pos[i])
