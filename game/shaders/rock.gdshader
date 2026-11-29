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
varying mat3 v_to_view;      // turns a direction on the rock into one seen by the camera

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

// Small impact craters, drawn rather than modelled. Space is cut into cells; some cells hold a
// crater. For a point on the surface this adds up the slope of every crater near it (xyz, to tilt
// the surface so the sun lights the rims) and how deep in a bowl it is (w).
vec4 craters(vec3 p, float cells) {
	vec3 q = p * cells;
	// No crater reaches further than half a cell, so only the eight cells round the point matter.
	vec3 base = floor(q - 0.5);
	vec4 sum = vec4(0.0);
	for (int x = 0; x <= 1; x++) {
		for (int y = 0; y <= 1; y++) {
			for (int z = 0; z <= 1; z++) {
				vec3 cell = base + vec3(float(x), float(y), float(z));
				float pick = hash3(cell + 11.0);
				if (pick < 0.3) {
					continue;
				}
				vec3 centre = cell + vec3(hash3(cell + 1.7), hash3(cell + 5.3), hash3(cell + 8.9));
				float radius = 0.13 + 0.16 * hash3(cell + 3.1);
				vec3 away = q - centre;
				float far = length(away);
				float d = far / radius;
				if (d > 1.7 || far < 1e-4) {
					continue;
				}
				// Height across a crater: a bowl (d < 1), a rim at d = 1, falling off outside.
				float bowl = clamp(1.0 - d * d, 0.0, 1.0);
				float off = d - 1.0;
				float width = off < 0.0 ? 0.02 : 0.09;
				float rim = exp(-off * off / width);
				float slope = (d < 1.0 ? 4.0 * d * bowl : 0.0) - 0.4 * 2.0 * off / width * rim;
				sum.xyz += away / far * slope * (radius / 0.24);
				sum.w += (1.0 - (1.0 - bowl) * (1.0 - bowl)) - 0.35 * rim;
			}
		}
	}
	return sum;
}

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_to_view = mat3(MODELVIEW_MATRIX);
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
	// Small craters and pitting. The slope they add tilts the surface, so the real sun lights one
	// side of each rim and shades the other.
	vec4 pocks = craters(v_pos, 2.7) + craters(v_pos + 7.0, 6.0) * vec4(vec3(0.7), 0.6);
	float e = 0.02;
	float grit = vnoise3(v_pos * 19.0);
	vec3 pit = vec3(vnoise3(v_pos * 19.0 + vec3(e * 19.0, 0.0, 0.0)), vnoise3(v_pos * 19.0 + vec3(0.0, e * 19.0, 0.0)),
			vnoise3(v_pos * 19.0 + vec3(0.0, 0.0, e * 19.0))) - grit;
	vec3 on = normalize(v_nrm);
	vec3 tilt = pocks.xyz * 0.75 + pit * 0.7;
	tilt -= on * dot(tilt, on);
	vec3 bumped = normalize(on - tilt);
	NORMAL = normalize(v_to_view * bumped);
	// Bowls collect dark dust; rims are freshly broken, paler rock.
	col *= 1.0 - 0.32 * clamp(pocks.w, 0.0, 1.0);
	col *= 1.0 + 0.3 * clamp(-pocks.w, 0.0, 1.0);
	col *= 0.9 + 0.2 * grit;
	ALBEDO = col * brightness;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
