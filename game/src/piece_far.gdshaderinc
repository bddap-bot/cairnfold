// Every masonry piece past the near distance: a box whose joints, edges and grain are drawn on it. Each value carried to
// the fragment, and each read of the room field, costs the Quest 2 for every far piece ("Far masonry", docs/design.md),
// so where a fragment lies on its piece rides in NORMAL, which every lit shader carries and this one lights without.
#include "res://src/sculpture.gdshaderinc"
#include "res://src/ground.gdshaderinc"
#include "res://src/bounce.gdshaderinc"
#include "res://src/piece.gdshaderinc"
#include "res://src/detail.gdshaderinc"

// Palette.code's Element values.
const float ELEMENT_STONE = 1.0;
const float ELEMENT_ROOF = 2.0;
// Half the joint round a piece, in shares of its half length, height and depth; a tile's, whose height is its thickness.
const vec3 JOINT = vec3(0.05, 0.1, 0.05);
const vec3 TILE_JOINT = vec3(0.12, 0.0, 0.0);
// The mean over a face of what is drawn on it.
const float STONE_MEAN = 0.95;
const float TILE_MEAN = 0.85;
#ifndef PLAIN
// Metres from the eye past which a piece is one plain shade, as PLAIN draws it at any distance: the length of the drawing
// in the shader costs the Quest 2 even where it is branched past.
uniform float drawn_m;
#endif
global uniform float window_night;
// WallLayout.GLASS.
uniform vec3 glass_colour;
varying vec3 given;
varying vec3 world_pos;
varying vec3 world_nrm;
#include "res://src/interior.gdshaderinc"

float mean_shade(float drawn) {
	return drawn > 1.5 ? TILE_MEAN : drawn > 0.5 ? STONE_MEAN : 1.0;
}

void vertex() {
	float element;
	float middle;
	// How the fragment draws the piece: 0 bare, 1 as a stone in its joints, n + 1 as a row of n tiles.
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
	if (piece_cut(piece, CAMERA_POSITION_WORLD) || piece_near_only(INSTANCE_CUSTOM.x)) {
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
		drawn = roof ? drawn + 1.0 : abs(element - ELEMENT_STONE) < 0.5 && COLOR.a > 0.5 ? 1.0 : 0.0;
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
		COLOR = vec4(COLOR.rgb * occlusion * mean_shade(drawn), light.a);
#else
		COLOR = vec4(COLOR.rgb * occlusion, light.a + 2.0 * drawn);
		NORMAL = corner;
#endif
		VERTEX = (VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	// Each face shades flat: Meshes.plain_box shares its corners, whose averaged normals ran its light dark to light
	// across each face, a stripe along a far row of tiles.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec3 stone = COLOR.rgb;
	// MSAA extrapolates past the triangle, as in stone.gdshaderinc.
#ifdef PLAIN
	float sky = clamp(COLOR.a, 0.0, 1.0);
#else
	float drawn = floor((COLOR.a + 0.5) * 0.5);
	float sky = clamp(COLOR.a - 2.0 * drawn, 0.0, 1.0);
	float bare = smoothstep(drawn_m * 0.6, drawn_m, length(VERTEX));
	float mean = mean_shade(drawn);
	float shade = mean;
	if (drawn > 0.5 && bare < 1.0) {
		// NORMAL is the box's corner, whose direction alone survives; on a face its largest part is that face's own 1.
		vec3 size = abs(NORMAL);
		float widest = max(size.x, max(size.y, size.z));
		vec3 at = NORMAL / widest;
		vec3 grain = vec3(at.x + at.z, at.y - at.z * 0.7, 0.0);
		float rough = texture(detail, grain.xy * vec2(0.36, 0.2) + stone.rg * 7.0).r;
		vec3 across = fwidth(at);
		vec3 joint = JOINT;
		float light = 1.0;
		if (drawn > 1.5) {
			float tiles = drawn - 1.0;
			float along = (at.x * 0.5 + 0.5) * tiles;
			at.x = fract(along) * 2.0 - 1.0;
			across.x *= tiles;
			joint = TILE_JOINT;
			// Each tile its own shade, by the strip's colour in whole steps, which no interpolation splits.
			light = 0.9 + 0.36 * (fract(sin(floor(along) * 12.9898 + floor(stone.g * 255.0 + 0.5) * 3.06) * 43758.5453) - 0.4);
			// Dark where the row above laps it; a lone piece is a ridge's cap, which nothing laps.
			light *= tiles > 1.5 ? mix(0.62, 1.08, smoothstep(0.1, 0.45, at.z)) : 1.0;
		} else {
			// Its arris catches the sky above and turns under below, but on an arch's stones, whose y runs through the wall.
			float turned = smoothstep(1.0 - joint.y * 4.0, 1.0 - joint.y, abs(at.y)) * step(size.y, 0.999 * widest);
			light = 1.0 + (at.y > 0.0 ? 0.16 : -0.22) * turned;
		}
		// A joint thinner than a pixel is as faint as its share of it, so a far wall neither sparkles nor darkens.
		vec3 seen = max(max(joint, across), vec3(1e-4));
		vec3 gap = (1.0 - clamp((1.0 - abs(at)) / seen, 0.0, 1.0)) * joint / seen * step(size, vec3(0.999 * widest));
		shade = mix((0.78 + rough * 0.45) * light * (1.0 - 0.5 * max(gap.x, max(gap.y, gap.z))), mean, bare);
	}
	stone *= shade;
#endif
	NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
	ALBEDO = SCULPTED ? SCULPTURE : stone;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	EMISSION = ALBEDO * given;
	TAKE_ROOM(sky);
}
