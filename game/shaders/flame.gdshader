// A flame standing on the ground (burning worlds): a tall soft shape that sways and flickers.
// The mesh is made in terrain_background.gd. UV.y runs from 0 at the foot to 1 at the tip;
// COLOR.a is a random number per flame, so no two move together. Drawn as added light.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float strength = 0.8;            // above 1 so the fire blooms

varying float v_up;
varying float v_seed;

void vertex() {
	v_up = UV.y;
	v_seed = COLOR.a * 40.0;
	// The higher up, the more it is thrown about; the foot stays where it is.
	float sway = UV.y * UV.y;
	VERTEX.x += sin(TIME * 5.3 + v_seed + UV.y * 4.0) * 0.35 * sway * COLOR.r;
	VERTEX.z += cos(TIME * 4.1 + v_seed * 1.7 + UV.y * 3.0) * 0.35 * sway * COLOR.r;
	VERTEX.y *= 0.82 + 0.26 * sin(TIME * 7.0 + v_seed * 2.3);
}

void fragment() {
	// White-yellow at the foot, orange in the body, red and thin at the tip.
	vec3 hot = vec3(1.0, 0.72, 0.28);
	vec3 body = vec3(1.0, 0.42, 0.06);
	vec3 tip = vec3(0.7, 0.08, 0.02);
	vec3 col = mix(mix(hot, body, smoothstep(0.0, 0.45, v_up)), tip, smoothstep(0.5, 1.0, v_up));
	float flicker = 0.75 + 0.25 * sin(TIME * 11.0 + v_seed * 3.1 + v_up * 9.0);
	ALBEDO = col * strength * flicker * (1.0 - v_up * v_up * 0.85);
}
