// Surface detail for the built-in models, worked out from the model's own shape so no
// textures or UVs are needed: plating with panel lines and wear, living tissue, or forged
// iron with glowing seams. A soft rim light picks the silhouette out from the ground.
shader_type spatial;

uniform vec3 albedo : source_color = vec3(0.5);
uniform float metallic = 0.4;
uniform float roughness = 0.45;
uniform int style = 0;                       // 0 plated hull, 1 living tissue, 2 forged iron
uniform vec3 rim_color : source_color = vec3(0.5, 0.7, 1.0);
uniform float rim_strength = 0.3;
uniform vec3 seam_color : source_color = vec3(0.0);   // forged iron: light in the seams
uniform float panel_size = 2.2;
uniform float relief = 0.9;        // how strongly seams, plates and veins catch the light (bump)

varying vec3 v_pos;
varying vec3 v_nrm;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.3 + 5.1) * 0.3 + vnoise(p * 4.9 + 1.7) * 0.15;
}

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
}

void fragment() {
	// Project along the axis the surface faces most, so detail does not smear on the sides.
	vec3 an = abs(v_nrm);
	vec2 uv = (an.y >= an.x && an.y >= an.z) ? v_pos.xz : (an.x > an.z ? v_pos.zy : v_pos.xy);
	vec3 col = albedo;
	float rough = roughness;
	vec3 emit = vec3(0.0);
	float height = 0.0;      // surface height in model units, for the relief lighting below

	if (style == 1) {
		// Tissue: mottled, wet in patches, with dark veins.
		float n = fbm(uv * 0.9);
		col *= 0.7 + 0.6 * n;
		float vein = 1.0 - smoothstep(0.0, 0.07, abs(vnoise(uv * 1.3 + 3.0) - 0.5));
		col = mix(col, col * 0.4 + vec3(0.06, 0.0, 0.03), vein * 0.7);
		float spots = smoothstep(0.72, 0.8, vnoise(uv * 3.1 + 9.0));
		col = mix(col, col * 1.5 + vec3(0.05, 0.06, 0.0), spots * 0.5);
		rough = mix(roughness, 0.18, smoothstep(0.35, 0.7, n));
		height = n * 0.25 - vein * 0.12 + spots * 0.05;
	} else {
		// Plating: staggered panels, each a slightly different shade, with dark seams.
		// Panels are longer than they are wide, and each row is shifted against the next.
		vec2 g = uv / vec2(panel_size, panel_size * 1.7);
		g.x += floor(g.y) * 0.37;
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float seam = 1.0 - smoothstep(0.0, 0.022, edge);
		float bevel = smoothstep(0.022, 0.06, edge);
		float shade = hash(cell);
		col *= 0.93 + 0.14 * shade;
		col *= mix(1.12, 1.0, bevel);          // a lighter lip just inside each seam
		col *= 1.0 - seam * 0.5;
		float wear = smoothstep(0.58, 0.78, fbm(uv * 2.3 + 11.0));
		if (style == 0) {
			// Scuffed paint shows brighter, smoother metal underneath.
			col = mix(col, col * 1.35 + vec3(0.03), wear * 0.3);
			rough = mix(rough, 0.22, wear * 0.6);
			// Small hatches and vents on some panels.
			float hatch = step(0.8, shade) * step(abs(f.x - 0.5), 0.22) * step(abs(f.y - 0.5), 0.16);
			col *= 1.0 - hatch * 0.35;
		} else {
			// Soot and rust, and heat in the seams.
			col = mix(col, vec3(0.3, 0.11, 0.05), wear * 0.55);
			rough = mix(rough, 0.9, wear);
			emit += seam_color * seam * (0.55 + 0.45 * sin(TIME * 2.0 + shade * 6.28));
		}
		rough += seam * 0.25;
		// Plates stand a little proud of the seams between them; worn patches are slightly dished.
		height = smoothstep(0.0, 0.07, edge) * 0.1 - wear * 0.02;
	}

	// Relief: tilt the normal by the slope of the height, measured on screen (no UVs or tangents needed).
	vec3 sx = dFdx(VERTEX);
	vec3 sy = dFdy(VERTEX);
	vec3 r1 = cross(sy, NORMAL);
	vec3 r2 = cross(NORMAL, sx);
	float det = dot(sx, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - relief * slope);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	emit += rim_color * fres * rim_strength;
	ALBEDO = col;
	METALLIC = metallic;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	EMISSION = emit;
}
