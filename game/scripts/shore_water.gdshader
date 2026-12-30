shader_type spatial;
render_mode specular_disabled;

uniform float flow_time = 0.0;
uniform vec3 toward_sun;
varying vec2 position_xz;

void vertex() {
	position_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Broad swells bend the shorter ripples to break up repeating glints.
	vec2 p = position_xz;
	p += sin(p.yx * vec2(0.23, 0.38) + flow_time * vec2(0.27, -0.36)) * 2.7;
	float a = sin(dot(p, vec2(0.56, 0.41)) + flow_time * 0.85);
	float b = sin(dot(p, vec2(-0.43, 0.88)) + flow_time * 1.15);
	float c = sin(dot(p, vec2(1.15, 2.61)) + flow_time * 1.92 + a + 1.7 * b);
	float d = sin(dot(p, vec2(3.41, -1.46)) - flow_time * 1.6 + b);
	float fade = 1.0 - 0.78 * smoothstep(1.2, 6.5, length(fwidth(position_xz)));
	vec2 slope = (vec2(a, b) + vec2(c, d) * 0.72) * 0.10 * fade;
	vec3 normal_world = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = mat3(VIEW_MATRIX) * normal_world;
	vec3 ray = reflect(-VIEW, NORMAL);
	float glint = clamp(dot(ray, mat3(VIEW_MATRIX) * toward_sun), 0.0, 1.0);
	float rim = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	ALBEDO = vec3(0.014, 0.27, 0.35) * (0.96 + (a + b) * 0.06);
	ROUGHNESS = 0.38;
	SPECULAR = 0.24;
	EMISSION = vec3(1.0, 0.41, 0.09) * rim * (0.46 * pow(glint, 35.0) + 1.95 * fade * pow(glint, 250.0));
}
