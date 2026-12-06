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


// The cloud layer is painted on the ground; anything standing under a cloud is hidden by it too.
uniform float cloud_cover = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.92, 0.94, 0.97);
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);
uniform float ground_level = -34.0;

varying vec3 v_nrm;
varying vec3 v_at;
varying vec3 v_world;

#include "ground_height.gdshaderinc"

// How much cloud lies over this point (x) and its colour there (yzw). Looked up for every pixel,
// where the line of sight meets level ground, exactly as the ground does it: a wide roof has
// only a few corners, and a cloud edge worked out there cuts straight across it.
vec4 cloud_over(vec3 world, vec3 eye) {
	float k = (eye.y - ground_level) / max(eye.y - world.y, 1.0);
	vec2 level = eye.xz + (world.xz - eye.xz) * k;
	vec2 cq = (vec2(level.x, level.y - scroll) + map_offset + vec2(0.0, -scroll * 0.9)) * 0.017 + vec2(TIME * 0.01, 0.0);
	float c = cloud_density(cq, cloud_cover);
	if (c <= 0.001) {
		return vec4(0.0);
	}
	float toward_sun = cloud_density(cq + vec2(0.05, 0.075) * 0.35, cloud_cover);
	float lit = clamp(1.0 - (toward_sun - c) * 1.6 - c * 0.18, 0.0, 1.0);
	return vec4(c * 0.88, mix(cloud_color * vec3(0.55, 0.6, 0.7), cloud_color * 1.08, lit));
}


void vertex() {
	v_nrm = mat3(MODEL_MATRIX) * NORMAL;
	// Position within the landmark (not the world), so its windows stay put as the ground scrolls.
	v_at = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	vec4 cloud = cloud_cover > 0.0 ? cloud_over(v_world, CAMERA_POSITION_WORLD) : vec4(0.0);
	col = mix(col, cloud.yzw, cloud.x);
	ALBEDO = col * light_tint * brightness + lamp * (1.0 - cloud.x);
}
