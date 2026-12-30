shader_type spatial;

// The two light strips are continuous along the route. Intersect a reflected
// view ray with their height in the local road frame, even around bends.
uniform sampler2D asphalt : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 rail;
uniform float width;
uniform vec3 left_light : source_color;
uniform vec3 right_light : source_color;

void fragment() {
	vec2 road = vec2((UV.x - 0.5) * width, UV.y * 15.0);
	float patches = texture(asphalt, road * vec2(0.049, 0.033)).r;
	float grit = texture(asphalt, road * 0.31).r;
	float wet = smoothstep(0.32, 0.62, patches + (grit - 0.5) * 0.32);
	vec3 pores = texture(grain, UV).rgb;
	ALBEDO = mix(vec3(0.018, 0.033, 0.087), vec3(0.006, 0.011, 0.036), wet) * (0.65 + grit * 0.7);
	METALLIC = 0.16;
	ROUGHNESS = mix(0.49, 0.135, wet);
	SPECULAR = 0.72;
	NORMAL_MAP = pores;
	NORMAL_MAP_DEPTH = mix(0.20, 0.045, wet);

	float cosine = max(dot(VIEW, NORMAL), 0.075);
	float reflected_x = road.x - rail.y * dot(VIEW, TANGENT) / cosine;
	reflected_x += (grit - 0.5) * 0.72 + (pores.x - 0.5) * 0.6;
	float delta = abs(abs(reflected_x) - rail.x);
	float spread = mix(1.1, 0.32, wet) + min(fwidth(reflected_x), 0.7);
	float strip = 1.0 - smoothstep(0.0, spread, delta);
	float spill = exp2(-delta * 0.82);
	float fresnel = 0.45 + 0.55 * pow(1.0 - min(cosine, 1.0), 3.0);
	vec3 tint = mix(left_light, right_light, smoothstep(-1.5, 1.5, reflected_x));
	EMISSION = tint * (strip * 1.18 + spill * 0.46) * fresnel * (0.16 + 0.84 * wet);
}
