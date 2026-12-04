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
const GROW_SECONDS := 25.0
const DROWN_SECONDS := 20.0
const BERRIES_PER_VINE := 4
const BERRY_STEP_TICKS := 4


const ELEVATION: Array[float] = [2.5, 99.0, 0.0, 0.35]

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.LEFT,
	Vector2i.DOWN,
	Vector2i.UP
]

const STARTING_CASH := 50
const BERRY_SALE_PRICE := 5 
const PUMP_UPGRADE_COST := 60
const HARVEST_QUOTA := 30
const SEASON_SECONDS := 300.0

enum Ground { SOIL, LEVEE, CHANNEL, BED }
enum Fixture { NONE, RESERVOIR, DRAIN, GATE_CLOSED, GATE_OPEN, COLLECTOR, BOOM }
enum Vine { NONE, YOUNG, RIPE }
enum Tool { INSPECT, DIG, GATE, PLANT, BOOM, ERASE, PUMP }
const BUILD_COSTS := {
	Tool.DIG: 2,
	Tool.GATE: 8,
	Tool.PLANT: 3,
	Tool.BOOM: 4,
}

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
var vine_age := PackedFloat32Array()
var submerged_time := PackedFloat32Array()
var berries: Array[Vector2i] = []
var berries_collected := 0
var berries_lost := 0
var berry_tick := 0
var money := STARTING_CASH
var pump_upgraded := false

func _init() -> void:
	var count := WIDTH * HEIGHT
	ground.resize(count)
	fixtures.resize(count)
	vines.resize(count)
	water.resize(count)
	outgoing_flow.resize(count * DIRECTIONS.size())
	vine_age.resize(count)
	submerged_time.resize(count)
	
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

func _placement_error(tool: int, cell: Vector2i) -> String:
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
		Tool.PUMP:
			return "" if tile_ground == Ground.BED else "Click a bed tile to pump that bed DRY!"

	return "Unknown tool."

func apply_tool(tool: int, cell: Vector2i) -> String:
	var reason := tool_error(tool, cell)
	if not reason.is_empty():
		return reason
	
	var price := tool_price(tool, cell)
	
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
			vine_age[i] = 0.0
			submerged_time[i] = 0.0
		Tool.BOOM:
			fixtures[i] = Fixture.BOOM
		Tool.ERASE:
			if fixtures[i] != Fixture.NONE:
				fixtures[i] = Fixture.NONE
			elif vines[i] != Vine.NONE:
				vines[i] = Vine.NONE
				vine_age[i] = 0.0
				submerged_time[i] = 0.0
			else:
				ground[i] = Ground.SOIL
		Tool.PUMP:
			pump_bed(cell)
	
	money -= price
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
				

func pump_bed(start: Vector2i) -> void:
	var queue: Array[Vector2i] = [start]
	var visited := {start: true}
	var cursor := 0
	
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		
		water[index_of(cell)] = 0.0
		
		for direction in DIRECTIONS:
			var neighbor := cell + direction
			if not in_bounds(neighbor):
				continue
			
			var neighbor_i := index_of(neighbor)
			
			if ground[neighbor_i] == Ground.BED:
				if not visited.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)
			
			elif pump_upgraded and fixtures[neighbor_i] == Fixture.GATE_OPEN:
				fixtures[neighbor_i] = Fixture.GATE_CLOSED
func step_crops() -> void:
	for i in range(WIDTH * HEIGHT):
		if vines[i] == Vine.NONE:
			continue
		
		if vines[i] == Vine.YOUNG:
			if is_flooded(i):
				submerged_time[i] += TICK_SECONDS
				if submerged_time[i] >= DROWN_SECONDS:
					vines[i] = Vine.NONE
					vine_age[i] = 0.0
					submerged_time[i] = 0.0
			else:
				submerged_time[i] = maxf(0.0, submerged_time[i] - TICK_SECONDS * 0.5)
				
				vine_age[i] += TICK_SECONDS
				if vine_age[i] >= GROW_SECONDS:
					vines[i] = Vine.RIPE
					vine_age[i] = 0.0
					submerged_time[i] = 0.0
		
		elif vines[i] == Vine.RIPE and is_flooded(i):
			var cell := Vector2i(i % WIDTH, int(i / WIDTH))
			for _b in range(BERRIES_PER_VINE):
				berries.append(cell)
			vines[i] = Vine.YOUNG
			vine_age[i] = 0.0
			submerged_time[i] = 0.0

func step_berries() -> void:
	var next_berries: Array[Vector2i] = []
	for cell in berries:
		var i := index_of(cell)
		var next_cell := cell
		var best_flow := 0.00001
		
		if water[i] > 0.02 and not blocks_water(i):
			for d_idx in range(DIRECTIONS.size()):
				var neighbor := cell + DIRECTIONS[d_idx]
				if not in_bounds(neighbor):
					continue
				var j := index_of(neighbor)
				if blocks_water(j) or fixtures[j] == Fixture.BOOM:
					continue
				var flow := outgoing_flow[i * DIRECTIONS.size() + d_idx]
				if flow > best_flow:
					best_flow = flow
					next_cell = neighbor
					
		var dest_i := index_of(next_cell)
		if fixtures[dest_i] == Fixture.COLLECTOR:
			berries_collected += 1
			money += BERRY_SALE_PRICE
		elif fixtures[dest_i] == Fixture.DRAIN:
			berries_lost += 1
		else:
			next_berries.append(next_cell)
	
	berries = next_berries

func tool_price(tool: int, cell: Vector2i) -> int:
	if not in_bounds(cell):
		return 0
	
	if tool == Tool.GATE:
		var fixture := fixtures[index_of(cell)]
		if fixture == Fixture.GATE_OPEN or fixture == Fixture.GATE_CLOSED:
			return 0
	
	return int(BUILD_COSTS.get(tool, 0))

func tool_error(tool: int, cell: Vector2i) -> String:
	var reason := _placement_error(tool, cell)
	if not reason.is_empty():
		return reason
	
	var price := tool_price(tool, cell)
	if money < price:
		return "Need $%d; you have %d." % [price, money]
	
	return ""

func buy_pump_upgrade() -> String:
	if pump_upgraded:
		return "Smart pump is already installed."
	if money < PUMP_UPGRADE_COST:
		return "The smart pump costs $%d." % PUMP_UPGRADE_COST
	
	money -= PUMP_UPGRADE_COST
	pump_upgraded = true
	return ""
