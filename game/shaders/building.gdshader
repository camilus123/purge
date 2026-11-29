// City buildings, drawn as scaled boxes through a MultiMesh. Everything is worked out from the
// box's own size: rows of windows on the walls (some lit), a parapet, roof machinery and, on
// tall towers, a helipad. COLOR.rgb is the wall colour, COLOR.a a random number per building.
shader_type spatial;

uniform float lit_fraction = 0.06;                                  // share of windows with the light on
uniform vec3 window_light : source_color = vec3(1.0, 0.8, 0.5);
uniform float window_glow = 2.2;
uniform float ruin = 0.0;                                           // 0..1 burnt out: sooty walls, broken glass
uniform vec3 growth : source_color = vec3(0.0);                     // tint creeping up the walls (Bloom)
uniform float growth_amount = 0.0;

varying vec3 v_local;
varying vec3 v_nrm;
varying vec3 v_dims;
varying vec3 v_col;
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
	v_dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_local = VERTEX * v_dims;
	v_nrm = NORMAL;
	v_col = COLOR.rgb;
	v_seed = COLOR.a * 97.0;
}

void fragment() {
	vec3 col = v_col;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float height = v_local.y + v_dims.y * 0.5;       // metres above the street

	if (abs(v_nrm.y) > 0.5) {
		// Roof: a raised edge, a darker deck, and blocks of machinery.
		vec2 p = v_local.xz;
		float edge = min(v_dims.x * 0.5 - abs(p.x), v_dims.z * 0.5 - abs(p.y));
		float parapet = 1.0 - smoothstep(0.22, 0.3, edge);
		col = mix(col * 0.62, col * 1.25, parapet);
		vec2 g = p / 1.15 + v_seed;
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float unit = step(0.72, hash(cell)) * step(0.18, f.x) * step(f.x, 0.82) * step(0.2, f.y) * step(f.y, 0.8) * (1.0 - parapet) * step(0.6, edge);
		col = mix(col, vec3(0.5, 0.52, 0.55) * (0.5 + 0.5 * hash(cell + 3.0)), unit * 0.8);
		if (v_dims.y > 13.0 && min(v_dims.x, v_dims.z) > 3.4) {
			// Tall towers get a helipad.
			float r = length(p);
			float ring = (1.0 - smoothstep(0.0, 0.08, abs(r - 1.25))) + step(abs(p.x), 0.12) * step(abs(p.y), 0.7)
					+ step(abs(p.y), 0.12) * step(abs(p.x), 0.5) + step(abs(abs(p.x) - 0.5), 0.12) * step(abs(p.y), 0.7);
			col = mix(mix(col, vec3(0.2, 0.22, 0.24), step(r, 1.4)), vec3(0.85, 0.8, 0.5), clamp(ring, 0.0, 1.0) * step(r, 1.4));
		}
		col *= 1.0 - ruin * 0.5 * vnoise(p * 0.9 + v_seed);
	} else {
		// Wall: floors of windows. Some buildings have separate windows, some long glass bands.
		float along = abs(v_nrm.x) > 0.5 ? v_local.z : v_local.x;
		float floor_h = 1.25;
		float bay = 0.95;
		vec2 g = vec2(along / bay + 0.5, height / floor_h);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float banded = step(0.62, hash(vec2(v_seed, 1.0)));
		float wx = mix(step(0.22, f.x) * step(f.x, 0.78), 1.0, banded);
		float window = wx * step(0.3, f.y) * step(f.y, 0.78) * step(1.0, cell.y) * step(height, v_dims.y - 0.35);
		float pane = hash(cell + v_seed);
		vec3 glass = mix(vec3(0.05, 0.08, 0.12), vec3(0.16, 0.24, 0.34), pane);
		float broken = step(1.0 - ruin * 0.7, hash(cell + v_seed + 7.0));
		glass = mix(glass, vec3(0.01), broken);
		col *= 0.88 + 0.12 * hash(vec2(cell.y, v_seed));       // floors differ a little in shade
		col = mix(col, glass, window);
		rough = mix(0.85, 0.18, window * (1.0 - broken));
		metal = window * 0.35 * (1.0 - broken);
		float lit = step(pane, lit_fraction) * window;
		emit = window_light * window_glow * lit * (0.55 + 0.45 * hash(cell + v_seed + 2.0));
		// Soot rising from the street on burnt buildings, growth creeping up on infested ones.
		float climb = smoothstep(v_dims.y * (0.3 + 0.5 * vnoise(vec2(along * 0.6, v_seed))), 0.0, height);
		col = mix(col, col * 0.25, ruin * (0.35 + 0.65 * climb) * (1.0 - lit));
		col = mix(col, growth, growth_amount * climb * (0.5 + 0.5 * vnoise(vec2(along, height) * 1.3 + v_seed)));
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
