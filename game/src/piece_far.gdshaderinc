// Every masonry piece past the near distance: a box whose joints, edges and grain are drawn on it. Each value carried to
// the fragment, and each read of the room field, costs the Quest 2 for every far piece ("Far masonry", docs/design.md),
// so where a fragment lies on its piece rides in NORMAL, which every lit shader carries and this one lights without.
#include "res://src/sculpture.gdshaderinc"
#include "res://src/ground.gdshaderinc"
#include "res://src/bounce.gdshaderinc"
#include "res://src/piece.gdshaderinc"
#include "res://src/detail.gdshaderinc"
#include "res://src/roof_shadow.gdshaderinc"

// Palette.code's Element values.
const float ELEMENT_STONE = 1.0;
const float ELEMENT_ROOF = 2.0;
// Half the joint round a piece, in shares of its half length, height and depth; a tile's, whose height is its thickness.
const vec3 JOINT = vec3(0.065, 0.13, 0.065);
// `drawn` for a stone by its WallLayout.Bed; a loose one has 1, a joint on every edge. No two stones lie flush, so what
// one shows of a hidden side past the next is mortar, as a modelled stone's round takes that step into its joint.
const float COURSED = -1.0;
const float STACKED = -2.0;
const float TOP = -3.0;
// How many joints wide the round of a corner is; the mortar shows past it, as a whole stone stands in its bed.
const float ROUND = 2.6;
const vec3 TILE_JOINT = vec3(0.12, 0.0, 0.0);
// The mean over a face of what is drawn on it.
const vec3 STONE_MEAN = vec3(0.955);
const vec3 TILE_MEAN = 0.76 * vec3(1.06, 0.98, 0.83);
#ifndef PLAIN
// Metres from the eye past which a stone is one plain shade, darker on a side the next one hides, and a tile half its own, as PLAIN draws it at any distance: the length of the drawing
// in the shader costs the Quest 2 even where it is branched past.
uniform float drawn_m;
#endif
global uniform float window_night;
// WallLayout.GLASS.
uniform vec3 glass_colour;
// WallLayout.MORTAR.
uniform vec3 mortar_colour;
varying vec3 given;
varying vec3 world_pos;
varying vec3 world_nrm;
#include "res://src/interior.gdshaderinc"

vec3 mean_shade(float drawn) {
	return drawn > 1.5 ? TILE_MEAN : abs(drawn) > 0.5 ? STONE_MEAN : vec3(1.0);
}

// How light the tile at `across`, -1 to 1 along a row of `tiles`, was fired: by the row's colour in whole steps, which no
// interpolation splits.
float fired(float across, float tiles, float green) {
	return fract(sin(floor((across * 0.5 + 0.5) * tiles) * 12.9898 + floor(green * 255.0 + 0.5) * 3.06) * 43758.5453);
}

