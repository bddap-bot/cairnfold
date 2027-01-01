#include "res://src/sculpture.gdshaderinc"
#include "res://src/ground.gdshaderinc"
#include "res://src/water.gdshaderinc"
#include "res://src/palette.gdshaderinc"
#include "res://src/bounce.gdshaderinc"
#include "res://src/meadow.gdshaderinc"
#include "res://src/stone_ground.gdshaderinc"
#include "res://src/detail.gdshaderinc"
#include "res://src/noise.gdshaderinc"
#include "res://src/wind.gdshaderinc"
// scripts/turf.py: r a mat of blades, half light on average; a the mottling of bare ground.
global uniform sampler2D turf : filter_linear_mipmap, repeat_enable;

// mediump: the Quest 2 is bound by ground fragments and runs it at twice the rate. Positions and UVs stay highp, 160 m
// at millimetres; the stone path keeps full precision to divide by a cover that can be tiny.
// Set from Meadow.GROUND.
uniform mediump vec3 earth : source_color;
uniform mediump vec3 trodden : source_color;
uniform mediump vec3 tilled : source_color;
uniform mediump vec3 sand : source_color;
uniform mediump vec3 bed : source_color = vec3(0.50, 0.44, 0.32);
uniform mediump vec3 cliff_light : source_color = vec3(0.80, 0.74, 0.63);
uniform mediump vec3 cliff_dark : source_color = vec3(0.34, 0.32, 0.30);
// Terrain.ROCK.
uniform mediump vec2 rock_steep;
// Quality.FULL_LAYER: a camera seeing it draws the sun's own shadows, so the ground lays none.
uniform uint full_layer;
// The share of its snow a path or paving is trodden clear of.
const mediump float TRODDEN = 0.65;
const mediump vec3 SNOW_HOLLOW = vec3(0.7, 0.82, 0.98);

varying highp vec2 world_xz;
varying mediump float steep;
// Per vertex: the volumes hold a probe a grid cell, as the vertices lie.
varying mediump vec3 given;
varying mediump float sky_seen;
// a: how far the vertex stands in a laid shadow.
varying mediump vec4 lush_shaded;
varying mediump vec3 meadow_dry;
#ifndef PLAIN
varying mediump float pond;
#endif

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 rim = clamp(world_pos.xz, ground_grid.x, -ground_grid.x);
	vec2 out_to = world_pos.xz - rim;
	if (dot(out_to, out_to) > 0.0) {
		// The bank's foot (Terrain.BANK_FOOT) keeps the mesh's height.
		vec2 slope = out_to * (ground_at(rim) - VERTEX.y) / dot(out_to, out_to);
		NORMAL = normalize(vec3(slope.x, 1.0, slope.y));
	} else {
		VERTEX.y = ground_at(world_pos.xz);
		if (ground_humps[0].w != 0.0 || ground_humps[1].w != 0.0) {
			NORMAL = ground_normal(world_pos.xz);
		} else {
			NORMAL = ground_point_normal(world_pos.xz);
		}
	}
	world_pos.y = VERTEX.y;
	world_xz = world_pos.xz;
	steep = 1.0 - NORMAL.y;
	vec3 bounce_at = bounce_on_ground(world_pos.xz);
	vec4 bounce = textureLod(bounce_volume, bounce_at, 0.0);
	given = given_back(bounce_at, bounce);
	sky_seen = bounce.a;
#ifndef PLAIN
	pond = pond_near(world_pos.xz);
#endif
	lush_shaded = vec4(blade_color(blade_top(0.0, 0.5), canopy), (CAMERA_VISIBLE_LAYERS & full_layer) != 0u ? 0.0 : laid_shade(bounce_at));
	meadow_dry = blade_color(blade_top(1.0, 0.5), canopy);
	float swept = 1.0 + GUST_SHEEN * wind_gust(world_pos.xz);
	lush_shaded.rgb *= swept;
	meadow_dry *= swept;
}

vec3 cliff(highp vec3 p, float along, float rock, vec3 under, vec3 green, float d, float fine, out float laid, out float tilt) {
	highp float y = p.y + (d - 0.5) * 1.2;
	highp float b = y / 0.55;
	highp float layer = floor(b);
	float f = float(b - layer);
	highp float unit = floor(y / 2.6);
	float bv = float(hash(vec2(layer, 3.0)));
	// Golden-ratio steps keep neighbouring units apart in tone, where a hash of neighbours can bunch.
	float uv = float(fract(unit * 0.618034 + 0.3));
	highp float u = mix(p.x, p.z, along) + (fine - 0.5) * 0.25;
	highp float ju = u / (1.4 + uv * 1.6) + uv * 5.3 + step(0.6, bv) * 0.5;
	highp float col = floor(ju);
	float jf = float(ju - col);
	float vb = float(hash(vec2(layer, col)));
	float thin_u = fwidth(float(ju));
	float thin_b = thin_u * 3.0;
	float joint = (1.0 - smoothstep(0.0, 0.04 + thin_u, min(jf, 1.0 - jf))) * (1.0 - smoothstep(0.1, 0.35, thin_u));
	float prominent = smoothstep(0.3, 0.6, bv);
	float lip = smoothstep(0.75, 0.95, f) * prominent;
	float undercut = (1.0 - smoothstep(0.0, 0.22, f)) * mix(0.3, 1.0, prominent) * (1.0 - smoothstep(0.15, 0.5, thin_b) * 0.6);
	float stain = texture(detail, vec2(float(u) * 0.3, float(y) * 0.02)).r;
	float streak = smoothstep(0.5, 0.75, stain + (1.0 - smoothstep(0.0, 0.25, min(jf, 1.0 - jf))) * 0.25);
	float tone = clamp(mix(0.15, 0.85, uv) + (vb - 0.5) * 0.3 + (fine - 0.5) * 0.4, 0.0, 1.0);
	vec3 face = mix(cliff_dark, cliff_light, tone);
	face *= 1.0 - streak * 0.4 * (1.0 - lip);
	face = mix(face, cliff_light * 1.1, lip * 0.55);
	face *= 1.0 - undercut * 0.55 - joint * 0.5;
	face = mix(face, green * 0.6, lip * smoothstep(0.45, 0.65, d + (vb - 0.5) * 0.5));
	tilt = lip * 0.9 - undercut * 0.8;
	float threshold = 0.1 + vb * 0.6;
	laid = smoothstep(threshold - 0.05, threshold + 0.05, rock + (d - 0.5) * 0.25);
	return mix(under, face, laid);
}

