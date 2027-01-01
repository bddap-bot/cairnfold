#include "res://src/sculpture.gdshaderinc"
#include "res://src/given.gdshaderinc"
#include "res://src/water.gdshaderinc"
#include "res://src/palette.gdshaderinc"

uniform float roughness = 1.0;
#ifndef FLOWER
// scripts/turf.py: a mat of leaves, half on average, so it scales a colour without changing it, and in alpha how
// light each whole leaf ranks among them, which is how high it lies.
global uniform sampler2D leaves : filter_linear_mipmap, repeat_enable;
#endif
#ifdef BACKLIT
#include "res://src/noise.gdshaderinc"
// The sun through a leaf: how much of its own colour, and warmer.
const vec3 THROUGH = vec3(0.3, 0.24, 0.12);
// Share of a grass blade's give at the blob's height; the blob moves as one, so the crown sways rather than ripples.
const float CROWN_GIVE = 0.12;
// Normals lean out from the trunk so the faces between blobs light as the outside does and the crown shades as one.
const float CROWN_ROUND = 0.8;
const vec3 CROWN_SHADE = vec3(0.62, 0.78, 0.95);
// Repeats of the leaves over a blob a metre wide, at its waist; half as many at its poles.
const float LEAF_SCALE = 0.55;
// Where a blob turns from the eye it dissolves, the lowest leaves first, so its outline is leaves and one clump parts
// into the next: the cosine to the eye it starts at.
const float RAGGED = 0.62;
#ifdef DISSOLVES
// Metres from the eye by which a blob is whole again, and how far it dissolves.
uniform float dissolve_m = 1e6;
varying float dissolves;
#else
// The blobs Flora's near leaves draw: those less than z from (x, y) on the ground.
uniform vec3 dissolving = vec3(0.0);
#endif
// The way the blob faces, as long as the blob is wide.
varying vec3 leaf_at;

// The mat flattened over the blob from its top and again from below, the higher leaf showing where the two meet.
vec4 leaves_at(vec3 facing, float wide, float blob) {
	vec2 over = facing.xz * sqrt(wide) * LEAF_SCALE;
	vec4 top = texture(leaves, over / (1.0 + max(facing.y, -0.7)) + blob);
	vec4 under = texture(leaves, over / (1.0 - min(facing.y, 0.7)) - blob);
	return top.a - under.a > -4.0 * facing.y ? top : under;
}
#endif

#ifdef FLOWER
// Flowers shrink to their roots before draw_reach, so the edge Flora culls at shows no pop.
#include "res://src/flora_lod.gdshaderinc"
// Quality.FULL_LAYER.
uniform uint full_layer;
// Aquatic heads only; land petals hand their colour to the far patch.
uniform float head_fade_begin = 10.0;
uniform float head_fade_end = 30.0;
// Meshes.FLOWER_HEIGHT: stalk length to the head, unscaled.
uniform float stem;
// Placed flowers (Flora's painted and ghost pools) rooted under a pond grow as water plants; the meadow's own drown.
// Past lily_depth a lily, shallower an iris. emergent_height and leaf_rise are in flower sizes.
instance uniform float planted = 0.0;
uniform float water_reach = 60.0;
uniform float lily_depth = 0.35;
uniform float lily_pad = 3.1;
uniform float lily_drift = 0.04;
uniform float emergent_height = 0.5;
uniform float leaf_rise = 0.4;
uniform float iris_bloom = 1.5;
uniform float bloom_cup = 0.9;
// Meshes.LEAF_SHOULDER, unscaled like stem; the shoulders stand just under the surface.
uniform float leaf_shoulder;
uniform vec3 pad_green : source_color = vec3(0.16, 0.36, 0.1);

// The water plant a flower rooted `depth` under a pond grows as: 0 none, 1 an iris, 2 a lily.
float water_form(float placed, float depth) {
	return planted_water(placed, depth) + placed * step(lily_depth, depth);
}
#endif

#ifdef BARK
// Meshes.BOUGH_FROM.
uniform float bough_from;
varying float moss_coat;
varying vec2 bark_uv;
#endif
#ifdef FLOWER
varying float far_head;
varying float lily;
#endif

