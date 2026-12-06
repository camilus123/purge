// Trees, drawn through a MultiMesh. One mesh serves both kinds: the vertex shader gives it the
// outline of a broadleaf crown or of a conifer. The mesh holds, for each vertex, a direction
// round the trunk in x and z (its length varies a little, which makes the crown lumpy) and how
// far up the tree it is in UV.x. COLOR.rgb is the leaf colour, COLOR.a the kind (0 broadleaf,
// 1 conifer). The instance's scale is the crown's radius and the tree's height.
// The ground is drawn unlit with its own sun, so the trees are too, with the same sun.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float brightness = 0.62;
uniform vec3 light_tint : source_color = vec3(1.0);
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);
// The same real ground colour the ground uses, so a wood's trees take the tone of that wood.
uniform bool use_colour_map = false;
uniform sampler2D map_colour : filter_linear, repeat_disable;
uniform float real_colour = 0.85;
// 1 = trees stand on the raised islands of the open sea: this shader decides which grow, and lifts them.
uniform float islands = 0.0;
// 1 = the map's "growth" is fire: trees near it are charred, some burn, and none stand in the lava.
uniform float fire_trees = 0.0;
// The cloud layer is painted on the ground; trees standing under a cloud are hidden by it too.
uniform float cloud_cover = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.92, 0.94, 0.97);
uniform float ground_level = -34.0;

varying vec3 v_col;
varying vec3 v_nrm;
varying vec3 v_at;
varying float v_up;
varying float v_sick;
varying float v_burn;
varying float v_cloud;       // how much cloud lies over this point of the tree

#include "ground_height.gdshaderinc"

void vertex() {
	float t = UV.x;
	vec2 dir = VERTEX.xz;
	float conifer = step(0.5, COLOR.a);
	// Broadleaf: an egg, widest a little below the middle. Conifer: a cone.
	float phi = 3.14159 * (0.2 + 0.8 * t);
	float r_leaf = pow(sin(phi), 0.8);
	vec3 n_leaf = vec3(dir.x * sin(phi), -cos(phi), dir.y * sin(phi));
	float r_cone = (1.0 - t) * 0.92 + 0.02;
	vec3 n_cone = vec3(dir.x * 0.8, 0.6, dir.y * 0.8);
	float r = mix(r_leaf, r_cone, conifer);
	VERTEX = vec3(dir.x * r, t, dir.y * r);
	v_sick = 0.0;
	v_burn = 0.0;
	if (use_growth_map || use_hill_map) {
		// Trees stand on the hills; those caught by the growth stand on its mounds and turn dark and leafless-looking.
		vec3 foot_ = MODEL_MATRIX[3].xyz;
		vec2 g_ = vec2(foot_.x, foot_.z - scroll) + map_offset;
		VERTEX.y += growth_rise(g_) / max(length(MODEL_MATRIX[1].xyz), 0.01);
		vec2 guv = (g_ - map_rect.xy) / map_rect.zw;
		if (use_growth_map && guv.x > 0.0 && guv.x < 1.0 && guv.y > 0.0 && guv.y < 1.0) {
			vec4 gw = textureLod(map_growth, guv, 0.0);
			v_sick = max(gw.b, smoothstep(0.45, 0.55, gw.r));
			if (fire_trees > 0.5) {
				if (gw.r > 0.5 || gw.g > 0.5) {
					VERTEX = vec3(0.0);                   // nothing stands in lava
				}
				// Some of the scorched trees are alight (this one or not: by where it stands).
				v_burn = step(0.45, hash(floor(g_ * 0.5))) * smoothstep(0.25, 0.7, gw.b);
			}
		}
	}
	if (islands > 0.5) {
		vec3 foot = MODEL_MATRIX[3].xyz;
		vec2 g = vec2(foot.x, foot.z - scroll) + map_offset;
		if (island_tree(g)) {
			VERTEX.y += (island_rise(g) - 0.25) / max(length(MODEL_MATRIX[1].xyz), 0.01);
		} else {
			VERTEX = vec3(0.0);
		}
	}
	// Heat shimmer: the tree wavers with the ground it stands on (moved in the world, then
	// turned back into the tree's own space, which is turned and stretched).
	if (heat_shimmer > 0.5 && VERTEX != vec3(0.0)) {
		vec3 here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 bend = heat_bend(vec2(here.x, here.z - scroll) + map_offset);
		vec3 back = (vec4(-bend.x, 0.0, -bend.y, 0.0) * MODEL_MATRIX).xyz;
		VERTEX.x += back.x / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.0001);
		VERTEX.z += back.z / max(dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz), 0.0001);
	}
	v_nrm = mat3(MODEL_MATRIX) * mix(n_leaf, n_cone, conifer);
	v_up = t;
	vec3 at = MODEL_MATRIX[3].xyz;
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vec3(0.0, 0.0, scroll);
	v_col = COLOR.rgb;
	v_cloud = 0.0;
	if (cloud_cover > 0.0 && VERTEX != vec3(0.0)) {
		// Worked out at the corners of the crown, not for every pixel: clouds are soft, trees small.
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 eye = CAMERA_POSITION_WORLD;
		float k = (eye.y - ground_level) / max(eye.y - world.y, 1.0);
		vec2 level = eye.xz + (world.xz - eye.xz) * k;
		vec2 cq = (vec2(level.x, level.y - scroll) + map_offset + vec2(0.0, -scroll * 0.9)) * 0.017 + vec2(TIME * 0.01, 0.0);
		v_cloud = cloud_density(cq, cloud_cover);
	}
	if (use_colour_map) {
		vec2 g = vec2(at.x, at.z - scroll) + map_offset;
		vec2 uv = clamp((g - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
		vec3 real = clamp(textureLod(map_colour, uv, 0.0).rgb * 2.0, vec3(0.45), vec3(1.9));
		v_col *= mix(vec3(1.0), real, real_colour);
	}
}

void fragment() {
	vec3 n = normalize(v_nrm);
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	float lit = clamp(dot(n, sun), 0.0, 1.0);
	// Clumps of leaves: lighter and darker patches fixed to the tree.
	float clump = vnoise(v_at.xz * 2.6 + v_at.y * 1.7) * 0.7 + vnoise(v_at.xz * 6.5 - v_at.y * 2.3) * 0.3;
	vec3 col = v_col * (0.42 + 0.95 * lit) * mix(0.5, 1.0, smoothstep(0.0, 0.55, v_up)) * (0.72 + 0.56 * clump);
	vec3 lit_up = vec3(0.0);
	if (fire_trees > 0.5) {
		// Charred black; a burning one glows from inside its crown and flickers.
		col = mix(col, vec3(0.022, 0.017, 0.015) * (0.6 + 0.8 * clump), clamp(v_sick * 1.25, 0.0, 1.0));
		float flick = 0.6 + 0.4 * sin(TIME * 9.0 + v_at.x * 3.0 + v_at.z * 2.0 + v_at.y * 6.0);
		lit_up = vec3(1.9, 0.55, 0.06) * v_burn * flick * smoothstep(0.35, 0.75, clump) * (0.4 + 0.6 * v_up);
	} else {
		col = mix(col, vec3(dot(col, vec3(0.333))) * vec3(0.9, 0.62, 0.75), v_sick * 0.8);
	}
	col = mix(col, cloud_color * 0.95, v_cloud * 0.88);
	ALBEDO = col * light_tint * brightness + lit_up * (1.0 - v_cloud * 0.88);
}
