// The shadow a tree throws on the ground: a soft dark oval. The ground is drawn unlit, so this
// stands in for a real shadow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float darkness = 0.42;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = (1.0 - smoothstep(0.55, 1.0, d)) * darkness;
}
