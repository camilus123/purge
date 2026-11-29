// Asteroid surface. Colour comes from the rock's own shape (darker in hollows, dusty on high
// ground, speckled) or, when a texture is supplied, from that texture projected from three sides
// so it needs no UVs.
shader_type spatial;

uniform vec3 albedo : source_color = vec3(0.3, 0.27, 0.25);
uniform bool use_texture = false;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.45;
uniform float brightness = 1.0;

varying vec3 v_pos;
varying vec3 v_nrm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(v_nrm)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 col = albedo;
	if (use_texture) {
		vec3 p = v_pos * tex_scale;
		col = texture(rock_tex, p.zy).rgb * w.x + texture(rock_tex, p.xz).rgb * w.y + texture(rock_tex, p.xy).rgb * w.z;
	} else {
		float n = vnoise3(v_pos * 2.1) * 0.6 + vnoise3(v_pos * 6.3 + 4.0) * 0.4;
		col *= 0.55 + 0.9 * n;
		col = mix(col, col * vec3(1.25, 1.1, 0.95), smoothstep(0.6, 0.8, vnoise3(v_pos * 1.1 + 9.0)));
	}
	// Hollows are in shadow and collect dark dust; high ground is paler.
	float high = smoothstep(0.75, 1.2, length(v_pos));
	col *= mix(0.5, 1.1, high);
	ALBEDO = col * brightness;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
