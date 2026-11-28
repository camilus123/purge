// Additive effect sprites (sparks, flashes, beams, fire, shock rings), drawn through a MultiMesh.
// Same instance layout as sprite_add: INSTANCE_CUSTOM = (kind, fade, velocity.x, velocity.y),
// where fade runs from 1 (just spawned) to 0. shapes[k].w picks the look:
//   0 glow with a white core, 1 fire puff that swells and breaks up, 2 expanding ring.
// The unused Y scale of the instance transform carries a random seed for the puffs.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 colors[48];
uniform vec4 shapes[48];
uniform float lag = 0.0;

varying vec3 v_col;
varying float v_core;
varying float v_fade;
varying float v_mode;
varying float v_seed;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	int k = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 sh = shapes[k];
	vec2 vel = INSTANCE_CUSTOM.zw;
	float fade = INSTANCE_CUSTOM.y;
	float sp = length(vel);
	vec2 d = sp > 0.001 ? vel / sp : vec2(0.0, -1.0);
	vec2 perp = vec2(d.y, -d.x);
	float grow = 1.0;
	if (sh.w > 1.5) {
		grow = mix(1.0, 0.12, fade);          // ring: opens out
	} else if (sh.w > 0.5) {
		grow = mix(1.35, 0.55, fade * fade);  // puff: swells quickly, then slowly
	}
	vec2 w = (perp * (VERTEX.x * sh.x) + d * (VERTEX.z * sh.y)) * grow - vel * lag;
	VERTEX = vec3(w.x, 0.0, w.y);
	v_col = colors[k].rgb;
	v_core = sh.z;
	v_fade = fade;
	v_mode = sh.w;
	v_seed = MODEL_MATRIX[1][1] * 37.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (v_mode > 1.5) {
		float ring = 1.0 - smoothstep(0.0, 0.14, abs(d - 0.82));
		ALBEDO = v_col * ring * v_fade * v_fade;
	} else if (v_mode > 0.5) {
		// A ball of fire with a ragged edge: white hot at first, cooling to its colour, then to embers.
		float n = vnoise(p * 2.2 + v_seed) * 0.6 + vnoise(p * 5.0 - v_seed) * 0.4;
		float body = smoothstep(1.0, 0.25, d + (n - 0.5) * 0.9 + (1.0 - v_fade) * 0.35);
		vec3 hot = mix(v_col, vec3(1.0, 0.95, 0.8) * 2.2, smoothstep(0.6, 1.0, v_fade) * (1.0 - d));
		vec3 ember = v_col * vec3(0.8, 0.3, 0.15);
		ALBEDO = mix(ember, hot, smoothstep(0.0, 0.5, v_fade)) * body * smoothstep(0.0, 0.25, v_fade);
	} else {
		float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
		float core = smoothstep(v_core, v_core * 0.3, d);
		ALBEDO = (v_col * glow + vec3(core)) * v_fade;
	}
}
