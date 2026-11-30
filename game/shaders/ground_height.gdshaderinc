// Noise shared by everything that needs to know the shape of the ground: the ground itself, the
// trees that stand on it and the shadows that fall on it. One copy, so they always agree.

float hash(vec2 p) {
	// Small multipliers keep this exact far out on the map (levels fly tens of thousands of units from the origin).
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
	return vnoise(p) * 0.5 + vnoise(p * 2.1 + 7.3) * 0.3 + vnoise(p * 4.3 + 1.9) * 0.2;
}

// Open sea with islands (the "ocean" look). `island_h` is the height of the sea bed and the land
// on a scale where the shore is at ISLAND_SHORE; `island_rise` is how far the land stands above
// the sea, in units. The beach is nearly level, then the ground climbs to the hills.
const float ISLAND_SHORE = 0.6;

float island_h(vec2 p) {
	return fbm(p * 0.011 + 55.0) + (vnoise(p * 0.06 + 3.0) - 0.5) * 0.025;
}

float island_rise(vec2 p) {
	float up = max(island_h(p) - ISLAND_SHORE, 0.0);
	return up * 58.0 * smoothstep(0.0, 0.04, up);
}

// Where trees grow on an island: in its woods, and here and there on the grass; never on the
// beach or the bare rock of the high ground.
bool island_tree(vec2 p) {
	float h = island_h(p);
	if (h < ISLAND_SHORE + 0.036 || h > 0.745) {
		return false;
	}
	return fbm(p * 0.018 + 90.0) > 0.585 || hash(p * 3.7 + 1.3) > 0.97;
}

// ---- the cloud layer between the ground and the ships

// Gradient noise: smoother than vnoise and without its square look. About 0..1.
float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a0 = hash(i) * 6.2831853;
	float a1 = hash(i + vec2(1.0, 0.0)) * 6.2831853;
	float a2 = hash(i + vec2(0.0, 1.0)) * 6.2831853;
	float a3 = hash(i + vec2(1.0, 1.0)) * 6.2831853;
	float n0 = dot(vec2(cos(a0), sin(a0)), f);
	float n1 = dot(vec2(cos(a1), sin(a1)), f - vec2(1.0, 0.0));
	float n2 = dot(vec2(cos(a2), sin(a2)), f - vec2(0.0, 1.0));
	float n3 = dot(vec2(cos(a3), sin(a3)), f - vec2(1.0, 1.0));
	return mix(mix(n0, n1, u.x), mix(n2, n3, u.x), u.y) * 0.75 + 0.5;
}

float cloud_fbm(vec2 p, int octaves) {
	float a = 0.5;
	float sum = 0.0;
	float total = 0.0;
	for (int i = 0; i < octaves; i++) {
		sum += a * gnoise(p);
		total += a;
		p = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 2.07 + 5.3;
		a *= 0.5;
	}
	return sum / total;
}

// How much cloud there is at a point of the cloud layer (0 = clear sky).
float cloud_density(vec2 cp, float cover) {
	float base = cloud_fbm(cp * 1.25, 5);
	float wisps = cloud_fbm(cp * 5.1 + 31.0, 3);
	// Big shapes from the base; the fine layer eats into their edges so they end in wisps, not blur.
	return smoothstep(0.0, 0.14, base - (0.6 - cover * 0.2) - (1.0 - wisps) * 0.1);
}
