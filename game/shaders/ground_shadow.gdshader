// The shadow a building throws on the ground: a soft-edged dark rectangle. The ground itself is
// drawn unlit, so this stands in for a real shadow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float darkness = 0.45;

void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(0.0, 0.1, e.x) * smoothstep(0.0, 0.1, e.y) * darkness;
}
