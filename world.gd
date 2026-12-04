extends Node3D
class_name GameWorld

const WORLD_HALF := 1200.0
const DECK_H := 9.0
const DECK_HALF_W := 9.0
const DECK_OFFSET := 16.0
const DECK_TAPER_IN := 460.0
const DECK_TAPER_OUT := 604.0

var rng := RandomNumberGenerator.new()
var _tree_positions: Array = []

var lattice: Array = []
var nodes: Array = []
var node_key_map := {}
var node_edges := {}
var edges: Array = []
var minimap_segments: Array = []

var buildings: Array = []
var building_grid := {}
var mesas: Array = []
var stadium_center := Vector2(-250, -250)
var stadium_radius := 30.0
var stadium_gap := 0.4

var ramps: Array = []
var drift_zones: Array = []

var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var building_mat: ShaderMaterial
var lamp_mat: ShaderMaterial
var glow_mat: ShaderMaterial
var road_mat: ShaderMaterial
var water_mat: ShaderMaterial

var garage_pos := Vector3(-150, 0, -150)
var stadium_pos := Vector3(-250, 0, -250)

const BUILDING_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float u_night = 0.0;
uniform sampler2D u_facade : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_obj;
varying vec3 v_wpos;
varying vec4 v_col;
varying vec4 v_cust;
void vertex() {
	v_obj = VERTEX;
	v_col = COLOR;
	v_cust = INSTANCE_CUSTOM;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float whash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	vec3 n = normalize(NORMAL);
	float bseed = whash(floor(v_wpos.xz / 5.0));
	float bhue = whash(floor(v_wpos.xz / 5.0) + 17.3);
	vec3 base = v_col.rgb;
	base *= 0.8 + 0.45 * bseed;
	base = mix(base, base.gbr, step(0.78, bhue) * 0.35);
	float side = 1.0 - abs(n.y);
	float win = 0.0;
	float lit = 0.0;
	float wall_u = abs(n.x) > abs(n.z) ? v_obj.z : v_obj.x;
	float world_h = 0.0;
	if (v_cust.z > 0.5) {
		world_h = (v_obj.y + 0.5) * max(v_cust.y, 1.0);
	}
	if (side > 0.5 && v_cust.z > 0.5) {
		float w = max(v_cust.x, 1.0);
		float h = max(v_cust.y, 1.0);
		float d = max(v_cust.w, 1.0);
		float u = wall_u;
		float span = abs(n.x) > abs(n.z) ? d : w;
		float fy = (v_obj.y + 0.5) * h / 3.4;
		float fu = (u + 0.5) * span / (3.2 + floor(bseed * 2.0) * 0.8);
		vec2 cell = floor(vec2(fu + bseed * 3.0, fy));
		vec2 f = fract(vec2(fu + bseed * 3.0, fy));
		float mask = step(0.2, f.x) * step(f.x, 0.8) * step(0.3, f.y) * step(f.y, 0.85);
		float ground = 1.0 - smoothstep(3.6, 4.4, world_h);
		mask *= 1.0 - ground * step(0.25, fract(fu * 0.5 + bseed));
		win = mask;
		float seed = whash(cell + floor(v_wpos.xz / 5.0) * 13.7);
		lit = step(0.45 + 0.3 * bhue, seed);
	}
	vec3 wall_tex = texture(u_facade, vec2(wall_u, v_obj.y) * 0.22 + bseed * 0.37).rgb;
	base *= mix(vec3(1.0), wall_tex * 1.75, 0.45);
	float trim = 1.0 - smoothstep(0.8, 0.2, abs(world_h - max(v_cust.y, 1.0) + 0.6)) * 0.25;
	float shop = (1.0 - smoothstep(3.4, 4.2, world_h)) * step(0.5, side) * step(0.5, v_cust.z);
	base = mix(base, base * vec3(0.75, 0.72, 0.7) * 1.15, shop * 0.7);
	vec3 col = mix(base, base * 0.55, win * (1.0 - u_night));
	col = mix(col, base * 0.5, win * u_night * (1.0 - lit));
	col *= mix(1.0, trim, step(0.5, side));
	ALBEDO = col;
	EMISSION = vec3(1.0, 0.85, 0.55) * win * lit * u_night * 1.4;
	EMISSION += vec3(0.9, 0.75, 0.45) * shop * u_night * 0.55 * step(0.35, bseed);
	ROUGHNESS = 0.9;
}
"""

const LAMP_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float u_night = 0.0;
void fragment() {
	ALBEDO = vec3(0.2, 0.2, 0.22);
	EMISSION = vec3(1.0, 0.9, 0.6) * u_night * 4.2;
	ROUGHNESS = 0.6;
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode blend_add, cull_disabled, unshaded;
uniform float u_night = 0.0;
varying vec2 v_uv;
void vertex() {
	v_uv = UV;
}
void fragment() {
	float d = length(v_uv - vec2(0.5));
	float a = clamp(1.0 - d * 2.0, 0.0, 1.0);
	a = a * a * u_night * 0.7;
	ALBEDO = vec3(1.0, 0.85, 0.55) * a;
}
"""

