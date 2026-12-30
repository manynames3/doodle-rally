shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Both projections are fixed on the moving mesh. Never select an image by
// camera angle. Blend on the temple, outside the eyes and cheek markings.
uniform sampler2D face_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nape_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 coat : source_color;
uniform sampler2D fibres : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool groomed = false;
uniform vec4 iris_tint : source_color = vec4(0.0);
uniform bool cornea = false;

instance uniform vec4 track_rim = vec4(0.0);
varying float lid_height;

void vertex() {
	lid_height = length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec4 front = texture(face_map,UV);
	// The eye domes carry the open eyes. Underneath, use the fur above
	// and below the orbit and a curved lid for the closed blink.
	vec2 lid = (COLOR.gb-0.5)*4.0;
	float dist = length(lid);
	if (dist < 1.27 && COLOR.r > 0.60) {
		float curve = lid.y-0.14+0.21*lid.x*lid.x;
		vec2 dy = vec2(0.0,0.057);
		vec3 upper = textureLod(face_map,UV-dy*(1.28+lid.y),3.15).rgb;
		vec3 lower = textureLod(face_map,UV+dy*(1.16-lid.y),3.15).rgb;
		vec3 skin = mix(upper,lower,smoothstep(-0.34,0.24,curve));
		skin *= mix(0.018,1.0,smoothstep(0.038,0.094,abs(curve)));
		front.rgb = mix(skin,front.rgb,smoothstep(1.05,1.27,dist));
	}
	if (cornea) {
		if (iris_tint.a > 0.5) {
			// Retain the light reflected in each real iris while changing
			// the hue of the gold rim. Keep the original lids and lashes.
			vec2 pos = vec2(abs(UV2.x*512.0-256.0)-42.75,UV2.y*512.0-153.5);
			float radius = length(pos/vec2(20.85,18.9));
			vec2 chart = UV2;
			chart.x -= sign(chart.x-0.5)*.003*(1.0-smoothstep(.4,.99,radius));
			vec3 reference = texture(nape_map,chart).rgb;
			float neutral = min(reference.r,min(reference.g,reference.b));
			float transmission = (.20+.83*reference.g)*(.65+.37*smoothstep(-12.,11.,pos.y));
			vec3 natural = vec3(neutral) + (reference.r-neutral)*iris_tint.rgb*transmission;
			float border = smoothstep(.986,1.186,radius);
			front.rgb = mix(natural,front.rgb,border);
		}
		ALBEDO = front.rgb * 0.42 * smoothstep(0.10,0.36,lid_height);
		EMISSION = front.rgb * 0.43 * smoothstep(0.10,0.36,lid_height);
		ROUGHNESS = 0.5;
		SPECULAR = 0.017;
	} else {
		vec4 rear = texture(nape_map,UV2);
		float weight = smoothstep(0.0,1.0,COLOR.r);
		// Alpha is only a confidence mask at the edge of the source cutout.
		// Prefer the other chart there, then use the driver's base colour.
		weight = mix(weight,1.0,1.0-smoothstep(0.65,0.96,rear.a));
		weight *= smoothstep(0.65,0.96,front.a);
		vec4 painted = mix(rear,front,weight);
		vec3 pigment = mix(coat.rgb,painted.rgb,smoothstep(0.65,0.99,painted.a));
		if (groomed) {
			// Keep fine fur attached to the face. Mask the nose, eyelids
			// and tongue and let the mip chain filter it at race distance.
			vec2 p = UV-vec2(0.5,0.38);
			float muzzle = smoothstep(.85,1.36,length(p/vec2(.064,.108)));
			float fur = mix(1.0,muzzle*smoothstep(1.1,1.38,dist),weight);
			float fade = 1.0-smoothstep(.002,.007,length(fwidth(UV)));
			float groom = texture(fibres,(UV+vec2(0.0,0.62*abs(p.x)))*vec2(2.7,3.1)).r;
			float nape = texture(fibres,UV2*vec2(2.6,3.2)).r;
			float hair = mix(nape,groom,weight)-.5;
			pigment *= mix(1.0,.87+hair*1.50,fur*fade);
			float luma = dot(pigment,vec3(.21,.715,.075));
			pigment = mix(pigment,vec3(luma),.085);
			// Bring out the nose leather and local contrast along the muzzle.
			float nose = smoothstep(.015,.15,pigment.r-pigment.g)*smoothstep(.18,.55,pigment.r);
			pigment *= 1.0 - nose*(1.0-muzzle)*weight*.34;
		}
		// The artwork contains its own soft fill. Leave room for track light
		// and shadow without clipping the pale muzzle or the eye highlights.
		ALBEDO = pigment * 0.42;
		EMISSION = pigment * 0.43;
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
		vec3 tint = track_rim.rgb;
		if (track_rim.a > 0.0) {
			tint = mix(tint, vec3(1.0, 0.13, 0.62) * track_rim.a, smoothstep(-0.4, 0.4, NORMAL.x));
		}
		EMISSION += tint * edge * (1.0 - weight * 0.85);
		ROUGHNESS = 0.89;
		SPECULAR = 0.055;
	}
}
