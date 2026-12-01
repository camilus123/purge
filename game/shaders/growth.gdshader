// The alien growth as solid things: tendrils lying across the land and pods standing on the
// sites. The mesh is made in terrain_background.gd.
//   COLOR.rgb = the tissue's own shade, COLOR.a = how much this piece glows.
//   UV.x = distance along a tendril (a pulse of light runs outward along it),
//   UV.y = how far up the piece this point is (0 at the ground, 1 on top): the glow sits on top.
// Drawn unlit with the ground's own sun, like everything else on the ground.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 vein : source_color = vec3(0.3, 0.6, 0.1);
uniform float vein_glow = 1.0;
uniform float brightness = 0.62;
uniform vec3 light_tint : source_color = vec3(1.0);

varying vec3 v_nrm;
varying vec3 v_at;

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
	v_nrm = NORMAL;
	v_at = VERTEX;
}

void fragment() {
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	vec3 n = normalize(v_nrm);
	float lit = 0.4 + 0.85 * clamp(dot(n, sun), 0.0, 1.0);
	// Wet, mottled tissue with a paler sheen where it faces the sky.
	float mottle = vnoise(v_at.xz * 1.7 + v_at.y * 1.3) * 0.6 + vnoise(v_at.xz * 5.1 - v_at.y * 2.0) * 0.4;
	vec3 col = COLOR.rgb * (0.65 + 0.7 * mottle) * lit;
	// Ribs across a tendril, like the segments of a root.
	col *= 1.0 - 0.25 * smoothstep(0.75, 1.0, sin(UV.x * 2.6)) * step(0.001, UV.x);
	col += vec3(0.05, 0.06, 0.05) * pow(clamp(n.y, 0.0, 1.0), 6.0);
	float pulse = 0.5 + 0.5 * sin(UV.x * 0.55 - TIME * 2.4 + COLOR.a * 6.0);
	// A thin bright vein along the very top of a tendril; the crown of a glowing pod.
	float glow = COLOR.a * smoothstep(0.9, 1.0, UV.y) * (0.25 + 0.75 * pulse);
	ALBEDO = col * light_tint * brightness + vein * vein_glow * glow * 0.9;
}
