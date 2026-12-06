// Buildings with their real outlines (stages with a map). The mesh is made in
// terrain_background.gd: walls and a roof for each footprint.
//   Roof points:  UV = (how far across the roof, -1..1 from eave to eave; 0 pitched, 1 flat),
//                 UV2 = the direction across the roof, for a pitched roof drawn on a flat top.
//   Wall points:  UV = (distance along the wall, height above the ground).
//   COLOR.rgb is the roof or wall colour, COLOR.a a random number per building.
// Drawn unlit with the ground's own sun, like the ground and the trees.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float brightness = 0.62;
uniform vec3 light_tint : source_color = vec3(1.0);
uniform float lit_fraction = 0.0;                                   // share of windows with the light on (dusk and night)
uniform vec3 window_light : source_color = vec3(1.0, 0.8, 0.5);
uniform float window_glow = 1.7;

// The cloud layer is painted on the ground; anything standing under a cloud is hidden by it too.
uniform float cloud_cover = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.92, 0.94, 0.97);
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);
uniform float ground_level = -34.0;

varying vec3 v_nrm;
varying vec3 v_world;
varying vec3 v_at;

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
	v_nrm = NORMAL;
	v_at = VERTEX;
	// Heat shimmer: the building wavers with the ground under it (its points are in map units).
	VERTEX.xz -= heat_bend(VERTEX.xz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	vec3 n = normalize(v_nrm);
	vec3 col = COLOR.rgb;
	vec3 lamp = vec3(0.0);
	float seed = COLOR.a * 53.0;
	if (n.y > 0.35) {
		if (UV.y < 0.5) {
			// Pitched: the two sides catch the sun differently; a ridge line and darker eaves.
			float side = UV.x < 0.0 ? -1.0 : 1.0;
			vec3 slope = normalize(n + vec3(UV2.x, 0.0, UV2.y) * side * 0.75);
			float lit = clamp(dot(slope, sun) / sun.y, 0.0, 1.4);
			col *= 0.5 + 0.62 * lit;
			col *= 0.9 + 0.2 * vnoise(v_at.xz * 5.0 + seed);
			col *= 1.0 - 0.3 * (1.0 - smoothstep(0.03, 0.09, abs(UV.x)));
			col *= 1.0 - 0.22 * smoothstep(0.86, 0.97, abs(UV.x));
		} else {
			// Flat: felt or sheet metal, weathered in patches, with a few roof units.
			col *= 0.86 + 0.28 * vnoise(v_at.xz * 1.3 + seed);
			col *= 0.94 + 0.12 * vnoise(vec2(v_at.x * 6.0, v_at.z * 0.7) + seed);
			vec2 g = v_at.xz / 0.9 + seed;
			vec2 f = fract(g);
			float unit = step(0.88, hash(floor(g))) * step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.7);
			col = mix(col, vec3(0.3, 0.31, 0.33) * (0.6 + 0.8 * hash(floor(g) + 5.0)), unit * 0.8);
		}
	} else {
		float lit = clamp(dot(n, sun), 0.0, 1.0);
		col *= 0.5 + 0.75 * lit;
		col *= mix(0.72, 1.0, smoothstep(0.0, 0.35, UV.y));
		// Rows of windows.
		vec2 w = vec2(fract(UV.x / 0.52), fract(UV.y / 0.46));
		float window = step(0.3, w.x) * step(w.x, 0.7) * step(0.35, w.y) * step(w.y, 0.8);
		col = mix(col, vec3(0.05, 0.07, 0.1), window * 0.75);
		float on = step(1.0 - lit_fraction, hash(floor(vec2(UV.x / 0.52, UV.y / 0.46)) + seed));
		lamp = window_light * window_glow * window * on;
	}
	vec4 cloud = cloud_cover > 0.0 ? cloud_over(v_world, CAMERA_POSITION_WORLD) : vec4(0.0);
	col = mix(col, cloud.yzw, cloud.x);
	ALBEDO = col * light_tint * brightness + lamp * (1.0 - cloud.x);
}
