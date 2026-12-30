// Sun and moon reach a room only through its openings (Interior), so no shadow-map gap, nor a ladder step drawing no
// sun shadow, lets light in elsewhere. ROOMLESS, as the ladder's last rungs draw (Interior.lit), lets it in everywhere: a
// branch would cost a Quest 2 as much as the rooms. Include after bounce.gdshaderinc. ROOM_HERE goes after vertex()'s
// last write to world_pos and world_nrm, TAKE_ROOM(sky) after fragment()'s EMISSION; each is several statements, so
// brace it.
// room_field filtered: x metres inside the walls' centre line, y floor, z ceiling; room_nearest the same unfiltered,
// alpha the room_data row, its fraction > 0 across an opening.
global uniform sampler2D room_field : filter_linear, repeat_disable;
global uniform sampler2D room_nearest : filter_nearest, repeat_disable;
// Interior.moves, nearest.
global uniform sampler2D room_moves : filter_nearest, repeat_disable;
global uniform sampler2D room_data : filter_nearest, repeat_disable;
global uniform vec3 sky_zenith;
global uniform vec3 sky_horizon;
global uniform float sky_ambient;

// Metres along the normal for the inside test; a stone's lumps stand well within the half-thickness either side.
const float ROOM_NUDGE = 0.05;
// Metres an opening's edge fades over, so a patch of sun on the floor does not alias.
const float ROOM_EDGE = 0.02;
// Texels per opening in a room_data row, after the row's count texel (Interior.OPENING).
const int OPENING = 4;
// The room_data row no room uses (Interior.NO_ROOM).
const int NO_ROOM = 0;
// Interior.READ_UNDER.
const float ROOM_UNDER = 1.5;
// Under any height: `a` of a move out of the room.
const float ROOM_FAR = 1000.0;
// Such a move is some two metres long, so a face looks out from three tenths of its normal along it: less, and the sides
// of a gable's cap stones light up at their outer edge; more, and a wall's rounded corners darken from outside.
const float ROOM_LOOKS_OUT = 0.65;
// Such a move turned back, to Interior.CLEAR_IN from CLEAR_OUT, for a read that starts a wall's half-thickness out.
const float ROOM_BACK = -0.6;
// Such a move's length squared where it starts at most half a metre past the centre line, as the wall's own stones do.
const float ROOM_IN_WALL = 4.0;

// Godot scales ambient light by AO and the sun by mix(1, AO, AO_LIGHT_AFFECT), unclamped, so an affect over 1 takes the
// sun below the sky's share: any pair of shares fits. AO stays this far under 1 where the sun is shut out, for the affect
// to stay within half precision.
const float ROOM_SKY_MAX = 0.98;

#ifdef ROOMLESS
const float room_in = 0.0;
#define ROOM_HERE
#define TAKE_ROOM(sky) AO = sky; AO_LIGHT_AFFECT = 0.0
#else
// room_in is 1 where the vertex lies in its room, so only a triangle across the walls' centre line (0 < room_in < 1)
// asks again per fragment.
varying flat int room_row;
varying float room_in;
#define ROOM_HERE vec2 room_here = room_of(world_pos, world_nrm); room_row = int(room_here.x + 0.5); room_in = room_here.y
#define SHARE_ROOM(sky, most) float sun_share = interior_light(world_pos, world_nrm, room_row, room_in); AO = min(sky, most); AO_LIGHT_AFFECT = (1.0 - sun_share) / max(1.0 - AO, 1e-3)
#ifdef CEILING
// Godot lights a face by the sky it looks at, down at the ground's colour; a ceiling sees its room's lit floor and walls.
// Only what ceilings are drawn with pays for it: on every stone and wall it cost a Quest 2 10 ms at the ladder's top
// beside a plastered wall.
#define TAKE_ROOM(sky) SHARE_ROOM(sky, sun_share); EMISSION += ALBEDO * (sky - AO) * sky_ambient * sky_horizon
#else
#define TAKE_ROOM(sky) SHARE_ROOM(sky, mix(ROOM_SKY_MAX, 1.0, sun_share))
#endif
#endif

vec2 room_uv(vec2 xz) {
	return (xz - bounce_grid.x) / bounce_grid.y;
}

int room_row_at(vec3 p) {
	return int(textureLod(room_nearest, room_uv(p.xz), 0.0).a + 0.5);
}