void fragment() {
	mediump float d = texture(detail, world_xz * 0.07).r;
	mediump vec4 mat = texture(turf, world_xz * 0.62);
	mediump float blades = mat.r;
	mediump float fine = mat.a;
	// COLOR.r is the grass's dryness.
	mediump vec3 meadow = mix(lush_shaded.rgb, meadow_dry, clamp(COLOR.r + (d - 0.5) * 0.8, 0.0, 1.0));
	mediump vec3 grass = meadow * (0.5 + blades);
	mediump float s = steep + (blades - 0.5) * 0.06;
	mediump vec3 c = mix(grass, earth, smoothstep(0.2, 0.32, s));
	vec4 cover = ground_cover(world_xz);
	float rocky = smoothstep(rock_steep.x, rock_steep.y, s);
	float paved = 0.0;
	// Snow lies on the ground down to a pond's edge, the ice covering the bed.
	mediump float lying = 1.0;
#ifndef PLAIN
	if (cover.g > 0.0) {
		float grit = texture(detail, world_xz * 3.7).r;
		int style = min(ground_style(world_xz, (vec2(fine, grit) - 0.5) * vec2(3.0, 2.5)), STONE_ROOM - 1);
		vec2 slope;
		c = stone_ground(style, world_xz, cover.g, c, earth, meadow, d, fine, grit, paved, slope);
		NORMAL = normalize(mix(NORMAL, stone_normal(NORMAL, VIEW_MATRIX[0].xyz, VIEW_MATRIX[2].xyz, slope), paved));
	}
#endif
	if (rocky > 0.0) {
		float laid;
		float tilt;
		// Rebuilt rather than carried: every varying costs every ground fragment, the Quest 2's bound.
		vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
		float along = smoothstep(-0.2, 0.2, abs(n.x) - abs(n.z));
		c = cliff((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, along, rocky, c, meadow, d, fine, laid, tilt);
		NORMAL = normalize(NORMAL + VIEW_MATRIX[1].xyz * tilt * laid);
		paved *= 1.0 - laid;
	}
#ifndef PLAIN
	if (pond > 0.0) {
		float under = water_depth_at(world_xz);
		// Only near a pond is the depth worth smoothing; elsewhere it is the dry floor, far below any bank.
		if (under > DRY + 0.1) {
			under = grid_smooth(water_depth, world_xz);
		}
		lying = smoothstep(0.02, -0.04, under - season_winter * ICE_RIM);
		mediump float shore = bank(under + (d - 0.5) * 0.12 + (fine - 0.5) * 0.06);
		if (shore > 0.0) {
			mediump float pebble = texture(detail, world_xz * 2.3).r;
			mediump float soaked = mix(1.0, 0.75, smoothstep(-0.1, 0.0, under));
			c = mix(c, mix(bed * (0.7 + pebble * 0.6), c, paved) * soaked, shore);
			c += caustic(detail, world_xz) * 0.35 * smoothstep(0.05, 0.3, under);
		}
	}
#endif
	// The turf closes on worn ground blade by blade.
	mediump float ragged = (d - 0.5) * 0.2 + (0.5 - blades) * 0.4;
	mediump vec3 worn = mix(trodden * (0.55 + fine * 0.9), tilled * (0.7 + fine * 0.6), smoothstep(0.4, 0.5, cover.b));
	c = mix(c, worn, smoothstep(0.34, 0.5, cover.r * (1.0 - cover.g) + ragged));
	// Slabs stay over the sand; a slope's own rock goes under it.
	ALBEDO = SCULPTED ? SCULPTURE : mix(c, sand * (0.92 + fine * 0.16), smoothstep(0.34, 0.5, cover.a * (1.0 - cover.g) + ragged));
	if (season_winter > 0.0) {
		// Drifts: white crests over blue hollows, where the snow lies thin enough for the grass to stand through.
		mediump float drift = smoothstep(0.3, 0.65, d + (fine - 0.5) * 0.12);
		mediump float thin = (1.0 - drift) * smoothstep(0.6, 0.85, blades) * 0.55;
		mediump float walked = smoothstep(0.3, 0.55, max(cover.r, max(cover.g, cover.a)) + ragged);
		ALBEDO = mix(ALBEDO, SNOW * mix(SNOW_HOLLOW, vec3(1.0), drift), snow_cover(1.0 - s, sky_seen, d) * lying * (1.0 - TRODDEN * walked) * (1.0 - thin));
	}
	EMISSION = ALBEDO * given;
	// After the light given back: a laid shadow holds off the sun or moon, not a lantern.
	ALBEDO *= mix(vec3(1.0), shade_tint, lush_shaded.a);
	ROUGHNESS = 1.0;
	AO = sky_seen;
}
