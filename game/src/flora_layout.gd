class_name FloraLayout
extends RefCounted

## Dim enough that full sun leaves them coloured.
const FLOWER_COLORS := [
	Color(0.86, 0.84, 0.78), Color(0.88, 0.62, 0.10), Color(0.80, 0.26, 0.16),
	Color(0.80, 0.36, 0.50), Color(0.46, 0.30, 0.72), Color(0.22, 0.36, 0.78),
]
## Metres across a drift of one colour: near ones read as flowers, far ones as colour lying on the land.
const FLOWER_CLUMP := 5.0
const FLOWER_GATHER := 0.48
const BLOBS := 8
## Metres across the ground one tussock gathers its clumps from, and how near its middle it draws them.
const GRASS_CLUMP := 1.7
const GRASS_GATHER := 0.3
const CLUMP_LEAN := 0.5
const GREENS := [Color(0.16, 0.34, 0.08), Color(0.21, 0.39, 0.08), Color(0.12, 0.30, 0.11), Color(0.27, 0.42, 0.08)]

static var _patches := _noise(9, 0.06)
## Whole swathes of the valley, lush in one and bleached in the next.
static var _fields := _noise(31, 0.016)
static var _beds := _noise(17, 0.08)


static func _noise(seed: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = frequency
	return n


static func dryness(p: Vector3) -> float:
	return clampf(0.42 + _patches.get_noise_2d(p.x, p.z) * 0.9 + _fields.get_noise_2d(p.x, p.z) * 1.1, 0.0, 1.0)


static func flower_color(p: Vector3) -> Color:
	var k := int(clump_trait(clump(p, FLOWER_CLUMP), Trait.COLOUR, FLOWER_CLUMP) * FLOWER_COLORS.size())
	return FLOWER_COLORS[mini(k, FLOWER_COLORS.size() - 1)]


## Drawn in toward the middle of its drift or tussock, `size` across, to `share` of how far out it lay, so open sward
## lies between one and the next.
static func gathered(p: Vector3, size: float, share: float, height: Callable) -> Vector3:
	var middle := clump(p, size)
	var x := lerpf(middle.x, p.x, share)
	var z := lerpf(middle.z, p.z, share)
	return Vector3(x, height.call(x, z) - SINK, z)


## A flower blooms while this is under the season's share in bloom (plant.gdshaderinc reads it per instance).
static func bloom_rank(p: Vector3) -> float:
	return hashed(floori(p.x * 64.0), floori(p.z * 64.0), Trait.BLOOM)


## Higher-ranked clumps thin out nearer the eye (grass.gdshader reads it per instance).
static func thin_rank(p: Vector3) -> float:
	return hashed(floori(p.x * 64.0), floori(p.z * 64.0), Trait.THIN)


static func flowery(p: Vector3) -> bool:
	return _beds.get_noise_2d(p.z * 1.9, p.x * 1.9) >= 0.05


enum Trait { X, Z, HEIGHT, FACING, TINT, COLOUR, BLOOM, THIN }


static func clump(p: Vector3, size: float) -> Vector3:
	var ci := floori(p.x / size)
	var cj := floori(p.z / size)
	var best := Vector3.ZERO
	var best_d := INF
	for j in range(cj - 1, cj + 2):
		for i in range(ci - 1, ci + 2):
			var c := Vector3((i + hashed(i, j, Trait.X)) * size, 0.0, (j + hashed(i, j, Trait.Z)) * size)
			var d := Vector2(p.x - c.x, p.z - c.z).length_squared()
			if d < best_d:
				best_d = d
				best = c
	return best


## `size` must be the one `centre` came from.
static func clump_trait(centre: Vector3, t: Trait, size: float) -> float:
	return hashed(floori(centre.x / size), floori(centre.z / size), t)


static func hashed(i: int, j: int, k: int) -> float:
	return fposmod(sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453, 1.0)


static func grass(p: Vector3, c: Vector3, rng: RandomNumberGenerator) -> Transform3D:
	var s := rng.randf_range(0.8, 1.15)
	var h := s * lerpf(0.6, 1.2, clump_trait(c, Trait.HEIGHT, GRASS_CLUMP)) * rng.randf_range(0.9, 1.1)
	var basis := Basis(Vector3.UP, clump_trait(c, Trait.FACING, GRASS_CLUMP) * TAU + rng.randf_range(-0.7, 0.7)).scaled(Vector3(s, h, s))
	basis.y += Vector3(p.x - c.x, 0.0, p.z - c.z) * (CLUMP_LEAN * h / GRASS_CLUMP)
	return Transform3D(basis, p)


static func flower(p: Vector3, rng: RandomNumberGenerator) -> Transform3D:
	var s := rng.randf_range(0.7, 1.4)
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p)


