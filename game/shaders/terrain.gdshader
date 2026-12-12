// Low-altitude ground: grassland, farm fields, forest, a river, roads and city blocks.
// Everything is procedural and keyed to ground coordinates, so it scrolls forever.
// The urban() function is mirrored in terrain_background.gd, which places the 3D buildings.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float scroll = 0.0;          // ground distance travelled
uniform vec2 map_offset = vec2(0.0); // where on the endless map this level flies
uniform float brightness = 0.62;     // kept low so bullets stay readable
uniform vec3 grass_a : source_color = vec3(0.16, 0.33, 0.1);
uniform vec3 grass_b : source_color = vec3(0.3, 0.42, 0.14);
uniform vec3 field_a : source_color = vec3(0.45, 0.42, 0.16);
uniform vec3 field_b : source_color = vec3(0.24, 0.4, 0.12);
uniform vec3 forest : source_color = vec3(0.05, 0.17, 0.06);
uniform vec3 water : source_color = vec3(0.06, 0.2, 0.36);
uniform vec3 road : source_color = vec3(0.2, 0.2, 0.22);
uniform vec3 pavement : source_color = vec3(0.4, 0.4, 0.41);
uniform vec3 corruption : source_color = vec3(0.2, 0.035, 0.23);
uniform float corruption_amount = 0.0;   // 0 = healthy; used by later level sets
uniform float urban_bias = 0.0;          // added to the city mask: more or less built-up land
uniform float ocean = 0.0;               // 1 = open sea with islands instead of a river through land
uniform float cloud_cover = 0.0;         // 0..1 drifting cloud layer above the ground
uniform vec3 light_tint : source_color = vec3(1.0);
uniform vec3 cloud_color : source_color = vec3(0.92, 0.94, 0.97);
uniform vec3 creep_vein : source_color = vec3(0.3, 0.6, 0.1);
uniform float hive = 0.0;                // 1 = inside a living structure: everything is tissue
uniform vec3 tissue_tint : source_color = vec3(0.1, 0.0, 0.03);   // fine mottling added to corrupted ground
uniform float vein_glow = 1.0;           // > 1 makes veins and lava bright enough to bloom
uniform float scorched = 0.0;            // 0..1 browns and blackens the healthy ground (burning worlds)

// Photo textures for the ground. Each one only supplies detail: its colour relative to its own
// average multiplies the colours above, so the palette (and how readable shots are) stays as tuned.
uniform bool use_tex = false;
uniform float relief = 1.0;              // strength of the sun shading on hills, trees, furrows and grain
uniform float street_light = 0.0;        // 1 = street lamps are lit (dusk)
uniform float crust = 0.0;               // 1 = corrupted ground is cracked lava rock (Pyre) instead of living creep
uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_grass = vec3(0.5);
uniform sampler2D tex_soil : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_soil = vec3(0.5);
uniform sampler2D tex_forest : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_forest = vec3(0.5);
uniform sampler2D tex_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_sand = vec3(0.5);
uniform sampler2D tex_concrete : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_concrete = vec3(0.5);
uniform sampler2D tex_asphalt : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_asphalt = vec3(0.5);
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_rock = vec3(0.5);
uniform sampler2D tex_crust : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_crust = vec3(0.5);
uniform sampler2D tex_lava : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg_lava = vec3(0.5);

// A seamless map of sea waves (red, green = slope of the surface, blue = height), made by
// tools/make_wave_map.py. Three copies at different sizes drift past each other.
uniform bool use_waves = false;
uniform sampler2D tex_waves : filter_linear_mipmap, repeat_enable;

// A designed map for this stage (made by tools/make_map.py). When present it replaces the rules
// for where woods, farms, towns, water and roads are; everything else is drawn the same way.
// map_ground: r woods, g farmland, b built-up (0.5 suburb, 1 centre), a water (0.5 = shore, 1/32 per unit).
// map_roads: r = sqrt(distance to the nearest road centre / 16), g its half width (1/8 per unit),
//            b centre-line dashes, a kind (0 railway, 0.33 lane, 0.66 street, 1 highway; 0.08 off at a road's end).
uniform bool use_map = false;
uniform sampler2D map_ground : filter_linear, repeat_disable;
uniform sampler2D map_roads : filter_linear, repeat_disable;
uniform sampler2D map_over : filter_linear, repeat_disable;     // bridges: same values as map_roads, drawn on top
// Real terrain for the map: r, g = slope across and along (0.5 = level, rise per unit), b = height.
uniform bool use_relief_map = false;
uniform sampler2D map_relief : filter_linear, repeat_disable;
uniform float real_relief = 5.0;         // how much real slopes are exaggerated in the shading
// More kinds of ground on the map: r mown or grazed grass, g orchard, b bare ground, a paved yard.
// 1 when real trees stand in the woods and orchards: the ground there is then the floor beneath them.
uniform float trees_3d = 0.0;
// The placed "growth" of a burning world: rifts full of lava, lava flows, scorched land round them.
uniform float growth_fire = 0.0;
uniform float lava_rivers = 0.0;         // 1 = the map's rivers and lakes run with lava too
// 1 when the map brings real buildings: the made-up grid of garden plots is then left out.
uniform float real_buildings = 0.0;
uniform bool use_cover_map = false;
uniform sampler2D map_cover : filter_linear, repeat_disable;
// What the satellite saw, as a multiple of the average colour of that kind of ground (0.5 = equal).
// Street lamps on a mapped stage at dusk: where each lamp's light falls (tools/make_lamps.py).
uniform bool use_lamps_map = false;
uniform sampler2D map_lamps : filter_linear, repeat_disable;
uniform bool use_colour_map = false;
uniform sampler2D map_colour : filter_linear, repeat_disable;
uniform float real_colour = 0.85;        // how much of the real colour variation is applied

// 1 = the islands of the open sea really stand up out of the water (the ground is a fine mesh then).
uniform float raised_ground = 0.0;
uniform float grid_cell = 2.0;           // the size of one square of that mesh

varying vec2 v_ground;
varying vec2 v_flat;                     // where this pixel would be on level ground: clouds are looked up there

#include "ground_height.gdshaderinc"

float fbm5(vec2 p) {
	float a = 0.5;
	float sum = 0.0;
	for (int i = 0; i < 5; i++) {
		sum += a * vnoise(p);
		p = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 2.03 + 7.1;
		a *= 0.5;
	}
	return sum / 0.97;
}

float lum(vec3 c) {
	return dot(c, vec3(0.333));
}

// Open-water swell: four layers of noise, each pushed around by the one before and each moving
// its own way, so no grid or repeat shows. Returns about 0..1.
float sea_waves(vec2 p, float t) {
	vec2 q = p * 0.07;
	float a = vnoise(q + vec2(t * 0.10, t * 0.06));
	float b = vnoise(vec2(q.x * 0.8 - q.y * 0.6, q.x * 0.6 + q.y * 0.8) * 2.3 + vec2(-t * 0.17, t * 0.13) + a * 1.4);
	float c = vnoise(vec2(q.x * 0.6 + q.y * 0.8, -q.x * 0.8 + q.y * 0.6) * 5.9 + vec2(t * 0.3, -t * 0.26) + b * 1.2);
	float d = vnoise(q * 14.0 + vec2(t * 0.55, t * 0.45) + c * 1.1);
	return a * 0.38 + b * 0.3 + c * 0.2 + d * 0.12;
}

// The sea surface at a point: xy = slope, z = height (about 0..1). `calm` flattens the long swell,
// as happens in shallow, sheltered water.
vec3 sea_surface(vec2 p, vec2 dx, vec2 dy, float calm) {
	// The wind blows down and to the left of the screen; every layer runs with it at its own speed.
	vec2 q1 = vec2(p.x * 0.88 + p.y * 0.47, -p.x * 0.47 + p.y * 0.88);
	vec2 q1x = vec2(dx.x * 0.88 + dx.y * 0.47, -dx.x * 0.47 + dx.y * 0.88);
	vec2 q1y = vec2(dy.x * 0.88 + dy.y * 0.47, -dy.x * 0.47 + dy.y * 0.88);
	vec3 big = textureGrad(tex_waves, (q1 - vec2(TIME * 2.2, 0.0)) / 150.0, q1x / 150.0, q1y / 150.0).rgb;
	vec2 q2 = vec2(p.x * 0.97 + p.y * 0.26, -p.x * 0.26 + p.y * 0.97) + 37.0;
	vec2 q2x = vec2(dx.x * 0.97 + dx.y * 0.26, -dx.x * 0.26 + dx.y * 0.97);
	vec2 q2y = vec2(dy.x * 0.97 + dy.y * 0.26, -dy.x * 0.26 + dy.y * 0.97);
	vec3 mid = textureGrad(tex_waves, (q2 - vec2(TIME * 1.5, TIME * 0.2)) / 52.0, q2x / 52.0, q2y / 52.0).rgb;
	vec2 q3 = vec2(p.x * 0.74 + p.y * 0.67, -p.x * 0.67 + p.y * 0.74) + 91.0;
	vec2 q3x = vec2(dx.x * 0.74 + dx.y * 0.67, -dx.x * 0.67 + dx.y * 0.74);
	vec2 q3y = vec2(dy.x * 0.74 + dy.y * 0.67, -dy.x * 0.67 + dy.y * 0.74);
	vec3 fine = textureGrad(tex_waves, (q3 - vec2(TIME * 1.0, -TIME * 0.15)) / 19.0, q3x / 19.0, q3y / 19.0).rgb;
	// Slopes are turned back from each layer's own direction into ground space.
	vec2 s1 = (big.rg - 0.5) * (1.0 - calm * 0.8);
	vec2 s2 = mid.rg - 0.5;
	vec2 s3 = fine.rg - 0.5;
	vec2 slope = vec2(s1.x * 0.88 - s1.y * 0.47, s1.x * 0.47 + s1.y * 0.88) * 1.0
			+ vec2(s2.x * 0.97 - s2.y * 0.26, s2.x * 0.26 + s2.y * 0.97) * 0.8
			+ vec2(s3.x * 0.74 - s3.y * 0.67, s3.x * 0.67 + s3.y * 0.74) * 0.55;
	return vec3(slope, big.b * 0.5 * (1.0 - calm * 0.8) + mid.b * 0.32 + fine.b * 0.18);
}

