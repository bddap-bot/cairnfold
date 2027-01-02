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
// The sun through a leaf: how much of its own colour, and warmer.
const vec3 THROUGH = vec3(0.3, 0.24, 0.12);
// Share of a grass blade's give at the blob's height; the blob moves as one, so the crown sways rather than ripples.
const float CROWN_GIVE = 0.12;
// Normals lean out from the trunk so the faces between blobs light as the outside does and the crown shades as one.
const float CROWN_ROUND = 0.8;
const vec3 CROWN_SHADE = vec3(0.62, 0.78, 0.95);
// Repeats of the leaves over a blob a metre wide.
const float LEAF_SCALE = 0.62;
// And of the sprays they gather in, as a share of it.
const float SPRAY_SCALE = 0.27;
// Where a blob turns from the eye it dissolves, the lowest leaves first, so its outline is leaves and one clump parts
// into the next: the cosine to the eye it starts at for a spray of middling height, and the spread about it from the
// lowest to the highest, as a share of it.
const float RAGGED = 0.62;
const float SPRAY_EDGE = 1.2;
#ifdef DISSOLVES
// Metres from the eye by which a blob is whole again, and how far it dissolves.
uniform float dissolve_m = 1e6;
varying float dissolves;
#else
// The blobs Flora's near leaves draw: those less than w from xyz by leaf_reach.
uniform vec4 dissolving = vec4(0.0);
#endif
// Flora.leaf_reach.
float leaf_reach(vec3 blob, vec3 from) {
	return length(vec3(blob.x - from.x, 2.0 * max(from.y - blob.y, 0.0), blob.z - from.z));
}
// The way the blob faces, as long as the blob is wide.
varying vec3 leaf_at;
#ifndef SHADE
const float BLOB_OUT = 1.05;
// Meshes.HOLLOWS.
const float HOLLOWS = 1.6;
// A blob's surface stands this far out along `way`, in its own frame, in puffs and the hollows between: Meshes.blob_out.
float blob_out(vec3 way) {
	return BLOB_OUT + 0.17 * sin(way.x * 5.2 + 2.3 * way.y) * cos(way.z * 4.8 - 1.7 * way.y) + 0.07 * sin(way.y * 7.0 + 3.0 * way.x);
}
#endif

// Where on the mat a leaf facing this way lies: the mat is laid on a blob from six sides, each leaf taking the nearest,
// at an even size to within a quarter. Where two sides meet one leaf lies over the next, as it does anywhere.
vec2 on_mat(vec3 facing, float blob) {
	vec3 a = abs(facing);
	vec4 side = a.y >= max(a.x, a.z) ? vec4(facing.xzy, 0.0) : a.x >= a.z ? vec4(facing.zyx, 0.37) : vec4(facing, 0.71);
	return side.xy / sqrt(abs(side.z)) + (blob + side.w) * sign(side.z);
}

