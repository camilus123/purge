// The shadow of a real-outline building: a flat dark shape laid on the ground. The ground is
// drawn unlit, so this stands in for a real shadow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float darkness = 0.4;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = darkness;
}
