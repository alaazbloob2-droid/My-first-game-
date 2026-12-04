class_name Soldier
extends CharacterBody3D
## soldier.gd - one class for every fighter in the world:
##   CT_LOCAL  - you (mouse look, viewmodel, weapon logic)
##   CT_REMOTE - another human over the network (interpolated ghost)
##   CT_BOT    - AI soldier (steering, target selection, burst fire)
##
## Soldiers are rigged low-poly humanoids (hips, knees, shoulders, elbows,
## neck) animated procedurally: walk, sprint, crouch, slide, air, fire kick,
## reload dip and a death fall. Weapons are detailed built meshes shared by
## the first-person viewmodel and the world model.

enum { CT_LOCAL, CT_REMOTE, CT_BOT }

const EYE_H := 1.58
const EYE_CROUCH := 1.02
const WALK := 4.7
const SPRINT := 7.1
const CROUCH_SPD := 2.5
const ADS_SPD := 2.9
const JUMP_V := 7.4
const SLIDE_T := 0.85
const GRAV := 22.0

const TEAM_COLS := [Color(0.29, 0.38, 0.48), Color(0.51, 0.33, 0.26)]

var main = null
var pid: int = 0
var nick := "Soldier"
var team := 0
var control := CT_LOCAL
var wid := "ar"
var wid_sec := "pistol"
var cur_wid := "ar"
var wstats := {}
var showcase := false

var hp := 100.0
var alive := true
var kills := 0
var deaths := 0
var streak := 0
var grenades := 2
var ammo := {}
var reload_left := 0.0
var fire_cd := 0.0
var fire_held := false
var lmb_down := false
var rmb_down := false
var switch_t := 0.0
var spawn_shield := 0.0
var last_hit_from := Vector3.ZERO
var since_hit := 99.0

var yaw := 0.0
var pitch := 0.0
var rec_p := 0.0
var rec_y := 0.0
var crouch_amt := 0.0
var want_crouch := false
var sprinting := false
var ads := 0.0
var slide_t := 0.0
var bob_t := 0.0
var step_acc := 0.0
var air_time := 0.0
var breath_t := 0.0
var fire_anim := 0.0

var ai_target = null
var ai_tick := 0.0
var ai_goal := Vector3.ZERO
var ai_goal_t := 0.0
var ai_strafe := 0.0
var ai_gren_cd := 4.0
var ai_strafe_t := 0.0
var ai_burst := 0
var ai_pause := 0.0
var ai_reaction := 0.0
var ai_crouch_t := 0.0
var rng := RandomNumberGenerator.new()

var head_p: Node3D
var cam: Camera3D
var model: Node3D
var j_hips: Node3D
var j_torso: Node3D
var j_head: Node3D
var j_sh_l: Node3D
var j_el_l: Node3D
var j_sh_r: Node3D
var j_el_r: Node3D
var j_hip_l: Node3D
var j_knee_l: Node3D
var j_hip_r: Node3D
var j_knee_r: Node3D
var j_gun: Node3D
var gun_muzzle: Node3D
var gun_eject: Node3D
var vm_root: Node3D
var vm_gun: Node3D
var vm_muzzle: Node3D
var vm_eject: Node3D
var vm_arm_r: Node3D
var vm_arm_l: Node3D
var flash_mesh: MeshInstance3D
var flash_light: OmniLight3D
var flash_t := 0.0
var tag: Label3D
var col: CollisionShape3D
var cap: CapsuleShape3D

var dead_t := 0.0
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_flags := 0
var vm_kick := 0.0
var sway := Vector2.ZERO
var vm_spec := {}

# ------------------------------------------------------------------ setup

func setup(m, cfg: Dictionary) -> void:
	main = m
	pid = int(cfg.get("pid", 0))
	nick = str(cfg.get("nick", "Soldier"))
	team = int(cfg.get("team", 0))
	control = int(cfg.get("control", CT_LOCAL))
	wid = str(cfg.get("wid", "ar"))
	wid_sec = str(cfg.get("sec", "pistol"))
	cur_wid = wid
	wstats = Settings.weapon_stats(cur_wid)
	rng.seed = hash(str(pid)) & 0x7fffffff

	name = "S_%d" % pid
	collision_layer = 2
	collision_mask = 1
	cap = CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.7
	col = CollisionShape3D.new()
	col.shape = cap
	add_child(col)

	head_p = Node3D.new()
	head_p.position = Vector3(0, EYE_H, 0)
	add_child(head_p)
	if control == CT_LOCAL:
		cam = Camera3D.new()
		cam.fov = float(Settings.getv("fov"))
		cam.near = 0.04
		cam.far = 900.0
		cam.current = true
		head_p.add_child(cam)
		_make_vm()

	_build_model()
	_refill_all()
	net_pos = global_position

func _refill_all() -> void:
	ammo = {}
	for w in [wid, wid_sec]:
		var d: Dictionary = Settings.weapon_stats(w)
		ammo[w] = {"mag": int(d["mag"]), "res": int(d["reserve"])}
	grenades = 2

func is_local() -> bool:
	return control == CT_LOCAL

func _is_ghost() -> bool:
	if control == CT_REMOTE:
		return true
	return control == CT_BOT and main != null and main.online and not main.is_host

# ------------------------------------------------------------------ materials

var _mats: Dictionary = {}

func _mat(key: String, c: Color, rough: float = 0.9, metal: float = 0.0) -> StandardMaterial3D:
	var k := "%s_%s_%d_%d" % [key, c.to_html(), int(rough * 10), int(metal * 10)]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mats[k] = m
	return m

func _tmat(key: String, tex: String, tint: Color, rough: float = 0.95, uv: float = 3.0) -> StandardMaterial3D:
	var k := "T%s_%s_%s_%.2f" % [key, tex, tint.to_html(), uv]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	var ap := "res://assets/textures/%s_albedo.png" % tex
	if ResourceLoader.exists(ap):
		m.albedo_texture = load(ap)
		var np := "res://assets/textures/%s_normal.png" % tex
		if ResourceLoader.exists(np):
			m.normal_enabled = true
			m.normal_texture = load(np)
			m.normal_scale = 0.5
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(uv, uv, uv)
	m.albedo_color = tint
	m.roughness = rough
	_mats[k] = m
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _team_color() -> Color:
	if Data.MODES[str(main.mode_id)]["teams"]:
		return TEAM_COLS[clampi(team, 0, 1)]
	return Color().from_hsv(fmod(float(absi(pid) % 97) / 97.0, 1.0), 0.45, 0.55)

# ------------------------------------------------------------------ weapon meshes

# per-weapon attachment mount points (rail y, optic anchor, grip, mag, stock)
const ATT_GEO := {
	"ar": {"rail_y": 0.048, "opt_z": -0.10, "grip": Vector3(0, -0.078, -0.30), "mag_ext": Vector3(0, -0.265, -0.075), "stock_top": Vector3(0, 0.048, 0.30)},
	"smg": {"rail_y": 0.045, "opt_z": -0.05, "grip": Vector3(0, -0.062, -0.14), "mag_ext": Vector3(0, -0.245, 0.0), "stock_top": Vector3(0, 0.040, 0.22)},
	"shot": {"rail_y": 0.042, "opt_z": 0.02, "grip": Vector3(0, -0.055, -0.30), "mag_ext": Vector3(0, 0, 0), "stock_top": Vector3(0, 0.030, 0.36)},
	"sniper": {"rail_y": 0.050, "opt_z": -0.06, "grip": Vector3(0, 0, 0), "mag_ext": Vector3(0, -0.115, -0.10), "stock_top": Vector3(0, 0.040, 0.36)},
	"lmg": {"rail_y": 0.055, "opt_z": -0.10, "grip": Vector3(0, -0.068, -0.26), "mag_ext": Vector3(0, -0.155, 0.02), "stock_top": Vector3(0, 0.048, 0.32)},
	"pistol": {"rail_y": 0.042, "opt_z": -0.01, "grip": Vector3(0, 0, 0), "mag_ext": Vector3(0, -0.155, 0.0), "stock_top": Vector3(0, 0, 0)},
}

