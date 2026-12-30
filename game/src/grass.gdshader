shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://src/sculpture.gdshaderinc"
#include "res://src/given.gdshaderinc"
#include "res://src/water.gdshaderinc"
#include "res://src/palette.gdshaderinc"
#include "res://src/wind.gdshaderinc"
#include "res://src/meadow.gdshaderinc"
#include "res://src/flora_lod.gdshaderinc"

uniform float backlight = 1.0;
uniform float gust_brighten = 0.22;
uniform float far_begin = 8.0;
uniform float far_end = 20.0;
// How much wider the clumps kept past the LOD band stand.
uniform float survivor_spread = 1.6;
// Quality.FULL_LAYER.
uniform uint full_layer;
uniform float accent_share = 0.05;
uniform float accent_height = 1.45;
uniform vec3 accent_tip : source_color = vec3(0.62, 0.70, 0.30);
uniform float hand_radius = 0.35;
uniform vec3 hand_left;
uniform vec3 hand_right;
// `planted` grass under a pond grows as pondweed, the meadow's own drowns. weed_reach is a share of the depth. Only the
// weed_keep share of clumps by rank grows, so a ribbon several times a blade's size costs no more than one.
instance uniform float planted = 0.0;
uniform float weed_reach = 0.7;
uniform float weed_stretch = 2.5;
uniform float weed_narrow = 0.5;
uniform float weed_keep = 0.25;
uniform float current_period = 6.0;
uniform float current_sway = 0.06;
uniform vec3 weed_root : source_color = vec3(0.09, 0.16, 0.06);
uniform vec3 weed_tip : source_color = vec3(0.36, 0.52, 0.14);
uniform vec3 weed_deep : source_color = vec3(0.10, 0.30, 0.24);
uniform float under_ice = 0.03;

varying float tip;
varying vec3 top;
varying float gust;
varying float far;
varying float weed;

vec3 parted(vec3 v, vec3 root, vec3 hand) {
	vec2 away = v.xz - hand.xz;
	float above = hand.y - root.y;
	float reach = (1.0 - smoothstep(0.0, hand_radius, length(away))) * step(-0.05, above) * (1.0 - smoothstep(0.05, 0.45, above));
	vec2 dir = normalize(away + 1e-4);
	return vec3(dir.x, -0.8, dir.y) * reach * hand_radius;
}

void vertex() {
	float ground = ground_at(INSTANCE_CUSTOM.zw);
	vec3 root = MODEL_MATRIX[3].xyz + vec3(0.0, ground, 0.0);
	float dist = distance(root, CAMERA_POSITION_WORLD);
	bool full = (CAMERA_VISIBLE_LAYERS & full_layer) != 0u;
	float rank = COLOR.a;
	float gone = rank < survivors
		? mix(draw_reach, draw_reach * survivors_from, rank / survivors)
		: mix(lod_begin + lod_band, lod_begin + sink, (rank - survivors) / (1.0 - survivors));
	if (!full && dist >= gone) {
		VERTEX = root;
	} else {
		tip = UV.y;
		float depth = water_depth_at(INSTANCE_CUSTOM.zw);
		weed = planted_water(planted, depth);
		float accent = step(1.0 - accent_share, INSTANCE_CUSTOM.y);
		top = mix(blade_top(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y), seasoned(accent_tip, season_meadow), accent);
		top = mix(top, mix(weed_tip, weed_deep, smoothstep(0.1, 1.2, depth)) * mix(0.8, 1.2, INSTANCE_CUSTOM.y), weed);
		VERTEX.y += ground;
		float size = length(MODEL_MATRIX[1].xyz);
		vec3 at = bounce_on_ground(root.xz);
		vec4 bounce = textureLod(bounce_volume, at, 0.0);
		given = vec4(given_back(at, bounce), bounce.a);
		float worn = max(bare(root.xz), bank(depth) * (1.0 - weed));
		// An unscaled clump's blades stand about 0.15 m.
		float stretch = mix(1.0, clamp(depth * weed_reach / (0.15 * size), 1.0, weed_stretch), weed);
		float wide = (1.0 - worn * 0.5) * mix(1.0, weed_narrow, weed);
		float buried = 1.0 - season_winter * (1.0 - weed);
		VERTEX = root + (VERTEX - root) * vec3(wide, (1.0 - worn) * mix(1.0, accent_height, accent) * stretch, wide) * buried;
		float lod = full ? 0.0 : smoothstep(lod_begin, lod_begin + lod_band, dist);
		VERTEX.xz = root.xz + (VERTEX.xz - root.xz) * mix(1.0, survivor_spread, lod * step(rank, survivors));

		gust = wind_gust(root.xz) * (1.0 - weed);
		float swell = TIME * TAU / current_period + dot(root.xz, vec2(0.9, 0.6)) - tip * 1.6;
		vec3 current = (vec3(wind_dir.x, 0.0, wind_dir.y) * (0.4 + 0.6 * sin(swell)) + vec3(-wind_dir.y, 0.0, wind_dir.x) * 0.5 * sin(swell * 0.61 + 1.3)) * current_sway * stretch;
		vec3 push = mix(wind_push(root.xz, gust), current, weed);
		VERTEX = bent(VERTEX, (push + parted(VERTEX, root, hand_left) + parted(VERTEX, root, hand_right)) * size * buried, tip);
		VERTEX.y = mix(VERTEX.y, min(VERTEX.y, root.y + max(depth - under_ice, depth * 0.5)), season_winter * weed);

		far = smoothstep(far_begin, far_end, dist);
		if (!full) {
			vec3 shade = mix(vec3(1.0), shade_tint, laid_shade(at));
			COLOR.rgb *= shade;
			// A laid shadow holds off the sun or moon, not a lantern.
			given.rgb /= SCULPTED ? vec3(1.0) : shade;
			VERTEX = mix(VERTEX, root, smoothstep(gone - sink, gone, dist));
		}
		// The sward takes the light as one field: blades lit each by its own facing read as loose shards.
		NORMAL = vec3(0.0, 1.0, 0.0);
		if (depth > DROWNS && (weed == 0.0 || rank >= weed_keep)) {
			VERTEX = vec3(INSTANCE_CUSTOM.z, ground, INSTANCE_CUSTOM.w);
		}
	}
}

void fragment() {
	// Far blades converge on their mid-tone so sub-pixel slivers do not flicker in a headset.
	float t = mix(tip, 0.6, far);
	// A blade rises from the ground's own tone, so through thin grass its root melts into the ground, not a dark tuft.
	float c = mix(mix(canopy, 1.0, tip), canopy, far);
	ALBEDO = SCULPTED ? SCULPTURE : mix(blade_color(top, c), mix(weed_root, top, t), weed) * COLOR.rgb * (1.0 + gust_brighten * gust * t * (1.0 - far));
	// Back faces arrive with the normal flipped.
	NORMAL = VIEW_MATRIX[1].xyz;
	ROUGHNESS = 0.9;
	BACKLIGHT = SCULPTED ? vec3(0.0) : top * backlight * t * (1.0 - 0.5 * far) * (1.0 - weed);
	TAKE_GIVEN;
}
