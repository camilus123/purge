// The shadow a tree throws on the ground: a soft dark oval. The ground is drawn unlit, so this
// stands in for a real shadow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float darkness = 0.42;

#include "ground_height.gdshaderinc"

uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);

void vertex() {
	if (use_hill_map) {
		// Laid over the map's hills: each corner goes up to the ground under it.
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y += (hill_rise(vec2(world.x, world.z - scroll) + map_offset) + 0.35) / max(length(MODEL_MATRIX[1].xyz), 0.01);
	}
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = (1.0 - smoothstep(0.55, 1.0, d)) * darkness;
}
