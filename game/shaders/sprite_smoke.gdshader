// Smoke puffs: dark, soft, ragged, blended over the scene (not additive), swelling as they fade.
// Same instance layout as the other sprite shaders; fade runs from 1 to 0.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 colors[48];
uniform vec4 shapes[48];
uniform float lag = 0.0;

varying vec3 v_col;
varying float v_alpha;
varying float v_fade;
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
	float fade = INSTANCE_CUSTOM.y;
	float grow = mix(1.6, 0.5, fade);
	vec2 w = vec2(VERTEX.x * sh.x, VERTEX.z * sh.y) * grow - INSTANCE_CUSTOM.zw * lag;
	VERTEX = vec3(w.x, 0.0, w.y);
	v_col = colors[k].rgb;
	v_alpha = colors[k].a;
	v_fade = fade;
	v_seed = MODEL_MATRIX[1][1] * 37.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float n = vnoise(p * 2.0 + v_seed) * 0.6 + vnoise(p * 4.6 - v_seed) * 0.4;
	float body = smoothstep(1.0, 0.2, d + (n - 0.5) * 0.8);
	// Lit from within while young (the fire below), cold and grey afterwards.
	vec3 warm = v_col + vec3(0.55, 0.22, 0.05) * smoothstep(0.75, 1.0, v_fade);
	ALBEDO = warm * (0.7 + 0.6 * n);
	ALPHA = body * v_alpha * smoothstep(0.0, 0.5, v_fade) * smoothstep(1.0, 0.9, v_fade);
}
