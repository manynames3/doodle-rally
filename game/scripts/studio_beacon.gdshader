shader_type spatial;
uniform float flow_time = 0.0;
varying float level;

void vertex() {
	level = VERTEX.y;
}

void fragment() {
	float light = smoothstep(0.6, 0.9, COLOR.b);
	float wave = sin(level * 0.45 - flow_time * 2.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.49;
	EMISSION = COLOR.rgb * light * (1.45 + 0.38 * wave);
}