func _add_attachments(root: Node3D, out: Dictionary, w: String, metal: Material, poly: Material, lensm: Material) -> void:
	var g: Dictionary = ATT_GEO[w]
	var atts := Settings.default_atts(w)
	var barrel_end: Vector3 = out["muzzle"]
	# optic
	var optic: String = str(atts["optic"])
	var opt_y := float(g["rail_y"])
	if optic == "red_dot":
		_box(root, Vector3(0.02, 0.028, 0.05), Vector3(0, opt_y + 0.006, float(g["opt_z"])), metal)
		var cy := opt_y + 0.036
		_box(root, Vector3(0.008, 0.034, 0.038), Vector3(-0.019, cy, float(g["opt_z"])), metal)
		_box(root, Vector3(0.008, 0.034, 0.038), Vector3(0.019, cy, float(g["opt_z"])), metal)
		_box(root, Vector3(0.03, 0.008, 0.038), Vector3(0, cy + 0.017, float(g["opt_z"])), metal)
		_box(root, Vector3(0.03, 0.008, 0.038), Vector3(0, cy - 0.017, float(g["opt_z"])), metal)
		var dot := _box(root, Vector3(0.006, 0.006, 0.002), Vector3(0, cy, float(g["opt_z"]) + 0.021), metal)
		dot.material_override = _dot_mat()
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out["ads_pos"] = Vector3(0, -cy, out["ads_pos"].z)
	elif optic == "acog":
		_box(root, Vector3(0.02, 0.034, 0.05), Vector3(0, opt_y + 0.009, float(g["opt_z"])), metal)
		var ay := opt_y + 0.052
		_cyl(root, 0.022, 0.15, Vector3(0, ay, float(g["opt_z"]) + 0.01), metal, Vector3(1.5708, 0, 0))
		_cyl(root, 0.027, 0.035, Vector3(0, ay, float(g["opt_z"]) - 0.066), metal, Vector3(1.5708, 0, 0))
		var gl := _cyl(root, 0.019, 0.008, Vector3(0, ay, float(g["opt_z"]) + 0.085), metal, Vector3(1.5708, 0, 0))
		gl.material_override = lensm
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cyl(root, 0.01, 0.02, Vector3(0, ay + 0.026, float(g["opt_z"])), metal)
		_box(root, Vector3(0.024, 0.02, 0.04), Vector3(0.024, ay, float(g["opt_z"]) + 0.03), metal)
		out["ads_pos"] = Vector3(0, -ay + 0.012, out["ads_pos"].z)
	elif optic == "sniper_scope":
		_box(root, Vector3(0.02, 0.04, 0.03), Vector3(0, opt_y + 0.012, float(g["opt_z"]) - 0.05), metal)
		_box(root, Vector3(0.02, 0.04, 0.03), Vector3(0, opt_y + 0.012, float(g["opt_z"]) + 0.05), metal)
		var sy := opt_y + 0.045
		_cyl(root, 0.028, 0.30, Vector3(0, sy, float(g["opt_z"])), metal, Vector3(1.5708, 0, 0))
		_cyl(root, 0.036, 0.07, Vector3(0, sy, float(g["opt_z"]) - 0.14), metal, Vector3(1.5708, 0, 0))
		var sl := _cyl(root, 0.031, 0.012, Vector3(0, sy, float(g["opt_z"]) - 0.178), lensm, Vector3(1.5708, 0, 0))
		sl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cyl(root, 0.026, 0.05, Vector3(0, sy, float(g["opt_z"]) + 0.15), metal, Vector3(1.5708, 0, 0))
		_cyl(root, 0.012, 0.02, Vector3(0, sy + 0.03, float(g["opt_z"]) + 0.03), metal)
		_cyl(root, 0.012, 0.02, Vector3(0.03, sy, float(g["opt_z"]) + 0.03), metal, Vector3(0, 0, 1.5708))
		out["ads_pos"] = Vector3(0, -sy, out["ads_pos"].z)
	else:
		if w != "pistol":
			_box(root, Vector3(0.012, 0.045, 0.012), Vector3(0, float(g["rail_y"]) + 0.005, float(g["opt_z"]) - 0.22), metal)
			_box(root, Vector3(0.04, 0.03, 0.035), Vector3(0, float(g["rail_y"]) + 0.005, float(g["opt_z"]) + 0.10), metal)
	# muzzle device
	var muz: String = str(atts["muzzle"])
	if muz == "comp":
		_box(root, Vector3(0.03, 0.042, 0.07), Vector3(barrel_end + Vector3(0, 0, -0.02)), metal)
		_box(root, Vector3(0.034, 0.006, 0.05), Vector3(barrel_end + Vector3(0, 0.012, -0.02)), poly)
		out["muzzle"] = barrel_end + Vector3(0, 0, -0.05)
	elif muz == "suppressor":
		_cyl(root, 0.021, 0.17, barrel_end + Vector3(0, 0, -0.07), metal, Vector3(1.5708, 0, 0))
		_cyl(root, 0.023, 0.02, barrel_end + Vector3(0, 0, -0.155), metal, Vector3(1.5708, 0, 0))
		out["muzzle"] = barrel_end + Vector3(0, 0, -0.165)
	# grip
	var grp: String = str(atts["grip"])
	if grp == "vert_grip":
		_box(root, Vector3(0.024, 0.08, 0.032), g["grip"], poly)
		_box(root, Vector3(0.028, 0.012, 0.036), g["grip"] + Vector3(0, 0.04, 0), poly)
	elif grp == "ranger":
		_box(root, Vector3(0.026, 0.07, 0.05), g["grip"] + Vector3(0, -0.005, 0.01), poly, Vector3(0.55, 0, 0))
	# magazine
	if str(atts["mag"]) == "ext" and w != "shot":
		_box(root, Vector3(0.044, 0.05, 0.058), g["mag_ext"], poly)
	# stock
	if str(atts["stock"]) == "heavy" and w != "pistol":
		_box(root, Vector3(0.048, 0.026, 0.14), g["stock_top"], poly)

func _dot_mat() -> StandardMaterial3D:
	var k := "reddot"
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.15, 0.1)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.12, 0.08)
	m.emission_energy_multiplier = 2.2
	_mats[k] = m
	return m

func _add_details(root: Node3D, w: String, metal: Material, poly: Material) -> void:
	# trigger + guard + ejection port + mag release on every gun
	var tz := -0.03 if w != "shot" else 0.0
	var ty := -0.065 if w != "pistol" else -0.052
	_box(root, Vector3(0.006, 0.022, 0.008), Vector3(0, ty + 0.006, tz + 0.02), metal)
	_box(root, Vector3(0.008, 0.006, 0.055), Vector3(0, ty - 0.018, tz + 0.015), metal)
	_box(root, Vector3(0.008, 0.03, 0.006), Vector3(0, ty - 0.004, tz - 0.012), metal)
	if w != "pistol":
		var dark := _mat("port", Color(0.06, 0.06, 0.065), 0.5, 0.6)
		_box(root, Vector3(0.004, 0.026, 0.06), Vector3(0.028, 0.012, 0.04), dark)
		_box(root, Vector3(0.012, 0.014, 0.02), Vector3(0.026, -0.01, 0.075), metal)

