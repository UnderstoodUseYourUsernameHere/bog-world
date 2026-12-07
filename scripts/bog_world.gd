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
const MAX_BERRIES_PER_TILE := 4
const BERRY_RELEASE_INTERVAL := 5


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
const WHEEL_UPGRADE_COST := 75
const EXPANSION_UPGRADE_COST := 90
const AUTO_SLUICE_UPGRADE_COST := 120
const WHEEL_PUSH := 0.12
const AUTO_SLUICE_INTERVAL := 10
const HARVEST_QUOTA := 30
const SEASON_SECONDS := 300.0
const SEASON_BONUS_PER_LEVEL := 25

enum Ground { SOIL, LEVEE, CHANNEL, BED }
enum Fixture { NONE, RESERVOIR, DRAIN, GATE_CLOSED, GATE_OPEN, COLLECTOR, BOOM, WHEEL_E, WHEEL_S, WHEEL_W, WHEEL_N, EXPRESS_COLLECTOR }
enum Vine { NONE, YOUNG, RIPE }
enum Tool { INSPECT, DIG, GATE, PLANT, BOOM, ERASE, PUMP, WHEEL, BUILD_BED, BUILD_LEVEE, BUILD_COLLECTOR }
enum WeatherEvent { NONE, RAINSTORM, JAM_FESTIVAL, DRY_SPELL }
const BUILD_COSTS := {
	Tool.DIG: 2,
	Tool.GATE: 8,
	Tool.PLANT: 3,
	Tool.BOOM: 4,
	Tool.WHEEL: 10,
	Tool.BUILD_BED: 6,
	Tool.BUILD_LEVEE: 2,
	Tool.BUILD_COLLECTOR: 35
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
var wheel_unlocked := false
var expansion_unlocked := false
var auto_sluice_unlocked := false
var auto_sluice_enabled := false
var auto_sluice_tick := 0
var season_number := 1
var season_quota := HARVEST_QUOTA
var total_berries_collected := 0
var events: Array[Dictionary] = []
var config: BogConfig
var map_id: String = "twin_beds"
var fixed_collectors: Dictionary = {}
var _water_delta := PackedFloat32Array()
var _wheel_delta := PackedFloat32Array()

var _flow_targets: Array[int] = []
var _flow_amounts: Array[float] = []
var _flow_directions: Array[int] = []

var _sluice_visited := PackedByteArray()
var built_flags := PackedByteArray()
var vine_berries_left := PackedByteArray()
var berry_ids: Array[int] = []
var _next_berry_id := 1
var _release_tick := 0
var active_event: int = WeatherEvent.NONE
var event_time_left: float = 0.0
var event_cooldown: float = 50.0
var _rain_tick := 0

func _init(cfg: BogConfig = null, p_map_id: String = "twin_beds") -> void:
	config = cfg if cfg != null else BogConfig.load_preset("normal")
	map_id = p_map_id
	var map_data := BogMaps.get_map(map_id)
	var layout: Array = map_data["layout"]
	money = config.starting_cash
	season_quota = config.starting_quota + int(map_data.get("quota_offset", 0))
	
	var count := WIDTH * HEIGHT
	ground.resize(count)
	fixtures.resize(count)
	vines.resize(count)
	water.resize(count)
	outgoing_flow.resize(count * DIRECTIONS.size())
	vine_age.resize(count)
	submerged_time.resize(count)
	_water_delta.resize(count)
	_wheel_delta.resize(count)
	_sluice_visited.resize(count)
	built_flags.resize(count)
	vine_berries_left.resize(count)
	
	assert(layout.size() == HEIGHT, "Wrong number of map rows.")
	for y in range(HEIGHT):
		var row: String = layout[y]
		assert(row.length() == WIDTH, "Wrong width on map row %d!" % y)
		
		for x in range(WIDTH):
			var glyph := row.substr(x, 1)
			assert(LEGEND.has(glyph), "Unknown map symbol '%s' at (%d, %d)." % [glyph, x, y])
			var tile: Array = LEGEND[glyph]
			var i := index_of(Vector2i(x, y))
			ground[i] = int(tile[0])
			fixtures[i] = int(tile[1])
			vines[i] = int(tile[2])
			if fixtures[i] == Fixture.COLLECTOR:
				fixed_collectors[Vector2i(x, y)] = true
	
	for i in range(count):
		if fixtures[i] == Fixture.RESERVOIR:
			water[i] = SOURCE_DEPTH

static func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT

static func index_of(cell: Vector2i) -> int:
	return cell.y * WIDTH + cell.x

static func is_border(cell: Vector2i) -> bool:
	return cell.x == 0 or cell.x == WIDTH - 1 or cell.y == 0 or cell.y == HEIGHT - 1

static func is_wheel(fixture: int) -> bool:
	return fixture >= Fixture.WHEEL_E and fixture <= Fixture.WHEEL_N

static func wheel_dir_index(fixture: int) -> int:
	match fixture:
		Fixture.WHEEL_E: return 0
		Fixture.WHEEL_W: return 1
		Fixture.WHEEL_S: return 2
		Fixture.WHEEL_N: return 3
	return -1

static func next_wheel(fixture: int) -> int:
	match fixture:
		Fixture.WHEEL_E: return Fixture.WHEEL_S
		Fixture.WHEEL_S: return Fixture.WHEEL_W
		Fixture.WHEEL_W: return Fixture.WHEEL_N
		_: return Fixture.WHEEL_E

func _placement_error(tool: int, cell: Vector2i) -> String:
	if not in_bounds(cell):
		return "Youre outside the board."
	if tool == Tool.INSPECT:
		return ""
	if is_border(cell):
		return "Map border is fixed."
	
	var i := index_of(cell)
	var tile_ground := ground[i]
	var fixture := fixtures[i]
	var bare := fixture == Fixture.NONE and vines[i] == Vine.NONE
	
	match fixture:
		Fixture.RESERVOIR, Fixture.DRAIN:
			return "That fixture is fixed!"
		Fixture.COLLECTOR, Fixture.EXPRESS_COLLECTOR:
			if fixed_collectors.has(cell):
				return "The main collector is fixed!"
			if tool != Tool.ERASE:
				return "There is already a collector here!"
	
	if tile_ground == Ground.LEVEE:
		if tool == Tool.ERASE and expansion_unlocked:
			return ""
		return "Levees are fixed. (Unlock Bog Expansion to remodel)"
	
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
			if tile_ground == Ground.BED and expansion_unlocked:
				return "" if water[i] <= 0.02 else "Drain this bed before removing it!"
			return "Nothing to erase here!"
		Tool.PUMP:
			if tile_ground != Ground.BED:
				return "Click a bed tile to pump that bed DRY!"
			if not pump_upgraded and _has_open_bed_gate(cell):
				return "Close ALL bed gates before pumping! (Or buy the SMART PUMP!)"
			return ""
		Tool.WHEEL:
			if not wheel_unlocked:
				return "Unlock Paddle Wheel in Upgrades ($%d)" % config.upgrade_wheel_cost
			if is_wheel(fixture):
				return ""
			return "" if tile_ground == Ground.CHANNEL and bare else "Wheels need an EMPTY channel!"
		Tool.BUILD_BED:
			if not expansion_unlocked:
				return "Unlock Bog Expansion in Upgrades ($%d)" % config.upgrade_expansion_cost
			return "" if tile_ground == Ground.SOIL and bare else "Build beds on bare soil!"
		Tool.BUILD_LEVEE:
			if not expansion_unlocked:
				return "Unlock Bog Expansion in Upgrades ($%d)" % config.upgrade_expansion_cost
			if not bare:
				return "Remove the fixture or vine before building a leveeee"
			return "" if water[i] <= 0.02 else "Drain this tile before building a leveeeeeeeeee!"
		Tool.BUILD_COLLECTOR:
			if not expansion_unlocked:
				return "Unlock Bog Expansion in Upgrades ($%d)" % config.upgrade_expansion_cost
			return "" if tile_ground == Ground.CHANNEL and bare else "Collectors need an empty channel!"

	return "Unknown tool."

func _has_open_bed_gate(start: Vector2i) -> bool:
	var queue: Array[Vector2i] = [start]
	var visited := {start: true}
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		for dir in DIRECTIONS:
			var n := cell + dir
			if not in_bounds(n):
				continue
			var ni := index_of(n)
			if ground[ni] == Ground.BED and not visited.has(n):
				visited[n] = true
				queue.append(n)
			elif fixtures[ni] == Fixture.GATE_OPEN:
				return true
	return false
	

func apply_tool(tool: int, cell: Vector2i) -> String:
	var reason := tool_error(tool, cell)
	if not reason.is_empty():
		return reason
	
	var price := tool_price(tool, cell)
	var refund := 0
	var i := index_of(cell)
	
	match tool:
		Tool.DIG:
			ground[i] = Ground.CHANNEL
			built_flags[i] |= 1
		Tool.GATE:
			if fixtures[i] == Fixture.GATE_CLOSED:
				fixtures[i] = Fixture.GATE_OPEN
			elif fixtures[i] == Fixture.GATE_OPEN:
				fixtures[i] = Fixture.GATE_CLOSED
				water[i] = 0.0
			else:
				fixtures[i] = Fixture.GATE_CLOSED
				water[i] = 0.0
				built_flags[i] |= 2
		Tool.PLANT:
			vines[i] = Vine.YOUNG
			vine_age[i] = 0.0
			submerged_time[i] = 0.0
			built_flags[i] |= 2
		Tool.BOOM:
			fixtures[i] = Fixture.BOOM
			built_flags[i] |= 2
		Tool.ERASE:
			refund = erase_refund(cell)
			if fixtures[i] != Fixture.NONE:
				fixtures[i] = Fixture.NONE
				built_flags[i] &= ~2
			elif vines[i] != Vine.NONE:
				vines[i] = Vine.NONE
				vine_age[i] = 0.0
				submerged_time[i] = 0.0
				built_flags[i] &= ~2
			else:
				ground[i] = Ground.SOIL
				built_flags[i] &= ~1
			if refund > 0:
				events.append({
					"cell": cell,
					"text": "+$%d" % refund,
					"color": Color("91d97e")
				})
		Tool.PUMP:
			pump_bed(cell)
		Tool.WHEEL:
			if is_wheel(fixtures[i]):
				fixtures[i] = next_wheel(fixtures[i])
			else:
				fixtures[i] = Fixture.WHEEL_E
				built_flags[i] |= 2
		Tool.BUILD_BED:
			ground[i] = Ground.BED
			built_flags[i]  |= 1
		Tool.BUILD_LEVEE:
			ground[i] = Ground.LEVEE
			water[i] = 0.0
			built_flags[i] |= 1
		Tool.BUILD_COLLECTOR:
			fixtures[i] = Fixture.EXPRESS_COLLECTOR
			built_flags[i] |= 2
	
	money += refund - price
	return ""
 
func blocks_water(i: int) -> bool:
	return ground[i] == Ground.LEVEE or fixtures[i] == Fixture.GATE_CLOSED

func head_at(i: int) -> float:
	return ELEVATION[ground[i]] + water[i]

func is_flooded(i: int) -> bool:
	return water[i] >= FLOOD_DEPTH

func step_water() -> void:
	var count := WIDTH * HEIGHT
	_water_delta.fill(0.0)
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
				
				if ground[i] == Ground.BED and ground[j] == Ground.SOIL:
					var seepage := minf(water[i] * 0.25, 0.04)
					targets.append(-1)
					amounts.append(seepage)
					dir_indices.append(-1)
					total += seepage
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
				_water_delta[i] -= moved
				
				if targets[k] >= 0:
					_water_delta[targets[k]] += moved
					outgoing_flow[i * DIRECTIONS.size() + dir_indices[k]] = moved
	for i in range(count):
		water[i] = maxf(0.0, water[i] + _water_delta[i])
	
	_wheel_delta.fill(0.0)
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var cell := Vector2i(x, y)
			var i := index_of(cell)
			if not is_wheel(fixtures[i]):
				continue
			if water[i] <= 0.02:
				continue
			var d_idx := wheel_dir_index(fixtures[i])
			var front := cell + DIRECTIONS[d_idx]
			if not in_bounds(front):
				continue
			var j := index_of(front)
			if blocks_water(j) or ground[j] == Ground.SOIL or water[j] >= SOURCE_DEPTH * 1.1:
				continue
			var pushed := minf(WHEEL_PUSH, water[i] * 0.35)
			_wheel_delta[i] -= pushed
			_wheel_delta[j] += pushed
			outgoing_flow[i * DIRECTIONS.size() + d_idx] += pushed 
	
	for i in range(count):
		water[i] = maxf(0.0, water[i] + _wheel_delta[i])
		if fixtures[i] == Fixture.RESERVOIR:
			var target_depth := SOURCE_DEPTH * 0.68 if active_event == WeatherEvent.DRY_SPELL else SOURCE_DEPTH
			water[i] = maxf(water[i], target_depth)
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
		vine_berries_left[index_of(cell)] = 0
		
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
	_release_tick += 1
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
				
				var grow_mult := 1.3 if active_event == WeatherEvent.DRY_SPELL else (1.1 if season_number >= 2 else 1.0)
				vine_age[i] += TICK_SECONDS * grow_mult
				if vine_age[i] >= config.grow_seconds:
					vines[i] = Vine.RIPE
					vine_age[i] = 0.0
					submerged_time[i] = 0.0
		
		elif vines[i] == Vine.RIPE and is_flooded(i):
			vine_berries_left[i] += config.berries_per_vine
			vines[i] = Vine.YOUNG
			vine_age[i] = 0.0
			submerged_time[i] = 0.0
		
		if vine_berries_left[i] > 0 and is_flooded(i):
			if (_release_tick + i * 3) % BERRY_RELEASE_INTERVAL == 0:
				var cell := Vector2i(i % WIDTH, int(i / WIDTH))
				berries.append(cell)
				berry_ids.append(_next_berry_id)
				_next_berry_id += 1
				vine_berries_left[i] -= 1

func step_berries() -> void:
	var next_berries: Array[Vector2i] = []
	var next_ids: Array[int] = []
	var tile_counts := {}
	var collected_at := {}
	var lost_at := {}
	
	for idx in range(berries.size()):
		var cell := berries[idx]
		var b_id := berry_ids[idx]
		var i := index_of(cell)
		var next_cell := cell
		var best_score := 0.00001
		
		if water[i] > 0.02 and not blocks_water(i):
			for d_idx in range(DIRECTIONS.size()):
				var neighbor := cell + DIRECTIONS[d_idx]
				if not in_bounds(neighbor):
					continue
				var j := index_of(neighbor)
				if blocks_water(j) or fixtures[j] == Fixture.BOOM:
					continue
				var flow := outgoing_flow[i * DIRECTIONS.size() + d_idx]
				if flow <= 0.00001:
					continue
				var is_exit := (
					fixtures[j] == Fixture.COLLECTOR
					or fixtures[j] == Fixture.EXPRESS_COLLECTOR
					or fixtures[j] == Fixture.DRAIN
				)
				var crowding := int(tile_counts.get(neighbor, 0))
				if not is_exit and crowding >= MAX_BERRIES_PER_TILE:
					continue
				var score := (flow / (1.0 + float(crowding) * 0.65)) * randf_range(0.85, 1.15)
				if score > best_score:
					best_score = score
					next_cell = neighbor
		
		var dest_i := index_of(next_cell)
		if fixtures[dest_i] == Fixture.COLLECTOR or fixtures[dest_i] == Fixture.EXPRESS_COLLECTOR:
			var mult := 2 if active_event == WeatherEvent.JAM_FESTIVAL else 1
			var earned := (config.express_berry_price if fixtures[dest_i] == Fixture.EXPRESS_COLLECTOR else config.berry_sale_price) * mult
			berries_collected += 1
			money += earned
			total_berries_collected += 1
			collected_at[next_cell] = int(collected_at.get(next_cell, 0)) + earned
		elif fixtures[dest_i] == Fixture.DRAIN:
			berries_lost += 1
			lost_at[next_cell] = int(lost_at.get(next_cell, 0)) + 1
		else:
			tile_counts[next_cell] = int(tile_counts.get(next_cell, 0)) + 1
			next_berries.append(next_cell)
			next_ids.append(b_id)
	
	berries = next_berries
	berry_ids = next_ids
	for c: Vector2i in collected_at:
		events.append({
			"cell": c,
			"text": "+$%d" % int(collected_at[c]),
			"color": Color("#ffe27a")
		})
	for c: Vector2i in lost_at:
		events.append({
			"cell": c,
			"text": "-$%d" % int(lost_at[c]),
			"color": Color("#ff7b7b")
		})

func tool_price(tool: int, cell: Vector2i) -> int:
	if not in_bounds(cell):
		return 0
	
	if tool == Tool.GATE:
		var fixture := fixtures[index_of(cell)]
		if fixture == Fixture.GATE_OPEN or fixture == Fixture.GATE_CLOSED:
			return 0
	
	if tool == Tool.WHEEL and is_wheel(fixtures[index_of(cell)]):
		return 0
	
	match tool:
		Tool.DIG: return config.cost_dig
		Tool.GATE: return config.cost_gate
		Tool.PLANT: return config.cost_plant
		Tool.BOOM: return config.cost_net
		Tool.WHEEL: return config.cost_wheel
		Tool.BUILD_BED: return config.cost_bed
		Tool.BUILD_LEVEE: return config.cost_levee
		Tool.BUILD_COLLECTOR: return config.cost_collector
		_: return 0

func erase_refund(cell: Vector2i) -> int:
	if not in_bounds(cell) or is_border(cell):
		return 0
	
	var i := index_of(cell)
	var flags := built_flags[i]
	
	if fixtures[i] != Fixture.NONE:
		if (flags & 2) == 0:
			return 0
		
		match fixtures[i]:
			Fixture.GATE_OPEN, Fixture.GATE_CLOSED:
				return int(config.cost_gate * config.refund_ratio)
			Fixture.BOOM:
				return int(config.cost_net * config.refund_ratio)
			Fixture.WHEEL_E, Fixture.WHEEL_S, Fixture.WHEEL_W, Fixture.WHEEL_N:
				return int(config.cost_wheel * config.refund_ratio)
			Fixture.COLLECTOR, Fixture.EXPRESS_COLLECTOR:
				return int(config.cost_collector * config.refund_ratio)
			_:
				return 0
	
	if vines[i] != Vine.NONE:
		return int(config.cost_plant * config.refund_ratio) if (flags & 2) != 0 else 0
	
	if (flags & 1) == 0:
		return 0 
	match ground[i]:
		Ground.LEVEE:
			return int(config.cost_levee * config.refund_ratio)
		Ground.CHANNEL:
			return int(config.cost_dig * config.refund_ratio)
		Ground.BED:
			return int(config.cost_bed * config.refund_ratio)
		_:
			return 0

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
		return "The smart pump costs $%d." % config.upgrade_pump_cost
	
	money -= config.upgrade_pump_cost
	pump_upgraded = true
	return ""

func buy_wheel_upgrade() -> String:
	if wheel_unlocked:
		return "Paddle Wheel is already unlocked."
	if money < config.upgrade_wheel_cost:
		return "Paddle Wheel costs $%d." % config.upgrade_wheel_cost
	money -= config.upgrade_wheel_cost
	wheel_unlocked = true
	return ""

func buy_expansion_upgrade() -> String:
	if expansion_unlocked:
		return "Bog expansion is already unlocked."
	if money < config.upgrade_expansion_cost:
		return "Bog Expansion costs $%d" % config.upgrade_expansion_cost
	money -= config.upgrade_expansion_cost
	expansion_unlocked = true
	return ""

func buy_auto_sluice_upgrade() -> String:
	if auto_sluice_unlocked:
		return "Auto-Sluice is already installed"
	if money < config.upgrade_auto_sluice_cost:
		return "Auto-Sluice costs $%d." % config.upgrade_auto_sluice_cost
	money -= config.upgrade_auto_sluice_cost
	auto_sluice_unlocked = true
	auto_sluice_enabled = true
	return ""

func has_affordable_upgrade() -> bool:
	return (
		(not pump_upgraded and money >= config.upgrade_pump_cost)
		or (not wheel_unlocked and money >= config.upgrade_wheel_cost)
		or (not expansion_unlocked and money >= config.upgrade_expansion_cost)
		or (not auto_sluice_unlocked and money >= config.upgrade_auto_sluice_cost)
	)

func step_auto_sluice() -> void:
	if not auto_sluice_unlocked or not auto_sluice_enabled:
		return
	
	auto_sluice_tick += 1
	if auto_sluice_tick < AUTO_SLUICE_INTERVAL:
		return
	auto_sluice_tick = 0
	
	var berry_cells := {}
	for b_cell in berries:
		berry_cells[index_of(b_cell)] = true
	
	_sluice_visited.fill(0)
	
	for start_y in range(HEIGHT):
		for start_x in range(WIDTH):
			var start := Vector2i(start_x, start_y)
			var start_i := index_of(start)
			if _sluice_visited[start_i] != 0 or ground[start_i] != Ground.BED:
				continue
			
			var queue: Array[Vector2i] = [start]
			_sluice_visited[start_i] = 1
			var cursor := 0
			var bed_indices: Array[int] = []
			var gate_set := {}
			var young_count := 0
			var ripe_count := 0
			var loose_count := 0
			var wet_count := 0
			
			while cursor < queue.size():
				var cell := queue[cursor]
				cursor += 1
				var ci := index_of(cell)
				bed_indices.append(ci)
				
				if vines[ci] == Vine.YOUNG:
					young_count += 1
				elif vines[ci] == Vine.RIPE:
					ripe_count += 1
				if berry_cells.has(ci):
					loose_count += 1
				if is_flooded(ci):
					wet_count += 1
				
				for dir in DIRECTIONS:
					var n := cell + dir
					if not in_bounds(n):
						continue
					var ni := index_of(n)
					if ground[ni] == Ground.BED and _sluice_visited[ni] == 0:
						_sluice_visited[ni] = 1
						queue.append(n)
					elif fixtures[ni] == Fixture.GATE_CLOSED or fixtures[ni] == Fixture.GATE_OPEN:
						gate_set[ni] = true
						if berry_cells.has(ni):
							loose_count += 1
			if gate_set.is_empty():
				continue
			
			if ripe_count > 0 and young_count == 0:
				for gi: int in gate_set:
					fixtures[gi] = Fixture.GATE_OPEN
			
			elif ripe_count == 0 and wet_count > 0 and loose_count == 0:
				for gi: int in gate_set:
					fixtures[gi] = Fixture.GATE_CLOSED
					water[gi] = 0.0
				for bi in bed_indices:
					water[bi] = 0.0

func step_weather() -> String:
	if active_event != WeatherEvent.NONE:
		event_time_left -= TICK_SECONDS
		if active_event == WeatherEvent.RAINSTORM:
			_rain_tick += 1
			if _rain_tick >= 12:
				_rain_tick = 0
				for i in range(WIDTH * HEIGHT):
					if (ground[i] == Ground.BED or ground[i] == Ground.CHANNEL) and fixtures[i] != Fixture.GATE_CLOSED:
						water[i] = minf(SOURCE_DEPTH, water[i] + 0.025)
		
		if event_time_left <= 0.0:
			active_event = WeatherEvent.NONE
			event_time_left = 0.0
			event_cooldown = randf_range(55.0, 75.0)
			return "ended"
		return ""
	
	event_cooldown -= TICK_SECONDS
	if event_cooldown <= 0.0:
		var pool := [WeatherEvent.RAINSTORM, WeatherEvent.JAM_FESTIVAL, WeatherEvent.DRY_SPELL]
		if season_number % 2 == 0:
			pool.append(WeatherEvent.RAINSTORM)
		else:
			pool.append(WeatherEvent.JAM_FESTIVAL)
		active_event = pool[randi() % pool.size()]
		event_time_left = 22.0
		return "started"
	return ""

func advance_season(extra_bonus: int) -> void:
	money += config.season_bonus_per_level * season_number + extra_bonus
	season_number += 1
	berries_collected = 0
	berries_lost = 0
	active_event = WeatherEvent.NONE
	event_time_left = 0.0
	event_cooldown = 45.0
	season_quota += config.quota_base_step + (season_number - 2) * config.quota_step_growth