vec4 room_at(vec2 xz) {
	return textureLod(room_field, room_uv(xz), 0.0);
}

bool room_spans(vec4 room, float y) {
	return room.x > 0.0 && y > room.y && y < room.z;
}

bool room_holds(vec3 p, vec3 n) {
	vec3 q = p + n * ROOM_NUDGE;
	return room_spans(room_at(q.xz), q.y);
}

bool within_walls(vec2 xz) {
	return room_at(xz).x > 0.0;
}

// `q`, read by a face looking along `n`, moved clear of the walls, unless its stone stands over the room's ceiling at
// height `foot`. Interior bakes the moves, as a Quest 2 pays in every stone's vertices for the branches that would find
// them, those that never run too. In the wall's outer half only a face looking out moves out; the wall's other faces
// there, which show through gaps to the room, turn back into it, as a face toward the wall from just before it does.
vec3 room_read(vec3 q, vec3 n, float foot) {
#ifdef ROOMLESS
	return q;
#else
	vec4 to = textureLod(room_moves, room_uv(q.xz), 0.0);
	bool outer = to.a < -ROOM_FAR;
	bool looks_out = outer && dot(n.xz, to.rg) >= ROOM_LOOKS_OUT;
	bool held = to.b > to.a && foot < to.b && !looks_out && (!outer || dot(to.rg, to.rg) > ROOM_IN_WALL);
	vec2 by = looks_out ? to.rg : held ? to.rg * (outer ? ROOM_BACK : 1.0) : vec2(0.0);
	return vec3(q.x + by.x, held && !outer ? max(min(q.y, to.b - ROOM_UNDER), to.a) : q.y, q.z + by.y);
#endif
}

// room_row and room_in in one read, each its own costing a Quest 2 more. The filtered row is whole wherever its texels
// are one room's, which they are inside a room, the one place it is asked for.
vec2 room_of(vec3 p, vec3 n) {
	vec3 q = p + n * ROOM_NUDGE;
	vec4 room = room_at(q.xz);
	return vec2(room.a, room_spans(room, q.y) ? 1.0 : 0.0);
}

// Signed distance to the opening's outline, negative inside; `at` in metres across from its middle and up from its
// sill; `round` rounds the top corners, -`round` all four.
float opening_edge(vec2 at, float half_width, float tall, float round) {
	float top = abs(round);
	float bottom = round < 0.0 ? top : 0.0;
	float x = abs(at.x);
	float edge = max(x - half_width, max(-at.y, at.y - tall));
	vec2 upper = vec2(x - (half_width - top), at.y - (tall - top));
	if (upper.x > 0.0 && upper.y > 0.0) {
		edge = length(upper) - top;
	}
	vec2 lower = vec2(x - (half_width - bottom), bottom - at.y);
	if (lower.x > 0.0 && lower.y > 0.0) {
		edge = length(lower) - bottom;
	}
	return edge;
}

// 1 outside every room; inside, the share the openings toward the light leave open (as Interior.crossing).
float interior_light(vec3 p, vec3 n, int vertex_row, float vertex_in) {
	int row = vertex_row;
	if (vertex_in < 0.001) {
		return 1.0;
	}
	if (vertex_in < 0.999) {
		row = room_row_at(p);
		if (row == NO_ROOM || !room_holds(p, n)) {
			return 1.0;
		}
	}
	vec4 counts = texelFetch(room_data, ivec2(0, row), 0);
	int first = 1;
	int openings = int(counts.x);
	float lit = 0.0;
	for (int i = 0; i < openings; i++) {
		int texel = first + OPENING * i;
		vec4 plane = texelFetch(room_data, ivec2(texel + 2, row), 0);
		if (p.x * plane.x + p.z * plane.y > plane.z) {
			continue;
		}
		vec4 across = texelFetch(room_data, ivec2(texel, row), 0);
		vec4 up = texelFetch(room_data, ivec2(texel + 1, row), 0);
		vec4 size = texelFetch(room_data, ivec2(texel + 3, row), 0);
		vec2 at = vec2(dot(p, across.xyz) + across.w, dot(p, up.xyz) + up.w);
		lit = max(lit, clamp(0.5 - opening_edge(at, plane.w, size.x, size.y) / ROOM_EDGE, 0.0, 1.0));
	}
	return lit;
}