func _build_weapon(w: String) -> Dictionary:
	var root := Node3D.new()
	var metal := _mat("gun", Color(0.16, 0.17, 0.18), 0.45, 0.75)
	var poly := _mat("poly", Color(0.13, 0.14, 0.14), 0.8, 0.0)
	var wood := _mat("wood", Color(0.30, 0.21, 0.13), 0.75, 0.0)
	var brassm := _mat("brass", Color(0.85, 0.68, 0.3), 0.35, 0.9)
	var lensm := _mat("lens", Color(0.15, 0.22, 0.3), 0.15, 0.4)
	lensm.emission_enabled = true
	lensm.emission = Color(0.1, 0.18, 0.25)
	lensm.emission_energy_multiplier = 0.4
	var out := {"root": root, "muzzle": Vector3(0, 0, -0.5), "eject": Vector3(0.05, 0.03, 0.0), "ads_pos": Vector3(0, -0.075, -0.30), "hip_pos": Vector3(0.24, -0.23, -0.48)}
	match w:
		"ar":
			_box(root, Vector3(0.055, 0.085, 0.30), Vector3(0, 0, 0.05), metal)          # upper
			_box(root, Vector3(0.05, 0.07, 0.24), Vector3(0, -0.045, 0.0), poly)         # lower
			_box(root, Vector3(0.045, 0.05, 0.34), Vector3(0, 0.0, -0.30), poly)         # handguard
			for i in 5:
				_box(root, Vector3(0.05, 0.012, 0.02), Vector3(0, 0.028, -0.2 - i * 0.055), metal)
			_cyl(root, 0.012, 0.24, Vector3(0, 0.008, -0.55), metal, Vector3(1.5708, 0, 0))
			_box(root, Vector3(0.03, 0.045, 0.06), Vector3(0, 0.008, -0.66), metal)      # muzzle brake
			# curved mag (two boxes)
			_box(root, Vector3(0.04, 0.13, 0.06), Vector3(0, -0.13, -0.02), poly, Vector3(0.25, 0, 0))
			_box(root, Vector3(0.038, 0.07, 0.055), Vector3(0, -0.215, -0.055), poly, Vector3(0.55, 0, 0))
			_box(root, Vector3(0.035, 0.10, 0.05), Vector3(0, -0.10, 0.12), poly, Vector3(-0.25, 0, 0))  # grip
			_box(root, Vector3(0.045, 0.075, 0.22), Vector3(0, -0.01, 0.28), poly)       # stock
			_box(root, Vector3(0.05, 0.11, 0.03), Vector3(0, -0.02, 0.40), poly)         # buttpad
			_box(root, Vector3(0.012, 0.045, 0.012), Vector3(0, 0.062, -0.42), metal)    # front post
			_box(root, Vector3(0.04, 0.03, 0.035), Vector3(0, 0.062, 0.02), metal)       # rear sight
			_box(root, Vector3(0.02, 0.02, 0.07), Vector3(0, 0.055, 0.18), metal)        # charging handle
			out["muzzle"] = Vector3(0, 0.008, -0.70)
			out["ads_pos"] = Vector3(0, -0.062, -0.30)
		"smg":
			_box(root, Vector3(0.05, 0.08, 0.26), Vector3(0, 0, 0.0), poly)
			_cyl(root, 0.014, 0.18, Vector3(0, 0.012, -0.20), metal, Vector3(1.5708, 0, 0))
			_box(root, Vector3(0.028, 0.035, 0.05), Vector3(0, 0.012, -0.31), metal)
			_box(root, Vector3(0.038, 0.20, 0.06), Vector3(0, -0.13, 0.0), poly, Vector3(0.12, 0, 0))
			_box(root, Vector3(0.032, 0.09, 0.045), Vector3(0, -0.09, 0.11), poly, Vector3(-0.2, 0, 0))
			_box(root, Vector3(0.035, 0.05, 0.14), Vector3(0, 0.01, 0.20), metal)        # folding stock
			_box(root, Vector3(0.012, 0.04, 0.012), Vector3(0, 0.055, -0.12), metal)
			_box(root, Vector3(0.035, 0.025, 0.03), Vector3(0, 0.055, 0.03), metal)
			out["muzzle"] = Vector3(0, 0.012, -0.34)
			out["ads_pos"] = Vector3(0, -0.055, -0.26)
		"shot":
			_box(root, Vector3(0.055, 0.075, 0.34), Vector3(0, 0, 0.08), metal)
			_cyl(root, 0.017, 0.5, Vector3(0, 0.018, -0.35), metal, Vector3(1.5708, 0, 0))
			_cyl(root, 0.014, 0.44, Vector3(0, -0.022, -0.32), metal, Vector3(1.5708, 0, 0))
			_box(root, Vector3(0.05, 0.05, 0.16), Vector3(0, -0.02, -0.30), wood)        # pump
			_box(root, Vector3(0.05, 0.10, 0.24), Vector3(0, -0.03, 0.32), wood)         # stock
			_box(root, Vector3(0.05, 0.12, 0.055), Vector3(0, -0.09, 0.17), wood)        # grip
			_box(root, Vector3(0.01, 0.03, 0.01), Vector3(0, 0.055, -0.5), metal)
			out["muzzle"] = Vector3(0, 0.018, -0.62)
			out["ads_pos"] = Vector3(0, -0.055, -0.30)
		"sniper":
			_box(root, Vector3(0.05, 0.075, 0.40), Vector3(0, 0, 0.10), poly)
			_cyl(root, 0.014, 0.62, Vector3(0, 0.01, -0.55), metal, Vector3(1.5708, 0, 0))
			_cyl(root, 0.02, 0.09, Vector3(0, 0.01, -0.87), metal, Vector3(1.5708, 0, 0))  # brake
			for i in 4:
				_box(root, Vector3(0.055, 0.012, 0.02), Vector3(0, 0.042, -0.28 - i * 0.07), metal)
			_box(root, Vector3(0.014, 0.014, 0.07), Vector3(0.04, 0.02, 0.12), metal)    # bolt
			_box(root, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.09, 0.13), poly)         # grip
			_box(root, Vector3(0.045, 0.09, 0.26), Vector3(0, -0.015, 0.34), poly)       # stock
			_box(root, Vector3(0.05, 0.12, 0.03), Vector3(0, -0.025, 0.47), poly)
			_box(root, Vector3(0.02, 0.06, 0.045), Vector3(0, -0.07, -0.10), metal)      # mag
			_box(root, Vector3(0.015, 0.02, 0.16), Vector3(-0.02, -0.05, -0.48), metal)  # bipod
			_box(root, Vector3(0.015, 0.02, 0.16), Vector3(0.02, -0.05, -0.48), metal)
			out["muzzle"] = Vector3(0, 0.01, -0.92)
			out["ads_pos"] = Vector3(0, -0.095, -0.26)
		"lmg":
			_box(root, Vector3(0.06, 0.095, 0.36), Vector3(0, 0, 0.04), metal)
			_cyl(root, 0.016, 0.44, Vector3(0, 0.012, -0.42), metal, Vector3(1.5708, 0, 0))
			_box(root, Vector3(0.035, 0.05, 0.08), Vector3(0, 0.012, -0.62), metal)
			for i in 4:
				_box(root, Vector3(0.065, 0.012, 0.02), Vector3(0, 0.052, -0.18 - i * 0.06), metal)
			_box(root, Vector3(0.13, 0.10, 0.18), Vector3(0, -0.09, 0.02), metal)        # box mag
			_box(root, Vector3(0.035, 0.10, 0.05), Vector3(0, -0.10, 0.16), poly)
			_box(root, Vector3(0.05, 0.09, 0.20), Vector3(0, -0.01, 0.30), poly)
			_box(root, Vector3(0.015, 0.09, 0.015), Vector3(0, 0.10, -0.30), metal)      # carry handle
			out["muzzle"] = Vector3(0, 0.012, -0.68)
			out["ads_pos"] = Vector3(0, -0.06, -0.32)
		"pistol":
			_box(root, Vector3(0.04, 0.055, 0.21), Vector3(0, 0.01, -0.02), metal)       # slide
			_box(root, Vector3(0.037, 0.05, 0.15), Vector3(0, -0.03, 0.0), poly)         # frame
			_box(root, Vector3(0.035, 0.10, 0.05), Vector3(0, -0.09, 0.05), poly, Vector3(-0.15, 0, 0))
			_box(root, Vector3(0.01, 0.015, 0.015), Vector3(0, 0.045, -0.10), metal)
			_box(root, Vector3(0.025, 0.012, 0.02), Vector3(0, 0.045, 0.05), metal)
			_cyl(root, 0.008, 0.03, Vector3(0, 0.008, -0.125), metal, Vector3(1.5708, 0, 0))
			out["muzzle"] = Vector3(0, 0.008, -0.14)
			out["ads_pos"] = Vector3(0, -0.045, -0.22)
			out["hip_pos"] = Vector3(0.20, -0.20, -0.38)
	_add_attachments(root, out, w, metal, poly, lensm)
	_add_details(root, w, metal, poly)
	var ej := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.012, 0.012, 0.03)
	ej.mesh = em
	ej.material_override = brassm
	ej.visible = false
	ej.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ej)
	out["eject_node"] = ej
	return out

# ------------------------------------------------------------------ soldier rig

