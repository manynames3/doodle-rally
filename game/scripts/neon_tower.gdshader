shader_type spatial;

// Keep a human-sized storey pitch on differently sized instanced towers.
varying vec2 facade;
varying float seed;
varying float side;

void vertex() {
	vec3 dimensions = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float bays = max(3.0, round(mix(dimensions.x, dimensions.z, abs(NORMAL.x)) / 3.0));
	facade = vec2((VERTEX.x * abs(NORMAL.z) + VERTEX.z * abs(NORMAL.x) + 0.5) * bays,
		(VERTEX.y + 0.5) * round(dimensions.y / 4.0));
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.0713, 0.033)));
	side = 1.0 - abs(NORMAL.y);
}

void fragment() {
	vec2 cell = fract(facade);
	vec2 index = floor(facade);
	float lit = fract(52.982 * fract(dot(index, vec2(0.06711, 0.005837)) + seed));
	float fade = 1.0 - smoothstep(0.12, 0.78, max(fwidth(facade.x), fwidth(facade.y)));
	vec2 edge = abs(cell - 0.5);
	float glass = (1.0 - smoothstep(0.32, 0.4, edge.x)) * (1.0 - smoothstep(0.1, 0.2, edge.y));
	float band = float(mod(index.y, 8.0) < 1.0) * (1.0 - smoothstep(0.04, 0.11, edge.y));
	vec3 neon = mix(vec3(0.04, 0.77, 1.0), vec3(0.86, 0.09, 0.64), smoothstep(0.32, 0.74, seed));
	vec3 panes = mix(neon, vec3(1.0, 0.63, 0.2), step(0.96, lit));
	ALBEDO = vec3(0.025, 0.035, 0.105) * (0.5 + seed);
	METALLIC = 0.44;
	ROUGHNESS = 0.39;
	EMISSION = side * (neon * 0.026 + fade * (panes * glass * smoothstep(0.65, 0.98, lit) * 0.48 + neon * band * 0.86));
}
