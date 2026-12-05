// Solid sprite for enemy bullets: bright fill, white core and a dark rim so the
// shape stays readable on any background. Same instance layout as sprite_add.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 colors[48];
uniform vec4 shapes[48];
uniform float lag = 0.0;

varying vec3 v_col;
varying float v_alpha;
varying float v_core;
varying float v_mode;
varying float v_seed;
varying vec2 v_world;
varying float v_landed;
varying float v_grow;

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
	float sp = length(vel);
	vec2 d = sp > 0.001 ? vel / sp : vec2(0.0, -1.0);
	vec2 perp = vec2(d.y, -d.x);
	// A landed pool (it moves straight down the screen with the ground) is drawn on a larger
	// square, to make room for the scar round it.
	v_landed = (sh.w > 3.5 && abs(vel.x) < 0.001 && vel.y > 0.0) ? 1.0 : 0.0;
	v_grow = 1.0 + 0.4 * v_landed;
	vec2 w = (perp * (VERTEX.x * sh.x) + d * (VERTEX.z * sh.y)) * v_grow - vel * lag;
	VERTEX = vec3(w.x, 0.0, w.y);
	v_col = colors[k].rgb;
	v_alpha = colors[k].a;
	v_core = sh.z;
	v_mode = sh.w;
	// Where this point is on the ground: the pool's pattern is fixed there, so a blob that is still
	// moving slides smoothly over it instead of changing in steps.
	v_world = MODEL_MATRIX[3].xz + w;
	v_seed = 0.0;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * v_grow;
	float d = length(p);
	if (v_mode > 3.5) {
		// A pool on the ground (acid, fire): a churning surface with a ragged, clearly marked edge.
		// The edge stays close to the real size of the hazard, so what you see is what hurts.
		float ang = atan(p.y, p.x);
		float edge = 0.9 + 0.05 * sin(ang * 5.0 + TIME * 1.3) + 0.04 * sin(ang * 9.0 - TIME * 2.1);
		vec2 q = v_world * 0.55;
		float churn = vnoise(q + vec2(TIME * 0.5, -TIME * 0.35)) * 0.6 + vnoise(q * 2.3 - vec2(TIME * 0.4, TIME * 0.6)) * 0.4;
		float bubbles = smoothstep(0.68, 0.8, vnoise(q * 3.1 + vec2(0.0, TIME * 0.9)));
		vec3 c = v_col * (0.45 + 1.1 * churn) + vec3(1.0) * bubbles * 0.35;
		float band = smoothstep(edge - 0.12, edge - 0.03, d);
		c = mix(c, v_col * 1.7 + vec3(0.08), band);              // bright lip
		float alpha = smoothstep(edge, edge - 0.03, d) * mix(v_alpha * (0.75 + 0.5 * churn), 0.95, band);
		if (v_landed > 0.5) {
			// Lying on the ground it has eaten into it: a ragged apron of dark, blistered tissue
			// spreads a little way out from the pool, so it belongs to the land it sits on.
			float reach = 1.18 + 0.12 * sin(ang * 3.0 + v_world.x * 0.3) + 0.08 * sin(ang * 7.0 - v_world.y * 0.4);
			float blister = smoothstep(0.62, 0.8, vnoise(v_world * 1.9)) * 0.5;
			// (Dark tissue round an acid pool; charred ground round a patch of fire.)
			vec3 scar_base = mix(vec3(0.13, 0.025, 0.15), vec3(0.07, 0.04, 0.03), step(v_col.g * 1.6, v_col.r));
			vec3 scar = mix(scar_base, v_col * 0.12, 0.25) * (0.45 + 0.6 * vnoise(v_world * 0.9) + blister);
			float outside = smoothstep(edge - 0.03, edge, d);
			c = mix(c, scar, outside);
			alpha = max(alpha, outside * smoothstep(reach, reach - 0.1, d) * 0.92);
		}
		ALBEDO = c;
		ALPHA = alpha;
	} else {
	float core = smoothstep(v_core, v_core * 0.4, d);
	float rim = smoothstep(0.66, 0.8, d);
	vec3 c = mix(v_col, vec3(1.8), core);
	c = mix(c, vec3(0.03, 0.0, 0.04), rim);
	ALBEDO = c;
	ALPHA = smoothstep(1.0, 0.9, d) * v_alpha;
	}
}