func _build_model() -> void:
	model = Node3D.new()
	model.position.y = -0.85
	add_child(model)
	var skin := _mat("skin", Color(0.60, 0.48, 0.38), 0.9)
	var tc := _team_color()
	var cloth := _tmat("cloth", "camo", Color(0.55, 0.58, 0.5).lerp(tc, 0.35), 0.95, 4.0)
	var cloth2 := _tmat("cloth2", "camo", Color(0.42, 0.45, 0.40).lerp(tc, 0.25), 0.95, 5.0)
	var vestc := _tmat("vest", "camo", tc.darkened(0.15), 0.9, 6.0)
	var bootm := _mat("boot", Color(0.10, 0.10, 0.11), 0.8)
	var gunm := _mat("gun", Color(0.16, 0.17, 0.18), 0.45, 0.75)

	j_hips = Node3D.new()
	j_hips.position = Vector3(0, 0.95, 0)
	model.add_child(j_hips)
	# pelvis
	_box(j_hips, Vector3(0.30, 0.16, 0.20), Vector3(0, 0.02, 0), cloth2)
	# torso
	j_torso = Node3D.new()
	j_torso.position = Vector3(0, 0.06, 0)
	j_hips.add_child(j_torso)
	_box(j_torso, Vector3(0.38, 0.34, 0.22), Vector3(0, 0.26, 0), cloth)
	_box(j_torso, Vector3(0.40, 0.26, 0.26), Vector3(0, 0.26, 0), vestc)      # vest
	_box(j_torso, Vector3(0.10, 0.12, 0.05), Vector3(-0.10, 0.28, -0.14), cloth2)  # pouches
	_box(j_torso, Vector3(0.10, 0.12, 0.05), Vector3(0.02, 0.28, -0.14), cloth2)
	_box(j_torso, Vector3(0.36, 0.10, 0.20), Vector3(0, 0.05, 0), cloth2)     # belt
	# head + helmet
	j_head = Node3D.new()
	j_head.position = Vector3(0, 0.46, 0)
	j_torso.add_child(j_head)
	_box(j_head, Vector3(0.17, 0.19, 0.18), Vector3(0, 0.08, 0), skin)
	_box(j_head, Vector3(0.23, 0.10, 0.235), Vector3(0, 0.185, 0), cloth2)    # helmet
	_box(j_head, Vector3(0.245, 0.03, 0.12), Vector3(0, 0.15, 0.055), cloth2) # brim
	_box(j_head, Vector3(0.15, 0.05, 0.02), Vector3(0, 0.09, -0.095), _mat("visor", Color(0.05, 0.06, 0.06), 0.2, 0.6))
	# arms (shoulder pivots)
	j_sh_r = Node3D.new()
	j_sh_r.position = Vector3(0.23, 0.38, 0)
	j_torso.add_child(j_sh_r)
	_box(j_sh_r, Vector3(0.11, 0.26, 0.11), Vector3(0, -0.12, 0), cloth, Vector3(0, 0, 0.12))
	j_el_r = Node3D.new()
	j_el_r.position = Vector3(0.015, -0.25, 0)
	j_sh_r.add_child(j_el_r)
	_box(j_el_r, Vector3(0.09, 0.24, 0.09), Vector3(0, -0.11, 0), cloth2)
	_box(j_el_r, Vector3(0.075, 0.07, 0.08), Vector3(0, -0.24, -0.02), skin)   # hand
	j_sh_l = Node3D.new()
	j_sh_l.position = Vector3(-0.23, 0.38, 0)
	j_torso.add_child(j_sh_l)
	_box(j_sh_l, Vector3(0.11, 0.26, 0.11), Vector3(0, -0.12, 0), cloth, Vector3(0, 0, -0.12))
	j_el_l = Node3D.new()
	j_el_l.position = Vector3(-0.015, -0.25, 0)
	j_sh_l.add_child(j_el_l)
	_box(j_el_l, Vector3(0.09, 0.24, 0.09), Vector3(0, -0.11, 0), cloth2)
	_box(j_el_l, Vector3(0.075, 0.07, 0.08), Vector3(0, -0.24, -0.03), skin)
	# legs
	j_hip_l = Node3D.new()
	j_hip_l.position = Vector3(-0.10, -0.04, 0)
	j_hips.add_child(j_hip_l)
	_box(j_hip_l, Vector3(0.14, 0.34, 0.16), Vector3(0, -0.17, 0), cloth)
	j_knee_l = Node3D.new()
	j_knee_l.position = Vector3(0, -0.35, 0)
	j_hip_l.add_child(j_knee_l)
	_box(j_knee_l, Vector3(0.12, 0.32, 0.14), Vector3(0, -0.16, 0), cloth2)
	_box(j_knee_l, Vector3(0.13, 0.09, 0.15), Vector3(0, -0.36, 0), bootm)     # boot
	j_hip_r = Node3D.new()
	j_hip_r.position = Vector3(0.10, -0.04, 0)
	j_hips.add_child(j_hip_r)
	_box(j_hip_r, Vector3(0.14, 0.34, 0.16), Vector3(0, -0.17, 0), cloth)
	j_knee_r = Node3D.new()
	j_knee_r.position = Vector3(0, -0.35, 0)
	j_hip_r.add_child(j_knee_r)
	_box(j_knee_r, Vector3(0.12, 0.32, 0.14), Vector3(0, -0.16, 0), cloth2)
	_box(j_knee_r, Vector3(0.13, 0.09, 0.15), Vector3(0, -0.36, 0), bootm)
	# weapon in hands
	j_gun = Node3D.new()
	j_gun.position = Vector3(0.14, 0.30, -0.26)
	j_torso.add_child(j_gun)
	var wspec := _build_weapon(cur_wid)
	var wroot: Node3D = wspec["root"]
	j_gun.add_child(wroot)
	gun_muzzle = Node3D.new()
	gun_muzzle.position = wspec["muzzle"]
	wroot.add_child(gun_muzzle)
	gun_eject = wspec["eject_node"]
	# muzzle flash
	flash_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	flash_mesh.mesh = qm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.82, 0.4, 0.95)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash_mesh.material_override = fm
	flash_mesh.visible = false
	flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun_muzzle.add_child(flash_mesh)
	# nametag
	tag = Label3D.new()
	tag.text = nick
	tag.font_size = 36
	tag.pixel_size = 0.004
	tag.modulate = _team_color().lightened(0.4)
	tag.outline_size = 10
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 1.95, 0)
	tag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(tag)

func _arm_grip_pose() -> void:
	# static pose: both arms gripping the weapon
	j_sh_r.rotation = Vector3(-0.95, -0.25, 0.30)
	j_el_r.rotation = Vector3(-0.85, 0, 0)
	j_sh_l.rotation = Vector3(-1.15, 0.35, -0.25)
	j_el_l.rotation = Vector3(-0.55, 0, 0)

# ------------------------------------------------------------------ viewmodel

func _make_vm() -> void:
	vm_root = Node3D.new()
	cam.add_child(vm_root)
	_make_vm_gun()
	_make_vm_arms()
	vm_root.position = vm_spec["hip_pos"]
	vm_root.visible = false

func _make_vm_arms() -> void:
	var sleeve := _tmat("arm", "camo", Color(0.52, 0.55, 0.47), 0.95, 4.0)
	var glove := _mat("glove", Color(0.16, 0.15, 0.14), 0.85)
	vm_arm_r = Node3D.new()
	vm_root.add_child(vm_arm_r)
	_box(vm_arm_r, Vector3(0.07, 0.07, 0.34), Vector3(0.085, -0.185, 0.24), sleeve, Vector3(0.55, 0.10, 0))
	_box(vm_arm_r, Vector3(0.055, 0.06, 0.075), Vector3(0.032, -0.105, 0.10), glove)
	vm_arm_l = Node3D.new()
	vm_root.add_child(vm_arm_l)
	_box(vm_arm_l, Vector3(0.07, 0.07, 0.32), Vector3(-0.095, -0.155, -0.10), sleeve, Vector3(0.45, 0.42, 0))
	_box(vm_arm_l, Vector3(0.055, 0.06, 0.075), Vector3(-0.012, -0.068, -0.28), glove)
	for a in [vm_arm_r, vm_arm_l]:
		for c in a.get_children():
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _make_vm_gun() -> void:
	if vm_gun != null:
		vm_gun.queue_free()
	vm_spec = _build_weapon(cur_wid)
	vm_gun = vm_spec["root"]
	vm_root.add_child(vm_gun)
	vm_muzzle = Node3D.new()
	vm_muzzle.position = vm_spec["muzzle"]
	vm_gun.add_child(vm_muzzle)
	vm_eject = vm_spec["eject_node"]
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.82, 0.4, 0.95)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.3, 0.3)
	flash_mesh.mesh = qm
	flash_mesh.material_override = fm
	flash_mesh.visible = false
	flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vm_muzzle.add_child(flash_mesh)
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.78, 0.42)
	flash_light.omni_range = 8.0
	flash_light.light_energy = 2.2
	flash_light.visible = false
	vm_muzzle.add_child(flash_light)
	# gloved hands
	var glove := _mat("glove", Color(0.16, 0.17, 0.16), 0.9)
	_box(vm_gun, Vector3(0.055, 0.055, 0.10), Vector3(0.005, -0.075, 0.10), glove)
	_box(vm_gun, Vector3(0.055, 0.055, 0.09), Vector3(-0.01, -0.05, -0.24), glove)