const ROAD_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float u_wet = 0.0;
uniform sampler2D u_road_tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec4 v_cust;
varying float v_up;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cust = INSTANCE_CUSTOM;
	v_up = NORMAL.y;
}
void fragment() {
	vec3 asphalt = vec3(0.16, 0.165, 0.18);
	vec3 dirt = vec3(0.45, 0.36, 0.24);
	float is_dirt = v_cust.z;
	float along = mix(wpos.z, wpos.x, v_cust.x);
	float perp = mix(wpos.x, wpos.z, v_cust.x);
	float dist_c = abs(perp - v_cust.y);
	vec3 col = mix(asphalt, dirt, is_dirt);
	vec3 road_tex = texture(u_road_tex, wpos.xz * 0.07).rgb;
	col *= mix(vec3(1.0), road_tex * 2.0, 0.5);
	float grain = fract(sin(dot(floor(wpos.xz * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	col *= 0.93 + grain * 0.14;
	float edge = step(5.4, dist_c) * step(dist_c, 5.9) * (1.0 - is_dirt);
	float dash = step(0.55, fract(along / 12.0));
	float center = step(dist_c, 0.28) * dash * (1.0 - is_dirt);
	col = mix(col, vec3(0.85, 0.85, 0.8), clamp(edge + center, 0.0, 1.0) * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.35, u_wet);
	METALLIC = u_wet * 0.2;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled;
void fragment() {
	vec2 p = UV * vec2(60.0, 800.0);
	float w1 = sin(p.y * 0.35 + TIME * 1.2 + sin(p.x * 0.5 + TIME * 0.7) * 1.5);
	float w2 = sin(p.y * 0.13 - TIME * 0.8 + sin(p.x * 0.9) * 2.0);
	float w = w1 * 0.5 + w2 * 0.5;
	vec3 deep = vec3(0.03, 0.12, 0.2);
	vec3 crest = vec3(0.25, 0.55, 0.65);
	vec3 col = mix(deep, crest, clamp(w * 0.5 + 0.5, 0.0, 1.0) * 0.4);
	ALBEDO = col;
	ALPHA = 0.88;
	ROUGHNESS = 0.15;
	METALLIC = 0.4;
	EMISSION = crest * clamp(w, 0.0, 1.0) * 0.08;
}
"""

func setup(seed_val: int) -> void:
	rng.seed = seed_val
	_build_lattice()
	_build_graph()
	_build_terrain()
	_build_roads()
	_build_ring()
	_build_buildings()
	_build_specials()
	_build_props()
	_build_water()
	_build_environment()
	_build_ramps()

func _lattice_lines() -> Array:
	var lines := []
	for i in range(-4, 5):
		lines.append(float(i) * 100.0)
	for v: float in [-800.0, -600.0, 600.0, 800.0, -950.0, 950.0, -1150.0, 1150.0]:
		if not lines.has(v):
			lines.append(v)
	lines.sort()
	return lines

func _build_lattice() -> void:
	lattice = _lattice_lines()

func _line_is_road(v: float) -> bool:
	return lattice.has(v)

func _segment_exists_x(x: float, za: float, zb: float) -> bool:
	if not _line_is_road(x):
		return false
	if absf(x) <= 400.0:
		return absf(za) <= 400.0 and absf(zb) <= 400.0
	if absf(x) >= 400.0 and absf(x) <= 800.0:
		return absf(za) <= 800.0 and absf(zb) <= 800.0
	if absf(x) < 0.001:
		return absf(za) <= 1150.0 and absf(zb) <= 1150.0
	return false

func _segment_exists_y(z: float, xa: float, xb: float) -> bool:
	if not _line_is_road(z):
		return false
	if absf(z) <= 400.0:
		return absf(xa) <= 400.0 and absf(xb) <= 400.0
	if absf(z) >= 400.0 and absf(z) <= 800.0:
		return absf(xa) <= 800.0 and absf(xb) <= 800.0
	if absf(z) < 0.001:
		return absf(xa) <= 1150.0 and absf(xb) <= 1150.0
	return false

func _node_index(x: float, z: float) -> int:
	var key := "%d_%d" % [roundi(x), roundi(z)]
	if node_key_map.has(key):
		return int(node_key_map[key])
	nodes.append(Vector2(x, z))
	var idx := nodes.size() - 1
	node_key_map[key] = idx
	node_edges[idx] = []
	return idx

func _add_edge(a: Vector2, b: Vector2, dirt: bool) -> void:
	var ia := _node_index(a.x, a.y)
	var ib := _node_index(b.x, b.y)
	if ia == ib:
		return
	for e in node_edges[ia]:
		var other: int = edges[e]["b"] if edges[e]["a"] == ia else edges[e]["a"]
		if other == ib:
			return
	edges.append({"a": ia, "b": ib, "pa": a, "pb": b, "len": a.distance_to(b), "dirt": dirt, "deck": false})
	var ei := edges.size() - 1
	node_edges[ia].append(ei)
	node_edges[ib].append(ei)

func _deck_center(side: int, t: float) -> Vector2:
	var taper := 1.0 - smoothstep(DECK_TAPER_IN, DECK_TAPER_OUT, absf(t))
	var off := DECK_OFFSET * taper
	match side:
		0:
			return Vector2(600.0 + off, t)
		1:
			return Vector2(-600.0 - off, t)
		2:
			return Vector2(t, 600.0 + off)
		_:
			return Vector2(t, -600.0 - off)

func _deck_height_at(t_abs: float) -> float:
	return DECK_H * (1.0 - smoothstep(DECK_TAPER_IN, DECK_TAPER_OUT, t_abs))

func _build_graph() -> void:
	for x in lattice:
		for i in range(lattice.size() - 1):
			var za: float = lattice[i]
			var zb: float = lattice[i + 1]
			if _segment_exists_x(x, za, zb):
				_add_edge(Vector2(x, za), Vector2(x, zb), false)
	for z in lattice:
		for i in range(lattice.size() - 1):
			var xa: float = lattice[i]
			var xb: float = lattice[i + 1]
			if _segment_exists_y(z, xa, xb):
				_add_edge(Vector2(xa, z), Vector2(xb, z), false)
	for sx: float in [-1.0, 1.0]:
		var chain: Array = []
		for i in range(20):
			chain.append(Vector2(950.0 * sx, -950.0 + 100.0 * i))
		for i in range(chain.size() - 1):
			_add_edge(chain[i], chain[i + 1], true)
	for sz: float in [-1.0, 1.0]:
		var chain: Array = []
		for i in range(20):
			chain.append(Vector2(-950.0 + 100.0 * i, 950.0 * sz))
		for i in range(chain.size() - 1):
			_add_edge(chain[i], chain[i + 1], true)
	for side in 4:
		var ring_chain: Array = []
		for i in range(31):
			var t := clampf(-604.0 + 40.29 * float(i), -604.0, 604.0)
			ring_chain.append(_deck_center(side, t))
		for i in range(ring_chain.size() - 1):
			var ia := _node_index(ring_chain[i].x, ring_chain[i].y)
			var ib := _node_index(ring_chain[i + 1].x, ring_chain[i + 1].y)
			if ia == ib:
				continue
			edges.append({"a": ia, "b": ib, "pa": ring_chain[i], "pb": ring_chain[i + 1], "len": ring_chain[i].distance_to(ring_chain[i + 1]), "dirt": false, "deck": true})
			node_edges[ia].append(edges.size() - 1)
			node_edges[ib].append(edges.size() - 1)
	_build_minimap_segments()

func _build_minimap_segments() -> void:
	for e in edges:
		var pa: Vector2 = e["pa"]
		var pb: Vector2 = e["pb"]
		var col := 2 if bool(e["deck"]) else (1 if bool(e["dirt"]) else 0)
		if pa.distance_to(pb) > 260.0:
			var steps := int(ceilf(pa.distance_to(pb) / 260.0))
			var prev := pa
			for i in range(1, steps + 1):
				var p := pa.lerp(pb, float(i) / float(steps))
				minimap_segments.append([prev, p, col])
				prev = p
		else:
			minimap_segments.append([pa, pb, col])

func terrain_height(x: float, z: float) -> float:
	var m := maxf(absf(x), absf(z))
	var base := 0.0
	if m > 820.0:
		var dune := sin(x * 0.021 + sin(z * 0.017) * 2.0) * cos(z * 0.019 + sin(x * 0.013) * 2.0)
		var dune2 := sin(x * 0.045 + 1.7) * sin(z * 0.041)
		base = (dune * 4.5 + dune2 * 2.5) * smoothstep(820.0, 900.0, m)
	elif m > 380.0:
		var hill := sin(x * 0.011) * cos(z * 0.013)
		base = hill * 2.2 * smoothstep(380.0, 500.0, m)
	var rd := distance_to_road(x, z)
	var flat := smoothstep(9.0, 26.0, rd)
	base = lerpf(base, 0.0, 1.0 - flat)
	var river_d := absf(x - Data.RIVER_X)
	if river_d < 60.0:
		var dip := smoothstep(60.0, 30.0, river_d)
		base = lerpf(base, -6.0, dip * flat)
	return base

func distance_to_road(x: float, z: float) -> float:
	var best := 1e9
	for v in lattice:
		var dx := absf(x - v)
		var dz := absf(z - v)
		if dx < best:
			best = dx
		if dz < best:
			best = dz
	return best

func _in_ring_deck(x: float, z: float) -> float:
	var h := -1.0
	for side in 4:
		var t := 0.0
		var perp := 0.0
		var ok := false
		if side < 2:
			if absf(z) <= DECK_TAPER_OUT + 8.0:
				t = z if side == 0 else -z
				perp = x if side == 0 else -x
				ok = true
		else:
			if absf(x) <= DECK_TAPER_OUT + 8.0:
				t = x if side == 2 else -x
				perp = z if side == 2 else -z
				ok = true
		if not ok:
			continue
		var taper := 1.0 - smoothstep(DECK_TAPER_IN, DECK_TAPER_OUT, absf(t))
		if taper <= 0.001:
			continue
		var center := 600.0 + DECK_OFFSET * taper
		var d := absf(perp - center)
		if d <= DECK_HALF_W:
			h = maxf(h, DECK_H * taper)
	return h

func _ramp_height(x: float, z: float) -> float:
	var best := 0.0
	for r in ramps:
		var dx := x - float(r["x"])
		var dz := z - float(r["z"])
		var ca: float = r["ca"]
		var sa: float = r["sa"]
		var lx := dx * ca + dz * sa
		var lz := -dx * sa + dz * ca
		var hw: float = float(r["w"]) * 0.5
		if absf(lx) <= hw and lz >= 0.0 and lz <= float(r["l"]):
			var s := lz / float(r["l"])
			var hs := s * s * (3.0 - 2.0 * s)
			best = maxf(best, float(r["h"]) * hs)
	return best

func _bridge_deck(x: float, z: float) -> float:
	for bz in Data.BRIDGE_ZS:
		if absf(z - bz) <= Data.ROAD_HALF and x > 700.0 and x < 820.0:
			return 0.0
	return -1.0

func ground_height(x: float, z: float) -> float:
	var deck := _in_ring_deck(x, z)
	if deck >= 0.0:
		return deck
	var bridge := _bridge_deck(x, z)
	var h := terrain_height(x, z)
	if bridge >= 0.0:
		h = maxf(h, bridge)
	var ramp := _ramp_height(x, z)
	if ramp > 0.0:
		h += ramp
	return h

func ground_normal(x: float, z: float) -> Vector3:
	var e := 2.0
	var h := ground_height(x, z)
	var hx := ground_height(x + e, z)
	var hz := ground_height(x, z + e)
	return Vector3(-(hx - h) / e, 1.0, -(hz - h) / e).normalized()

func road_kind(x: float, z: float) -> int:
	var deck := _in_ring_deck(x, z)
	if deck >= 0.0:
		return 0
	var m := maxf(absf(x), absf(z))
	if m > Data.LOOP_R - 14.0 and m < Data.LOOP_R + 14.0:
		return 1
	if distance_to_road(x, z) <= Data.ROAD_HALF:
		return 0
	var river_d := absf(x - Data.RIVER_X)
	if river_d < Data.RIVER_HALF and m < 900.0:
		return 2
	if m <= Data.CITY_HALF:
		return 0
	return 2

func grip_at(x: float, z: float) -> float:
	match road_kind(x, z):
		0:
			return 1.0
		1:
			return 0.82
		_:
			return 0.7

func _register_building(x1: float, z1: float, x2: float, z2: float, h: float) -> void:
	buildings.append({"x1": x1, "z1": z1, "x2": x2, "z2": z2, "h": h})
	var idx := buildings.size() - 1
	var c0 := Vector2i(int(floor(x1 / 50.0)), int(floor(z1 / 50.0)))
	var c1 := Vector2i(int(floor(x2 / 50.0)), int(floor(z2 / 50.0)))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var key := cx * 10000 + cz
			if not building_grid.has(key):
				building_grid[key] = PackedInt32Array()
			building_grid[key].append(idx)

func collide_circle(p: Vector3, r: float) -> Dictionary:
	var push := Vector3.ZERO
	var hit := false
	var cx := int(floor(p.x / 50.0))
	var cz := int(floor(p.z / 50.0))
	for ox: int in [-1, 0, 1]:
		for oz: int in [-1, 0, 1]:
			var key := (cx + ox) * 10000 + (cz + oz)
			if not building_grid.has(key):
				continue
			for bi in building_grid[key]:
				var b: Dictionary = buildings[bi]
				var px := clampf(p.x, float(b["x1"]), float(b["x2"]))
				var pz := clampf(p.z, float(b["z1"]), float(b["z2"]))
				var dx := p.x - px
				var dz := p.z - pz
				var d2 := dx * dx + dz * dz
				if d2 < r * r and p.y < float(b["h"]) + 1.0:
					hit = true
					if d2 > 0.0001:
						var d := sqrt(d2)
						push += Vector3(dx / d, 0.0, dz / d) * (r - d)
					else:
						var ex := minf(p.x - float(b["x1"]), float(b["x2"]) - p.x)
						var ez := minf(p.z - float(b["z1"]), float(b["z2"]) - p.z)
						if ex < ez:
							push += Vector3(signf(p.x - (float(b["x1"]) + float(b["x2"])) * 0.5), 0.0, 0.0) * (r + ex)
						else:
							push += Vector3(0.0, 0.0, signf(p.z - (float(b["z1"]) + float(b["z2"])) * 0.5)) * (r + ez)
	for mesa in mesas:
		var dxm := p.x - float(mesa["x"])
		var dzm := p.z - float(mesa["z"])
		var rm: float = mesa["r"]
		var dm := Vector2(dxm, dzm).length()
		if dm < rm + r and p.y < float(mesa["h"]):
			hit = true
			if dm > 0.01:
				push += Vector3(dxm / dm, 0.0, dzm / dm) * (rm + r - dm)
			else:
				push += Vector3(0.0, 0.0, 1.0) * (rm + r)
	var ds := Vector2(p.x - stadium_center.x, p.z - stadium_center.y)
	var dst := ds.length()
	var ang := atan2(ds.y, ds.x)
	var in_gap := absf(wrapf(ang, -PI, PI)) < stadium_gap
	if dst > stadium_radius - 2.0 and dst < stadium_radius + 2.0 + r and not in_gap and p.y < 16.0:
		hit = true
		if dst > 0.01:
			var dir := ds / dst
			var target := stadium_radius + 2.0 + r if dst > stadium_radius else stadium_radius - 2.0 - r
			push += Vector3(dir.x, 0.0, dir.y) * (target - dst)
	if absf(p.x) > WORLD_HALF - 20.0:
		push += Vector3(-signf(p.x), 0.0, 0.0) * (absf(p.x) - (WORLD_HALF - 20.0))
		hit = true
	if absf(p.z) > WORLD_HALF - 20.0:
		push += Vector3(0.0, 0.0, -signf(p.z)) * (absf(p.z) - (WORLD_HALF - 20.0))
		hit = true
	return {"push": push, "hit": hit}

func _terrain_color(x: float, z: float, h: float) -> Color:
	var m := maxf(absf(x), absf(z))
	var river_d := absf(x - Data.RIVER_X)
	var col := Color(0.32, 0.34, 0.28)
	if m <= Data.CITY_HALF:
		if distance_to_road(x, z) > Data.ROAD_HALF + 2.0:
			col = Color(0.36, 0.37, 0.38)
		else:
			col = Color(0.3, 0.31, 0.32)
	elif river_d < Data.RIVER_HALF + 14.0:
		col = Color(0.4, 0.33, 0.24)
	elif m <= 850.0:
		col = Color(0.3, 0.42, 0.22)
		if distance_to_road(x, z) < Data.ROAD_HALF + 3.0:
			col = Color(0.42, 0.38, 0.28)
	else:
		col = Color(0.72, 0.6, 0.4)
		if distance_to_road(x, z) < 16.0 and m < Data.LOOP_R + 30.0:
			col = Color(0.55, 0.45, 0.3)
	var n := fmod(absf(sin(x * 12.9898 + z * 78.233) * 43758.5453), 1.0)
	col = col.lightened(n * 0.06)
	if h < -3.0:
		col = Color(0.35, 0.28, 0.2)
	return col

func _build_terrain() -> void:
	var step := 12.5
	var count := int(WORLD_HALF * 2.0 / step) + 1
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for iz in range(count):
		for ix in range(count):
			var x := -WORLD_HALF + step * ix
			var z := -WORLD_HALF + step * iz
			var h := terrain_height(x, z)
			verts.append(Vector3(x, h, z))
			colors.append(_terrain_color(x, z, h))
	var indices := PackedInt32Array()
	for iz in range(count - 1):
		for ix in range(count - 1):
			var i0 := iz * count + ix
			var i1 := i0 + 1
			var i2 := i0 + count
			var i3 := i2 + 1
			indices.append_array([i0, i2, i1, i1, i2, i3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dtex := load("res://assets/textures/detail_noise.png")
	if dtex != null:
		mat.albedo_texture = dtex
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.125, 0.125, 0.125)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _strip_instance(p0: Vector2, p1: Vector2, width: float, height: float, y_top: float, dirt: bool) -> Dictionary:
	var mid := (p0 + p1) * 0.5
	var dir := p1 - p0
	var length := dir.length()
	if length < 1.0:
		return {}
	dir = dir / length
	var horizontal := absf(dir.x) > absf(dir.y)
	var ang := atan2(dir.y, dir.x)
	var basis := Basis(Vector3.UP, -ang).scaled(Vector3(length, height, width))
	var origin := Vector3(mid.x, y_top - height * 0.5, mid.y)
	var center_perp := mid.y if horizontal else mid.x
	return {"t": Transform3D(basis, origin), "custom": Vector4(1.0 if horizontal else 0.0, center_perp, 1.0 if dirt else 0.0, 0.0)}

func _ground_road_segments() -> Array:
	var segs := []
	for e in edges:
		if bool(e["deck"]):
			continue
		segs.append([e["pa"], e["pb"], bool(e["dirt"])])
	return segs

func _build_roads() -> void:
	var segs := _ground_road_segments()
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(1, 1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = strip_mesh
	mm.instance_count = segs.size()
	for i in range(segs.size()):
		var inst := _strip_instance(segs[i][0], segs[i][1], Data.ROAD_HALF * 2.0, 0.5, 0.06, segs[i][2])
		if inst.is_empty():
			inst = _strip_instance(segs[i][0], segs[i][0] + Vector2(1, 0), 1.0, 0.5, 0.06, true)
		mm.set_instance_transform(i, inst["t"])
		mm.set_instance_custom_data(i, Color(inst["custom"].x, inst["custom"].y, inst["custom"].z, 0.0))
	road_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = ROAD_SHADER
	road_mat.shader = sh
	var road_tex := load("res://assets/textures/asphalt.png")
	if road_tex != null:
		road_mat.set_shader_parameter("u_road_tex", road_tex)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = road_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _build_ring() -> void:
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(1, 1, 1)
	var deck_data: Array = []
	for side in 4:
		for i in range(31):
			var t := clampf(-604.0 + 40.29 * float(i), -604.0, 604.0)
			var h := _deck_height_at(absf(t))
			if h < 0.4:
				continue
			var c := _deck_center(side, t)
			var dir_next := _deck_center(side, clampf(t + 4.0, -604.0, 604.0)) - c
			deck_data.append([c, h, atan2(dir_next.y, dir_next.x)])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = deck_mesh
	mm.instance_count = deck_data.size()
	for i in range(deck_data.size()):
		var c: Vector2 = deck_data[i][0]
		var h: float = deck_data[i][1]
		var ang: float = deck_data[i][2]
		var basis := Basis(Vector3.UP, -ang).scaled(Vector3(20.3, 1.4, 20.3))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(c.x, h - 0.7, c.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.22, 0.22, 0.24)
	deck_mat.roughness = 0.9
	mmi.material_override = deck_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	var pillar_data: Array = []
	for side in 4:
		for i in range(11):
			var t := -450.0 + 90.0 * i
			var h := _deck_height_at(absf(t))
			if h > 4.0:
				pillar_data.append([_deck_center(side, t), h])
	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = 0.8
	pillar_mesh.bottom_radius = 1.1
	pillar_mesh.height = 1.0
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.mesh = pillar_mesh
	pm.instance_count = pillar_data.size()
	for i in range(pillar_data.size()):
		var c: Vector2 = pillar_data[i][0]
		var h: float = pillar_data[i][1]
		pm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, h - 1.4, 1)), Vector3(c.x, (h - 1.4) * 0.5, c.y)))
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pm
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.4, 0.4, 0.42)
	pmi.material_override = pillar_mat
	add_child(pmi)

func _build_buildings() -> void:
	var towers := []
	var houses := []
	var roofs := []
	var warehouses := []
	var park_blocks := [Vector2(50, -150), Vector2(-150, 250), Vector2(250, 50), Vector2(-350, 150)]
	var skip_blocks := [Vector2(-150, -150), Vector2(-250, -250)]
	for i in range(8):
		for j in range(8):
			var c := Vector2(-350.0 + 100.0 * i, -350.0 + 100.0 * j)
			if skip_blocks.has(c):
				continue
			if park_blocks.has(c):
				for t in range(6):
					_tree_positions.append(c + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-30.0, 30.0)))
				continue
			var dist_c := c.length()
			var height_factor := clampf(1.4 - dist_c / 420.0, 0.3, 1.4)
			var count := 1 + (randi() % 2)
			for b in range(count):
				var w := rng.randf_range(24.0, 44.0)
				var d := rng.randf_range(24.0, 44.0)
				var h := rng.randf_range(16.0, 55.0) * height_factor + rng.randf_range(0.0, 25.0)
				if dist_c < 220.0 and randf() < 0.3:
					h = rng.randf_range(70.0, 120.0)
				var cx := c.x + rng.randf_range(-10.0, 10.0)
				var cz := c.y + rng.randf_range(-10.0, 10.0)
				var x1 := cx - w * 0.5
				var x2 := cx + w * 0.5
				var z1 := cz - d * 0.5
				var z2 := cz + d * 0.5
				if distance_to_road(x1, z1) < 12.0 or distance_to_road(x2, z2) < 12.0:
					continue
				var tint := rng.randf_range(0.55, 0.85)
				var col := Color(tint * rng.randf_range(0.8, 1.05), tint, tint * rng.randf_range(0.9, 1.1))
				if randf() < 0.25:
					col = Color(0.5, 0.55, 0.65) * rng.randf_range(0.8, 1.1)
				towers.append({"x1": x1, "z1": z1, "x2": x2, "z2": z2, "h": h, "c": col})
				_register_building(x1, z1, x2, z2, h)
	for qx: float in [-1.0, 1.0]:
		for qz: float in [-1.0, 1.0]:
			for bi in range(2):
				for bj in range(2):
					var bx := 400.0 + 200.0 * bi
					var bz := 400.0 + 200.0 * bj
					var c2 := Vector2(qx * (bx + 100.0), qz * (bz + 100.0))
					for k in range(5):
						var hx := c2.x + rng.randf_range(-70.0, 70.0)
						var hz := c2.y + rng.randf_range(-70.0, 70.0)
						if distance_to_road(hx, hz) < 14.0:
							continue
						var roll := randf()
						if roll < 0.55:
							var w2 := rng.randf_range(10.0, 16.0)
							var d2 := rng.randf_range(8.0, 12.0)
							var h2 := rng.randf_range(4.0, 7.0)
							houses.append({"x1": hx - w2 * 0.5, "z1": hz - d2 * 0.5, "x2": hx + w2 * 0.5, "z2": hz + d2 * 0.5, "h": h2, "c": Color(rng.randf_range(0.6, 0.95), rng.randf_range(0.55, 0.9), rng.randf_range(0.5, 0.85))})
							roofs.append({"cx": hx, "cz": hz, "w": w2, "d": d2, "h": h2, "ang": 0.0 if randf() < 0.5 else PI * 0.5})
							_register_building(hx - w2 * 0.5, hz - d2 * 0.5, hx + w2 * 0.5, hz + d2 * 0.5, h2)
							if randf() < 0.7:
								_tree_positions.append(Vector2(hx + rng.randf_range(-28.0, 28.0), hz + rng.randf_range(-28.0, 28.0)))
						elif roll < 0.7:
							var w3 := rng.randf_range(30.0, 55.0)
							var d3 := rng.randf_range(20.0, 40.0)
							var h3 := rng.randf_range(7.0, 12.0)
							warehouses.append({"x1": hx - w3 * 0.5, "z1": hz - d3 * 0.5, "x2": hx + w3 * 0.5, "z2": hz + d3 * 0.5, "h": h3, "c": Color(rng.randf_range(0.4, 0.6), rng.randf_range(0.42, 0.55), rng.randf_range(0.4, 0.5))})
							_register_building(hx - w3 * 0.5, hz - d3 * 0.5, hx + w3 * 0.5, hz + d3 * 0.5, h3)
						else:
							_tree_positions.append(Vector2(hx, hz))
	for m in range(9):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(880.0, 1120.0)
		var mx := cos(ang) * rad
		var mz := sin(ang) * rad
		if distance_to_road(mx, mz) < 70.0:
			continue
		var r := rng.randf_range(24.0, 45.0)
		var h4 := rng.randf_range(35.0, 85.0)
		mesas.append({"x": mx, "z": mz, "r": r, "h": h4})
		var mesa_mesh := CylinderMesh.new()
		mesa_mesh.top_radius = r * 0.6
		mesa_mesh.bottom_radius = r * 1.3
		mesa_mesh.height = h4
		mesa_mesh.radial_segments = 9
		var mesa_mi := MeshInstance3D.new()
		mesa_mi.mesh = mesa_mesh
		var mesa_mat := StandardMaterial3D.new()
		mesa_mat.albedo_color = Color(0.62, 0.42, 0.28)
		mesa_mat.roughness = 1.0
		mesa_mi.material_override = mesa_mat
		mesa_mi.position = Vector3(mx, h4 * 0.5 - 4.0, mz)
		add_child(mesa_mi)
	_commit_boxes(towers, true)
	_build_roof_props()
	_commit_boxes(houses, false)
	_commit_boxes(warehouses, false)
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(1, 1, 1)
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.mesh = roof_mesh
	rm.instance_count = roofs.size() * 2
	var ridx := 0
	for r in roofs:
		var rise := float(r["h"]) * 0.7
		var run := float(r["d"]) * 0.5 + 1.0
		var slope := atan2(rise, run)
		var half := sqrt(run * run + rise * rise) + 0.5
		var rot := Basis(Vector3.UP, float(r["ang"]))
		for sgn: float in [-1.0, 1.0]:
			var local_b := Basis(Vector3(1, 0, 0), sgn * slope).scaled(Vector3(float(r["w"]) + 1.5, 0.4, half))
			var local_off := Vector3(0, rise * 0.5 + 0.2, sgn * run * 0.25)
			var world_off := rot * local_off
			rm.set_instance_transform(ridx, Transform3D(rot * local_b, Vector3(float(r["cx"]), float(r["h"]) + 0.1, float(r["cz"])) + world_off))
			ridx += 1
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rm
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.45, 0.2, 0.15)
	roof_mat.roughness = 1.0
	rmi.material_override = roof_mat
	add_child(rmi)

func _build_roof_props() -> void:
	if buildings.is_empty():
		return
	var prop_mesh := BoxMesh.new()
	prop_mesh.size = Vector3(1, 1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = prop_mesh
	var count := 0
	for b in buildings:
		if float(b["h"]) >= 8.0:
			count += 3
	mm.instance_count = maxi(count, 1)
	var idx := 0
	for b in buildings:
		var bh := float(b["h"])
		if bh < 8.0:
			continue
		var x1 := float(b["x1"]) + 2.0
		var z1 := float(b["z1"]) + 2.0
		var x2 := float(b["x2"]) - 2.0
		var z2 := float(b["z2"]) - 2.0
		var n := 3
		for k in range(n):
			var pw := rng.randf_range(1.5, 4.0)
			var ph := rng.randf_range(1.0, 2.6)
			var pd := rng.randf_range(1.5, 4.0)
			var px := rng.randf_range(x1, maxf(x1, x2 - pw))
			var pz := rng.randf_range(z1, maxf(z1, z2 - pd))
			mm.set_instance_transform(idx, Transform3D(Basis().scaled(Vector3(pw, ph, pd)), Vector3(px, bh + ph * 0.5, pz)))
			idx += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.52, 0.5, 0.48)
	mat.roughness = 0.95
	mmi.material_override = mat
	add_child(mmi)

func _commit_boxes(items: Array, windows: bool) -> void:
	if items.is_empty():
		return
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = windows
	mm.mesh = box
	mm.instance_count = items.size()
	for i in range(items.size()):
		var it: Dictionary = items[i]
		var w := float(it["x2"]) - float(it["x1"])
		var d := float(it["z2"]) - float(it["z1"])
		var h := float(it["h"])
		var cx := (float(it["x1"]) + float(it["x2"])) * 0.5
		var cz := (float(it["z1"]) + float(it["z2"])) * 0.5
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(w, h, d)), Vector3(cx, h * 0.5, cz)))
		mm.set_instance_color(i, it["c"])
		if windows:
			mm.set_instance_custom_data(i, Color(w, h, d, d))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if windows:
		mmi.material_override = building_mat
	else:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.95
		mmi.material_override = mat
	add_child(mmi)

func _build_specials() -> void:
	var garage := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(26, 8, 18)
	garage.mesh = gm
	garage.position = Vector3(garage_pos.x, 4.0, garage_pos.z)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.85, 0.45, 0.1)
	gmat.roughness = 0.8
	garage.material_override = gmat
	add_child(garage)
	_register_building(garage_pos.x - 13, garage_pos.z - 9, garage_pos.x + 13, garage_pos.z + 9, 8.0)
	for gi in range(3):
		var gl := OmniLight3D.new()
		var gang := -0.9 + 0.9 * float(gi)
		gl.position = Vector3(garage_pos.x + gang * 12.0, 5.5, garage_pos.z + 14.0)
		gl.omni_range = 18.0
		gl.light_energy = 1.6
		gl.light_color = Color(1.0, 0.85, 0.6)
		add_child(gl)
	var porch := OmniLight3D.new()
	porch.position = Vector3(garage_pos.x, 6.5, garage_pos.z + 10.5)
	porch.omni_range = 12.0
	porch.light_energy = 1.2
	porch.light_color = Color(1.0, 0.9, 0.7)
	add_child(porch)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(14, 5.5, 0.4)
	door.mesh = dm
	door.position = Vector3(garage_pos.x, 2.75, garage_pos.z + 9.2)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.2, 0.2, 0.22)
	door.material_override = dmat
	add_child(door)
	var sign := Label3D.new()
	sign.text = "REX'S GARAGE"
	sign.font_size = 220
	sign.pixel_size = 0.01
	sign.modulate = Color(1.0, 0.75, 0.2)
	sign.outline_size = 40
	sign.position = Vector3(garage_pos.x, 9.6, garage_pos.z + 9.4)
	add_child(sign)
	var field := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = stadium_radius - 2.0
	fm.bottom_radius = stadium_radius - 2.0
	fm.height = 0.3
	field.mesh = fm
	field.position = Vector3(stadium_pos.x, 0.15, stadium_pos.z)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.25, 0.55, 0.2)
	field.material_override = fmat
	add_child(field)
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(1, 1, 1)
	var wall_data: Array = []
	var segs_n := 40
	for i in range(segs_n):
		var ang := TAU * float(i) / float(segs_n)
		if absf(wrapf(ang, -PI, PI)) < stadium_gap + 0.12:
			continue
		wall_data.append(ang)
	var wm := MultiMesh.new()
	wm.transform_format = MultiMesh.TRANSFORM_3D
	wm.use_colors = true
	wm.mesh = wall_mesh
	wm.instance_count = wall_data.size()
	for i in range(wall_data.size()):
		var ang: float = wall_data[i]
		var px := stadium_pos.x + cos(ang) * stadium_radius
		var pz := stadium_pos.z + sin(ang) * stadium_radius
		var basis := Basis(Vector3.UP, -ang).scaled(Vector3(5.0, 14.0, 1.6))
		wm.set_instance_transform(i, Transform3D(basis, Vector3(px, 7.0, pz)))
		wm.set_instance_color(i, Color(0.75, 0.75, 0.78) if i % 2 == 0 else Color(0.85, 0.3, 0.25))
	var wmi := MultiMeshInstance3D.new()
	wmi.multimesh = wm
	var wall_mat := StandardMaterial3D.new()
	wall_mat.vertex_color_use_as_albedo = true
	wmi.material_override = wall_mat
	add_child(wmi)

func _build_props() -> void:
	var lamp_positions := []
	for e in edges:
		if bool(e["deck"]):
			continue
		var pa: Vector2 = e["pa"]
		var pb: Vector2 = e["pb"]
		var len: float = pa.distance_to(pb)
		var n := int(len / 55.0)
		for i in range(n):
			var t := (float(i) + 0.5) / float(n)
			var p := pa.lerp(pb, t)
			if maxf(absf(p.x), absf(p.y)) > 840.0:
				continue
			var dir := (pb - pa).normalized()
			var side := Vector2(-dir.y, dir.x) * (Data.ROAD_HALF + 1.6)
			if i % 2 == 1:
				side = -side
			lamp_positions.append(p + side)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.12
	pole_mesh.bottom_radius = 0.18
	pole_mesh.height = 1.0
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(1.4, 0.3, 0.5)
	var glow_mesh := PlaneMesh.new()
	glow_mesh.size = Vector2(11, 11)
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.mesh = pole_mesh
	pm.instance_count = lamp_positions.size()
	var hm := MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	hm.mesh = head_mesh
	hm.instance_count = lamp_positions.size()
	var gm := MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_3D
	gm.mesh = glow_mesh
	gm.instance_count = lamp_positions.size()
	for i in range(lamp_positions.size()):
		var p: Vector2 = lamp_positions[i]
		pm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, 6.5, 1)), Vector3(p.x, 3.25, p.y)))
		hm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, 6.5, p.y)))
		gm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, 0.12, p.y)))
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pm
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.3, 0.3, 0.32)
	pmi.material_override = pole_mat
	add_child(pmi)
	var hmi := MultiMeshInstance3D.new()
	hmi.multimesh = hm
	lamp_mat = ShaderMaterial.new()
	var lsh := Shader.new()
	lsh.code = LAMP_SHADER
	lamp_mat.shader = lsh
	hmi.material_override = lamp_mat
	add_child(hmi)
	var gmi := MultiMeshInstance3D.new()
	gmi.multimesh = gm
	glow_mat = ShaderMaterial.new()
	var gsh := Shader.new()
	gsh.code = GLOW_SHADER
	glow_mat.shader = gsh
	gmi.material_override = glow_mat
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gmi)
	while _tree_positions.size() < 340:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(410.0, 840.0)
		var tp := Vector2(cos(ang) * rad, sin(ang) * rad)
		if distance_to_road(tp.x, tp.y) > 16.0:
			_tree_positions.append(tp)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.25
	trunk_mesh.bottom_radius = 0.4
	trunk_mesh.height = 1.0
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 0.5
	leaf_mesh.height = 1.0
	leaf_mesh.radial_segments = 8
	leaf_mesh.rings = 4
	var tm := MultiMesh.new()
	tm.transform_format = MultiMesh.TRANSFORM_3D
	tm.mesh = trunk_mesh
	tm.instance_count = _tree_positions.size()
	var lm := MultiMesh.new()
	lm.transform_format = MultiMesh.TRANSFORM_3D
	lm.use_colors = true
	lm.mesh = leaf_mesh
	lm.instance_count = _tree_positions.size()
	for i in range(_tree_positions.size()):
		var p: Vector2 = _tree_positions[i]
		var g := terrain_height(p.x, p.y)
		var th := rng.randf_range(3.0, 5.5)
		var sc := rng.randf_range(2.5, 4.5)
		tm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, th, 1)), Vector3(p.x, g + th * 0.5, p.y)))
		lm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.3), sc)), Vector3(p.x, g + th + sc * 0.35, p.y)))
		var green := rng.randf_range(0.35, 0.6)
		lm.set_instance_color(i, Color(green * 0.7, green, green * 0.5))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tm
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.35, 0.25, 0.15)
	tmi.material_override = trunk_mat
	add_child(tmi)
	var lmi := MultiMeshInstance3D.new()
	lmi.multimesh = lm
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.roughness = 1.0
	lmi.material_override = leaf_mat
	add_child(lmi)
	var cacti := []
	for i in range(120):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(860.0, 1150.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		if distance_to_road(p.x, p.y) < 22.0:
			continue
		cacti.append(p)
	var cactus_mesh := CylinderMesh.new()
	cactus_mesh.top_radius = 0.35
	cactus_mesh.bottom_radius = 0.45
	cactus_mesh.height = 1.0
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.mesh = cactus_mesh
	cm.instance_count = cacti.size()
	for i in range(cacti.size()):
		var p: Vector2 = cacti[i]
		var g := terrain_height(p.x, p.y)
		var h := rng.randf_range(1.8, 3.5)
		cm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, h, 1)), Vector3(p.x, g + h * 0.5, p.y)))
	var cmi := MultiMeshInstance3D.new()
	cmi.multimesh = cm
	var cactus_mat := StandardMaterial3D.new()
	cactus_mat.albedo_color = Color(0.25, 0.5, 0.25)
	cmi.material_override = cactus_mat
	add_child(cmi)
	var rocks := []
	for i in range(140):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(830.0, 1170.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		if distance_to_road(p.x, p.y) < 16.0:
			continue
		rocks.append(p)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.5
	rock_mesh.height = 1.0
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 3
	var km := MultiMesh.new()
	km.transform_format = MultiMesh.TRANSFORM_3D
	km.mesh = rock_mesh
	km.instance_count = rocks.size()
	for i in range(rocks.size()):
		var p: Vector2 = rocks[i]
		var g := terrain_height(p.x, p.y)
		var s := rng.randf_range(0.8, 3.0)
		var b := Basis().scaled(Vector3(s, s * 0.6, s * rng.randf_range(0.7, 1.3))).rotated(Vector3.UP, rng.randf() * TAU)
		km.set_instance_transform(i, Transform3D(b, Vector3(p.x, g + s * 0.15, p.y)))
	var kmi := MultiMeshInstance3D.new()
	kmi.multimesh = km
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.5, 0.44, 0.38)
	kmi.material_override = rock_mat
	add_child(kmi)

func _build_water() -> void:
	var water := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(Data.RIVER_HALF * 2.6, 2400.0)
	water.mesh = wm
	water.position = Vector3(Data.RIVER_X, Data.WATER_Y, 0.0)
	water_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	water_mat.shader = sh
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	for bz in Data.BRIDGE_ZS:
		for sgn: float in [-1.0, 1.0]:
			var wall := MeshInstance3D.new()
			var wmesh := BoxMesh.new()
			wmesh.size = Vector3(120.0, 1.3, 0.7)
			wall.mesh = wmesh
			wall.position = Vector3(Data.RIVER_X, 0.65, bz + sgn * (Data.ROAD_HALF + 0.4))
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(0.55, 0.55, 0.58)
			wall.material_override = wmat
			add_child(wall)
		for px: float in [725.0, 795.0]:
			var pillar := MeshInstance3D.new()
			var pmm := BoxMesh.new()
			pmm.size = Vector3(2.0, 8.0, 2.0)
			pillar.mesh = pmm
			pillar.position = Vector3(px, -4.0, bz)
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(0.45, 0.45, 0.48)
			pillar.material_override = pmat
			add_child(pillar)

func _build_environment() -> void:
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_density = 0.0012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = false
	add_child(sun)
	building_mat = ShaderMaterial.new()
	var bsh := Shader.new()
	bsh.code = BUILDING_SHADER
	building_mat.shader = bsh
	var facade_tex := load("res://assets/textures/facade.png")
	if facade_tex != null:
		building_mat.set_shader_parameter("u_facade", facade_tex)

func _build_ramps() -> void:
	ramps = [
		{"x": 150.0, "z": 120.0, "ang": 0.0, "w": 10.0, "l": 18.0, "h": 4.5},
		{"x": 150.0, "z": 60.0, "ang": PI, "w": 10.0, "l": 18.0, "h": 4.5},
		{"x": -300.0, "z": -120.0, "ang": PI * 0.5, "w": 12.0, "l": 22.0, "h": 6.0},
		{"x": 200.0, "z": 740.0, "ang": 0.0, "w": 10.0, "l": 20.0, "h": 5.0},
		{"x": 830.0, "z": -40.0, "ang": PI, "w": 11.0, "l": 20.0, "h": 4.5},
		{"x": 900.0, "z": 600.0, "ang": 0.0, "w": 12.0, "l": 26.0, "h": 7.0},
		{"x": 0.0, "z": -1060.0, "ang": PI, "w": 16.0, "l": 44.0, "h": 12.0},
		{"x": -950.0, "z": -300.0, "ang": PI * 0.5, "w": 12.0, "l": 24.0, "h": 6.0},
	]
	drift_zones = [
		{"pos": Vector2(-250, 50), "r": 45.0},
		{"pos": Vector2(900, 600), "r": 60.0},
		{"pos": Vector2(250, -1000), "r": 70.0},
		{"pos": Vector2(-250, -250), "r": 26.0},
	]
	for r in ramps:
		var ang: float = r["ang"]
		var slope := atan2(float(r["h"]), float(r["l"]))
		var hyp := sqrt(pow(float(r["l"]), 2.0) + pow(float(r["h"]), 2.0))
		var mesh := BoxMesh.new()
		mesh.size = Vector3(float(r["w"]), 1.6, hyp)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var basis := Basis(Vector3(1, 0, 0), slope)
		var yaw := Basis(Vector3.UP, -ang)
		var ca := cos(ang)
		var sa := sin(ang)
		r["ca"] = ca
		r["sa"] = sa
		var mid_local := Vector3(0, float(r["h"]) * 0.5 - 0.8, float(r["l"]) * 0.5)
		var world_mid := yaw * (basis * mid_local)
		var g := terrain_height(float(r["x"]), float(r["z"]))
		mi.transform = Transform3D(yaw * basis, Vector3(float(r["x"]), g, float(r["z"])) + world_mid)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.6, 0.6, 0.62)
		rmat.roughness = 0.85
		mi.material_override = rmat
		add_child(mi)

func update_night(night: float, wet: float) -> void:
	if building_mat:
		building_mat.set_shader_parameter("u_night", night)
	if lamp_mat:
		lamp_mat.set_shader_parameter("u_night", night)
	if glow_mat:
		glow_mat.set_shader_parameter("u_night", night)
	if road_mat:
		road_mat.set_shader_parameter("u_wet", wet)

func update_sun(time_24: float, night: float) -> void:
	var day_angle := (time_24 - 6.0) / 12.0 * PI
	var elev := sin(day_angle) * 70.0 - 10.0
	sun.rotation_degrees = Vector3(-clampf(elev, -30.0, 80.0), time_24 * 15.0 - 90.0, 0.0)
	var day_light := clampf(sin(day_angle), 0.0, 1.0)
	var warm := clampf(1.0 - absf(sin(day_angle)) * 2.5, 0.0, 1.0)
	sun.light_energy = day_light * 1.3 + 0.06
	sun.light_color = Color(1.0, lerpf(1.0, 0.55, warm), lerpf(1.0, 0.3, warm))
	if night > 0.6:
		sun.light_energy = 0.22
		sun.light_color = Color(0.52, 0.6, 0.85)
	var top := Color(0.25, 0.5, 0.9).lerp(Color(0.045, 0.055, 0.14), night)
	var horizon := Color(0.75, 0.85, 0.95).lerp(Color(0.1, 0.11, 0.2), night)
	var sunrise := Color(1.0, 0.5, 0.25).lerp(Color(0.12, 0.1, 0.22), night)
	var sun_low := clampf(1.0 - absf(sin(day_angle)) * 3.0, 0.0, 1.0)
	horizon = horizon.lerp(sunrise, sun_low * (1.0 - night * 0.5))
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_bottom_color = horizon.darkened(0.4)
	sky_mat.ground_horizon_color = horizon
	env.ambient_light_energy = lerpf(1.0, 0.58, night)
	env.fog_light_color = horizon

func set_fog(density: float) -> void:
	env.fog_density = density

func make_checkpoint(color: Color) -> Node3D:
	var root := Node3D.new()
	var torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 5.4
	tm.outer_radius = 6.6
	tm.rings = 24
	tm.ring_segments = 10
	torus.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	torus.material_override = mat
	torus.rotation_degrees = Vector3(90, 0, 0)
	root.add_child(torus)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 2.2
	bm.bottom_radius = 3.2
	bm.height = 70.0
	bm.radial_segments = 8
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(color.r, color.g, color.b, 0.16)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.position.y = 35.0
	root.add_child(beam)
	root.set_meta("ring_mat", mat)
	return root

func make_marker(color: Color, label: String) -> Node3D:
	var root := Node3D.new()
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(color.r, color.g, color.b, 0.22)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.6
	bm.bottom_radius = 2.6
	bm.height = 40.0
	bm.radial_segments = 8
	beam.mesh = bm
	beam.material_override = bmat
	beam.position.y = 20.0
	root.add_child(beam)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 5.0
	dm.bottom_radius = 5.0
	dm.height = 0.2
	disc.mesh = dm
	disc.material_override = bmat
	disc.position.y = 0.2
	root.add_child(disc)
	var lab := Label3D.new()
	lab.text = label
	lab.font_size = 96
	lab.pixel_size = 0.012
	lab.modulate = color
	lab.outline_size = 24
	lab.position.y = 12.0
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(lab)
	return root

func edge_point(e_idx: int, t: float) -> Vector2:
	var e: Dictionary = edges[e_idx]
	return (e["pa"] as Vector2).lerp(e["pb"] as Vector2, clampf(t, 0.0, 1.0))

func edge_dir(e_idx: int) -> Vector2:
	var e: Dictionary = edges[e_idx]
	return ((e["pb"] as Vector2) - (e["pa"] as Vector2)).normalized()

func lane_point(e_idx: int, t: float, reverse: bool) -> Vector3:
	var e: Dictionary = edges[e_idx]
	var dir := ((e["pb"] as Vector2) - (e["pa"] as Vector2)).normalized()
	if reverse:
		dir = -dir
	var right := Vector2(-dir.y, dir.x)
	var base := (e["pa"] as Vector2).lerp(e["pb"] as Vector2, clampf(t, 0.0, 1.0))
	var p := base + right * 3.5
	var y := ground_height(p.x, p.y)
	return Vector3(p.x, y, p.y)

func spawn_on_road(near: Vector2, r_min: float, r_max: float) -> Dictionary:
	var tries := 60
	while tries > 0:
		tries -= 1
		var e_idx := randi() % edges.size()
		var e: Dictionary = edges[e_idx]
		var t := randf()
		var p := (e["pa"] as Vector2).lerp(e["pb"] as Vector2, t)
		var d := p.distance_to(near)
		if d >= r_min and d <= r_max:
			return {"edge": e_idx, "t": t, "pos": p, "deck": bool(e["deck"])}
	for e_idx in range(edges.size()):
		var e: Dictionary = edges[e_idx]
		var p: Vector2 = e["pa"]
		var d := p.distance_to(near)
		if d >= r_min * 0.5:
			return {"edge": e_idx, "t": 0.1, "pos": p, "deck": bool(e["deck"])}
	return {"edge": 0, "t": 0.5, "pos": Vector2.ZERO, "deck": false}

func road_snap(pos: Vector2) -> Dictionary:
	var best_d := 1e9
	var best := {"edge": 0, "t": 0.0, "pos": pos}
	for e_idx in range(edges.size()):
		var e: Dictionary = edges[e_idx]
		var pa: Vector2 = e["pa"]
		var pb: Vector2 = e["pb"]
		var ab := pb - pa
		var l2 := ab.length_squared()
		if l2 < 0.01:
			continue
		var t := clampf((pos - pa).dot(ab) / l2, 0.0, 1.0)
		var p := pa.lerp(pb, t)
		var d := p.distance_to(pos)
		if d < best_d:
			best_d = d
			best = {"edge": e_idx, "t": t, "pos": p}
	return best

func route_positions(route: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for wp in route:
		var x := float(wp[0])
		var z := float(wp[1])
		out.append(Vector3(x, ground_height(x, z), z))
	return out

func next_edge_choice(node_idx: int, from_dir: Vector2, prev_edge: int) -> int:
	var options: Array = node_edges[node_idx]
	if options.is_empty():
		return prev_edge
	if options.size() == 1:
		return int(options[0])
	var candidates: Array = []
	for e_idx in options:
		if e_idx == prev_edge:
			continue
		var e: Dictionary = edges[e_idx]
		var na: int = e["a"]
		var dir := ((e["pb"] as Vector2) - (e["pa"] as Vector2)).normalized()
		if na != node_idx:
			dir = -dir
		candidates.append([e_idx, dir.dot(from_dir)])
	candidates.sort_custom(func(a, b): return a[1] > b[1])
	var pick: Array = candidates[0]
	if candidates.size() > 1 and randf() < 0.35:
		pick = candidates[1]
	return int(pick[0])