## Metres.
const SINK := 0.02


static func brush(center: Vector3, radius: float, count: int, rng: RandomNumberGenerator, ground: Callable) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in count:
		var r := sqrt(rng.randf()) * radius
		var a := rng.randf() * TAU
		var x := center.x + cos(a) * r
		var z := center.z + sin(a) * r
		var spot := Vector3(x, 0, z)
		# Read at the stored single-precision spot, as the ghost reads it.
		spot.y = ground.call(spot.x, spot.z) - SINK
		out.append(spot)
	return out


## Every species has BLOBS blobs, so a tree changes species in the slots it holds.
enum Species { OAK, FIR, POPLAR, BIRCH, CHERRY }
## Metres across a grove of one kind of tree, and the kinds the meadow grows, by their share of groves.
const GROVE := 17.0
const GROVES: Array[Species] = [Species.OAK, Species.OAK, Species.BIRCH, Species.OAK, Species.FIR, Species.POPLAR, Species.OAK, Species.CHERRY]


static func grove(p: Vector3) -> Species:
	return GROVES[mini(int(clump_trait(clump(p, GROVE), Trait.TINT, GROVE) * GROVES.size()), GROVES.size() - 1)]


## Scale range: below it a crown sinks into the grass, past it a crown roofs over a house.
const SCALES := Vector2(0.4, 3.0)
const BARK := {Species.OAK: Color(0.24, 0.16, 0.10), Species.FIR: Color(0.21, 0.14, 0.10), Species.POPLAR: Color(0.29, 0.25, 0.18), Species.BIRCH: Color(0.70, 0.68, 0.62), Species.CHERRY: Color(0.20, 0.13, 0.11)}
## How far a bare tree's boughs reach out from its trunk, in trunk heights, carried in its bark colour's alpha: as wide
## as its crown, and none on a fir, which keeps its needles.
const BOUGH_SPREAD := {Species.OAK: 0.5, Species.FIR: 0.0, Species.POPLAR: 0.13, Species.BIRCH: 0.28, Species.CHERRY: 0.75}
## A foliage blob's colour alpha: SHED on a broadleaf, whose leaves fall for the winter, KEPT on a fir or a bush.
const SHED := 0.0
const KEPT := 1.0
const LEAVES := {Species.FIR: Color(0.06, 0.19, 0.12), Species.POPLAR: Color(0.25, 0.42, 0.10), Species.BIRCH: Color(0.35, 0.52, 0.13), Species.CHERRY: Color(0.95, 0.66, 0.70)}


## How far a clump's tone moves its colour, a channel at a time: a leaf's shade is cool, a blossom's still pink.
const LEAF_TONE := Color(0.28, 0.21, 0.08)
const BLOSSOM_TONE := Color(0.08, 0.2, 0.16)


