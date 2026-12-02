class_name BogWorld
extends RefCounted

const WIDTH := 24
const HEIGHT := 16
const NO_CELL := Vector2i(-1, -1)

enum Ground { SOIL, LEVEE, CHANNEL, BED }
enum Fixture { NONE, RESERVOIR, DRAIN, GATE_CLOSED, GATE_OPEN, COLLECTOR, BOOM }
enum Vine { NONE, YOUNG, RIPE }
enum Tool { INSPECT, DIG, GATE, PLANT, BOOM, ERASE }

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

func tool_error(tool: int, cell: Vector2i) -> String:
	if not in_bounds(cell):
		return "Youre outside the board."
	if tool == Tool.INSPECT:
		return ""
	
	var i := index_of(cell)
	var tile_ground := ground[i]
	var fixture := fixtures[i]
	var bare := fixture == Fixture.NONE and vines[i] == Vine.NONE
	
	if tile_ground == Ground.LEVEE:
		return "Levees are fixed."
	
	match fixture:
		Fixture.RESERVOIR, Fixture.DRAIN, Fixture.COLLECTOR:
			return "That fixtures fixed!"
	
	match tool:
		Tool.DIG:
			return "" if tile_ground == Ground.SOIL and bare else "Digging needs bare soil, bud."
		Tool.GATE:
			if fixture == Fixture.GATE_CLOSED or fixture == Fixture.GATE_OPEN:
				return ""
			return "" if tile_ground == Ground.CHANNEL and bare else "Gates need an empty channel!"
		Tool.PLANT:
			return "" if tile_ground == Ground.BED and bare else "Plant on an empty bed tile, man."
		Tool.BOOM:
			return "" if tile_ground == Ground.CHANNEL and bare else "Boom booms need an empty channel!"
		Tool.ERASE:
			if not bare or tile_ground == Ground.CHANNEL:
				return ""
			return "...Theres nothing to erase here?"
	
	return "Unknown tool."

func apply_tool(tool: int, cell: Vector2i) -> String:
	var reason := tool_error(tool, cell)
	if not reason.is_empty():
		return reason
	
	var i := index_of(cell)
	match tool:
		Tool.DIG:
			ground[i] = Ground.CHANNEL
		Tool.GATE:
			if fixtures[i] == Fixture.GATE_CLOSED:
				fixtures[i] = Fixture.GATE_OPEN
			else:
				fixtures[i] = Fixture.GATE_CLOSED
		Tool.PLANT:
			vines[i] = Vine.YOUNG
		Tool.BOOM:
			fixtures[i] = Fixture.BOOM
		Tool.ERASE:
			if fixtures[i] != Fixture.NONE:
				fixtures[i] = Fixture.NONE
			elif vines[i] != Vine.NONE:
				vines[i] = Vine.NONE
			else:
				ground[i] = Ground.SOIL
	
	return ""
 