void vertex() {
#ifdef BARK
	moss_coat = INSTANCE_CUSTOM.r;
	bark_uv = UV;
	// A bare tree's boughs (Meshes.bare_trunk) are every vertex over its trunk's top: the trunk's transform stands them
	// as wide as the trunk is thick, and they reach out COLOR.a trunk heights instead (FloraLayout.BOUGH_SPREAD).
	vec3 axis = MODEL_MATRIX[1].xyz;
	vec3 from_trunk = VERTEX - MODEL_MATRIX[3].xyz;
	float along = dot(from_trunk, axis) / dot(axis, axis);
	// The foot flares into roots, every other side of the trunk's eight a ridge.
	float foot = max(-along - 0.2, 0.0) / 0.3;
	VERTEX += (from_trunk - axis * along) * foot * foot * (0.7 + 0.5 * cos(UV.x * TAU * 4.0));
	if (along > bough_from) {
		VERTEX += (from_trunk - axis * along) * (length(axis) * COLOR.a / length(MODEL_MATRIX[0].xyz) - 1.0);
	}
#endif
	float ground = ground_at(INSTANCE_CUSTOM.zw);
	VERTEX.y += ground;
#ifdef BACKLIT
#ifdef DISSOLVES
	dissolves = 1.0 - smoothstep(0.5, 0.95, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz) / dissolve_m);
	// Out at dissolve_m it lies on the coarser ball the solid crowns wear (Meshes.blob), and its leaves as on that.
	vec2 as_coarse = mix(UV, vec2(1.0), dissolves);
	vec3 blob_centre = MODEL_MATRIX[3].xyz + vec3(0.0, ground, 0.0);
	VERTEX = blob_centre + (VERTEX - blob_centre) * as_coarse.x;
#endif
	vec2 out_of_crown = VERTEX.xz - INSTANCE_CUSTOM.zw;
	vec3 facing = normalize(NORMAL);
	leaf_at = facing * length(MODEL_MATRIX[0].xyz);
#ifdef DISSOLVES
	leaf_at *= as_coarse.y;
#endif
	// A lump's own rise, before the crown rounds it: the rounding tilts a wide bush's every face sideways.
	float lump_up = facing.y;
	NORMAL = normalize(facing + CROWN_ROUND * vec3(out_of_crown.x, 0.0, out_of_crown.y) / max(length(out_of_crown), 0.3));
	VERTEX += wind_push(INSTANCE_CUSTOM.zw, wind_gust(INSTANCE_CUSTOM.zw)) * CROWN_GIVE * max(MODEL_MATRIX[3].y, 0.0);
#endif
#ifdef PARTED
	vec3 root = MODEL_MATRIX[3].xyz + vec3(0.0, ground, 0.0);
	float depth = water_depth_at(root.xz);
	float wet = 0.0;
#ifdef FLOWER
	float form = water_form(planted, depth);
	wet = step(0.5, form);
#endif
	VERTEX = mix(root, VERTEX, 1.0 - max(bare(root.xz), bank(depth) * (1.0 - wet)));
#endif
#ifdef FLOWER
	if (INSTANCE_CUSTOM.r >= season_bloom) {
		VERTEX = root;
	}
	float size = length(MODEL_MATRIX[1].xyz);
	float up = clamp((VERTEX.y - root.y) / (size * stem), 0.0, 1.0);
	lily = step(1.5, form);
	float iris = wet - lily;
	float leaf = step(UV.y, -0.5);
	float on_head = step(0.5, UV.x);
	vec3 off = VERTEX - root;
	float rise = off.y / size;
	// Head vertices lie within a small disc about the stalk's top; the eye is UV.y 1.
	vec2 pad = off.xz * mix(1.0, lily_pad, on_head);
	off.xz = mix(off.xz * mix(1.0, iris_bloom, iris * on_head), pad, lily);
	// The surface stands 2 cm over the root (FloraLayout.brush).
	float head = mix(size * stem, mix(depth + emergent_height * size, depth + 0.03, lily), wet);
	off.y = mix(off.y, off.y - size * stem + head, up * wet) + lily * on_head * UV.y * 0.03 * size + iris * on_head * length(off.xz) * bloom_cup;
	float leaf_y = rise < leaf_shoulder ? rise / leaf_shoulder * depth : depth + (rise - leaf_shoulder) / (stem - leaf_shoulder) * leaf_rise * size;
	off = mix(off, vec3(off.x, leaf_y, off.z) * iris, leaf);
	up = mix(up, clamp(off.y / head, 0.0, 1.0), leaf);
	VERTEX = root + off;
	vec3 drift = vec3(wind_dir.x, 0.0, wind_dir.y) * sin(TIME * 0.9 + dot(root.xz, vec2(1.3, 0.7))) * lily_drift;
	VERTEX = mix(bent(VERTEX, wind_push(root.xz, wind_gust(root.xz)) * size * STALK_GIVE, up), VERTEX + drift * up, lily);
	float dist = distance(root, CAMERA_POSITION_WORLD);
	far_head = wet * smoothstep(head_fade_begin, head_fade_end, dist);
	if ((CAMERA_VISIBLE_LAYERS & full_layer) == 0u) {
		VERTEX = mix(VERTEX, root, flora_fade(dist, mix(draw_reach, water_reach, wet), draw_fade));
	}