func switch_weapon(w: String) -> void:
	if w == cur_wid or switch_t > 0.0 or not alive:
		return
	cur_wid = w
	wstats = Settings.weapon_stats(cur_wid)
	switch_t = 0.45
	reload_left = 0.0
	if is_local():
		_make_vm_gun()
	_rebuild_world_gun()

func rebuild_weapon() -> void:
	wstats = Settings.weapon_stats(cur_wid)
	if is_local():
		_make_vm_gun()
	_rebuild_world_gun()

func _rebuild_world_gun() -> void:
	if j_gun == null or model == null:
		return
	flash_mesh = null
	for c in j_gun.get_children():
		c.queue_free()
	var wspec := _build_weapon(cur_wid)
	var wroot: Node3D = wspec["root"]
	j_gun.add_child(wroot)
	gun_muzzle = Node3D.new()
	gun_muzzle.position = wspec["muzzle"]
	wroot.add_child(gun_muzzle)
	gun_eject = wspec["eject_node"]
	flash_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	flash_mesh.mesh = qm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.82, 0.4, 0.95)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash_mesh.material_override = fm
	flash_mesh.visible = false
	gun_muzzle.add_child(flash_mesh)
	_arm_grip_pose()

# ------------------------------------------------------------------ helpers

func eye_pos() -> Vector3:
	return global_position + Vector3(0, lerpf(EYE_H, EYE_CROUCH, crouch_amt) - 0.02, 0)

func head_line() -> float:
	return global_position.y + lerpf(1.38, 0.92, crouch_amt)

func muzzle_world() -> Vector3:
	if is_local() and vm_muzzle != null:
		return vm_muzzle.global_position
	if gun_muzzle != null:
		return gun_muzzle.global_position
	return eye_pos() + Vector3(0, -0.1, 0)

func cur_spread() -> float:
	var d: Dictionary = wstats
	var s := float(d["spread"])
	if ads > 0.5:
		s = float(d["ads_spread"])
	var speed := Vector2(velocity.x, velocity.z).length()
	s += speed * 0.16
	if not is_on_floor():
		s += 2.2
	if crouch_amt > 0.5:
		s *= 0.7
	return s

func ammo_now() -> Array:
	var a: Dictionary = ammo.get(cur_wid, {"mag": 0, "res": 0})
	return [int(a["mag"]), int(a["res"])]

func give_ammo() -> void:
	_refill_all()
	grenades = 2

# ------------------------------------------------------------------ state net

func net_send_state() -> Array:
	var f := 0
	if Vector2(velocity.x, velocity.z).length() > 1.0:
		f |= 1
	if crouch_amt > 0.4:
		f |= 2
	if sprinting:
		f |= 4
	if not is_on_floor():
		f |= 8
	if ads > 0.5:
		f |= 16
	return [pid, global_position.x, global_position.y, global_position.z, yaw, f, cur_wid]

func net_apply_state(a: Array) -> void:
	if a.size() < 7 or is_local():
		return
	net_pos = Vector3(float(a[1]), float(a[2]), float(a[3]))
	net_yaw = float(a[4])
	net_flags = int(a[5])
	if str(a[6]) != cur_wid:
		switch_weapon(str(a[6]))

func remote_shot(from: Vector3, to: Vector3) -> void:
	flash_t = 0.05
	main.fx_tracer(from, to, Color(1.0, 0.85, 0.4))

# ------------------------------------------------------------------ damage / death

func on_spawned(pos: Vector3) -> void:
	global_position = pos
	lmb_down = false
	rmb_down = false
	velocity = Vector3.ZERO
	hp = 100.0
	alive = true
	dead_t = 0.0
	spawn_shield = 2.0
	streak = 0
	reload_left = 0.0
	slide_t = 0.0
	crouch_amt = 0.0
	want_crouch = false
	fire_anim = 0.0
	if model != null:
		model.rotation = Vector3.ZERO
		model.position = Vector3(0, -0.85, 0)
		model.visible = not is_local()
	_refill_all()
	cur_wid = wid
	if is_local():
		_make_vm_gun()
		vm_root.visible = true
		if cam != null:
			cam.current = true
	elif model != null:
		_arm_grip_pose()
	collision_layer = 2
	collision_mask = 1
	net_pos = pos

func on_damaged(dmg: float, from_pos: Vector3) -> void:
	last_hit_from = from_pos
	since_hit = 0.0
	if control == CT_BOT and (ai_target == null or not is_instance_valid(ai_target) or not ai_target.alive):
		var to_a := from_pos - global_position
		if to_a.length() > 0.5:
			yaw = atan2(-to_a.x, -to_a.z)
			ai_goal = from_pos + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			ai_goal_t = 4.0
	if is_local():
		main.sfx.hurt()
		main.ui.hurt_from(from_pos, global_position, yaw)

func die() -> void:
	alive = false
	lmb_down = false
	rmb_down = false
	deaths += 1
	streak = 0
	collision_layer = 0
	collision_mask = 1
	dead_t = 0.001
	ads = 0.0
	if is_local():
		main.sfx.die()
		main.ui.set_dead(true)
		main.ui.set_scope(false)

func start_ai() -> void:
	ai_goal = main.world.random_nav(rng)
	ai_goal_t = 0.0

# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if not is_local() or main == null or main.state != main.ST_PLAY:
		return
	if event is InputEventMouseButton:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			lmb_down = false
			rmb_down = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			lmb_down = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			rmb_down = event.pressed
		if not alive:
			return
	elif not alive:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = float(Settings.getv("sens")) * 0.0022
		if ads > 0.5:
			sens *= float(Settings.getv("ads_sens")) / maxf(float(wstats["zoom"]) * 0.7, 0.6)
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens, -1.5, 1.5)
		sway.x = clampf(sway.x + event.relative.x * 0.0004, -0.04, 0.04)
		sway.y = clampf(sway.y + event.relative.y * 0.0004, -0.04, 0.04)

# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	breath_t += delta
	if flash_t > 0.0:
		flash_t -= delta
		var on := flash_t > 0.0 and alive
		if flash_mesh != null:
			flash_mesh.visible = on
		if flash_light != null and is_local():
			flash_light.visible = on
	if fire_anim > 0.0:
		fire_anim = maxf(fire_anim - delta * 6.0, 0.0)
	if _is_ghost():
		var k := clampf(delta * 12.0, 0.0, 1.0)
		velocity = (net_pos - global_position) * 12.0
		global_position = global_position.lerp(net_pos, k)
		yaw = lerp_angle(yaw, net_yaw, k)
		rotation.y = yaw
		_animate_model(delta)
	elif control == CT_BOT:
		rotation.y = yaw
		_animate_model(delta)
	elif is_local():
		rotation.y = yaw
		_update_camera(delta)
		_animate_model(delta)
		_update_viewmodel(delta)

