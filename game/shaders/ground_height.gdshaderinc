// Noise shared by everything that needs to know the shape of the ground: the ground itself, the
// trees that stand on it and the shadows that fall on it. One copy, so they always agree.

// The stage map's place on the ground: x min, y min, width, length.
uniform vec4 map_rect = vec4(-72.0, -3040.0, 144.0, 3200.0);
// The alien growth on a map: r = sites (0.5 = edge, 1/32 per unit, more is further in),
// g = tendrils (0.5 = edge, 1/8 per unit), b = how sick the land round it is.
uniform bool use_growth_map = false;
uniform sampler2D map_growth : filter_linear, repeat_disable;
uniform float growth_height = 3.0;       // how high a site's mound stands, in units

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

// A map's real hills: how far the ground stands above the valley floor, 0..1 (made by
// tools/osm_to_map.py from real heights). terrain_background.gd reads the same image.
uniform bool use_hill_map = false;
uniform sampler2D map_hills : filter_linear, repeat_disable;
uniform float hill_height = 22.0;        // how many units the highest ground stands up

float hill_rise(vec2 p) {
	if (!use_hill_map) {
		return 0.0;
	}
	return textureLod(map_hills, clamp((p - map_rect.xy) / map_rect.zw, 0.0, 1.0), 0.0).r * hill_height;
}

// How far the ground is pushed up by a growth site at a point: nothing outside it, rising quickly
// inside its edge to a flattish mound. terrain_background.gd works the same sum out for buildings.
// (The map's hills are counted in here too, so everything that follows the growth follows them.)
float growth_rise(vec2 p) {
	float hills = hill_rise(p);
	if (!use_growth_map) {
		return hills;
	}
	vec2 uv = (p - map_rect.xy) / map_rect.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return hills;
	}
	float inside = (textureLod(map_growth, uv, 0.0).r - 0.5) * 32.0;
	return hills + (inside > 0.0 ? growth_height * (1.0 - exp(-inside / 5.0)) : 0.0);
}

// Inside the hive there is no land: the floor is all tissue. It has ribs across the way, slow
// swells, and walls that stand up along both edges. Made of sines only, so that
// terrain_background.gd can work out exactly the same height for the things standing on it.
uniform float hive_floor = 0.0;          // 1 = the hive's floor is raised into these shapes

float hive_rise(vec2 p) {
	if (hive_floor < 0.5) {
		return 0.0;
	}
	float rib = 0.5 + 0.5 * sin(p.y * 0.35 + sin(p.x * 0.08) * 3.0);
	rib = rib * rib * rib;                 // narrow ridges with broad hollows between
	float wall = smoothstep(22.0, 50.0, abs(p.x + sin(p.y * 0.02) * 6.0));
	float swell = sin(p.x * 0.045 + 1.3) * sin(p.y * 0.031 + 0.4) + 0.6 * sin((p.x - p.y) * 0.017);
	return rib * 3.2 + wall * wall * 17.0 + (swell * 0.5 + 0.8) * 2.6 * (1.0 - wall);
}

// The Throne World: black rock standing out of a sea of lava. `hell_h` is the height of the land
// on a scale where the lava's surface is at HELL_LAVA; below it is lake or river, above it the
// rock climbs to crags. Made of sines only, so that terrain_background.gd can work out exactly
// the same height for what stands on it.
uniform float hell_world = 0.0;          // 1 = this is the Throne World
const float HELL_LAVA = -0.25;

float hell_h(vec2 p) {
	float broad = sin(p.x * 0.021 + 1.7) * sin(p.y * 0.017 + 0.4);
	float cross = sin((p.x + p.y) * 0.033 + 2.1) * 0.5 + sin((p.x - p.y * 1.3) * 0.027) * 0.5;
	float crag = 1.0 - abs(sin(p.x * 0.045 + sin(p.y * 0.031) * 1.5));
	return broad * 0.9 + cross * 0.6 + crag * crag * 0.7;
}

float hell_rise(vec2 p) {
	if (hell_world < 0.5) {
		return 0.0;
	}
	float up = max(hell_h(p) - HELL_LAVA, 0.0);
	return min(pow(up, 1.3) * 5.5, 13.0);
}

// Inside the rift there is no ground, only a sea of lava. Slabs of black crust drift on it
// (where `rift_f` is high) and the rift's walls stand up along both edges. Sines only, so that
// terrain_background.gd can work out the same heights for what stands on the slabs and walls.
uniform float rift_world = 0.0;          // 1 = this is the inside of the rift

float rift_f(vec2 p) {
	return sin(p.x * 0.047 + 0.6) * sin(p.y * 0.039 + 1.1) + 0.55 * sin((p.x * 0.8 + p.y) * 0.061 + 2.3) + 0.45 * sin((p.x - p.y * 0.7) * 0.083);
}

float rift_wall(vec2 p) {
	return smoothstep(30.0, 56.0, abs(p.x + sin(p.y * 0.017) * 7.0) + sin(p.y * 0.13) * 3.0 + sin(p.y * 0.37 + p.x * 0.21) * 1.5);
}

// How much of a slab there is at a point (0 open lava, 1 on a slab).
float rift_slab(vec2 p) {
	return smoothstep(0.6, 0.72, rift_f(p)) * (1.0 - smoothstep(0.0, 0.25, rift_wall(p)));
}

float rift_rise(vec2 p) {
	if (rift_world < 0.5) {
		return 0.0;
	}
	float wall = rift_wall(p);
	return rift_slab(p) * (2.6 + 0.5 * sin(p.x * 0.11 + p.y * 0.07)) + wall * wall * 18.0;
}

// Heat shimmer: over molten lava the air is hot and bends what is seen through it. This is how
// far, and which way, the view of a ground position is shifted just now (in units; it wavers
// quickly). The ground looks its picture up that far to one side, and trees and buildings are
// moved the opposite way by the same amount, so that everything on the ground wavers together.
uniform float heat_shimmer = 0.0;        // 1 = on (burning worlds, and the player's setting)
uniform float heat_rivers = 0.0;         // 1 = the map's water is lava and shimmers too
uniform sampler2D heat_water : filter_linear, repeat_disable;     // the map's ground image: a = water (0.5 = the shore)

vec2 heat_bend(vec2 g) {
	if (heat_shimmer < 0.5) {
		return vec2(0.0);
	}
	float hot = 0.0;
	if (rift_world > 0.5) {
		hot = 0.85;                            // everything in the rift is over fire
	} else if (hell_world > 0.5) {
		hot = smoothstep(HELL_LAVA + 0.07, HELL_LAVA - 0.06, hell_h(g));
	} else if (use_growth_map) {
		vec2 uv = (g - map_rect.xy) / map_rect.zw;
		if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
			vec4 hm = textureLod(map_growth, uv, 0.0);
			hot = max(smoothstep(0.44, 0.56, hm.r), smoothstep(0.36, 0.56, hm.g));
			if (heat_rivers > 0.5) {
				hot = max(hot, smoothstep(0.46, 0.54, textureLod(heat_water, uv, 0.0).a));
			}
		}
	}
	if (hot < 0.001) {
		return vec2(0.0);
	}
	float waver = vnoise(g * 0.5 + vec2(TIME * 1.1, -TIME * 0.8));
	return vec2(sin(TIME * 7.3 + g.y * 1.5 + waver * 8.0), cos(TIME * 6.1 + g.x * 1.7 + waver * 7.0)) * 0.3 * hot;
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
