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
uniform float fine_skin = 1.0;            // 0 leaves out the smaller marks (where the growth fills the screen, to save time)
uniform float brightness = 0.62;
uniform vec3 light_tint : source_color = vec3(1.0);

// The cloud layer is painted on the ground; anything standing under a cloud is hidden by it too.
uniform float cloud_cover = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.95, 0.96, 0.98);
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);
uniform float ground_level = -34.0;

varying vec3 v_nrm;
varying float v_cloud;
varying vec3 v_at;

#include "ground_height.gdshaderinc"

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// The skin of the growth, drawn rather than modelled (as the asteroids' craters are). Space is cut
// into cells; each holds a blister (a raised dome) or a pore (a pit with a swollen lip). For a
// point on the surface this adds up the slope of those near it (xyz, to tilt the surface so the
// sun picks them out) and whether it is on a blister (w > 0) or down a pore (w < 0).
vec4 skin(vec3 p, float cells) {
	vec3 q = p * cells;
	// Nothing reaches further than half a cell, so only the eight cells round the point matter.
	vec3 base = floor(q - 0.5);
	vec4 sum = vec4(0.0);
	for (int x = 0; x <= 1; x++) {
		for (int y = 0; y <= 1; y++) {
			for (int z = 0; z <= 1; z++) {
				vec3 cell = base + vec3(float(x), float(y), float(z));
				float pick = hash3(cell + 11.0);
				if (pick < 0.12) {
					continue;
				}
				vec3 centre = cell + vec3(hash3(cell + 1.7), hash3(cell + 5.3), hash3(cell + 8.9));
				float radius = 0.15 + 0.14 * hash3(cell + 3.1);
				vec3 away = q - centre;
				float far = length(away);
				float d = far / radius;
				if (d > 1.7 || far < 1e-4) {
					continue;
				}
				float dome = clamp(1.0 - d * d, 0.0, 1.0);
				if (pick > 0.5) {
					// A blister: height (1 - d^2)^2, falling away on every side.
					sum.xyz -= away / far * 4.0 * d * dome * (radius / 0.22);
					sum.w += dome * dome;
				} else {
					// A pore: a pit, and a lip round it.
					float off = d - 1.0;
					float width = off < 0.0 ? 0.03 : 0.1;
					float lip = exp(-off * off / width);
					sum.xyz += away / far * ((d < 1.0 ? 4.0 * d * dome : 0.0) - 0.9 * off / width * lip) * (radius / 0.22);
					sum.w -= (1.0 - (1.0 - dome) * (1.0 - dome)) - 0.3 * lip;
				}
			}
		}
	}
	return sum;
}

void vertex() {
	v_nrm = NORMAL;
	v_at = VERTEX;
	v_cloud = 0.0;
	if (cloud_cover > 0.0) {
		// Worked out at the corners, not for every pixel: clouds are soft.
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 eye = CAMERA_POSITION_WORLD;
		float k = (eye.y - ground_level) / max(eye.y - world.y, 1.0);
		vec2 level = eye.xz + (world.xz - eye.xz) * k;
		vec2 cq = (vec2(level.x, level.y - scroll) + map_offset + vec2(0.0, -scroll * 0.9)) * 0.017 + vec2(TIME * 0.01, 0.0);
		v_cloud = cloud_density(cq, cloud_cover);
	}
}

void fragment() {
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	vec3 smooth_n = normalize(v_nrm);
	// Blisters and pores at two sizes, and fine wrinkles, tilt the surface.
	vec4 marks = skin(v_at, fine_skin > 0.5 ? 0.55 : 0.7);
	if (fine_skin > 0.5) {
		marks += skin(v_at + 7.0, 1.3) * vec4(vec3(0.7), 0.6);
	}
	float e = 0.03;
	float crease = vnoise(v_at.xz * 9.0 + v_at.y * 6.0);
	vec3 fold = vec3(vnoise((v_at.xz + vec2(e, 0.0)) * 9.0 + v_at.y * 6.0), vnoise(v_at.xz * 9.0 + (v_at.y + e) * 6.0),
			vnoise((v_at.xz + vec2(0.0, e)) * 9.0 + v_at.y * 6.0)) - crease;
	vec3 tilt = marks.xyz * 0.7 + fold * 1.6;
	tilt -= smooth_n * dot(tilt, smooth_n);
	vec3 n = normalize(smooth_n - tilt);
	float lit = 0.4 + 0.85 * clamp(dot(n, sun), 0.0, 1.0);
	// Wet, mottled tissue with a paler sheen where it faces the sky.
	float mottle = vnoise(v_at.xz * 1.7 + v_at.y * 1.3) * 0.6 + vnoise(v_at.xz * 5.1 - v_at.y * 2.0) * 0.4;
	vec3 col = COLOR.rgb * (0.65 + 0.7 * mottle) * lit;
	// Ribs across a tendril, like the segments of a root.
	col *= 1.0 - 0.25 * smoothstep(0.75, 1.0, sin(UV.x * 2.6)) * step(0.001, UV.x);
	// Blisters are thin-skinned and paler; pores are dark and deep.
	col *= 1.0 + 0.45 * clamp(marks.w, 0.0, 1.0);
	col = mix(col, col * vec3(1.25, 0.9, 1.05), clamp(marks.w, 0.0, 1.0) * 0.5);
	col *= 1.0 - 0.6 * clamp(-marks.w, 0.0, 1.0);
	// It is wet: a small hard highlight where a slope throws the sun straight up at the camera.
	vec3 half_way = normalize(sun + vec3(0.0, 1.0, 0.0));
	col += vec3(0.5, 0.52, 0.55) * pow(clamp(dot(n, half_way), 0.0, 1.0), 20.0) * 0.22;
	float pulse = 0.5 + 0.5 * sin(UV.x * 0.55 - TIME * 2.4 + COLOR.a * 6.0);
	// A thin bright vein along the very top of a tendril; the crown of a glowing pod.
	float glow = COLOR.a * smoothstep(0.9, 1.0, UV.y) * (0.25 + 0.75 * pulse);
	col = mix(col, cloud_color * 0.95, v_cloud * 0.88);
	ALBEDO = col * light_tint * brightness + vein * vein_glow * glow * 0.9 * (1.0 - v_cloud * 0.88);
}
