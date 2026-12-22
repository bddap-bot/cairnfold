// Every masonry piece past the near distance: a stone, tile or beam is a few pixels wide there, so its detail and moss
// average to the colour they scale (0.78 + 0.45 x its mean of 0.5) and its light varies too little across it to read
// per pixel. Only what costs nothing per fragment is kept: each value carried to the fragment, and each read of the room
// field, costs the Quest 2 for every far piece ("Far masonry", docs/design.md).
#include "res://src/sculpture.gdshaderinc"
#include "res://src/ground.gdshaderinc"
#include "res://src/bounce.gdshaderinc"
#include "res://src/piece.gdshaderinc"

// Palette.code's Element value for roof covering.
const float ELEMENT_ROOF = 2.0;
global uniform float window_night;
// WallLayout.GLASS.
uniform vec3 glass_colour;
varying float occlusion;
varying vec4 given;
varying vec3 world_pos;
varying vec3 world_nrm;
#include "res://src/interior.gdshaderinc"

void vertex() {
	mat4 piece = PIECE_MATRIX;
	if (piece_cut(piece, CAMERA_POSITION_WORLD) || piece_near_only(PIECE_CUSTOM.x)) {
		VERTEX = vec3(0.0);
	} else {
		world_pos = laid_point((piece * vec4(VERTEX, 1.0)).xyz);
		world_nrm = laid_dir(normalize(mat3(piece) * NORMAL));
		occlusion = piece_occlusion(PIECE_CUSTOM.x);
		ROOM_HERE;
		float ground = ground_at(world_pos.xz);
		vec3 q = abs(PIECE_CUSTOM.y - ELEMENT_ROOF) < 0.5 ? read_over_cover(world_pos, world_nrm) : read_over(world_pos, world_nrm);
		given = given_read(volume_coord(room_read(room_row, q, world_nrm, laid_point(piece[3].xyz), 0.0), ground), lamp_over(world_pos, world_nrm, ground));
		// Glass (Stones.glazed): its colour is its night glow, which rides in the light so no value more reaches the fragment.
		if (COLOR.a < 0.5) {
			given.rgb += COLOR.rgb * window_night / max(glass_colour, vec3(0.004));
			COLOR.rgb = glass_colour;
		}
#ifdef BAKED
		VERTEX = world_pos;
		NORMAL = world_nrm;
#endif
	}
}

void fragment() {
	// Each face shades flat: Meshes.plain_box shares its corners, whose averaged normals ran its light dark to light
	// across each face, a stripe along a far row of tiles.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
	ALBEDO = SCULPTED ? SCULPTURE : COLOR.rgb * occlusion;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	EMISSION = ALBEDO * given.rgb;
	// Extrapolated past the triangle by MSAA, as in stone.gdshaderinc.
	TAKE_ROOM(clamp(given.a, 0.0, 1.0));
}