func _animate_model(delta: float) -> void:
	if model == null or j_hips == null:
		return
	if not alive:
		dead_t += delta
		var f := clampf(delta * 6.0, 0.0, 1.0)
		model.rotation.x = lerpf(model.rotation.x, -1.5, f)
		j_hips.position.y = lerpf(j_hips.position.y, 0.35, f)
		j_hip_l.rotation.x = lerpf(j_hip_l.rotation.x, 0.5, f)
		j_hip_r.rotation.x = lerpf(j_hip_r.rotation.x, -0.35, f)
		j_knee_l.rotation.x = lerpf(j_knee_l.rotation.x, 0.9, f)
		j_knee_r.rotation.x = lerpf(j_knee_r.rotation.x, 0.6, f)
		j_sh_l.rotation.z = lerpf(j_sh_l.rotation.z, -1.2, f)
		j_sh_r.rotation.z = lerpf(j_sh_r.rotation.z, 1.2, f)
		j_head.rotation.z = lerpf(j_head.rotation.z, 0.4, f)
		if dead_t > 3.0:
			model.position.y = lerpf(model.position.y, -1.7, clampf(delta * 1.2, 0.0, 1.0))
		return
	if not _is_ghost() and control == CT_BOT:
		_arm_grip_pose()
	elif control == CT_REMOTE:
		_arm_grip_pose()
	var c := clampf(delta * 10.0, 0.0, 1.0)
	var target_crouch := 1.0 if (want_crouch or slide_t > 0.0) else 0.0
	crouch_amt = lerpf(crouch_amt, target_crouch, c)
	var speed := Vector2(velocity.x, velocity.z).length()
	var swing := clampf(speed / WALK, 0.0, 1.4)
	bob_t += delta * (4.4 + speed * 1.35)
	var g := bob_t
	var amp := 0.62 * swing if not sprinting else 0.85 * swing
	var lean := 0.0
	if slide_t > 0.0:
		lean = -0.45
	elif sprinting:
		lean = 0.30
	elif want_crouch:
		lean = 0.35
	# hips / legs
	var hip_y := lerpf(0.95, 0.62, crouch_amt)
	if not is_on_floor():
		hip_y += 0.03
	j_hips.position.y = lerpf(j_hips.position.y, hip_y, c)
	j_hips.position.y += sin(g * 2.0) * 0.025 * swing
	if is_on_floor():
		j_hip_l.rotation.x = lerpf(j_hip_l.rotation.x, sin(g) * amp + (0.9 if slide_t > 0.0 else 0.0), c)
		j_hip_r.rotation.x = lerpf(j_hip_r.rotation.x, -sin(g) * amp + (0.9 if slide_t > 0.0 else 0.0), c)
		j_knee_l.rotation.x = lerpf(j_knee_l.rotation.x, maxf(0.0, sin(g - 0.7)) * amp * 1.3 + (1.2 if want_crouch else 0.0) + (0.4 if slide_t > 0.0 else 0.0), c)
		j_knee_r.rotation.x = lerpf(j_knee_r.rotation.x, maxf(0.0, sin(g + PI - 0.7)) * amp * 1.3 + (1.2 if want_crouch else 0.0) + (0.4 if slide_t > 0.0 else 0.0), c)
	else:
		j_hip_l.rotation.x = lerpf(j_hip_l.rotation.x, 0.45, c)
		j_hip_r.rotation.x = lerpf(j_hip_r.rotation.x, -0.35, c)
		j_knee_l.rotation.x = lerpf(j_knee_l.rotation.x, 1.15, c)
		j_knee_r.rotation.x = lerpf(j_knee_r.rotation.x, 0.75, c)
	# torso / head
	j_torso.rotation.x = lerpf(j_torso.rotation.x, lean, c)
	j_torso.rotation.z = lerpf(j_torso.rotation.z, sin(g) * 0.05 * swing, c)
	j_torso.position.y = 0.06 + sin(breath_t * 1.7) * 0.004
	j_head.rotation.x = lerpf(j_head.rotation.x, -lean * 0.7, c)
	# weapon kick / reload
	var rl_ph := 0.0
	if reload_left > 0.0:
		var wd: float = float(wstats["reload"])
		rl_ph = 1.0 - reload_left / maxf(wd, 0.01)
	j_gun.rotation.x = fire_anim * 0.22 + sin(rl_ph * PI) * -0.65
	j_gun.position.z = -0.26 + fire_anim * 0.03
	j_gun.position.y = 0.30 + sin(g * 2.0) * 0.008 * swing
	j_el_l.rotation.x = -0.55 + sin(rl_ph * PI) * -1.1
	# nametag distance rules
	if tag != null:
		var show := control != CT_LOCAL and not showcase
		if show and not main.mode_teams:
			show = main.me != null and global_position.distance_to(main.me.global_position) < 14.0
		elif show:
			show = main.me == null or not main.mode_teams or main.me.team == team or global_position.distance_to(main.me.global_position) < 30.0
		tag.visible = show

func _update_camera(delta: float) -> void:
	if head_p == null or cam == null:
		return
	head_p.position.y = lerpf(EYE_H, EYE_CROUCH, crouch_amt)
	var shake := 0.0
	if main.shake_t > 0.0:
		shake = main.shake_t * float(Settings.getv("shake"))
	head_p.position.x = rng.randf_range(-1.0, 1.0) * shake * 0.07
	head_p.position.z = rng.randf_range(-1.0, 1.0) * shake * 0.07
	rec_p = lerpf(rec_p, 0.0, clampf(delta * 7.0, 0.0, 1.0))
	rec_y = lerpf(rec_y, 0.0, clampf(delta * 7.0, 0.0, 1.0))
	head_p.rotation.x = pitch + rec_p
	head_p.rotation.y = 0.0
	rotation.y = yaw + rec_y
	var d: Dictionary = wstats
	var base := float(Settings.getv("fov"))
	var zoom := float(d["zoom"])
	var scoping := bool(d["scope"]) and ads > 0.85
	if bool(d["scope"]):
		# magnified optics render through the PiP scope lens only;
		# the world outside the lens stays at normal FOV
		cam.fov = base
	else:
		cam.fov = lerpf(base, base / maxf(zoom, 1.0), ads)
	if is_local():
		main.update_scope_cam(scoping, self, base, zoom)
	vm_root.visible = alive and not scoping
	main.ui.set_scope(scoping)

func _update_viewmodel(delta: float) -> void:
	if vm_root == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3(sin(bob_t * 0.9) * 0.007, absf(cos(bob_t)) * 0.007, 0) * clampf(speed / 5.0, 0.0, 1.0) * (1.0 - ads * 0.85)
	var t_pos: Vector3 = (vm_spec["hip_pos"] as Vector3).lerp(vm_spec["ads_pos"], ads) + bob
	vm_kick = lerpf(vm_kick, 0.0, clampf(delta * 11.0, 0.0, 1.0))
	t_pos.z += vm_kick * 0.055 + fire_anim * 0.012
	t_pos.y += vm_kick * 0.010
	sway = sway.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	var rl_dip := 0.0
	if reload_left > 0.0:
		var wd: float = float(wstats["reload"])
		var ph := 1.0 - reload_left / maxf(wd, 0.01)
		rl_dip = sin(ph * PI) * 0.5
	var raise := sin(clampf(switch_t / 0.45, 0.0, 1.0) * PI) * 0.6
	vm_root.position = vm_root.position.lerp(t_pos, clampf(delta * 14.0, 0.0, 1.0))
	vm_root.rotation = Vector3(
		-sway.y * 1.8 + rl_dip * 0.9 + raise - fire_anim * 0.05,
		-sway.x * 1.8 + rl_dip * 0.4,
		sway.x * 0.9)
	# reload / swap arm animation
	if vm_arm_l != null:
		vm_arm_l.position.y = -rl_dip * 0.10
		vm_arm_l.position.z = -rl_dip * 0.06
		vm_arm_l.rotation.x = -rl_dip * 0.55
	if vm_arm_r != null:
		vm_arm_r.position.y = -raise * 0.22

# ------------------------------------------------------------------ physics

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if spawn_shield > 0.0:
		spawn_shield -= delta
	if fire_cd > 0.0:
		fire_cd -= delta
	if switch_t > 0.0:
		switch_t -= delta
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			_finish_reload()
	since_hit += delta
	if hp < 100.0 and since_hit > 4.5:
		hp = minf(hp + 14.0 * delta, 100.0)
	match control:
		CT_LOCAL:
			_local_physics(delta)
		CT_BOT:
			if _is_ghost():
				velocity = Vector3.ZERO
			else:
				_bot_physics(delta)
		CT_REMOTE:
			velocity = Vector3.ZERO

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAV * delta

func _move_common(wish: Vector3, target_speed: float, delta: float) -> void:
	var accel := 11.0 if is_on_floor() else 3.0
	var hv := Vector2(velocity.x, velocity.z)
	var tgt := Vector2(wish.x, wish.z).normalized() * target_speed if wish.length() > 0.1 else Vector2.ZERO
	hv = hv.lerp(tgt, clampf(delta * accel, 0.0, 1.0))
	velocity.x = hv.x
	velocity.z = hv.y
	_apply_gravity(delta)
	move_and_slide()
	var spd := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and spd > 1.0:
		step_acc += spd * delta
		if step_acc > (2.6 if sprinting else 3.1):
			step_acc = 0.0
			if is_local():
				main.sfx.step(sprinting)

