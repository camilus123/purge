// A soft dark patch on the ground under each ship. The ground is drawn unlit, so real
// shadow maps cannot fall on it; these stand in and show how high above it things fly.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float darkness = 0.42;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.35, d) * darkness;
}
