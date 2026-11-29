// Trees, drawn through a MultiMesh. One mesh serves both kinds: the vertex shader gives it the
// outline of a broadleaf crown or of a conifer. The mesh holds, for each vertex, a direction
// round the trunk in x and z (its length varies a little, which makes the crown lumpy) and how
// far up the tree it is in UV.x. COLOR.rgb is the leaf colour, COLOR.a the kind (0 broadleaf,
// 1 conifer). The instance's scale is the crown's radius and the tree's height.
// The ground is drawn unlit with its own sun, so the trees are too, with the same sun.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float brightness = 0.62;
uniform vec3 light_tint : source_color = vec3(1.0);
uniform float scroll = 0.0;
uniform vec2 map_offset = vec2(0.0);
// The same real ground colour the ground uses, so a wood's trees take the tone of that wood.
uniform bool use_colour_map = false;
uniform sampler2D map_colour : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float real_colour = 0.85;

varying vec3 v_col;
varying vec3 v_nrm;
varying vec3 v_at;
varying float v_up;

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

void vertex() {
	float t = UV.x;
	vec2 dir = VERTEX.xz;
	float conifer = step(0.5, COLOR.a);
	// Broadleaf: an egg, widest a little below the middle. Conifer: a cone.
	float phi = 3.14159 * (0.2 + 0.8 * t);
	float r_leaf = pow(sin(phi), 0.8);
	vec3 n_leaf = vec3(dir.x * sin(phi), -cos(phi), dir.y * sin(phi));
	float r_cone = (1.0 - t) * 0.92 + 0.02;
	vec3 n_cone = vec3(dir.x * 0.8, 0.6, dir.y * 0.8);
	float r = mix(r_leaf, r_cone, conifer);
	VERTEX = vec3(dir.x * r, t, dir.y * r);
	v_nrm = mat3(MODEL_MATRIX) * mix(n_leaf, n_cone, conifer);
	v_up = t;
	vec3 at = MODEL_MATRIX[3].xyz;
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vec3(0.0, 0.0, scroll);
	v_col = COLOR.rgb;
	if (use_colour_map) {
		vec2 g = vec2(at.x, at.z - scroll) + map_offset;
		vec2 uv = clamp((g - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
		vec3 real = clamp(textureLod(map_colour, uv, 0.0).rgb * 2.0, vec3(0.45), vec3(1.9));
		v_col *= mix(vec3(1.0), real, real_colour);
	}
}

void fragment() {
	vec3 n = normalize(v_nrm);
	vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
	float lit = clamp(dot(n, sun), 0.0, 1.0);
	// Clumps of leaves: lighter and darker patches fixed to the tree.
	float clump = vnoise(v_at.xz * 2.6 + v_at.y * 1.7) * 0.7 + vnoise(v_at.xz * 6.5 - v_at.y * 2.3) * 0.3;
	vec3 col = v_col * (0.42 + 0.95 * lit) * mix(0.5, 1.0, smoothstep(0.0, 0.55, v_up)) * (0.72 + 0.56 * clump);
	ALBEDO = col * light_tint * brightness;
}