func _local_physics(delta: float) -> void:
	if main.state != main.ST_PLAY or main.paused:
		return
	var fwd := 0.0
	var side := 0.0
	if Settings.key_down("forward"):
		fwd -= 1.0
	if Settings.key_down("back"):
		fwd += 1.0
	if Settings.key_down("left"):
		side -= 1.0
	if Settings.key_down("right"):
		side += 1.0
	var aiming := (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or rmb_down) and alive
	ads = lerpf(ads, 1.0 if aiming else 0.0, clampf(delta * 10.0, 0.0, 1.0))
	sprinting = Settings.key_down("sprint") and fwd > 0.1 and ads < 0.3 and slide_t <= 0.0 and not want_crouch
	var c_key := Settings.key_down("crouch")
	if c_key and not want_crouch and sprinting and slide_t <= 0.0 and is_on_floor():
		slide_t = SLIDE_T
		velocity += -transform.basis.z * 4.2
		velocity.y = 0.4
	want_crouch = c_key and slide_t <= 0.0
	if slide_t > 0.0:
		slide_t -= delta
		if not c_key:
			slide_t = 0.0
	if Settings.key_down("jump") and is_on_floor() and slide_t <= 0.0:
		velocity.y = JUMP_V
	var spd_mul := float(wstats.get("speed", 1.0))
	var target := WALK * spd_mul
	if slide_t > 0.0:
		target = (SPRINT + 2.2) * spd_mul
	elif want_crouch:
		target = CROUCH_SPD * spd_mul
	elif sprinting:
		target = SPRINT * spd_mul
	elif ads > 0.5:
		target = ADS_SPD * spd_mul
	var dir := (transform.basis * Vector3(side, 0, fwd))
	if dir.length() > 1.0:
		dir = dir.normalized()
	_move_common(dir, target, delta)
	_local_weapons(delta)
	if main.ui != null:
		var a := ammo_now()
		main.ui.set_ammo(a[0], a[1], str(wstats["name"]), grenades)

func _local_weapons(delta: float) -> void:
	var d: Dictionary = wstats
	var pressing := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or lmb_down
	var edge := pressing and not fire_held
	fire_held = pressing
	if not alive:
		return
	for i in 3:
		if Input.is_key_pressed(int(Settings.K.get("streak%d" % (i + 1), 0))):
			main.try_streak(pid, i)
	if Input.is_key_pressed(int(Settings.K.get("reload", KEY_R))):
		_try_reload()
	if Input.is_key_pressed(int(Settings.K.get("grenade", KEY_G))):
		if grenades > 0 and fire_cd <= 0.0 and reload_left <= 0.0:
			grenades -= 1
			fire_cd = 0.7
			main.sfx.pin()
			main.spawn_grenade(pid, eye_pos(), aim_dir(), 16.0)
	if Input.is_key_pressed(int(Settings.K.get("melee", KEY_V))):
		if fire_cd <= 0.0:
			fire_cd = 0.6
			main.sfx.knife()
			_melee()
	if Input.is_key_pressed(KEY_Q):
		switch_weapon(wid_sec if cur_wid == wid else wid)
	var can_fire := reload_left <= 0.0 and switch_t <= 0.0 and fire_cd <= 0.0
	var a: Dictionary = ammo.get(cur_wid, {"mag": 0, "res": 0})
	if pressing and can_fire and int(a["mag"]) > 0:
		if bool(d["auto"]) or edge:
			_fire_shot()
	elif pressing and can_fire and int(a["mag"]) <= 0:
		_try_reload()

func aim_dir() -> Vector3:
	if cam == null:
		return -transform.basis.z
	return -cam.global_transform.basis.z

func aim_origin() -> Vector3:
	if cam == null:
		return eye_pos()
	return cam.global_position

func _try_reload() -> void:
	if reload_left > 0.0 or switch_t > 0.0:
		return
	var a: Dictionary = ammo.get(cur_wid, {"mag": 0, "res": 0})
	var d: Dictionary = wstats
	if int(a["mag"]) >= int(d["mag"]) or int(a["res"]) <= 0:
		return
	reload_left = float(d["reload"])
	if is_local():
		main.sfx.reload()

func _finish_reload() -> void:
	var d: Dictionary = wstats
	var a: Dictionary = ammo[cur_wid]
	var need := int(d["mag"]) - int(a["mag"])
	var take := mini(need, int(a["res"]))
	a["mag"] = int(a["mag"]) + take
	a["res"] = int(a["res"]) - take

func _melee() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye_pos(), eye_pos() + aim_dir() * 2.1, 2, [get_rid()])
	var hit := space.intersect_ray(q)
	if hit.has("collider") and hit["collider"] is Soldier:
		var v: Soldier = hit["collider"]
		main.report_hit(v.pid, 135.0, pid, false, "melee")

func _fire_shot() -> void:
	var d: Dictionary = wstats
	var a: Dictionary = ammo[cur_wid]
	a["mag"] = int(a["mag"]) - 1
	fire_cd = 60.0 / float(d["rpm"])
	spawn_shield = 0.0
	fire_anim = 1.0
	vm_kick = float(d["kick"])
	rec_p += deg_to_rad(float(d["recoil"]) * 0.55) * (0.5 if ads > 0.5 else 1.0)
	rec_y += deg_to_rad(float(d["recoil"]) * 0.3) * (1.0 if rng.randf() > 0.5 else -1.0)
	var suppressed := bool(d.get("stealth", false))
	if is_local():
		main.sfx.shot(int(d["sfx"]), muzzle_world(), main.fx_node, false, suppressed)
		_eject_shell()
	if not suppressed:
		main.fx_muzzle(muzzle_world())
	var spread_deg := cur_spread() * (1.0 if ads < 0.5 else lerpf(1.0, 0.25, ads))
	var n := int(d["pellets"])
	for i in n:
		var dir := aim_dir()
		var right := cam.global_transform.basis.x if cam != null else transform.basis.x
		var up := cam.global_transform.basis.y if cam != null else transform.basis.y
		var e := deg_to_rad(spread_deg)
		dir = (dir + right * rng.randf_range(-e, e) + up * rng.randf_range(-e, e)).normalized()
		_cast_bullet(dir, float(d["dmg"]), float(d["hs"]), float(d["range"]), pid, str(cur_wid))

func _eject_shell() -> void:
	if vm_eject == null:
		return
	var shell := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.012, 0.012, 0.03)
	shell.mesh = em
	shell.material_override = _mat("brass", Color(0.85, 0.68, 0.3), 0.35, 0.9)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.fx_node.add_child(shell)
	shell.global_position = vm_eject.global_position
	shell.rotation = Vector3(rng.randf_range(0, 3), rng.randf_range(0, 3), rng.randf_range(0, 3))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(shell, "global_position", shell.global_position + Vector3(rng.randf_range(0.2, 0.45), -0.8, rng.randf_range(0.1, 0.3)), 0.5)
	tw.tween_property(shell, "rotation:x", shell.rotation.x + 9.0, 0.5)
	tw.chain().tween_callback(shell.queue_free)

func _cast_bullet(dir: Vector3, dmg: float, hsm: float, wrange: float, shooter: int, wname: String) -> void:
	var from := aim_origin()
	var to := from + dir * wrange
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2, [get_rid()])
	var hit := space.intersect_ray(q)
	var end := to
	if hit.has("collider"):
		end = hit["position"]
		var c = hit["collider"]
		if c is Soldier and c.alive and not c.pid == pid:
			var fall := 1.0
			var dist := from.distance_to(end)
			if dist > wrange * 0.6:
				fall = clampf(1.0 - (dist - wrange * 0.6) / (wrange * 1.4), 0.45, 1.0)
			var hs: bool = end.y > c.head_line()
			var final := dmg * fall * (hsm if hs else 1.0)
			main.report_hit(c.pid, final, pid, hs, wname)
			main.fx_blood(end)
		elif not (c is Soldier):
			main.fx_impact(end, hit.get("normal", Vector3.UP))
	main.fx_tracer(muzzle_world(), end, Color(1.0, 0.85, 0.4))
	if main.online and not main.is_host:
		main.rpc_id(1, "net_shot", [muzzle_world(), end, cur_wid])

# ------------------------------------------------------------------ bot AI