#endif
	given = given_over(VERTEX, NORMAL, ground);
#ifdef BACKLIT
	// Leaves let the sky through: a dark probe beside a house would sink a black hole in a crown.
	given.a = mix(1.0, given.a, 0.4);
#endif
#ifdef PARTED
	// As World._drown: a tree or bush never stands in water.
	if (depth > DROWNS && wet == 0.0) {
		VERTEX = vec3(INSTANCE_CUSTOM.z, ground, INSTANCE_CUSTOM.w);
	}
#endif
#ifdef BACKLIT
	// Which leaves of the mat the blob wears, by its tone, which carrying, turning and sizing its plant leave alone.
	float on_mat = fract(COLOR.r / max(COLOR.g, 0.01) * 61.0);
	COLOR.rgb = seasoned(COLOR.rgb, season_foliage) * mix(vec3(1.0), CROWN_SHADE, smoothstep(0.2, -0.8, NORMAL.y));
	// Only kept crowns show it: a broadleaf's is shed just below. Hashed where the wind does not move it, so it holds still.
	COLOR.rgb = mix(COLOR.rgb, SNOW, snow_cover(lump_up + 0.3, 1.0, hash((INSTANCE_CUSTOM.zw + out_of_crown) * 7.0)));
	// A broadleaf's blob (FloraLayout.SHED in its colour's alpha) is shed for the winter.
	if (COLOR.a < 0.5 && season_winter > 0.5) {
		VERTEX = vec3(INSTANCE_CUSTOM.z, ground, INSTANCE_CUSTOM.w);
	}
#ifndef DISSOLVES
	if (distance(MODEL_MATRIX[3].xz, dissolving.xy) < dissolving.z) {
		VERTEX = vec3(INSTANCE_CUSTOM.z, ground, INSTANCE_CUSTOM.w);
	}
#endif
	COLOR.a = on_mat;
#endif
}

#ifdef FLOWER
uniform vec3 stalk : source_color;
uniform vec3 eye : source_color;
// How far in from a petal's end its corners are cut, of its length.
const float PETAL_ROUND = 0.42;
#endif

void fragment() {
#ifdef FLOWER
	vec3 bloom = mix(COLOR.rgb, pad_green, lily * (1.0 - smoothstep(0.45, 0.6, UV.y)));
	vec3 head = mix(bloom, eye, smoothstep(0.55 + 0.3 * lily, 0.9 + 0.08 * lily, UV.y));
	if (UV.x > 0.5) {
		// From -1 to 1 across the petal, which is cut round and dips to a darker rib.
		float across = (UV.x - 1.5) / max(1.0 - UV.y, 0.01) * 2.0;
		if (UV.y < PETAL_ROUND * across * across * (1.0 - lily)) {
			discard;
		}
		head *= 0.82 + 0.22 * abs(across);
	}
	ALBEDO = mix(stalk, mix(head, stalk, far_head), step(0.5, UV.x));
#else
	ALBEDO = COLOR.rgb;
#endif
#ifdef BARK
	// The leaves drawn out along the trunk are its grain.
	ALBEDO *= 0.4 + 1.2 * texture(leaves, bark_uv * vec2(1.0, 0.16)).r;
	if (moss_coat > 0.0) {
		float patches = sin(bark_uv.x * 37.0 + sin(bark_uv.y * 28.0)) * sin(bark_uv.y * 49.0 + bark_uv.x * 16.0);
		float coat = moss_coat * smoothstep(-0.5, 0.3, patches + 0.7 - bark_uv.y * 0.6);
		ALBEDO = mix(ALBEDO, vec3(0.23, 0.37, 0.065) * (0.85 + 0.3 * patches), coat);
	}
#endif
	if (SCULPTED) {
		ALBEDO = SCULPTURE;
	}
	ROUGHNESS = roughness;
	TAKE_GIVEN;
#ifdef BACKLIT
	float wide = length(leaf_at);
	vec3 facing = leaf_at / wide;
	vec4 mat = leaves_at(facing, wide, COLOR.a);
#ifdef DISSOLVES
	if (mat.a < (1.0 - dot(facing, mat3(INV_VIEW_MATRIX) * VIEW) / RAGGED) * dissolves) {
		discard;
	}
#endif
	float leaf = mat.r;
	if (!SCULPTED) {
		ALBEDO *= 0.2 + 1.6 * leaf;
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX[1].xyz + VIEW_MATRIX[0].xyz) * (leaf - 0.5) * 0.7);
	BACKLIGHT = SCULPTED ? vec3(0.0) : COLOR.rgb * THROUGH * leaf * 2.0 * (1.0 - season_winter);
#endif
}
