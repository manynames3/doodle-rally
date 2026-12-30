shader_type sky;

uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 toward_sun;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float facing = max(dot(EYEDIR, toward_sun), 0.0);
	vec3 peach = mix(vec3(0.96, 0.44, 0.32), vec3(1.45, 0.57, 0.17), pow(facing, 6.0));
	vec3 blue = mix(vec3(0.102, 0.23, 0.55), vec3(0.036, 0.15, 0.50), smoothstep(0.22, 0.85, h));
	vec3 sky_color = mix(peach, blue, smoothstep(0.0, 0.34, h));
	vec2 uv = EYEDIR.xz / (h + 0.18) * 0.15;
	float n = texture(cloud_noise, uv).r * 0.73 + texture(cloud_noise, uv * 3.6).r * 0.27;
	float cover = smoothstep(0.48, 0.65, n) * smoothstep(0.015, 0.1, h);
	vec3 clouds = mix(vec3(1.3, 0.57, 0.31), vec3(0.32, 0.21, 0.42), smoothstep(0.51, 0.69, n));
	sky_color = mix(sky_color, clouds, cover * 0.84);
	float radius = distance(EYEDIR, toward_sun);
	sky_color += vec3(0.87, 0.33, 0.085) * (exp(-radius * 7.0) + 1.45 * exp(-radius * 23.0));
	sky_color += vec3(5.0, 3.1, 1.3) * (1.0 - smoothstep(0.044, 0.047, radius));
	COLOR = mix(sky_color, vec3(0.10, 0.23, 0.32), smoothstep(0.0, 0.35, -EYEDIR.y));
}
