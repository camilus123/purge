// Parts of the hand-made landmarks on a stage map (a bridge tower, a dome, a chimney). One flat
// colour per part, lit by the ground's own sun like the buildings round it. Tall glass parts can
// have rows of windows, some lit at dusk; any part can glow (lamps, lit clock faces).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 albedo : source_color = vec3(0.6);
uniform vec3 emission : source_color = vec3(0.0);
uniform float brightness = 0.62;
uniform vec3 light_tint : source_color = vec3(1.0);
uniform float windows = 0.0;             // 1 = rows of windows on the upright faces
uniform float lit_fraction = 0.0;        // share of those windows with the light on
uniform vec3 window_light : source_color = vec3(1.0, 0.8, 0.5);

varying vec3 v_nrm;
varying vec3 v_at;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_nrm = mat3(MODEL_MATRIX) * NORMAL;
	// Position within the landmark (not the world), so its windows stay put as the ground scrolls.
	v_at = VERTEX;
}

void fragment() {
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	vec3 n = normalize(v_nrm);
	vec3 col = albedo * (0.5 + 0.75 * clamp(dot(n, sun), 0.0, 1.0));
	vec3 lamp = emission;
	if (windows > 0.5 && abs(n.y) < 0.75) {
		float along = abs(n.x) > abs(n.z) ? v_at.z : v_at.x;
		vec2 cell = vec2(along / 0.5, v_at.y / 0.45);
		vec2 w = fract(cell);
		float window = step(0.22, w.x) * step(w.x, 0.78) * step(0.3, w.y) * step(w.y, 0.8);
		col = mix(col, col * 0.35, window * 0.7);
		lamp += window_light * 1.7 * window * step(1.0 - lit_fraction, hash(floor(cell) + 3.0));
	}
	ALBEDO = col * light_tint * brightness + lamp;
}