## {trunk: unit-height cylinder's transform, bark: Color (alpha the boughs' reach, BOUGH_SPREAD), blobs: [[Transform3D, Color (alpha SHED or KEPT)]]}.
static func tree(at: Vector3, seed: int, species := Species.OAK, scale := 1.0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var base := at - Vector3.UP * 0.2
	var blobs := []
	var h: float
	var girth := 1.0
	match species:
		Species.OAK:
			h = rng.randf_range(2.6, 4.8)
			var green: Color = GREENS[rng.randi() % GREENS.size()]
			var size := h * 0.62
			var crown := base + Vector3.UP * (h + size * 0.2)
			for b in BLOBS:
				# A head, a ring of boughs in leaf about it, and two low ones out on their own.
				var tier := 0 if b < 1 else 1 if b < 6 else 2
				var a: float = [0.0, (b - 1 + rng.randf_range(-0.3, 0.3)) * TAU / 5.0, rng.randf_range(0.0, 0.4) * TAU + (b - 6) * PI][tier]
				var off: Vector3 = Vector3(cos(a), 0.0, sin(a)) * size * [0.1, 0.66, 1.0][tier] * rng.randf_range(0.8, 1.2)
				off.y = size * ([0.62, 0.1, -0.3][tier] + rng.randf_range(-0.2, 0.2))
				var s: float = size * [0.66, 0.56, 0.38][tier] * rng.randf_range(0.85, 1.15)
				blobs.append(_blob(rng, Vector3(s, s * 0.82, s), crown + off, green))
		Species.FIR:
			h = rng.randf_range(4.5, 6.5)
			girth = 0.75
			for b in BLOBS:
				var t := b / float(BLOBS - 1)
				var r := h * lerpf(0.34, 0.06, t) * rng.randf_range(0.9, 1.1)
				var off := Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)) * r * 0.08
				blobs.append(_blob(rng, Vector3(r, r * 0.45 + h * 0.04, r), base + Vector3.UP * h * lerpf(0.42, 1.12, t) + off, LEAVES[species], KEPT))
		Species.POPLAR:
			h = rng.randf_range(5.0, 7.0)
			girth = 0.6
			for b in BLOBS:
				var t := b / float(BLOBS - 1)
				var r := h * 0.14 * (1.0 - absf(t - 0.4) * 0.7) * rng.randf_range(0.9, 1.1)
				var off := Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)) * r * 0.25
				blobs.append(_blob(rng, Vector3(r, r * 2.0, r), base + Vector3.UP * h * lerpf(0.35, 1.05, t) + off, LEAVES[species]))
		Species.BIRCH:
			h = rng.randf_range(4.0, 5.5)
			girth = 0.5
			for b in BLOBS:
				# Up the stem by turns, wide at the waist, the bark showing between.
				var t := b / float(BLOBS - 1)
				var a := b * 2.4 + rng.randf_range(-0.4, 0.4)
				var off := Vector3(cos(a), 0.0, sin(a)) * h * 0.2 * sin(PI * lerpf(0.35, 0.95, t))
				var s := h * lerpf(0.21, 0.13, t) * rng.randf_range(0.9, 1.1)
				blobs.append(_blob(rng, Vector3(s, s * 1.15, s), base + Vector3.UP * h * lerpf(0.58, 1.2, t) + off, LEAVES[species]))
		Species.CHERRY:
			h = rng.randf_range(2.6, 3.6)
			girth = 1.1
			var crown := base + Vector3.UP * h * 1.15
			for b in BLOBS:
				# A dome in three tiers: five low and wide, two over them, one on top.
				var tier := 0 if b < 5 else 1 if b < 7 else 2
				var a: float = (b + rng.randf_range(-0.25, 0.25)) * TAU / [5.0, 2.0, 1.0][tier]
				var off: Vector3 = Vector3(cos(a), 0.0, sin(a)) * h * [0.84, 0.44, 0.06][tier] * rng.randf_range(0.85, 1.1)
				off.y = h * ([0.0, 0.34, 0.56][tier] + rng.randf_range(-0.08, 0.08))
				var s: float = h * [0.45, 0.44, 0.38][tier] * rng.randf_range(0.9, 1.1)
				blobs.append(_blob(rng, Vector3(s, s * 0.75, s), crown + off, LEAVES[species]))
	var grown := Transform3D(Basis.from_scale(Vector3.ONE * scale), at * (1.0 - scale))
	var low: float = blobs.map(func(b: Array) -> float: return b[0].origin.y).min()
	var high: float = blobs.map(func(b: Array) -> float: return b[0].origin.y).max()
	for b in blobs:
		b[1] = _toned(b[1], lerpf(-0.9, 0.9, (b[0].origin.y - low) / (high - low)) + rng.randf_range(-0.35, 0.35), BLOSSOM_TONE if species == Species.CHERRY else LEAF_TONE)
		b[0] = grown * b[0]
	return {"trunk": grown * Transform3D(Basis().scaled(Vector3(girth, h, girth)), base + Vector3.UP * h * 0.5), "bark": Color(BARK[species], BOUGH_SPREAD[species]), "blobs": blobs}


static func _blob(rng: RandomNumberGenerator, scale: Vector3, at: Vector3, green: Color, leaves := SHED) -> Array:
	return [Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(scale), at), Color(green, leaves)]


## A crown's clumps stand apart in tone, the high ones light and warm and the low ones dark and cool.
static func _toned(green: Color, light: float, by: Color) -> Color:
	return Color(green.r * (1.0 + by.r * light), green.g * (1.0 + by.g * light), green.b * (1.0 + by.b * light), green.a)


static func bush(at: Vector3, rng: RandomNumberGenerator) -> Array:
	var s := rng.randf_range(0.4, 0.9)
	return [Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), at + Vector3.UP * 0.1), _toned(Color(GREENS[rng.randi() % GREENS.size()] * 0.95, KEPT), fposmod(s * 37.0, 2.0) - 1.0, LEAF_TONE)]
