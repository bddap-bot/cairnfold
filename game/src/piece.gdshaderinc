// A piece's INSTANCE_CUSTOM: occlusion, material code, end turns, or on a far row of tiles how many it draws.
#include "res://src/carried.gdshaderinc"

// piece_range: eye distances [x, y) an instance draws (Masonry._ranges); the rest collapse to a point.
instance uniform vec2 piece_range = vec2(0.0, 1e30);

bool piece_cut(mat4 piece, vec3 eye) {
	float d = distance(piece[3].xyz, eye);
	return d < piece_range.x || d >= piece_range.y;
}

// Masonry.NEAR_ONLY and FAR_ONLY ride on a piece's occlusion: a far row of tiles stands in for its tiles.
bool piece_near_only(float tag) {
	return tag >= 2.0 && tag < 4.0;
}

bool piece_far_only(float tag) {
	return tag >= 4.0;
}

float piece_occlusion(float tag) {
	return tag - (tag >= 4.0 ? 4.0 : tag >= 2.0 ? 2.0 : 0.0);
}

// Turned with the piece but not stretched with it: a wall's mortar, metres long and a hand deep, else looks along the wall
// for its light, and a thin tile under its neighbours, and both find the dark inside. A normal's true transform would tip
// a far box's, each corner's the mean of three faces, onto the thinnest axis: a flat cap's straight up, off the light beside it.
vec3 piece_normal(mat4 piece, vec3 n) {
	return normalize(mat3(piece) * (n * inversesqrt(vec3(dot(piece[0].xyz, piece[0].xyz), dot(piece[1].xyz, piece[1].xyz), dot(piece[2].xyz, piece[2].xyz)))));
}
