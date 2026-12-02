class_name BogWorld
extends RefCounted

const WIDTH := 24
const HEIGHT := 16
const NO_CELL := Vector2i(-1, -1)
const TICK_SECONDS := 0.04
const FLOW_RATE := 0.22
const MIN_FLOW := 0.0005
const SOURCE_DEPTH := 1.8
const DRAIN_PER_TICK := 0.05
const FLOOD_DEPTH := 0.2

const ELEVATION: Array[float] = [2.5, 99.0, 0.0, 0.35]

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.LEFT,
	Vector2i.DOWN,
	Vector2i.UP
]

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
var water := PackedFloat32Array()
var outgoing_flow := PackedFloat32Array()

func _init() -> void:
	var count := WIDTH * HEIGHT
	ground.resize(count)
	fixtures.resize(count)
	vines.resize(count)
	water.resize(count)
	outgoing_flow.resize(count * DIRECTIONS.size())
	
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
	
	for i in range(count):
		if fixtures[i] == Fixture.RESERVOIR:
			water[i] = SOURCE_DEPTH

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
			if tile_ground != Ground.BED or not bare:
				return "Plant on an empty bed tile!"
			return "" if water[i] < FLOOD_DEPTH else "Drain this bed before planting, man!"
		Tool.BOOM:
			return "" if tile_ground == Ground.CHANNEL and bare else "Boom booms need an empty channel!"
		Tool.ERASE:
			if not bare:
				return ""
			if tile_ground == Ground.CHANNEL:
				return "" if water[i] <= 0.02 else "Cannot fill a wet channel!!!"
			return "Nothing to erase here!"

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
 
func blocks_water(i: int) -> bool:
	return ground[i] == Ground.LEVEE or fixtures[i] == Fixture.GATE_CLOSED

func head_at(i: int) -> float:
	return ELEVATION[ground[i]] + water[i]

func is_flooded(i: int) -> bool:
	return water[i] >= FLOOD_DEPTH

func step_water() -> void:
	var count := WIDTH * HEIGHT
	var delta := PackedFloat32Array()
	delta.resize(count)
	outgoing_flow.fill(0.0)
	
	var targets: Array[int] = []
	var amounts: Array[float] = []
	var dir_indices: Array[int] = []
	
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var cell := Vector2i(x, y)
			var i := index_of(cell)
			if water[i] <= MIN_FLOW or blocks_water(i):
				continue
			
			var my_head := head_at(i)
			targets.clear()
			amounts.clear()
			dir_indices.clear()
			var total := 0.0
			
			for d_idx in range(DIRECTIONS.size()):
				var neighbor := cell + DIRECTIONS[d_idx]
				if not in_bounds(neighbor):
					continue
				
				var j := index_of(neighbor)
				if blocks_water(j):
					continue
				
				var difference := my_head - head_at(j)
				if difference <= MIN_FLOW:
					continue
				
				var flow := difference * FLOW_RATE
				targets.append(j)
				amounts.append(flow)
				dir_indices.append(d_idx)
				total += flow
			
			if total <= 0.0:
				continue
			
			var scale := 1.0 if total <= water[i] else water[i] / total
			for k in range(targets.size()):
				var moved := amounts[k] * scale
				delta[i] -= moved
				delta[targets[k]] += moved
				outgoing_flow[i * DIRECTIONS.size() + dir_indices[k]] = moved
	
	for i in range(count):
		water[i] = maxf(0.0, water[i] + delta[i])
		if fixtures[i] == Fixture.RESERVOIR:
			water[i] = maxf(water[i], SOURCE_DEPTH)
		elif fixtures[i] == Fixture.DRAIN:
			water[i] = maxf(0.0, water[i] - DRAIN_PER_TICK)
				
