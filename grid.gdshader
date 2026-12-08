shader_type spatial;

uniform vec3 base_col : source_color = vec3(0.53, 0.55, 0.57);
uniform vec3 line_col : source_color = vec3(0.72, 0.75, 0.78);
uniform vec3 major_col : source_color = vec3(0.88, 0.90, 0.93);
uniform float range_half = 380.0;

float grid_line(vec2 p, float size, float w) {
	vec2 q = abs(fract(p / size - 0.5) - 0.5) * size;
	float fw = fwidth(p.x) + fwidth(p.y);
	return 1.0 - smoothstep(w, w + fw * 1.6, min(q.x, q.y));
}

void fragment() {
	vec2 p = UV * range_half * 2.0 - range_half;
	float g1 = grid_line(p, 10.0, 0.03);
	float g2 = grid_line(p, 50.0, 0.06);
	float edge = 1.0 - smoothstep(range_half - 12.0, range_half, max(abs(p.x), abs(p.y)));
	vec3 col = base_col;
	col = mix(col, line_col, g1 * 0.45);
	col = mix(col, major_col, g2 * 0.8);
	col = mix(vec3(0.42, 0.44, 0.46), col, edge);
	ALBEDO = col;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
