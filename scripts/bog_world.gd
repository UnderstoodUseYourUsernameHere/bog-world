class_name BogWorld
extends RefCounted

const WIDTH := 24
const HEIGHT := 16
const NO_CELL := Vector2i(-1, -1)

enum Ground { SOIL, LEVEE, CHANNEL, BED }
enum Fixture { NONE, RESERVOIR, DRAIN, GATE_CLOSED, GATE_OPEN, COLLECTOR }
enum Vine { NONE, YOUNG, RIPE }

const LEGEND := {
	".": [Ground.SOIL,     Fixture.NONE,        Vine.NONE],
	"#": [Ground.LEVEE,    Fixture.NONE,        Vine.NONE],
	"~": [Ground.CHANNEL,  Fixture.NONE,        Vine.NONE],
	"b": [Ground.BED,      Fixture.NONE,        Vine.NONE],
	"r": [Ground.BED,      Fixture.NONE,        Vine.RIPE],
	"y": [Ground.BED,      Fixture.NONE,        Vine.YOUNG],
	"R": [Ground.CHANNEL,  Fixture.RESERVOIR,   Vine.NONE],
	"D": [Ground.CHANNEL,  Fixture.DRAIN,       Vine.NONE],
	"G": [Ground.CHANNEL,  Fixture.GATE_CLOSED, Vine.NONE],
	"g": [Ground.CHANNEL,  Fixture.GATE_OPEN,   Vine.NONE],
	"H": [Ground.CHANNEL,  Fixture.COLLECTOR,   Vine.NONE]
}

const LAYOUT: Array[String] = [
	"########################",
	"#......................#",
	"#.....########.........#",
	"#.....#brrrrb#.........#",
	"#..~~~Gbbbbbbg~~~~.....#",
	"#..~..#brrrrb#...~.....#",
	"#..~..########...~.....#",
	"#.R~.............~~~~~D#",
	"#..~.............~.~##~#",
	"#..~..########...~.~H~~#",
	"#..~..#byyyyb#...~.....#",
	"#..~~~GbbbbbbG~~~~.....#",
	"#.....#byyyyb#.........#",
	"#.....########.........#",
	"#......................#",
	"########################",
]

var ground := PackedByteArray()
var fixtures := PackedByteArray()
var vines := PackedByteArray()

func _init() -> void:
	var count := WIDTH * HEIGHT
	ground.resize(count)
	fixtures.resize(count)
	vines.resize(count)
	
	assert(LAYOUT.size() == HEIGHT, "Wrong number of map rows.")
	for y in range(HEIGHT):
		var row := LAYOUT[y]
		assert(row.length() == WIDTH, "Wrong width on map row %d!" % y)
		
		for x in range(WIDTH):
			var glyph := row.substr(x, 1)
			assert(LEGEND.has(glyph), "Unknown map symbol '%s' at (%d, %d)." % [glyph, x, y])
			var tile: Array = LEGEND[glyph]
			var i := index_of(Vector2i(x, y))
			ground[i] = int(tile[0])
			fixtures[i] = int(tile[1])
			vines[i] = int(tile[2])

static func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT

static func index_of(cell: Vector2i) -> int:
	assert(in_bounds(cell), "Invalid cell: %s" % [cell])
	return cell.y * WIDTH + cell.x