func _bot_physics(delta: float) -> void:
	var diff := int(Settings.getv("difficulty"))
	ai_tick -= delta
	if ai_tick <= 0.0:
		ai_tick = 0.28 + rng.randf() * 0.14
		_pick_target(diff)
	var speed := WALK
	var wish := Vector3.ZERO
	var tgt_pos := Vector3.ZERO
	var has_t: bool = ai_target != null and is_instance_valid(ai_target) and ai_target.alive
	if has_t:
		tgt_pos = ai_target.global_position
		var to_t := tgt_pos - global_position
		to_t.y = 0.0
		var dist := to_t.length()
		var want_yaw := atan2(-to_t.x, -to_t.z)
		yaw = lerp_angle(yaw, want_yaw, clampf(delta * 9.0, 0.0, 1.0))
		ai_reaction -= delta
		ai_strafe_t -= delta
		if ai_strafe_t <= 0.0:
			ai_strafe_t = rng.randf_range(0.5, 1.4)
			ai_strafe = float(rng.randi_range(-1, 1))
		ai_gren_cd -= delta
		if ai_gren_cd <= 0.0 and grenades > 0 and dist > 8.0 and dist < 26.0 and rng.randf() < 0.3:
			ai_gren_cd = rng.randf_range(7.0, 14.0)
			grenades -= 1
			if is_local():
				main.sfx.pin()
			var dirg := (tgt_pos + Vector3(0, 0.4, 0) - eye_pos()).normalized()
			main.spawn_grenade(pid, eye_pos(), dirg, 11.5)
		var pref := 18.0
		match cur_wid:
			"shot":
				pref = 7.0
			"sniper":
				pref = 55.0
			"smg":
				pref = 11.0
			"lmg":
				pref = 26.0
		var fwd_dot := 1.0 if dist > pref * 1.2 else (-1.0 if dist < pref * 0.6 else 0.0)
		var side := Vector3(to_t.z, 0, -to_t.x).normalized() * ai_strafe
		wish = (to_t.normalized() * fwd_dot + side).normalized() if fwd_dot != 0.0 or side.length() > 0.1 else Vector3.ZERO
		speed = CROUCH_SPD if want_crouch else WALK * (1.05 if diff == 2 else 0.95)
		ai_crouch_t -= delta
		if ai_crouch_t <= -rng.randf_range(1.5, 4.0):
			ai_crouch_t = rng.randf_range(0.8, 2.0) if rng.randf() < 0.3 else -1.0
		want_crouch = ai_crouch_t > 0.0
		var pref2 := pref * 2.2
		if cur_wid == "sniper":
			pref2 = 130.0
		if ai_reaction <= 0.0 and dist < pref2 and _bot_los(tgt_pos + Vector3(0, 1.1, 0)):
			_bot_fire(tgt_pos, dist, diff, delta)
	else:
		ai_reaction = [0.65, 0.38, 0.16][clampi(diff, 0, 2)]
		want_crouch = false
		ai_goal_t -= delta
		var to_g := ai_goal - global_position
		to_g.y = 0.0
		if to_g.length() < 2.5 or ai_goal_t <= 0.0:
			ai_goal = main.world.random_nav(rng)
			ai_goal_t = rng.randf_range(6.0, 14.0)
			var half: float = main.world.size * 0.5
			if main.mode_id == "dom":
				var best_f := -1
				var best_d := 1e9
				for fi in main.world.flag_defs.size():
					var own: int = int(main.flag_owners[fi])
					if own == team:
						continue
					var fp: Vector3 = main.world.flag_defs[fi]
					var dd: float = Vector2(fp.x - global_position.x, fp.z - global_position.z).length()
					if dd < best_d:
						best_d = dd
						best_f = fi
				if best_f >= 0 and rng.randf() < 0.85:
					var fp2: Vector3 = main.world.flag_defs[best_f]
					ai_goal = fp2 + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
			elif main.mode_teams:
				if rng.randf() < 0.7:
					var sx := 1.0 if team == 0 else -1.0
					ai_goal = Vector3(sx * rng.randf_range(half * 0.25, half * 0.55), 0.1, sx * rng.randf_range(half * 0.25, half * 0.55))
				elif rng.randf() < 0.5:
					var en = _nearest_enemy_any()
					if en != null:
						ai_goal = en.global_position + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
			else:
				if rng.randf() < 0.55:
					var en = _nearest_enemy_any()
					if en != null:
						ai_goal = en.global_position + Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10))
		var dir := to_g.normalized()
		yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), clampf(delta * 5.0, 0.0, 1.0))
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(eye_pos(), eye_pos() + dir * 3.2, 1)
		var hit := space.intersect_ray(q)
		if hit.has("collider"):
			var avoid := Vector3(dir.z, 0, -dir.x) * (1.0 if rng.randf() > 0.5 else -1.0)
			dir = (dir * 0.2 + avoid).normalized()
		wish = dir
		speed = SPRINT if ai_goal_t < 5.0 else WALK
	if wish.length() > 0.1 and has_t:
		var space2 := get_world_3d().direct_space_state
		var q2 := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + Vector3(0, 0.9, 0) + wish * 2.2, 1)
		if space2.intersect_ray(q2).has("collider"):
			wish = Vector3(wish.z, 0, -wish.x) * (1.0 if rng.randf() > 0.5 else -1.0)
	if slide_t > 0.0:
		slide_t -= delta
	_move_common(wish, speed, delta)
	if reload_left <= 0.0:
		var a: Dictionary = ammo.get(cur_wid, {"mag": 0, "res": 0})
		if int(a["mag"]) <= 0:
			a["mag"] = int(wstats["mag"])
			a["res"] = maxi(int(a["res"]), int(wstats["reserve"]))
			reload_left = float(wstats["reload"])
			main.sfx.shot(int(wstats["sfx"]), muzzle_world(), main.fx_node, true, bool(wstats.get("stealth", false)))

func _nearest_enemy_any():
	var best = null
	var bd := 1e9
	for s in main.soldiers_list():
		if s.pid == pid or not s.alive:
			continue
		if main.mode_teams and s.team == team:
			continue
		var d: float = s.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = s
	return best

func _pick_target(diff: int) -> void:
	var best = null
	var bd := 1e9
	for s in main.soldiers_list():
		if s.pid == pid or not s.alive:
			continue
		if main.mode_teams and s.team == team:
			continue
		var d: float = s.global_position.distance_to(global_position)
		if d > 150.0:
			continue
		if not _bot_los(s.global_position + Vector3(0, 1.1, 0)):
			continue
		if d < bd:
			bd = d
			best = s
	if best != ai_target:
		if best != null:
			ai_reaction = [0.65, 0.38, 0.16][clampi(diff, 0, 2)]
			ai_burst = 0
		ai_target = best
	elif best != null:
		ai_target = best

func _bot_los(tgt: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye_pos(), tgt, 1)
	return not space.intersect_ray(q).has("collider")

func _bot_fire(tgt_pos: Vector3, dist: float, diff: int, delta: float) -> void:
	var d: Dictionary = wstats
	var a: Dictionary = ammo.get(cur_wid, {"mag": 0, "res": 0})
	if int(a["mag"]) <= 0 or reload_left > 0.0 or fire_cd > 0.0:
		return
	if ai_pause > 0.0:
		ai_pause -= delta
		return
	if ai_burst <= 0:
		ai_burst = rng.randi_range(3, 8) if bool(d["auto"]) else 1
		if rng.randf() < 0.22:
			ai_pause = rng.randf_range(0.4, 1.1)
			return
	ai_burst -= 1
	a["mag"] = int(a["mag"]) - 1
	fire_cd = (60.0 / float(d["rpm"])) * (1.25 if diff < 2 else 1.05)
	fire_anim = 1.0
	var err_deg: float = [3.0, 1.7, 0.8][clampi(diff, 0, 2)]
	err_deg *= 1.0 + dist * 0.007
	err_deg += cur_spread() * 0.12
	var aim_at := tgt_pos + Vector3(0, 0.05, 0)
	var dir := (aim_at - eye_pos()).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var up := right.cross(dir).normalized()
	var e := deg_to_rad(err_deg)
	dir = (dir + right * rng.randf_range(-e, e) + up * rng.randf_range(-e, e)).normalized()
	var from := eye_pos()
	var to := from + dir * float(d["range"])
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2, [get_rid()])
	var hit := space.intersect_ray(q)
	var end := to
	if hit.has("collider"):
		end = hit["position"]
		var c = hit["collider"]
		if c is Soldier and c.alive and c.pid != pid and not (main.mode_teams and c.team == team):
			var hs: bool = end.y > c.head_line()
			var final := float(d["dmg"]) * (float(d["hs"]) if hs else 1.0)
			main.report_hit(c.pid, final, pid, hs, str(cur_wid))
			main.fx_blood(end)
		elif not (c is Soldier):
			main.fx_impact(end, hit.get("normal", Vector3.UP))
	main.fx_tracer(muzzle_world(), end, Color(1.0, 0.85, 0.4))
	flash_t = 0.05
	main.sfx.shot(int(d["sfx"]), muzzle_world(), main.fx_node, dist > 45.0)