void vertex() {
	float element;
	float middle;
	// How the fragment draws the piece: 0 bare, 1 or less than 0 as a stone in its joints, n + 1 as a row of n tiles.
	float drawn;
	vec3 corner;
#ifdef BAKED
	// Masonry.bake: in the world's frame, never carried, and drawn only wholly past the near distance.
	{
		// Masonry.bake packs the corner and the tiles over the occlusion.
		float corners = floor(CUSTOM0.x * 0.5);
		float occlusion = CUSTOM0.x - corners * 2.0;
		drawn = floor(corners / 8.0);
		corner = mod(floor((corners - drawn * 8.0) / vec3(1.0, 2.0, 4.0)), 2.0) * 2.0 - 1.0;
		element = CUSTOM0.y;
		middle = CUSTOM0.z;
		world_pos = VERTEX;
		world_nrm = NORMAL;
#else
	mat4 piece = MODEL_MATRIX;
	// Each of a row's tiles is cut by its own distance, so the row stands in for them from where its far end is past the near one.
	vec3 off = piece[3].xyz - CAMERA_POSITION_WORLD;
	vec3 along = piece_far_only(INSTANCE_CUSTOM.x) ? piece[0].xyz * 0.5 : vec3(0.0);
	if (dot(off, off) + dot(along, along) + 2.0 * abs(dot(off, along)) < piece_range.x * piece_range.x || piece_near_only(INSTANCE_CUSTOM.x)) {
		VERTEX = vec3(0.0);
	} else {
		float occlusion = piece_occlusion(INSTANCE_CUSTOM.x);
		element = INSTANCE_CUSTOM.y;
		drawn = piece_far_only(INSTANCE_CUSTOM.x) ? INSTANCE_CUSTOM.z : 1.0;
		corner = sign(VERTEX);
		corner.y *= piece[1].y < 0.0 ? -1.0 : 1.0;
		middle = laid_point(piece[3].xyz).y;
		VERTEX = (piece * vec4(VERTEX, 1.0)).xyz;
		world_pos = laid_point(VERTEX);
		world_nrm = laid_dir(piece_normal(piece, NORMAL));
#endif
		bool roof = abs(element - ELEMENT_ROOF) < 0.5;
		drawn = roof ? drawn + 1.0 : abs(element - ELEMENT_STONE) < 0.5 && COLOR.a > 0.5 ? (COLOR.a < 0.75 ? 1.0 : COURSED - round(10.0 - 10.0 * COLOR.a)) : 0.0;
		ROOM_HERE;
		float ground = ground_settled(world_pos.xz);
		vec3 q = roof ? read_over_cover(world_pos, world_nrm) : room_read(read_over(world_pos, world_nrm), world_nrm, middle);
		vec4 light = given_read(volume_coord(q, ground), lamp_over(world_pos, world_nrm, ground));
		given = light.rgb;
		// Glass (Stones.glazed): its colour is its night glow, which rides in the light so no value more reaches the fragment.
		if (COLOR.a < 0.5) {
			given += COLOR.rgb * window_night / max(glass_colour, vec3(0.004));
			COLOR.rgb = glass_colour;
		}
		// The sky's share and `drawn` ride where the glass mark was, and occlusion in the colour: two values more to the
		// fragment cost the Quest 2 1.6 to 2.1 ms over a large garden from the air.
#ifdef PLAIN
		COLOR = vec4(COLOR.rgb * occlusion * (roof ? vec3(1.0) : mean_shade(drawn)), light.a + (roof ? 2.0 * drawn : min(2.0 * drawn, 0.0)));
#else
		COLOR = vec4(COLOR.rgb * occlusion, light.a + 2.0 * drawn);
#endif
		NORMAL = corner;
		VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	// Each face shades flat: Meshes.plain_box shares its corners, whose averaged normals ran its light dark to light
	// across each face, a stripe along a far row of tiles.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= dot(face, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 stone = COLOR.rgb;
	float drawn = floor((COLOR.a + 0.5) * 0.5);
	// MSAA extrapolates past the triangle, as in stone.gdshaderinc.
	float sky = clamp(COLOR.a - 2.0 * drawn, 0.0, 1.0);
	// NORMAL is the box's corner, whose direction alone survives; on a face its largest part is that face's own 1.
	vec3 size = abs(NORMAL);
	float widest = max(size.x, max(size.y, size.z));
	bool roof = drawn > 1.5;
	bool row = drawn > 2.5;
	// A row of tiles' front edge, a pixel high across a garden, is shaded as the slope it ends: facing down the slope and
	// under it, it broke the roof into dark dashes.
	// From above, where its top shows, whatever faces down in a row is that edge, or the row's end.
	float down = -dot(face, VIEW_MATRIX[1].xyz);
	bool edge = row && down > 0.0 && (dot(VIEW, VIEW_MATRIX[1].xyz) > 0.0 ? size.z > size.x : size.z > 0.999 * widest);
	if (edge) {
		face = normalize(VIEW_MATRIX[1].xyz + face * down);
	}
	float own = roof ? fired(NORMAL.x / widest, drawn - 1.0, stone.g) : 0.5;
	// What a piece is where its drawing has faded: of a tile, half its own firing.
	vec3 mean = roof ? TILE_MEAN * (0.9 + 0.2 * own) : mean_shade(drawn);
#ifdef PLAIN
	if (roof) {
		stone *= mean;
	}
	float bare = 1.0;
#else
	float bare = smoothstep(drawn_m * 0.6, drawn_m, length(VERTEX));
	if (drawn != 0.0 && bare < 1.0) {
		vec3 at = NORMAL / widest;
		vec3 grain = vec3(at.x + at.z, at.y - at.z * 0.7, 0.0);
		float rough = texture(detail, grain.xy * vec2(0.36, 0.2) + stone.rg * 7.0).r;
		vec3 across = fwidth(at);
		vec3 joint = drawn > 0.0 ? JOINT : drawn == TOP ? vec3(JOINT.x * 0.5, 0.0, 0.0) : vec3(JOINT.xy, 0.0);
		float light = 1.0;
		vec3 firing = vec3(1.0);
		if (roof) {
			float tiles = drawn - 1.0;
			at.x = fract((at.x * 0.5 + 0.5) * tiles) * 2.0 - 1.0;
			across.x *= tiles;
			joint = TILE_JOINT;
			light = 0.76 + 0.22 * own;
			// And its own firing, warmer on the whole than the strip's colour, as RoofLayout's modelled tiles are.
			firing = mix(vec3(1.02, 0.95, 0.96), vec3(1.1, 1.01, 0.7), own);
			// Dark where the row above laps it, and past the round of its nose, where the row below shows; a lone piece is a
			// ridge's cap, which nothing laps.
			if (edge) {
				light = 0.9;
			} else if (row) {
				vec2 nose = max(vec2((abs(at.x) - 0.55) / 0.45, (at.z - 0.8) / 0.2), 0.0);
				light *= mix(0.62, 1.08, smoothstep(0.1, 0.45, at.z)) * mix(1.0, 0.6, smoothstep(0.85, 1.05, length(nose)) * clamp(0.3 / max(across.x, 1e-4), 0.0, 1.0));
			}
		} else {
			// Its arris catches the sky above and turns under below, but on an arch's stones, whose y runs through the wall.
			float turned = smoothstep(1.0 - JOINT.y * 4.0, 1.0 - JOINT.y, abs(at.y)) * step(size.y, 0.999 * widest);
			light = 1.0 + (at.y > 0.0 ? 0.16 : -0.22) * turned;
		}
		// A joint thinner than a pixel is as faint as its share of it, so a far wall neither sparkles nor darkens.
		vec3 seen = max(max(joint, across), vec3(1e-4));
		// Divided by once: a division costs the Quest 2 as much as several sums, and this runs on most of a view among walls.
		vec3 per = 1.0 / seen;
		vec3 share = joint * per;
		vec3 gap = clamp(1.0 - (1.0 - abs(at)) * per * (1.0 / ROUND), 0.0, 1.0) * step(size, vec3(0.999 * widest));
		float bed = smoothstep(1.0 - 1.4 / ROUND, 1.0 - 0.7 / ROUND, length(gap)) * dot(share, gap) / max(gap.x + gap.y + gap.z, 1e-4);
		// Past the edge MSAA extrapolates to, a sliver of side reads as the face beside it, whose edge is mortar as well.
		float beneath = 0.0;
		if (drawn < 0.0 && (drawn != TOP || at.y < 0.0)) {
			vec2 hidden = smoothstep(vec2(0.95, 0.93), vec2(0.99), size.xy / widest);
			bed = max(bed, max(drawn == COURSED ? hidden.x : 0.0, hidden.y));
			beneath = at.y < 0.0 ? step(0.999 * widest, size.y) : 0.0;
		}
		stone *= mix((0.78 + rough * 0.45) * light * firing, mean, bare);
		// Never lighter than its stone, which carries the shade of the corner it stands in, and darker still beneath, where the
		// light off the meadow drew an orange line under a wall's coping.
		stone = mix(stone, roof ? stone * 0.5 : min(stone, mortar_colour * (0.6 - 0.3 * beneath)), bed * (1.0 - bare));
	} else {
		stone *= mean;
	}
#endif
	// What shows of a side the next stone hides is the joint between them: lit as a side, it was a pale slit. Short of
	// the edge, past which MSAA extrapolates a face into the side beside it.
	if (drawn < 0.0 && size.z < 0.95 * widest && (size.y > size.x ? drawn != TOP || NORMAL.y < 0.0 : drawn == COURSED)) {
		stone *= 1.0 - 0.45 * bare;
	}
	if (roof) {
		LIGHT_VERTEX += (VIEW_MATRIX * vec4(sun_toward * ROOF_PULL, 0.0)).xyz;
	}
	NORMAL = face;
	ALBEDO = SCULPTED ? SCULPTURE : stone;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	EMISSION = ALBEDO * given;
	TAKE_ROOM(sky);
}