// At a level of detail of its own: a quad across the line between two sides would take one from the jump.
vec4 leaves_at(vec3 facing, vec3 across, float blob, float scale) {
	float texels = length(across) * 0.7 * scale * float(textureSize(leaves, 0).x);
	return textureLod(leaves, on_mat(facing, blob) * scale, log2(max(texels, 1.0)));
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
	// A tree's boughs (Meshes.boughed) are every vertex over its trunk's top: the trunk's transform stands them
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
	dissolves = 1.0 - smoothstep(0.7, 0.95, leaf_reach(MODEL_MATRIX[3].xyz + vec3(0.0, ground, 0.0), CAMERA_POSITION_WORLD) / dissolve_m);
#endif
#ifndef SHADE
	// Meshes.blob_face: only the cap of the blob the eye sees, its rim where the blob turns away and ragged with leaves, so a
	// blob has no straight side. UV is the way round and out to the rim, UV2 how far the leaves stand over the rim.
	{
		mat3 frame = mat3(MODEL_MATRIX);
		vec3 wide = vec3(dot(frame[0], frame[0]), dot(frame[1], frame[1]), dot(frame[2], frame[2]));
		vec3 centre = MODEL_MATRIX[3].xyz + vec3(0.0, ground, 0.0);
		vec3 eye = (CAMERA_POSITION_WORLD - centre) * frame / wide;
		float off = length(eye);
		eye /= off;
		vec3 aside = normalize(vec3(eye.z, 0.0, -eye.x) + vec3(1e-4, 0.0, 0.0));
		vec3 over = cross(eye, aside);
		float nearest = clamp(BLOB_OUT / off, 0.0, 1.0);
		vec2 out_to = UV * sqrt(1.0 - nearest * nearest);
		vec3 way = eye * sqrt(1.0 - dot(out_to, out_to)) + aside * out_to.x + over * out_to.y;
		// A clump that fills more of the view ends in smaller sprays.
		float stands = blob_out(way) * (1.0 + UV2.x * clamp(off / 7.0, 0.3, 1.0));
		VERTEX = centre + frame * (way * stands);
		NORMAL = frame * (way / wide);
		COLOR.rgb *= clamp(0.55 + way.y * stands * 0.35, 0.36, 0.9) * (1.0 + HOLLOWS * (blob_out(way) - BLOB_OUT));
	}
#endif
	vec2 out_of_crown = VERTEX.xz - INSTANCE_CUSTOM.zw;
	vec3 facing = normalize(NORMAL);
	leaf_at = facing * length(MODEL_MATRIX[0].xyz);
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
	float worn = fract(COLOR.r / max(COLOR.g, 0.01) * 61.0);
	COLOR.rgb = seasoned(COLOR.rgb, season_foliage) * mix(vec3(1.0), CROWN_SHADE, smoothstep(0.2, -0.8, NORMAL.y));
	// A broadleaf's blob (FloraLayout.SHED in its colour's alpha) is shed for the winter.
	if (COLOR.a < 0.5 && season_winter > 0.5) {
		VERTEX = vec3(INSTANCE_CUSTOM.z, ground, INSTANCE_CUSTOM.w);
	}
#ifndef DISSOLVES
	if (leaf_reach(MODEL_MATRIX[3].xyz, dissolving.xyz) < dissolving.w) {
		VERTEX = vec3(INSTANCE_CUSTOM.z, ground, INSTANCE_CUSTOM.w);
	}
#endif
	COLOR.a = worn;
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
#ifdef BACKLIT
	float wide = length(leaf_at);
	vec3 facing = leaf_at / wide;
	vec3 across = fwidth(facing);
	float scale = sqrt(wide) * LEAF_SCALE;
	vec4 mat = leaves_at(facing, across, COLOR.a, scale);
	// The mat again, several times as large: leaves gather in sprays, the low ones in the shade of the high.
	float spray = leaves_at(facing, across, COLOR.a, scale * SPRAY_SCALE).r;
	float square_on = clamp(dot(facing, mat3(INV_VIEW_MATRIX) * VIEW), 0.0, 1.0);
#ifdef DISSOLVES
	if (mat.a < (1.0 - square_on / RAGGED + (0.5 - spray) * SPRAY_EDGE) * dissolves) {
		discard;
	}
#endif
	float leaf = mat.r;
	if (!SCULPTED) {
		ALBEDO *= mix((0.35 + 1.3 * leaf) * (0.2 + 1.6 * spray), 1.0, min(COLOR.b, 0.55));
		// By the blob's own rise, not the rounded crown's, which tilts a wide bush's every face sideways.
		ALBEDO = mix(ALBEDO, SNOW, snow_cover(facing.y + 0.3, 1.0, spray));
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX[1].xyz + VIEW_MATRIX[0].xyz) * (leaf * 0.5 + spray * 0.9 - 0.7));
	// A crown is thin where it turns from the eye, and glows there with the sun behind it.
	float thin = 1.0 - square_on;
	BACKLIGHT = SCULPTED ? vec3(0.0) : COLOR.rgb * THROUGH * (0.4 + 1.2 * leaf) * (1.0 + 3.0 * thin * thin) * (1.0 - season_winter);
#endif
	TAKE_GIVEN;
}
