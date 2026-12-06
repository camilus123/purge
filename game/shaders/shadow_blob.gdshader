// A soft dark patch on the ground under each ship. The ground is drawn unlit, so real
// shadow maps cannot fall on it; these stand in and show how high above it things fly.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "ground_height.gdshaderinc"

uniform float darkness = 0.42;
// 1 = the ground has raised islands: the patch is laid over the hills.
uniform float raised = 0.0;
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);

void vertex() {
	if (raised > 0.5 || use_growth_map || use_hill_map || hive_floor > 0.5 || hell_world > 0.5 || rift_world > 0.5) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 g = vec2(world.x, world.z - scroll) + map_offset;
		float rise = (raised > 0.5 ? island_rise(g) : 0.0) + growth_rise(g) + hive_rise(g) + hell_rise(g) + rift_rise(g);
		VERTEX.y += (rise + (rise > 0.0 ? 0.5 : 0.0)) / max(length(MODEL_MATRIX[1].xyz), 0.01);
	}
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.35, d) * darkness;
}