// > 0.75 means city. Must match TerrainBackground.urban().
float urban(vec2 p) {
	return sin(p.x * 0.021 + 1.7) * 0.6 + sin(p.y * 0.011 + 0.4) * 0.8 + sin((p.x + p.y) * 0.007) * 0.5;
}

// Cities are made of whole blocks (32 units, streets on the lines between them). A block is built
// up when the city value at its centre is high enough. Must match TerrainBackground.block_urban().
float block_urban(vec2 q) {
	return urban(floor(q / 32.0) * 32.0 + 16.0);
}

float line_mask(float coord, float period, float half_width) {
	float d = abs(fract(coord / period + 0.5) - 0.5) * period;
	return 1.0 - smoothstep(half_width - 0.25, half_width + 0.25, d);
}

// Detail from a tiled photo: 1.0 on average, lighter and darker where the photo is. The screen-space
// rates of change are passed in so it can be called inside branches without mip-map artefacts.
vec3 detail(sampler2D t, vec3 avg, vec2 p, float tile, vec2 dx, vec2 dy) {
	return clamp(textureGrad(t, p / tile, dx * 1.35 / tile, dy * 1.35 / tile).rgb / max(avg, vec3(0.02)), vec3(0.25), vec3(3.0));
}

// The same at two sizes, turned against each other, so the repeat of the tile does not show from the air.
// `broad` returns the brightness of the large layer alone. Relief is taken from that: shading the
// pixel-fine layer makes the ground crawl and sparkle as it scrolls.
vec3 detail2(sampler2D t, vec3 avg, vec2 p, float tile, vec2 dx, vec2 dy, out float broad) {
	vec2 q = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) + 13.7;
	vec2 qx = vec2(dx.x * 0.8 - dx.y * 0.6, dx.x * 0.6 + dx.y * 0.8);
	vec2 qy = vec2(dy.x * 0.8 - dy.y * 0.6, dy.x * 0.6 + dy.y * 0.8);
	vec3 big = detail(t, avg, q, tile * 4.3, qx, qy);
	broad = dot(big, vec3(0.333));
	return detail(t, avg, p, tile, dx, dy) * mix(vec3(1.0), big, 0.6);
}

// The skin of the alien growth where it lies on the ground: blisters, pores and wrinkles.
// Returns its height (x, in units, for the sun shading) and how pale or dark it is there (y).
vec2 tissue_skin(vec2 p, float cells) {
	vec2 q = p * cells;
	vec2 base = floor(q - 0.5);            // nothing reaches further than half a cell
	vec2 sum = vec2(0.0);
	for (int x = 0; x <= 1; x++) {
		for (int y = 0; y <= 1; y++) {
			vec2 cell = base + vec2(float(x), float(y));
			float pick = hash(cell + 11.0);
			if (pick < 0.1) {
				continue;
			}
			vec2 centre = cell + vec2(hash(cell + 1.7), hash(cell + 5.3));
			float radius = 0.17 + 0.13 * hash(cell + 3.1);
			float d = length(q - centre) / radius;
			if (d > 1.7) {
				continue;
			}
			float dome = clamp(1.0 - d * d, 0.0, 1.0);
			if (pick > 0.5) {
				sum += vec2(dome * dome, dome * dome) * (radius / 0.24);
			} else {
				float off = d - 1.0;
				float lip = exp(-off * off / (off < 0.0 ? 0.03 : 0.1));
				sum += vec2(0.35 * lip - (1.0 - (1.0 - dome) * (1.0 - dome)), -dome) * (radius / 0.24);
			}
		}
	}
	return sum / cells;
}

// The marks on bare rock (the Throne World): craters with a raised rim, and boulders, at one size.
// Space is cut into cells; a cell may hold one or the other. Returns the height they add in units
// (x, for the sun shading: negative in a crater, positive on a rim or a boulder) and how pale or
// dark the rock is there (y). Nothing reaches further than half a cell, so only the four cells
// round the point are looked at. Done the way the asteroids' small craters are.
vec2 rock_marks(vec2 p, float cells) {
	vec2 q = p * cells;
	vec2 base = floor(q - 0.5);
	vec2 sum = vec2(0.0);
	for (int x = 0; x <= 1; x++) {
		for (int y = 0; y <= 1; y++) {
			vec2 cell = base + vec2(float(x), float(y));
			float pick = hash(cell + 21.0);
			if (pick < 0.22) {
				continue;
			}
			vec2 centre = cell + vec2(hash(cell + 2.7), hash(cell + 6.3));
			float radius = 0.15 + 0.14 * hash(cell + 4.1);
			float d = length(q - centre) / radius;
			if (d > 1.7) {
				continue;
			}
			float size = radius / cells;                 // its radius in units
			float dome = clamp(1.0 - d * d, 0.0, 1.0);
			if (pick > 0.84) {
				// A boulder.
				sum += vec2(dome * size * 0.55, dome * 0.35);
			} else {
				// A crater: a bowl with a flattish floor, a sharp rim, a gentle apron outside it.
				float off = d - 1.0;
				float rim = exp(-off * off / (off < 0.0 ? 0.02 : 0.1));
				float bowl = 1.0 - (1.0 - dome) * (1.0 - dome);
				sum += vec2((0.36 * rim - bowl) * size * 0.42, 0.45 * rim - bowl * 0.75);
			}
		}
	}
	return sum;
}

// Molten rock at a point: xyz = its light (it shines by itself, well above 1 where it is hottest),
// w = how much of it is cooled crust. `heat` is 0 at the edge of the lava and 1 in the middle.
// Slabs of dark crust drift on it and break up; the cracks between them glow.
vec4 lava(vec2 p, float heat) {
	float t = TIME * 0.05;
	// The whole surface is carried along and folded, slowly.
	vec2 q = p * 0.16;
	float drift = vnoise(q * 0.6 + vec2(t * 0.7, -t));
	float slab = vnoise(q + vec2(drift * 1.1, t * 1.5)) * 0.62 + vnoise(q * 2.9 - vec2(t * 2.2, drift)) * 0.38;
	// Where it has cooled enough a crust forms, and the crust is broken into plates: the nearest
	// two of a scatter of points decide which plate a spot belongs to, and how near it is to the
	// seam between two plates.
	vec2 pq = p * 0.12 + vec2(drift * 1.2, t * 0.8);
	vec2 base = floor(pq);
	float near1 = 9.0;
	float near2 = 9.0;
	float plate = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = base + vec2(float(x), float(y));
			float h1 = hash(cell + 1.3);
			float d = length(pq - cell - vec2(h1, fract(h1 * 57.31)));
			if (d < near1) {
				near2 = near1;
				near1 = d;
				plate = fract(h1 * 113.7);
			} else if (d < near2) {
				near2 = d;
			}
		}
	}
	float seam = near2 - near1;                              // 0 on the line between two plates
	float cover = smoothstep(0.36, 0.5, slab + (1.0 - heat) * 0.3);
	float cooled = cover * smoothstep(0.015, 0.07 + 0.08 * plate, seam);
	float crack = cover * (1.0 - smoothstep(0.0, 0.045, seam));
	// Fine veins across the plates, slowly opening and closing.
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(vnoise(q * 4.3 + drift) - 0.5));
	float temp = clamp(heat * (1.0 - cooled * 0.93) + (crack * 0.3 + vein * cooled * 0.3) * heat + 0.06 * sin(TIME * 1.3 + slab * 20.0), 0.0, 1.0);
	// Each plate has its own shade; older ones are greyer with ash.
	vec3 rock = mix(vec3(0.04, 0.027, 0.025), vec3(0.075, 0.062, 0.058), plate * plate) * (0.7 + 0.6 * vnoise(p * 0.9));
	vec3 glow = mix(vec3(0.5, 0.03, 0.0), vec3(1.7, 0.42, 0.03), smoothstep(0.2, 0.6, temp));
	glow = mix(glow, vec3(2.1, 0.95, 0.16), smoothstep(0.78, 1.0, temp));
	return vec4(mix(rock, glow, smoothstep(0.08, 0.3, temp)), cooled);
}

