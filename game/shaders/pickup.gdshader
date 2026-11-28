// Pickups: a dark rounded tile with a bright symbol that says what it is, so they cannot be
// mistaken for bullets or mines. INSTANCE_CUSTOM = (type, scale, 0, 0).
// Types: 0 credits (gold diamond), 1 repair (green cross), 2 shield (blue shield), 3 ammo (pink shell).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

varying float v_type;

float box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

void vertex() {
	v_type = INSTANCE_CUSTOM.x;
	VERTEX.xz *= INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	int t = int(v_type + 0.5);
	vec3 tint = vec3(1.0, 0.82, 0.2);
	float sym = 1.0;
	if (t == 0) {
		// Credits: a diamond outline with a solid centre.
		float d = abs(p.x) + abs(p.y);
		sym = min(abs(d - 0.5) - 0.07, d - 0.2);
	} else if (t == 1) {
		// Repair: a cross.
		tint = vec3(0.3, 1.0, 0.4);
		sym = min(box(p, vec2(0.5, 0.15)), box(p, vec2(0.15, 0.5)));
	} else if (t == 2) {
		// Shield: flat top, pointed bottom.
		tint = vec3(0.35, 0.7, 1.0);
		float w = p.y < 0.0 ? 0.44 : 0.44 * (1.0 - p.y / 0.56);
		sym = max(abs(p.x) - w, max(-p.y - 0.48, p.y - 0.56));
	} else {
		// Ammo: a shell with a pointed nose and a base plate.
		tint = vec3(1.0, 0.4, 0.9);
		float body = box(p - vec2(0.0, 0.1), vec2(0.17, 0.3));
		float nose = max(abs(p.x) - 0.17 * clamp((p.y + 0.56) / 0.36, 0.0, 1.0), max(-p.y - 0.56, p.y + 0.2));
		float base = box(p - vec2(0.0, 0.5), vec2(0.27, 0.06));
		sym = min(body, min(nose, base));
	}
	float frame = box(p, vec2(0.7)) - 0.2;
	float inside = smoothstep(0.03, -0.03, frame);
	float border = smoothstep(-0.16, -0.12, frame);
	vec3 col = mix(vec3(0.02, 0.03, 0.06), tint * 0.9, border);
	col = mix(col, tint * 2.2, smoothstep(0.03, -0.03, sym));
	ALBEDO = col;
	ALPHA = inside * 0.95;
}
