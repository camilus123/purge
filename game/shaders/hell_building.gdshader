// The works of the Throne World: black towers, altars and spikes, and bare rock needles. The
// mesh is made in terrain_background.gd.
//   COLOR.rgb = the stone's own shade.
//   COLOR.a   = 0 bare rock, 0.5 a building (glowing slits in its walls), 1 molten (it shines).
//   UV.x = how far round the piece (0..1), UV.y = how far up it (0 at its foot, 1 at its top).
// Drawn unlit with the ground's own sun; lava light reaches it from below.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "ground_height.gdshaderinc"

uniform float brightness = 0.5;
uniform vec3 light_tint : source_color = vec3(1.0);
uniform vec3 fire : source_color = vec3(1.0, 0.3, 0.04);
// The cloud layer is painted on the ground; anything standing under a cloud is hidden by it too.
uniform float cloud_cover = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.14, 0.11, 0.1);
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);
uniform float ground_level = -34.0;

varying vec3 v_nrm;
varying vec3 v_at;
varying vec3 v_world;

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
	// Heat shimmer: it wavers with the ground it stands on (its points are in ground units).
	VERTEX.xz -= heat_bend(VERTEX.xz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	vec3 n = normalize(v_nrm);
	float lit = 0.35 + 0.8 * clamp(dot(n, sun), 0.0, 1.0);
	// Rough dark stone, streaked down its length.
	float grain = vnoise(vec2(UV.x * 23.0, v_at.y * 0.7)) * 0.6 + vnoise(v_at.xz * 1.9 + v_at.y) * 0.4;
	vec3 col = COLOR.rgb * (0.6 + 0.8 * grain) * lit;
	vec3 shine = vec3(0.0);
	// The lava's light from below, strongest at the foot.
	shine += fire * (1.0 - UV.y) * (1.0 - UV.y) * 0.16 * (0.8 + 0.2 * sin(TIME * 2.3 + v_at.x));
	if (COLOR.a > 0.75) {
		// Molten: a pool on an altar, the fire in a tower's crown.
		float boil = vnoise(v_at.xz * 1.3 + vec2(TIME * 0.4, -TIME * 0.3));
		shine += mix(vec3(1.4, 0.3, 0.02), vec3(2.3, 1.1, 0.2), boil) * (0.8 + 0.2 * sin(TIME * 5.0 + v_at.z * 2.0));
		col = vec3(0.0);
	} else if (COLOR.a > 0.25 && abs(n.y) < 0.7) {
		// Narrow slits in the walls with fire behind them, not all of them lit.
		float column = UV.x * 12.0;
		float row = UV.y * 6.0;
		float slit = step(abs(fract(column) - 0.5), 0.09) * step(0.2, fract(row)) * step(fract(row), 0.72);
		float burning = step(0.45, hash(vec2(floor(column), floor(row)) + floor(v_at.xz * 0.2)));
		shine += fire * 1.9 * slit * burning * (0.7 + 0.3 * sin(TIME * 6.0 + floor(column) * 2.0 + floor(row)));
		col *= 1.0 - 0.5 * slit;
	}
	vec4 cloud = cloud_cover > 0.0 ? cloud_over(v_world, CAMERA_POSITION_WORLD) : vec4(0.0);
	col = mix(col, cloud.yzw, cloud.x);
	ALBEDO = col * light_tint * brightness + shine * (1.0 - cloud.x);
}