void vertex() {
	if (raised_ground > 0.5) {
		// The mesh slides with the ground by up to one square and then jumps back, so each corner
		// always sits on the same spot of the ground and hills do not ripple as they scroll.
		VERTEX.z += mod(scroll, grid_cell);
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_ground = vec2(world.x, world.z - scroll) + map_offset;
	v_flat = v_ground;
	if (raised_ground > 0.5) {
		float rise = (ocean > 0.5 ? island_rise(v_ground) : 0.0) + growth_rise(v_ground) + hive_rise(v_ground) + hell_rise(v_ground) + rift_rise(v_ground);
		VERTEX.y += rise;
		// Follow the line of sight down to level ground.
		vec3 eye = CAMERA_POSITION_WORLD;
		float t = (eye.y - world.y) / max(eye.y - world.y - rise, 1.0);
		vec2 level = eye.xz + (world.xz - eye.xz) * t;
		v_flat = vec2(level.x, level.y - scroll) + map_offset;
	}
}

void fragment() {
	vec2 p = v_ground;
	vec3 glow_add = vec3(0.0);             // light given off by the ground itself (lava, embers); cloud hides it
	float cloud_hide = 0.0;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	// Heat shimmer over lava: the ground is looked up a little to one side (see heat_bend).
	p += heat_bend(p);
	// The designed map, if this stage has one. `rules` is 1 where the endless rules still apply.
	// Off either end of the map (a stage that runs longer than its map) the rules take over again,
	// rather than the map's last row being smeared out.
	bool mapped = use_map && p.y > map_rect.y + 0.5 && p.y < map_rect.y + map_rect.w - 0.5;
	vec4 mg = vec4(0.0);
	vec4 mr = vec4(1.0, 0.0, 0.0, 0.0);
	vec4 mo = vec4(1.0, 0.0, 0.0, 0.0);
	float rules = 1.0;
	float real_lamp = 0.0;
	if (mapped) {
		vec2 muv = clamp((p - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
		mg = textureLod(map_ground, muv, 0.0);
		mr = textureLod(map_roads, muv, 0.0);
		mo = textureLod(map_over, muv, 0.0);
		if (use_lamps_map && street_light > 0.001) {
			real_lamp = textureLod(map_lamps, muv, 0.0).r;
		}
		rules = 0.0;
	}
	float u = block_urban(p) + urban_bias;
	if (mapped) {
		u = mg.b > 0.75 ? 1.2 : (mg.b > 0.25 ? 0.8 : 0.0);
	}
	float city = step(0.75, u);
	// Streets belong to a block on either side, so the last street of a city is drawn too.
	float city_near = max(max(step(0.75, block_urban(p + vec2(2.4, 2.4)) + urban_bias), step(0.75, block_urban(p - vec2(2.4, 2.4)) + urban_bias)),
			max(step(0.75, block_urban(p + vec2(2.4, -2.4)) + urban_bias), step(0.75, block_urban(p + vec2(-2.4, 2.4)) + urban_bias)));
	// Outer blocks are suburbs: houses in gardens. Only the middle of a city is paved.
	float downtown = smoothstep(0.9, 0.97, u);

	// Countryside: grass with large colour drift, a patchwork of fields, dark forest patches.
	float n = fbm(p * 0.03);
	vec3 col = mix(grass_a, grass_b, n);
	// `ht` is the height of the ground in units, built up as each kind of ground is painted. It is
	// only used at the end, to shade slopes facing the sun and away from it.
	// (On a map with real terrain the made-up rolling hills are left out; the real slopes are added below.)
	float ht = (mapped && use_relief_map) ? 0.0 : (cloud_fbm(p * 0.011 + 7.0, 3) - 0.5) * 16.0;
	vec3 meadow = col;
	float water_mask = 0.0;
	if (use_tex) {
		float broad;
		col *= detail2(tex_grass, avg_grass, p, 34.0, dx, dy, broad);
		ht += broad * 0.5;
	}
	vec2 fcell = floor(p / vec2(26.0, 18.0));
	float mainland = 1.0 - step(0.5, ocean);       // islands have no farms, highways or rivers
	float farm = smoothstep(0.5, 0.56, vnoise(p * 0.009 + 40.0)) * mainland;
	if (mapped) {
		farm = smoothstep(0.4, 0.6, mg.g);
	}
	vec2 fin = fract(p / vec2(26.0, 18.0));
	float border = step(0.04, fin.x) * step(0.05, fin.y);
	bool real_fields = mapped && use_colour_map;
	if (real_fields) {
		border = 1.0;           // the real patchwork of fields comes from the satellite colour, not from a grid
	}
	float furrow_wave = sin((hash(fcell) > 0.5 ? p.x : p.y) * 3.0);
	float furrow = 0.92 + 0.08 * furrow_wave;
	vec3 fieldc = mix(field_a, field_b, hash(fcell + 3.7)) * furrow;
	if (real_fields) {
		fieldc = mix(field_a, field_b, 0.5);
	}
	if (use_tex && farm > 0.001) {
		// Crop rows follow each field's own direction; the soil shows through between them.
		float broad_soil;
		fieldc *= mix(vec3(1.0), detail2(tex_soil, avg_soil, p, 26.0, dx, dy, broad_soil), 0.8);
	}
	col = mix(col, mix(col * 0.7, fieldc, border), farm);
	// Ploughed rows, and hedges between the fields.
	ht += farm * (furrow_wave * 0.07 + (1.0 - border) * 0.9) * (real_fields ? 0.0 : 1.0);
	float trees = smoothstep(0.55, 0.62, fbm(p * 0.018 + 90.0)) * (1.0 - farm);
	if (mapped) {
		// The map gives the shape of each wood; a little noise roughens its edge.
		trees = smoothstep(0.42, 0.58, mg.r + (vnoise(p * 0.16) - 0.5) * 0.3);
	}
	vec3 woods = forest * (0.7 + 0.6 * vnoise(p * 0.9));
	if (use_tex && trees > 0.001) {
		float broad_trees;
		vec3 canopy = detail2(tex_forest, avg_forest, p, 42.0, dx, dy, broad_trees);
		woods = forest * 2.4 * pow(canopy, vec3(1.4));
		ht += trees * broad_trees * 2.2 * (1.0 - trees_3d);
	}
	// Trees stand above the grass and shade the ground on the side away from the sun.
	float tree_shadow = smoothstep(0.55, 0.62, fbm((p - vec2(1.2, 1.7)) * 0.018 + 90.0)) * (1.0 - farm);
	if (mapped) {
		vec2 suv = clamp((p - vec2(1.2, 1.7) - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
		tree_shadow = smoothstep(0.42, 0.58, textureLod(map_ground, suv, 0.0).r + (vnoise((p - vec2(1.2, 1.7)) * 0.16) - 0.5) * 0.3);
	}
	col *= 1.0 - 0.35 * clamp(tree_shadow - trees, 0.0, 1.0);
	col = mix(col, woods * mix(1.0, 0.42, trees_3d), trees);
	ht += trees * 2.6 * (1.0 - trees_3d);

	// River wandering down the map.
	// The river keeps to the right of the highway that runs along the flight path, so the two never share a bed.
	float river_x = sin(p.y * 0.008) * 13.0 + sin(p.y * 0.021 + 2.0) * 5.0 + 36.0;
	float rd = abs(p.x - river_x);
	if (mapped) {
		// Water on the map is a distance to the shore; the code below thinks in distance from the
		// middle of a river whose bank is 4.4 out, so the two are lined up here.
		river_x = 0.0;
		rd = 4.4 - (mg.a - 0.5) * 32.0;
	}

	// City blocks: pavement with a street grid.
	vec3 block = pavement * (0.85 + 0.25 * hash(floor(p / 8.0)));
	vec3 tarmac = road;
	if (use_tex) {
		if (city > 0.001) {
			block *= detail(tex_concrete, avg_concrete, p, 20.0, dx, dy);
		}
		tarmac *= detail(tex_asphalt, avg_asphalt, p, 14.0, dx, dy);
	}
	vec4 mc = vec4(0.0);
	if (mapped && use_cover_map) {
		vec2 cuv = clamp((p - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
		mc = textureLod(map_cover, cuv, 0.0);
		// Mown or grazed grass: paler and yellower than rough grass, with faint streaks from mowing.
		float mown = smoothstep(0.4, 0.6, mc.r) * (1.0 - trees);
		col = mix(col, col * vec3(1.2, 1.14, 0.82) * (0.94 + 0.12 * vnoise(vec2(p.x * 0.22 + p.y * 0.05, p.y * 1.3))), mown);
		// Orchards and vineyards: rows of small trees on grass.
		float orchard = smoothstep(0.4, 0.6, mc.g);
		vec2 og = vec2(fract(p.x / 1.7) - 0.5, fract(p.y / 1.25 + floor(p.x / 1.7) * 0.5) - 0.5);
		float fruit_tree = (1.0 - smoothstep(0.2, 0.36, length(og))) * orchard * (1.0 - trees_3d);
		col = mix(col, forest * 1.9, fruit_tree * 0.85);
		ht += fruit_tree * 0.9;
		// Bare ground: quarries, rock and building sites.
		float bare = smoothstep(0.4, 0.6, mc.b);
		if (bare > 0.001) {
			vec3 stone = vec3(0.47, 0.44, 0.39);
			float broad_bare = 0.5;
			if (use_tex) {
				stone *= detail2(tex_rock, avg_rock, p, 24.0, dx, dy, broad_bare);
			}
			// Worked faces and tracks: terraces following the outline of the pit.
			stone *= 0.9 + 0.2 * smoothstep(0.4, 0.6, fract(mc.b * 5.0 + vnoise(p * 0.08)));
			col = mix(col, stone, bare);
			ht = mix(ht, broad_bare * 2.5 - mc.b * 3.0, bare);
		}
	}
	if (mapped && use_colour_map) {
		// The real colour of this spot relative to the average for its kind of ground.
		vec2 kuv = clamp((p - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
		vec3 real = clamp(textureLod(map_colour, kuv, 0.0).rgb * 2.0, vec3(0.45), vec3(1.9));
		col *= mix(vec3(1.0), real, real_colour * (1.0 - smoothstep(0.4, 0.6, mc.b)));
	}
	// Suburban ground: mown gardens divided into plots, with paths.
	vec3 garden = meadow * vec3(0.92, 1.0, 0.86);
	if (use_tex && city > 0.5) {
		float broad_g;
		garden = mix(grass_a, grass_b, 0.55) * vec3(0.95, 1.05, 0.9) * detail2(tex_grass, avg_grass, p, 34.0, dx, dy, broad_g);
	}
	float plot = max(line_mask(p.x, 8.0, 0.14), line_mask(p.y, 8.0, 0.14));
	garden = mix(garden, pavement * 0.75, plot * 0.55 * (1.0 - real_buildings));
	col = mix(col, mix(garden, block, downtown), city);
	ht = mix(ht, lum(block) * 0.15, city);
	if (mapped && use_cover_map) {
		// Paved yards and car parks: tarmac with rows of bays.
		float yard = smoothstep(0.4, 0.6, mc.a);
		// Two rows of bays back to back, then an aisle, repeating. Edges are softened by the size
		// of a pixel so the small marks do not flicker as the ground scrolls.
		float aa = max(length(dx), length(dy));
		float rp = fract(p.y / 3.2) * 3.2;
		float in_rows = 1.0 - smoothstep(2.2 - aa, 2.2 + aa, rp);
		float second = step(1.1, rp);
		float ry = (rp - second * 1.1) / 1.1;                    // 0..1 from one end of a bay to the other
		float bx = abs(fract(p.x / 0.6) - 0.5);
		vec3 lot = tarmac * 1.25;
		float bay_line = max(smoothstep(0.44 - aa, 0.44 + aa, bx), 1.0 - smoothstep(0.04, 0.04 + aa * 1.5, abs(rp - 1.1))) * in_rows;
		lot = mix(lot, vec3(0.72, 0.72, 0.68), bay_line * 0.4);
		// Parked cars in most of the bays, in the usual colours, with a darker windscreen band.
		vec2 bay = vec2(floor(p.x / 0.6), floor(p.y / 3.2) * 2.0 + second);
		float car = step(0.38, hash(bay)) * in_rows
				* (1.0 - smoothstep(0.33 - aa, 0.33 + aa, bx * 1.0)) * (1.0 - smoothstep(0.4 - aa, 0.4 + aa, abs(ry - 0.5)));
		float pick = hash(bay + 3.0);
		vec3 paint = pick < 0.3 ? vec3(0.82, 0.83, 0.82) : (pick < 0.55 ? vec3(0.5, 0.52, 0.56)
				: (pick < 0.75 ? vec3(0.13, 0.14, 0.17) : (pick < 0.88 ? vec3(0.6, 0.17, 0.14) : vec3(0.16, 0.27, 0.5))));
		paint *= 1.0 - 0.45 * step(abs(ry - 0.42), 0.13) * step(bx, 0.25);
		lot = mix(lot, paint, car * 0.92);
		col = mix(col, lot, yard);
		ht = mix(ht, 0.1 + car * 0.25, yard);
	}
	float street_x = line_mask(p.x, 32.0, 1.3);
	float street_y = line_mask(p.y, 32.0, 1.3);
	// A stretch of street exists where the block on either side of it is built up; the square
	// where two streets cross exists when any of its four corners is. (Testing only the corners
	// made every street overshoot the last block and stop in the grass.)
	float beside_x = max(step(0.75, block_urban(p + vec2(2.6, 0.0)) + urban_bias), step(0.75, block_urban(p - vec2(2.6, 0.0)) + urban_bias));
	float beside_y = max(step(0.75, block_urban(p + vec2(0.0, 2.6)) + urban_bias), step(0.75, block_urban(p - vec2(0.0, 2.6)) + urban_bias));
	float near_x = line_mask(p.x, 32.0, 2.45);
	float near_y = line_mask(p.y, 32.0, 2.45);
	float road_near = max(max(near_x * beside_x, near_y * beside_y), near_x * near_y * city_near) * rules;
	float street = max(street_x, street_y) * road_near;
	// Pavements: a paler strip with a kerb on both sides of every street.
	float walk = max(line_mask(p.x, 32.0, 2.2), line_mask(p.y, 32.0, 2.2)) * road_near;
	col = mix(col, block * 1.22, clamp(walk - street, 0.0, 1.0) * city);
	ht += clamp(walk - street, 0.0, 1.0) * city * 0.14;
	col = mix(col, tarmac, street);
	// Lane markings, stopping short of the crossings.
	float mark_x = line_mask(p.x, 32.0, 0.07) * step(0.45, fract(p.y / 2.6)) * (1.0 - line_mask(p.y, 32.0, 3.0));
	float mark_y = line_mask(p.y, 32.0, 0.07) * step(0.45, fract(p.x / 2.6)) * (1.0 - line_mask(p.x, 32.0, 3.0));
	col = mix(col, vec3(0.75, 0.75, 0.7), max(mark_x, mark_y) * road_near * 0.8);

	// Country lanes: narrow roads on some of the same grid lines the city streets use, so a street
	// that leaves a city carries on across the fields instead of stopping at the last house.
	float lane_col_x = step(0.6, hash(vec2(floor(p.x / 32.0 + 0.5), 3.0)));
	float lane_row_y = step(0.6, hash(vec2(floor(p.y / 32.0 + 0.5), 5.0)));
	float lanes = max(line_mask(p.x, 32.0, 0.85) * lane_col_x, line_mask(p.y, 32.0, 0.85) * lane_row_y) * mainland * (1.0 - road_near) * rules;
	col = mix(col, mix(tarmac, vec3(0.4, 0.37, 0.31), 0.45), lanes);
	ht = mix(ht, 0.15, lanes);

	// Highways run straight along grid lines too (every sixth line across, every eighth along), so
	// inside a city a highway is simply its widest avenue and every street meets it squarely.
	float hx = line_mask(p.x, 192.0, 2.2) * mainland * rules;
	float hy = line_mask(p.y, 256.0, 2.2) * mainland * rules;
	// Where two highways cross there is a roundabout. Must match TerrainBackground.on_highway().
	vec2 hub = vec2(round(p.x / 192.0) * 192.0, round(p.y / 256.0) * 256.0);
	float hub_r = mix(1000.0, length(p - hub), mainland * rules);
	float ring_road = 1.0 - smoothstep(7.5, 7.8, hub_r);
	float highway = max(max(hx, hy), ring_road);
	col = mix(col, tarmac * 0.9, highway);
	ht = mix(ht, 0.5, highway);
	// Pale edge lines, which stop where the roundabout begins.
	float outside_hub = smoothstep(8.2, 8.6, hub_r);
	// Centre lines and edge lines are broken wherever another road joins (side streets, lanes, the
	// roundabout), so a crossing reads as a junction on the level and not as an overpass.
	float cross_rows = line_mask(p.y, 32.0, 2.8) * max(beside_y, lane_row_y);
	float cross_cols = line_mask(p.x, 32.0, 2.8) * max(beside_x, lane_col_x);
	float mouth_rows = line_mask(p.y, 32.0, 1.6) * max(beside_y, lane_row_y);
	float mouth_cols = line_mask(p.x, 32.0, 1.6) * max(beside_x, lane_col_x);
	float shoulder = max((line_mask(p.x, 192.0, 2.2) - line_mask(p.x, 192.0, 1.95)) * (1.0 - mouth_rows),
			(line_mask(p.y, 256.0, 2.2) - line_mask(p.y, 256.0, 1.95)) * (1.0 - mouth_cols)) * mainland;
	col = mix(col, vec3(0.6, 0.6, 0.57), clamp(shoulder, 0.0, 1.0) * 0.6 * outside_hub * rules);
	float stop_rows = (line_mask(abs(p.x - round(p.x / 192.0) * 192.0) - 2.9, 1000.0, 0.16)) * line_mask(p.y, 32.0, 1.2) * beside_y * (1.0 - line_mask(p.y, 256.0, 3.0));
	float stop_cols = (line_mask(abs(p.y - round(p.y / 256.0) * 256.0) - 2.9, 1000.0, 0.16)) * line_mask(p.x, 32.0, 1.2) * beside_x * (1.0 - line_mask(p.x, 192.0, 3.0));
	col = mix(col, vec3(0.78, 0.78, 0.74), max(stop_rows, stop_cols) * mainland * rules * 0.85);
	float dash_x = line_mask(p.x, 192.0, 0.15) * step(0.5, fract(p.y / 6.0)) * mainland * rules * outside_hub * (1.0 - cross_rows);
	float dash_y = line_mask(p.y, 256.0, 0.15) * step(0.5, fract(p.x / 6.0)) * mainland * rules * outside_hub * (1.0 - cross_cols);
	col = mix(col, vec3(0.8, 0.75, 0.5), max(dash_x, dash_y));
	if (hub_r < 9.0) {
		// The roundabout: a planted island with a kerb, a lane line round the ring, an outer edge line.
		float island = 1.0 - smoothstep(3.3, 3.5, hub_r);
		vec3 planted = meadow * mix(1.0, 0.55, 1.0 - smoothstep(1.2, 1.9, hub_r));
		col = mix(col, planted, island);
		col = mix(col, vec3(0.7, 0.7, 0.66), (1.0 - smoothstep(0.0, 0.18, abs(hub_r - 3.5))) * 0.9);
		float ang = atan(p.y - hub.y, p.x - hub.x);
		col = mix(col, vec3(0.8, 0.75, 0.5), (1.0 - smoothstep(0.0, 0.1, abs(hub_r - 5.5))) * step(0.5, fract(ang * 3.5)) * 0.8);
		// The outer edge is open where the four roads join.
		float joins = max(step(abs(p.x - hub.x), 2.4), step(abs(p.y - hub.y), 2.4));
		col = mix(col, vec3(0.6, 0.6, 0.57), (1.0 - smoothstep(0.0, 0.14, abs(hub_r - 7.5))) * (1.0 - joins) * 0.7);
		ht = mix(ht, 1.0, island);
	}

	// The river, drawn over fields and city alike. In the country it has sandy banks; in a city it
	// runs between stone quays. Must match TerrainBackground.river_distance().
	if (rd < 9.0 && mainland > 0.5) {
		float in_water = 1.0 - smoothstep(4.2, 4.6, rd);
		vec3 bank = vec3(0.5, 0.47, 0.33);
		vec3 quay = pavement * 0.8;
		if (use_tex) {
			bank *= detail(tex_sand, avg_sand, p, 22.0, dx, dy);
			quay *= detail(tex_concrete, avg_concrete, p, 12.0, dx, dy);
		}
		// The quay is a hard-edged wall with a pale coping stone; the country bank fades into the grass.
		quay = mix(quay, quay * 1.5, smoothstep(5.6, 5.8, rd) * (1.0 - smoothstep(6.2, 6.4, rd)));
		float bank_mask = mix(1.0 - smoothstep(5.0, 7.0, rd), 1.0 - smoothstep(6.3, 6.5, rd), city);
		if (mapped) {
			// Real streams are narrow: a thin muddy edge, not a beach.
			bank_mask = mix(1.0 - smoothstep(4.6, 5.4, rd), 1.0 - smoothstep(5.2, 5.4, rd), city);
		}
		col = mix(col, mix(bank, quay, city), bank_mask);
		ht = mix(ht, mix(-1.2 + smoothstep(4.5, 7.0, rd) * 1.2, 0.2, city), bank_mask);

		vec3 river;
		if (crust > 0.5 && use_tex && !(mapped && growth_fire > 0.5)) {
			// A river of lava: the texture slides downstream and pulses. (On a map with placed rifts
			// water stays water unless the stage says its rivers run with lava; see further down.)
			river = water * detail(tex_lava, avg_lava, p + vec2(0.0, TIME * 1.5), 30.0, dx, dy) * (0.9 + 0.15 * sin(TIME * 1.3 + p.y * 0.1));
		} else {
			// Water: deep and dark in mid-stream, paler and greener in the shallows, with long
			// ripples carried downstream and soft light on their crests.
			float depth = smoothstep(4.6, 1.2, rd);
			vec2 f1 = vec2((p.x - river_x) * 0.55, p.y * 0.16 + TIME * 0.5);
			vec2 f2 = vec2((p.x - river_x) * 1.3 + 7.0, p.y * 0.4 + TIME * 0.95);
			vec2 f3 = vec2((p.x - river_x) * 3.2 - 3.0, p.y * 1.0 + TIME * 1.7);
			float w1 = vnoise(f1);
			float w2 = vnoise(f2 + w1 * 1.5);
			float w3 = vnoise(f3 + w2);
			float wave = w1 * 0.5 + w2 * 0.33 + w3 * 0.17;
			vec3 deep = water * 0.6;
			vec3 shallow = water * 1.25 + vec3(0.02, 0.09, 0.07);
			river = mix(shallow, deep, depth) * (0.8 + 0.45 * wave);
			// Sky light on the wave crests: broad and faint, with a few sharper sparkles.
			river += vec3(0.35, 0.45, 0.55) * smoothstep(0.55, 0.85, wave) * 0.12;
			ht = mix(ht, -1.4 + (w1 * 0.7 + w2 * 0.3) * 0.5 * rules, in_water);
			water_mask = max(water_mask, in_water);
			// A thin line of foam and wet sand where water meets the bank.
			if (mapped && use_waves) {
				// On a map a river runs in any direction, so its surface comes from the wave map, which
				// has no direction of its own, at a small scale: fine ripples, sky on their slopes.
				// The colour is a river's: green-brown in the shallows over gravel, dark in the channel.
				vec3 sf = sea_surface(p * 2.6, dx * 2.6, dy * 2.6, 1.0);
				vec3 rn = normalize(vec3(-sf.x * 1.7, 1.0, -sf.y * 1.7));
				vec3 sun_dir = normalize(vec3(-0.5, 0.72, -0.48));
				vec3 channel = water * 0.45 + vec3(0.0, 0.035, 0.03);
				vec3 shoal = vec3(0.1, 0.24, 0.2) + water * 0.3;
				river = mix(shoal, channel, depth) * (0.86 + 0.28 * sf.z) * clamp(dot(rn, sun_dir) / sun_dir.y, 0.78, 1.28);
				river = mix(river, vec3(0.3, 0.42, 0.5), clamp((0.03 + 0.97 * pow(1.0 - rn.y, 3.0)) * 1.5, 0.0, 0.13));
			}
			float lap = smoothstep(3.7, 4.4, rd + (w2 - 0.5) * 0.7);
			river = mix(river, river * 1.3 + vec3(0.18, 0.2, 0.2), lap * (mapped ? 0.3 : 0.55));
		}
		col = mix(col, river, in_water);

		// Bridges: every highway, and about one city street in three. Other streets stop at the quay.
		float street_row = floor(p.y / 32.0 + 0.5);
		// (Outside a city every country lane that reaches the river crosses it.)
		float has_bridge = max(step(0.62, hash(vec2(street_row, 7.0))) * city, lane_row_y * (1.0 - city)) * rules;
		float deck = max(hy, line_mask(p.y, 32.0, 1.5) * has_bridge);
		float span = 1.0 - smoothstep(6.6, 6.9, rd);
		if (deck * span > 0.001) {
			float lane = max(line_mask(p.y, 256.0, 2.2), line_mask(p.y, 32.0, 1.5) * has_bridge);
			float kerb = max(line_mask(p.y, 256.0, 2.2) - line_mask(p.y, 256.0, 1.8), (line_mask(p.y, 32.0, 1.5) - line_mask(p.y, 32.0, 1.15)) * has_bridge);
			vec3 bridge = mix(tarmac * 0.95, vec3(0.62, 0.62, 0.6), clamp(kerb, 0.0, 1.0));
			bridge = mix(bridge, vec3(0.8, 0.75, 0.5), dash_y);
			col = mix(col, bridge, lane * span);
		}
		// The shadow a bridge throws on the water beside it.
		float sh_main = line_mask(p.y - 2.6, 256.0, 2.2) * rules;
		float sh_street = line_mask(p.y - 1.9, 32.0, 1.5) * has_bridge;
		col *= 1.0 - 0.4 * max(sh_main, sh_street) * in_water * (1.0 - deck);
	}

	if (mapped) {
		// Two layers: roads and railways on the ground, then bridges above them.
		for (int layer = 0; layer < 2; layer++) {
			vec4 r = layer == 0 ? mr : mo;
			float r_dist = r.r * r.r * 16.0;
			float r_half = r.g * 8.0;
			float r_kind = r.a;
			if (r_dist > r_half + 3.0) {
				continue;
			}
			// The kind is 0 (railway), 0.33 (lane), 0.66 (street) or 1 (highway); 0.08 off means this
			// point is beyond the end of the road.
			bool is_highway = r_kind > 0.87;
			bool is_street = r_kind > 0.54 && r_kind <= 0.87;
			bool is_lane = r_kind > 0.2 && r_kind <= 0.54;
			bool is_rail = r_kind <= 0.2;
			float exact = is_highway ? 1.0 : (is_street ? 0.66 : (is_lane ? 0.33 : 0.0));
			bool past_end = abs(r_kind - exact) > 0.04;
			if (layer == 1 && past_end) {
				// A bridge stops square at its abutments; the road on the ground carries on from there.
				continue;
			}
			float on_road = 1.0 - smoothstep(r_half - 0.12, r_half + 0.12, r_dist);
			// A wide river under a ground-level road is treated as a bridge too (the map does not always
			// say so). A stream that narrow just runs through a pipe under the road.
			float over_water = smoothstep(0.5, 0.52, mg.a) * (past_end ? 0.0 : 1.0);
			float raised = layer == 1 ? 1.0 : over_water;
			// Pavements beside streets and avenues in built-up blocks.
			float paved = (1.0 - smoothstep(r_half + 0.8, r_half + 1.0, r_dist)) * city * float(is_street || is_highway) * (1.0 - raised);
			col = mix(col, block * 1.22, paved * (1.0 - on_road));
			ht += paved * (1.0 - on_road) * 0.14;
			// A bridge: its shadow falls on whatever is below, and it has a deck wider than the road
			// with pale parapets along both edges.
			float deck = (1.0 - smoothstep(r_half + 0.36, r_half + 0.46, r_dist)) * raised;
			if (layer == 1) {
				// The shadow lies to one side (the sun is in the upper left): this point is shaded if
				// the bridge is above the point a little towards the sun.
				vec4 up = textureLod(map_over, clamp((p - vec2(1.1, 1.5) - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999)), 0.0);
				float up_dist = up.r * up.r * 16.0;
				float up_exact = up.a > 0.87 ? 1.0 : (up.a > 0.54 ? 0.66 : (up.a > 0.2 ? 0.33 : 0.0));
				float shaded = (1.0 - smoothstep(up.g * 8.0 + 0.3, up.g * 8.0 + 0.9, up_dist)) * step(abs(up.a - up_exact), 0.04);
				col *= 1.0 - 0.42 * shaded * (1.0 - deck);
			}
			// The deck: concrete edge beams with a railing line along each side. Nothing across the ends.
			col = mix(col, vec3(0.5, 0.5, 0.49), deck);
			float railing = smoothstep(r_half + 0.14, r_half + 0.22, r_dist) * (1.0 - smoothstep(r_half + 0.3, r_half + 0.38, r_dist)) * raised;
			col = mix(col, vec3(0.78, 0.78, 0.76), railing);
			vec3 surface = tarmac * (is_highway ? 0.9 : 1.0);
			if (is_lane) {
				// Minor roads are plain tarmac, a touch paler and worn, with no markings.
				surface = tarmac * 1.12 + vec3(0.012, 0.01, 0.006);
			}
			if (is_rail) {
				// A railway: a bed of grey-brown stone, sleepers across it, and two rails.
				float grit = vnoise(p * 3.0);
				surface = vec3(0.36, 0.33, 0.3) * (0.8 + 0.4 * grit);
				float sleeper = step(0.55, fract((p.x + p.y) * 0.9)) * (1.0 - smoothstep(0.4, 0.5, r_dist));
				surface = mix(surface, vec3(0.2, 0.16, 0.13), sleeper * 0.5);
				float rail = smoothstep(0.2, 0.25, r_dist) * (1.0 - smoothstep(0.3, 0.35, r_dist));
				surface = mix(surface, vec3(0.55, 0.56, 0.6), rail);
			}
			// A narrow grass verge, slightly worn, either side of a road in open country.
			float verge = (1.0 - smoothstep(r_half + 0.25, r_half + 0.7, r_dist)) * (1.0 - city) * (1.0 - raised);
			col = mix(col, col * vec3(0.86, 0.84, 0.74), verge * (1.0 - on_road) * 0.6);
			col = mix(col, surface, on_road);
			// Edge lines on highways; centre-line dashes on highways and streets.
			float edge_line = smoothstep(r_half - 0.42, r_half - 0.3, r_dist) * (1.0 - smoothstep(r_half - 0.22, r_half - 0.1, r_dist)) * float(is_highway);
			// The joint where the bridge deck meets the road: a thin dark line across, seen at each end.
			col = mix(col, vec3(0.6, 0.6, 0.57), edge_line * 0.6);
			// (A stored distance cannot quite reach zero on the line itself, so the lines are not hair-thin.)
			float centre = 1.0 - smoothstep(is_highway ? 0.17 : 0.14, is_highway ? 0.26 : 0.2, r_dist);
			float marked = (is_rail || is_lane) ? 0.0 : 1.0;
			col = mix(col, is_highway ? vec3(0.8, 0.75, 0.5) : vec3(0.75, 0.75, 0.7), centre * smoothstep(0.4, 0.6, r.b) * (is_highway ? 1.0 : 0.8) * marked);
			ht = mix(ht, mix(0.3, 1.6, raised), max(on_road, deck));
			water_mask *= 1.0 - max(on_road, deck);
		}
	}

	// Open sea with islands. `h` is the height of the sea bed and the land; the shore is where it
	// crosses `shore`. Islands are wild: beach, grass and woods, bare rock on the high ground.
	if (ocean > 0.5) {
		float shore = ISLAND_SHORE;
		float h = island_h(p);
		float wave = sea_waves(p, TIME);
		// Land.
		vec3 sand = vec3(0.74, 0.68, 0.5);
		vec3 crag = vec3(0.4, 0.38, 0.35);
		if (use_tex) {
			if (h > shore - 0.12) {
				sand *= detail(tex_sand, avg_sand, p, 18.0, dx, dy);
			}
			if (h > 0.7) {
				float broad_crag;
				crag *= detail2(tex_rock, avg_rock, p, 30.0, dx, dy, broad_crag);
			}
		}
		vec3 land = mix(col, crag, smoothstep(0.74, 0.79, h + (vnoise(p * 0.25) - 0.5) * 0.03));
		// The beach: dry sand, then a darker wet strip where the waves reach.
		float inland = smoothstep(shore + 0.022, shore + 0.04, h + (vnoise(p * 0.3 + 5.0) - 0.5) * 0.012);
		float wet = 1.0 - smoothstep(shore + 0.002, shore + 0.012, h);
		land = mix(mix(sand, sand * vec3(0.62, 0.6, 0.58), wet), land, inland);
		// The islands rise from the beach to their hills; rock is rougher than grass.
		float land_ht = (h - shore) * 150.0 + lum(sand) * 0.2 * (1.0 - inland) + ht * 0.25
				+ smoothstep(0.74, 0.79, h) * lum(crag) * 1.6;
		// Water: turquoise over the sandy shallows, deep blue further out.
		float depth = smoothstep(shore, shore - 0.2, h);
		// The sea bed shows through the shallows: rippled sand, darker beds of weed, scattered rock.
		float bed = vnoise(vec2(p.x * 0.5 + sin(p.y * 0.21) * 1.5, p.y * 0.16)) * 0.5 + vnoise(p * 1.3) * 0.5;
		float weed = smoothstep(0.52, 0.68, fbm(p * 0.045 + 19.0)) * smoothstep(0.02, 0.12, depth);
		vec3 floor_col = sand * (0.8 + 0.4 * bed);
		floor_col = mix(floor_col, vec3(0.1, 0.2, 0.14), weed * 0.75);
		// Bright moving lines of light that waves focus on a shallow bed.
		float caustic = pow(abs(sin(vnoise(p * 0.55 + vec2(TIME * 0.25, TIME * 0.18)) * 9.0)), 8.0) * (1.0 - weed);
		vec3 shallow = mix(floor_col * vec3(0.3, 0.72, 0.68) + vec3(0.25, 0.4, 0.35) * caustic * 0.18, vec3(0.04, 0.33, 0.42), smoothstep(0.0, 0.22, depth));
		vec3 open_sea = mix(water * 1.15, water * 0.5, smoothstep(0.35, 1.0, depth));
		vec3 sea = mix(shallow, open_sea, smoothstep(0.08, 0.36, depth));
		sea *= 0.74 + 0.55 * wave;
		// Surf: a soft band of foam breathing in and out along the beach, and a thin bright edge.
		float reach = shore - h;
		float breath = 0.5 + 0.5 * sin(TIME * 0.8 + vnoise(p * 0.05) * 9.0);
		float froth = vnoise(p * 1.1 + vec2(TIME * 0.4, 0.0)) * 0.6 + vnoise(p * 3.3) * 0.4;
		float surf = smoothstep(0.014 + 0.012 * breath, 0.002, reach) * smoothstep(0.3, 0.75, froth);
		float edge = smoothstep(0.004 + 0.003 * breath, 0.0, reach);
		// Sandbanks that only just break the surface get a little foam, not a white ring.
		float real_beach = smoothstep(shore + 0.004, shore + 0.02, fbm((p + vec2(2.0, 3.0)) * 0.011 + 55.0) + 0.012);
		sea = mix(sea, vec3(0.9, 0.94, 0.94), clamp(surf * 0.45 + edge * 0.7, 0.0, 1.0) * (0.35 + 0.65 * real_beach));
		float is_land = smoothstep(shore - 0.001, shore + 0.002, h);
		col = mix(sea, land, is_land);
		float open_water = (1.0 - is_land) * smoothstep(0.02, 0.3, depth);
		if (use_waves && is_land < 0.999) {
			// The sea as it looks from the air: its own colour in the troughs, sky on the slopes,
			// and the backs of the waves facing the sun a little brighter. Looking straight down
			// there is no patch of sun glitter; that only appears looking towards the sun.
			vec3 surf_ = sea_surface(p, dx, dy, 1.0 - smoothstep(0.1, 0.6, depth));
			vec3 wn = normalize(vec3(-surf_.x * 2.4, 1.0, -surf_.y * 2.4));
			vec3 refl = reflect(vec3(0.0, -1.0, 0.0), wn);
			vec3 sky = mix(vec3(0.1, 0.2, 0.38), vec3(0.42, 0.55, 0.68), pow(clamp(1.0 - refl.y, 0.0, 1.0), 1.5));
			float fresnel = 0.03 + 0.97 * pow(1.0 - wn.y, 3.0);
			vec3 sun_dir = normalize(vec3(-0.5, 0.72, -0.48));
			float facing = clamp(dot(wn, sun_dir) / sun_dir.y, 0.7, 1.35);
			vec3 wet = col * (0.8 + 0.4 * surf_.z) * facing;
			wet = mix(wet, sky, clamp(fresnel * 1.6, 0.0, 0.28));
			// Foam where a crest is high and steep, in open water only: a few short streaks.
			float steep = length(surf_.xy);
			float foam = smoothstep(0.8, 0.9, surf_.z) * smoothstep(0.3, 0.42, steep) * smoothstep(0.35, 0.8, depth);
			wet = mix(wet, vec3(0.8, 0.86, 0.9), foam * 0.4);
			col = mix(col, wet, open_water);
		}
		// The sea does its own shading above; the general relief pass treats it as level.
		ht = mix(0.0, land_ht, is_land);
		water_mask = 1.0 - is_land;
	}

	// Spreading corruption: creep that swallows fields, roads and city blocks alike, with glowing veins.
	vec3 burnt = vec3(dot(col, vec3(0.33))) * vec3(0.55, 0.42, 0.34);
	if (use_tex && scorched > 0.001) {
		float broad_rock;
		burnt *= mix(vec3(1.0), detail2(tex_rock, avg_rock, p, 40.0, dx, dy, broad_rock), 0.6);
	}
	// How burnt the ground is: all of it by the stage's setting, or, on a map with placed rifts,
	// only round the rifts and flows.
	float scorch_here = scorched;
	vec4 fire_map = vec4(0.0);
	bool fire_placed = use_growth_map && mapped && growth_fire > 0.5;
	if (fire_placed) {
		fire_map = textureLod(map_growth, clamp((p - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999)), 0.0);
		scorch_here = clamp(fire_map.b * 1.15, 0.0, 1.0) * (1.0 - water_mask);
		burnt = mix(burnt, burnt * vec3(0.5, 0.42, 0.4), fire_map.b);          // black nearest the fire
	}
	col = mix(col, burnt, scorch_here);
	ht += scorch_here * lum(burnt / max(vec3(dot(col, vec3(0.33))) * vec3(0.55, 0.42, 0.34), vec3(0.02))) * 0.25 * (1.0 - water_mask);
	if (rift_world > 0.5) {
		// Inside the rift: a sea of lava, slabs of crust afloat on it, the rift's walls at the edges.
		glow_add = vec3(0.0);
		water_mask = 0.0;
		float wall = rift_wall(p);
		float on_slab = rift_slab(p);
		// The sea. Hotter and cooler reaches drift across it; here and there it turns in a whirlpool.
		vec2 lp = p;
		float heat = 0.3 + 0.5 * vnoise(p * 0.013 + vec2(3.0, TIME * 0.012)) * vnoise(p * 0.04 + 9.0) * 2.0;
		float core = 0.0;
		vec2 wc = floor(p / 120.0);
		if (hash(wc + 3.0) > 0.5) {
			vec2 eye = (wc + 0.32 + 0.36 * vec2(hash(wc + 1.0), hash(wc + 2.0))) * 120.0;
			vec2 off = p - eye;
			float d = length(off);
			if (d < 26.0) {
				// Arms of hotter lava wound in towards the eye, turning; the surface is dragged round a little.
				float k = 1.0 - d / 26.0;
				float turn = k * k * 2.2;
				lp = eye + vec2(off.x * cos(turn) - off.y * sin(turn), off.x * sin(turn) + off.y * cos(turn));
				float arms = sin(atan(off.y, off.x) * 3.0 + log(d + 0.6) * 4.0 + TIME * 0.9);
				heat += k * (0.12 + 0.3 * arms) + k * k * 0.35;
				core = exp(-d * d / 5.0);
			}
		}
		vec4 sea = lava(lp, clamp(heat, 0.0, 1.0));
		col = vec3(0.0);
		glow_add = sea.rgb + vec3(2.4, 1.5, 0.5) * core;
		ht = sea.w * 0.7;
		// The slabs: black rock, cratered and cracked, hot at the rim where the lava laps it.
		vec3 crust_rock = vec3(0.05, 0.042, 0.04);
		float broad_slab = 1.0;
		if (use_tex) {
			crust_rock *= detail2(tex_rock, avg_rock, p, 34.0, dx, dy, broad_slab) * 1.5;
		}
		vec2 marks = rock_marks(p + 13.0, 0.15) + rock_marks(p + 70.0, 0.45);
		float seam_line = (1.0 - smoothstep(0.0, 0.035, abs(gnoise(p * 0.07 + 5.0) - 0.5))) * smoothstep(0.45, 0.6, vnoise(p * 0.05 + 2.0));
		crust_rock *= (1.0 + clamp(marks.y, -0.8, 0.9) * 0.7) * (1.0 - 0.45 * seam_line);
		float rim_heat = on_slab * (1.0 - smoothstep(0.72, 0.9, rift_f(p)));
		col = mix(col, crust_rock, on_slab);
		rim_heat *= rim_heat;
		glow_add = glow_add * (1.0 - on_slab) + vec3(1.1, 0.16, 0.01) * rim_heat * 0.5 + vec3(1.4, 0.3, 0.03) * seam_line * on_slab * 0.4;
		ht = mix(ht, rift_rise(p) * 1.9 + broad_slab * 1.2 + marks.x * 3.2 - seam_line * 0.6, on_slab);
		// The walls: dark rock climbing out of the sea, with lava running down it in falls.
		if (wall > 0.001) {
			vec3 cliff = vec3(0.045, 0.036, 0.034) * (0.7 + 0.6 * vnoise(vec2(p.x * 0.5, p.y * 0.12)));
			if (use_tex) {
				float broad_cliff;
				cliff *= detail2(tex_rock, avg_rock, vec2(p.x * 0.6, p.y), 30.0, dx, dy, broad_cliff) * 1.4;
			}
			float lane = vnoise(vec2(p.y * 0.07 + sin(p.x * 0.2) * 0.25, 2.0));
			float fall = (1.0 - smoothstep(0.03, 0.07, abs(lane - 0.5))) * smoothstep(0.02, 0.3, wall);
			float sign_x = p.x > 0.0 ? 1.0 : -1.0;
			vec4 run = lava(vec2(p.y * 1.4, p.x * 0.5 + sign_x * TIME * 5.0), 0.75);
			float climb = smoothstep(0.0, 0.35, wall);
			col = mix(col, cliff, climb * (1.0 - fall));
			glow_add = mix(glow_add, run.rgb * fall, climb);
			ht = mix(ht, rift_rise(p) * 1.5 + lane * 2.0, climb);
		}
		// Sparks torn past by the wind in the rift: short bright streaks.
		float streak = step(0.965, vnoise(vec2(p.x * 2.6, p.y * 0.22 + TIME * 7.0))) * step(0.45, vnoise(p * 0.07 + vec2(0.0, TIME * 0.3)));
		glow_add += vec3(1.7, 0.7, 0.12) * streak * 0.8;
	}
	if (hell_world > 0.5) {
		// The Throne World: nothing of the ordinary land is left. Black rock, paler ash on the high
		// ground, and lava filling everything below a level.
		float h = hell_h(p);
		vec3 basalt = vec3(0.055, 0.046, 0.044);
		float broad_rock2 = 1.0;
		if (use_tex) {
			basalt *= detail2(tex_rock, avg_rock, p, 38.0, dx, dy, broad_rock2) * 1.5;
		}
		vec3 ash = vec3(0.12, 0.105, 0.1) * (0.8 + 0.4 * vnoise(p * 0.5));
		col = mix(basalt, ash, smoothstep(0.5, 1.5, h + (vnoise(p * 0.2) - 0.5) * 0.4));
		// Layers in the rock show as bands across the slopes.
		col *= 0.86 + 0.14 * sin(h * 46.0 + vnoise(p * 0.3) * 4.0);
		// Its surface: craters at three sizes, boulders, and cracks.
		vec2 big_marks = rock_marks(p, 0.055);
		vec2 marks = big_marks * vec2(1.5, 1.0) + rock_marks(p + 40.0, 0.15) + rock_marks(p + 90.0, 0.45);
		float crack_line = 1.0 - smoothstep(0.0, 0.045, abs(gnoise(p * 0.17 + 5.0) - 0.5));
		crack_line = max(crack_line, (1.0 - smoothstep(0.0, 0.05, abs(gnoise(p * 0.41 + 31.0) - 0.5))) * 0.6);
		col *= 1.0 + clamp(marks.y, -0.8, 0.9) * 0.75;
		col *= 1.0 - 0.45 * crack_line;
		// A deep crater floor here and there still glows.
		// A few of the largest craters still have a dull red glow deep in their floor.
		glow_add += vec3(0.9, 0.12, 0.01) * smoothstep(0.62, 0.78, -big_marks.y) * smoothstep(0.74, 0.82, vnoise(p * 0.02 + 9.0)) * (0.5 + 0.5 * vnoise(p * 0.8 + TIME * 0.2)) * 0.5;
		ht = hell_rise(p) * 1.9 + broad_rock2 * 1.3 + marks.x * 3.4 - crack_line * 0.6;
		water_mask = 0.0;
		// Cracks in the rock near the lava glow.
		float crack = 1.0 - smoothstep(0.0, 0.03, abs(vnoise(p * 0.1 + 17.0) - 0.5));
		// (Only close to the lava, and broken up, so they read as fissures and not as drawn lines.)
		glow_add += vec3(1.5, 0.36, 0.03) * crack * smoothstep(HELL_LAVA + 0.42, HELL_LAVA + 0.04, h) * smoothstep(0.4, 0.6, vnoise(p * 0.33)) * 0.7;
		// The lava: `inside` is how far below its surface the ground is, scaled to units from the shore.
		float inside = (HELL_LAVA - h) * 26.0 + (vnoise(p * 0.5) - 0.5) * 1.0;
		float molten = smoothstep(-0.1, 0.25, inside);
		if (inside > -3.4) {
			vec4 lv = lava(p, clamp(inside / 2.6, 0.0, 1.0) * mix(1.0, 0.8, smoothstep(3.0, 8.0, inside)));
			float rim = smoothstep(-1.2, -0.1, inside) * (1.0 - molten);
			col = mix(col, vec3(0.04, 0.03, 0.027) * (0.7 + 0.6 * vnoise(p * 1.7)), rim * 0.9);
			ht += rim * 1.0 - molten * 0.8 + molten * lv.w * 0.5;
			col = mix(col, vec3(0.0), molten);
			glow_add += lv.rgb * molten;
			glow_add += vec3(1.0, 0.3, 0.04) * exp(min(inside, 0.0) * 0.55) * (1.0 - molten) * 0.25 * smoothstep(-3.4, -2.2, inside);
			// Fire along stretches of the shore.
			float rim_zone = smoothstep(-2.3, -0.4, inside) * (1.0 - molten);
			float alight = smoothstep(0.42, 0.62, vnoise(p * 0.07 + vec2(TIME * 0.02, 3.0)));
			float lick = vnoise(p * 0.8 + vec2(TIME * 0.4, -TIME * 2.1)) * 0.6 + vnoise(p * 2.3 + vec2(-TIME * 0.7, -TIME * 3.4)) * 0.4;
			float tongue = smoothstep(0.5, 0.78, lick + rim_zone * 0.38 - 0.18) * rim_zone * alight;
			glow_add += mix(vec3(1.2, 0.2, 0.015), vec3(1.8, 0.75, 0.13), smoothstep(0.3, 0.95, tongue)) * tongue * 0.8;
		}
		// Sparks on the wind.
		vec2 on_wind2 = p + vec2(TIME * 2.2, TIME * 3.1);
		glow_add += vec3(1.6, 0.6, 0.1) * step(0.95, vnoise(on_wind2 * 2.9)) * step(0.5, vnoise(on_wind2 * 0.31)) * (1.0 - molten) * 0.7;
	}
	float cn = fbm(p * 0.02 + 300.0);
	float creep = smoothstep(1.0 - corruption_amount, 1.06 - corruption_amount, cn + vnoise(p * 0.11) * 0.08) * step(0.001, corruption_amount) * (1.0 - hell_world) * (1.0 - rift_world);
	if (fire_placed) {
		// A burning world's rifts and lava flows, where the map puts them. Lava is hottest in the
		// middle of a rift or flow and cools to a dark, raised rim at its edge.
		creep = 0.0;
		float rift_in = (fire_map.r - 0.5) * 32.0 + (vnoise(p * 0.4) - 0.5) * 1.2;       // units inside the edge
		float flow_in = (fire_map.g - 0.5) * 8.0 + (vnoise(p * 0.7) - 0.5) * 0.5;
		float river_in = lava_rivers > 0.5 ? (mg.a - 0.5) * 32.0 : -9.0;
		float inside = max(max(rift_in, flow_in), river_in);
		float molten = smoothstep(-0.1, 0.25, inside);
		if (inside > -3.4) {
			// (Wide lava, a whole river of it, is not white-hot right across: it tops out lower.)
			vec4 lv = lava(p, clamp(inside / 2.4, 0.0, 1.0) * mix(1.0, 0.8, smoothstep(3.0, 7.0, inside)));
			// The rim: cooled rock heaped up along the edge.
			float rim = smoothstep(-1.1, -0.1, inside) * (1.0 - molten);
			col = mix(col, vec3(0.05, 0.035, 0.03) * (0.7 + 0.6 * vnoise(p * 1.7)), rim * 0.9);
			ht += rim * 1.1 - molten * 0.9 + molten * lv.w * 0.5;
			col = mix(col, vec3(0.0), molten);
			glow_add += lv.rgb * molten;
			// Its light falls on the ground beside it.
			glow_add += vec3(1.0, 0.3, 0.04) * exp(min(inside, 0.0) * 0.55) * (1.0 - molten) * 0.22 * smoothstep(-3.4, -2.2, inside);
			water_mask *= 1.0 - molten;
		}
		// Fire along the edge of the lava: tongues of flame that lick out from the rim and die back,
		// driven by two layers of noise sliding past each other.
		float rim_zone = smoothstep(-2.3, -0.4, inside) * (1.0 - molten);
		// Only stretches of the edge are alight at any time, and which ones drifts slowly.
		float alight = smoothstep(0.42, 0.62, vnoise(p * 0.07 + vec2(TIME * 0.02, 3.0)));
		float lick = vnoise(p * 0.8 + vec2(TIME * 0.4, -TIME * 2.1)) * 0.6 + vnoise(p * 2.3 + vec2(-TIME * 0.7, -TIME * 3.4)) * 0.4;
		float tongue = smoothstep(0.5, 0.78, lick + rim_zone * 0.38 - 0.18) * rim_zone * alight;
		glow_add += mix(vec3(1.2, 0.2, 0.015), vec3(1.8, 0.75, 0.13), smoothstep(0.3, 0.95, tongue)) * tongue * 0.8;
		// Patches of the scorched ground are still burning, further out.
		float blaze = gnoise(p * 0.28 + vec2(TIME * 0.1, -TIME * 0.7)) * 0.65 + gnoise(p * 0.85 + vec2(TIME * 0.3, -TIME * 1.6)) * 0.35;
		float ground_fire = smoothstep(0.57, 0.74, blaze) * smoothstep(0.3, 0.75, fire_map.b) * (1.0 - molten) * (1.0 - rim_zone);
		glow_add += mix(vec3(1.2, 0.22, 0.02), vec3(1.9, 0.8, 0.15), ground_fire) * ground_fire * 0.55;
		// Sparks carried on the wind over the burnt land.
		vec2 on_wind = p + vec2(TIME * 2.2, TIME * 3.1);
		float spark = step(0.94, vnoise(on_wind * 2.9)) * step(0.5, vnoise(on_wind * 0.31));
		glow_add += vec3(1.6, 0.6, 0.1) * spark * fire_map.b * (1.0 - molten);
		// Embers in the scorched ground: specks that come and go.
		float ember = step(0.9, vnoise(p * 2.6)) * step(0.55, vnoise(p * 0.37 + vec2(TIME * 0.11, 0.0)));
		glow_add += vec3(1.3, 0.4, 0.05) * ember * fire_map.b * (1.0 - molten) * (0.5 + 0.5 * sin(TIME * 3.0 + p.x * 3.0 + p.y * 2.0));
	} else if (use_growth_map && mapped) {
		// On a map the growth is placed, not scattered: sites with a ragged edge, the ground stained
		// under each tendril, and the land round them turning sickly.
		vec4 gw = textureLod(map_growth, clamp((p - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999)), 0.0);
		float site = smoothstep(0.49, 0.53, gw.r + (vnoise(p * 0.35) - 0.5) * 0.035);
		float stain = smoothstep(0.4, 0.5, gw.g + (vnoise(p * 0.9) - 0.5) * 0.08);
		creep = max(site, stain * 0.9);
		float sick = gw.b * (1.0 - creep) * (1.0 - water_mask);
		col = mix(col, vec3(dot(col, vec3(0.333))) * vec3(1.0, 0.92, 0.5), sick * 0.6);
		ht += growth_rise(p) * 2.2;
	}
	vec3 tissue = corruption * (0.45 + 0.75 * vnoise(p * 0.45)) + tissue_tint * vnoise(p * 1.7);
	// Veins: thin bright lines where two noise fields cross, pulsing slowly.
	float vein = 1.0 - smoothstep(0.0, 0.02, abs(vnoise(p * 0.085 + 17.0) - 0.5));
	vein *= 0.6 + 0.4 * sin(TIME * 1.6 + cn * 20.0);
	if (use_tex && crust > 0.5 && (creep > 0.001 || hive > 0.5)) {
		// Cracked lava rock: the photo's glowing cracks come through as heat.
		float broad_crust;
		vec3 d = detail2(tex_crust, avg_crust, p, 56.0, dx, dy, broad_crust);
		tissue = corruption * 1.6 * d + creep_vein * 0.22 * smoothstep(1.5, 3.0, d.r);
	}
	float skin_ht = 0.0;
	if (creep > 0.001 && crust < 0.5 && hive < 0.5) {
		// Living tissue is not smooth: blisters and pores at two sizes, and long wrinkles.
		vec2 marks = tissue_skin(p, 0.42) * 1.5 + tissue_skin(p + 31.0, 1.05) * 1.2;
		float wrinkle = 1.0 - abs(gnoise(vec2(p.x * 0.55 + p.y * 0.2, p.y * 0.5 - p.x * 0.15)) * 2.0 - 1.0);
		skin_ht = marks.x + wrinkle * wrinkle * 0.45;
		tissue *= 1.0 + clamp(marks.y, -0.6, 0.9) * 0.45;
		tissue = mix(tissue, tissue * vec3(1.3, 0.9, 1.1), clamp(marks.y, 0.0, 1.0) * 0.35);
	}
	tissue = mix(tissue, creep_vein * vein_glow, vein * 0.4);
	// A sickly rim where the creep meets healthy ground.
	float rim = creep * (1.0 - creep) * 4.0;
	col = mix(col, tissue, creep);
	col = mix(col, creep_vein * 0.5, rim * 0.35);
	// Creep lies thick on the ground; lava rock is rough; veins are raised (or sunk, when molten).
	ht = mix(ht, 1.2 + lum(tissue) * (crust > 0.5 ? 5.0 : 3.0) + vein * (crust > 0.5 ? -0.5 : 0.5) + skin_ht * 1.6, creep * (1.0 - water_mask * crust));
	water_mask *= 1.0 - creep * (1.0 - crust);
	if (hive > 0.5) {
		// Inside the hive: ribbed tissue running along the flight path, pulsing.
		float rib = 0.5 + 0.5 * sin(p.y * 0.35 + sin(p.x * 0.08) * 3.0);
		float pulse = 0.85 + 0.15 * sin(TIME * 2.0 + p.y * 0.05);
		float ridge = rib * rib * rib;
		col = mix(tissue * 0.62, tissue * 1.7, ridge) * pulse;
		col = mix(col, creep_vein * vein_glow, vein * 0.45);
		float wall_edge = smoothstep(mix(46.0, 24.0, hive_floor), mix(60.0, 50.0, hive_floor), abs(p.x + sin(p.y * 0.02) * 6.0));
		// The same skin as the growth outside: blisters, pores and wrinkles.
		vec2 marks = tissue_skin(p, 0.42) * 1.5 + tissue_skin(p + 31.0, 1.05) * 1.2;
		float wrinkle = 1.0 - abs(gnoise(vec2(p.x * 0.55 + p.y * 0.2, p.y * 0.5 - p.x * 0.15)) * 2.0 - 1.0);
		col *= 1.0 + clamp(marks.y, -0.6, 0.9) * 0.45;
		col = mix(col, col * vec3(1.3, 0.9, 1.1), clamp(marks.y, 0.0, 1.0) * 0.35);
		// Where the floor is really raised, the walls are lit by their slope and need less paint.
		col = mix(col, vec3(0.05, 0.01, 0.05), wall_edge * mix(0.8, 0.0, hive_floor));
		// The walls are paler, stretched tissue with the light catching it.
		float strand = 0.5 + 0.5 * sin(p.y * 1.3 + sin(p.x * 0.3) * 2.0);
		col = mix(col, (col * vec3(1.9, 1.25, 1.6) + vec3(0.03, 0.0, 0.03)) * (0.75 + 0.5 * strand), wall_edge * hive_floor);
		ht = hive_rise(p) * 1.6 + mix(rib * 2.0, strand * wall_edge * 1.2, hive_floor) + (marks.x + wrinkle * wrinkle * 0.45) * 1.6 + vein * 0.5;
	}

	// Relief: the slope of `ht` in ground space, from how it changes across the screen, lit by a
	// sun in the upper left. Flat ground is unchanged; slopes facing the sun brighten, others darken.
	float det = dx.x * dy.y - dx.y * dy.x;
	if (abs(det) > 1e-9) {
		float hx_ = dFdx(ht);
		float hy_ = dFdy(ht);
		vec2 grad = vec2(hx_ * dy.y - hy_ * dx.y, hy_ * dx.x - hx_ * dy.x) / det;
		if (mapped && use_relief_map) {
			vec2 ruv = clamp((p - map_rect.xy) / map_rect.zw, vec2(0.001), vec2(0.999));
			grad += (textureLod(map_relief, ruv, 0.0).rg - 0.5) * real_relief * (1.0 - water_mask);
		}
		grad = clamp(grad, vec2(-3.0), vec2(3.0));
		vec3 nrm = normalize(vec3(-grad.x * relief, 1.0, -grad.y * relief));
		vec3 sun = normalize(vec3(-0.5, 0.72, -0.48));
		float lit = clamp(dot(nrm, sun) / sun.y, 0.35, 1.7);
		col *= mix(1.0, lit, 0.85);
		if (water_mask > 0.001 && crust < 0.5 && ocean < 0.5) {
			// Sun glinting off the faces of the waves that tilt towards it.
			vec3 wn = normalize(vec3(-grad.x * 1.6, 1.0, -grad.y * 1.6));
			float glint = pow(max(dot(wn, normalize(sun + vec3(0.0, 1.0, 0.0))), 0.0), 220.0);
			col += vec3(1.0, 0.97, 0.9) * glint * 0.16 * water_mask;
		}
	}
	if (street_light > 0.001 && road_near > 0.001) {
		// Street lamps: pools of warm light every few metres along both kerbs.
		float sx_ = abs(abs(fract(p.x / 32.0 + 0.5) - 0.5) * 32.0 - 1.7);
		float sy_ = abs(abs(fract(p.y / 32.0 + 0.5) - 0.5) * 32.0 - 1.7);
		float ax = (fract(p.y / 8.0) - 0.5) * 8.0;
		float ay = (fract(p.x / 8.0 + 0.5) - 0.5) * 8.0;
		float lamp = exp(-(sx_ * sx_ + ax * ax) * 0.45) + exp(-(sy_ * sy_ + ay * ay) * 0.45);
		col += vec3(1.0, 0.72, 0.4) * lamp * 0.5 * street_light * road_near;
	}
	col += vec3(1.0, 0.72, 0.4) * real_lamp * 0.62 * street_light;

	// Broad, faint patches of light and shade drifting across the ground.
	float shade = smoothstep(0.45, 0.7, fbm(p * 0.006 + vec2(TIME * 0.01, 0.0)));
	col *= mix(1.0, 0.78, shade);
	// A layer of broken cloud between the ground and the ship. It scrolls faster than the ground,
	// so it reads as closer to the camera, and it throws its shadow on the ground beside it.
	if (cloud_cover > 0.0) {
		vec2 cp = (p + vec2(0.0, -scroll * 0.9)) * 0.017 + vec2(TIME * 0.01, 0.0);
		// The cloud layer is level: over raised ground it is looked up where the line of sight
		// would meet level ground, so hills pass under the clouds instead of bending them.
		vec2 cq = (v_flat + vec2(0.0, -scroll * 0.9)) * 0.017 + vec2(TIME * 0.01, 0.0);
		vec2 sun_step = vec2(0.05, 0.075);
		// The shadow is soft and has no fine detail: it is far below the cloud.
		float shadow = smoothstep(0.0, 0.2, cloud_fbm((cp - sun_step * 2.2) * 1.25, 3) - (0.6 - cloud_cover * 0.2) - 0.05);
		col *= 1.0 - 0.38 * shadow;
		float c = cloud_density(cq, cloud_cover);
		if (c > 0.001) {
			// Lit from one side: where there is more cloud towards the sun, this part is in shade.
			float toward_sun = cloud_density(cq + sun_step * 0.35, cloud_cover);
			float lit = clamp(1.0 - (toward_sun - c) * 1.6 - c * 0.18, 0.0, 1.0);
			vec3 cloud = mix(cloud_color * vec3(0.55, 0.6, 0.7), cloud_color * 1.08, lit);
			col = mix(col, cloud, c * 0.88);
			cloud_hide = c * 0.88;
		}
	}
	ALBEDO = col * light_tint * brightness + glow_add * (1.0 - cloud_hide);
}
