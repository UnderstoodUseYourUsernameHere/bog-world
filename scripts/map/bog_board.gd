class_name BogBoard
extends Control

signal cell_pressed(cell: Vector2i)
signal cell_dragged(cell: Vector2i)
signal gate_quick_toggled(cell: Vector2i)

const CELL_PX := 32
const GROUND_COLORS: Array[Color] = [
	Color("#3b503b"), # SOIL
	Color("#838868"), # LEVEE (weird word)
	Color("#182d30"),  # This is like the channel floor and not the water itself
	Color("#654534"), # BED!! 
]

var world: BogWorld
var hovered_cell := BogWorld.NO_CELL
var selected_cell := BogWorld.NO_CELL
var _preview_tool: int = BogWorld.Tool.INSPECT
var _visual_time := 0.0
var _dragging := false
var _last_drag_cell := BogWorld.NO_CELL
var _popups: Array[Dictionary] = []
var _berry_visuals: Dictionary = {}

func _ready() -> void:
	mouse_exited.connect(_on_mouse_exited)

func _on_mouse_exited() -> void:
	_dragging = false
	_last_drag_cell = BogWorld.NO_CELL
	_set_hover(BogWorld.NO_CELL)

func bind_world(model: BogWorld) -> void:
	world = model
	_popups.clear()
	_berry_visuals.clear()
	_dragging = false
	_last_drag_cell = BogWorld.NO_CELL
	queue_redraw()

static func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell * CELL_PX), Vector2(CELL_PX, CELL_PX))

static func cell_at_local(point: Vector2) -> Vector2i:
	var cell := Vector2i(floori(point.x / CELL_PX), floori(point.y / CELL_PX))
	return cell if BogWorld.in_bounds(cell) else BogWorld.NO_CELL

func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	
	if event is InputEventMouseMotion:
		var cell := cell_at_local(event.position)
		_set_hover(cell)
		if _dragging:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_dragging = false
				_last_drag_cell = BogWorld.NO_CELL
			elif cell != BogWorld.NO_CELL and cell != _last_drag_cell:
				_last_drag_cell = cell
				selected_cell = cell
				cell_dragged.emit(cell)
				queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				_dragging = false
				_last_drag_cell = BogWorld.NO_CELL
				return
			
			var cell := cell_at_local(event.position)
			if cell == BogWorld.NO_CELL:
				return
			
			_dragging = true
			_last_drag_cell = cell 
			selected_cell = cell
			_set_hover(cell)
			cell_pressed.emit(cell)
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: 
			var cell := cell_at_local(event.position)
			if cell == BogWorld.NO_CELL:
				return
			
			selected_cell = cell
			_set_hover(cell)
			gate_quick_toggled.emit(cell)
			queue_redraw()
			accept_event()

func _set_hover(cell: Vector2i) -> void:
	if cell != hovered_cell:
		hovered_cell = cell
		queue_redraw()

func _draw() -> void:
	if world == null:
		return
	
	var board_rect := Rect2(
		Vector2.ZERO,
		Vector2(BogWorld.WIDTH * CELL_PX, BogWorld.HEIGHT * CELL_PX)
	)
	
	var shadow := Rect2(board_rect.position + Vector2(0, 6), board_rect.size)
	draw_rect(shadow.grow(6.0), Color(0, 0, 0, 0.25))
	draw_rect(board_rect.grow(5.0), Color("#0b1915"))
	
	for y in range(BogWorld.HEIGHT):
		for x in range(BogWorld.WIDTH):
			var cell := Vector2i(x, y)
			var i := BogWorld.index_of(cell)
			var rect := cell_rect(cell)
			
			_draw_terrain_cell(rect, cell, world.ground[i])
			_draw_water_cell(rect, cell, i)
			_draw_vine(rect.get_center(), i)
			_draw_fixture(rect.get_center(), i, world.fixtures[i])
	
	var berry_slots := {}
	for idx in range(world.berries.size()):
		var b_id := world.berry_ids[idx]
		var cell := world.berries[idx]
		_draw_smooth_berry(b_id, cell, idx)
	
	if world.active_event == BogWorld.WeatherEvent.RAINSTORM:
		var drop_col := Color(0.75, 0.92, 1.0, 0.24)
		for r in range(28):
			var rx := fmod(float(r * 97) + _visual_time * 90.0, board_rect.size.x)
			var ry := fmod(float(r * 53) + _visual_time * 240.0, board_rect.size.y)
			draw_line(Vector2(rx, ry), Vector2(rx - 4, ry + 10), drop_col, 1.2, true)
	
	_draw_popups()
	draw_rect(board_rect.grow(2.0), Color("#77876b"), false, 2.0)
	
	if selected_cell != BogWorld.NO_CELL:
		draw_rect(cell_rect(selected_cell).grow(-3.0), Color("#ffc75c"), false, 2.0)
	
	if hovered_cell != BogWorld.NO_CELL:
		_draw_hover_preview(cell_rect(hovered_cell).grow(-6.0))

func  _draw_terrain_cell(rect: Rect2, cell: Vector2i, ground_type: int) -> void:
	var variation := float((cell.x * 17 + cell.y * 11) % 5) * 0.012
	draw_rect(rect, GROUND_COLORS[ground_type].lightened(variation))
	
	match ground_type:
		BogWorld.Ground.SOIL:
			var grass := rect.position + Vector2(
				6 + (cell.x * 7 + cell.y * 3) % 15,
				8 + (cell.x * 3 + cell.y * 5) % 12
			)
			draw_line(grass, grass + Vector2(2, -4), Color("#66865a"), 1.0)
			draw_line(
				grass + Vector2(4, 0),
				grass + Vector2(5, -3),
				Color("#66865a"), 1.0, true
			)
		BogWorld.Ground.BED:
			for row in range(3):
				var start := rect.position + Vector2(0, 6 + row * 10)
				draw_line(start, start + Vector2(CELL_PX, 0), Color("#493124"), 2.0)
	
	if ground_type == BogWorld.Ground.CHANNEL:
		return
	
	for direction in BogWorld.DIRECTIONS:
		var neighbor := cell + direction
		if BogWorld.in_bounds(neighbor):
			var neighbor_i := BogWorld.index_of(neighbor)
			if world.ground[neighbor_i] == ground_type:
				continue
		
		var edge := rect.get_center() + Vector2(direction) * 15.0
		var tangent := Vector2(-direction.y, direction.x) * 16.0
		var trim := Color("#a5ad80") if direction.y < 0 else Color("#293a29")
		
		if ground_type == BogWorld.Ground.BED:
			trim = Color("#3d2a21")
		
		draw_line(edge - tangent, edge + tangent, trim, 2.0)

func _draw_water_cell(rect: Rect2, cell: Vector2i, i: int) -> void:
	var depth := world.water[i]
	if depth <= 0.01:
		return
	
	var depth_ratio := clampf(depth / BogWorld.SOURCE_DEPTH, 0.0, 1.0)
	var tint := Color("#549d96").lerp(Color("#245868"), depth_ratio)
	tint.a = clampf(0.35 + depth * 0.35, 0.35, 0.90)
	draw_rect(rect, tint)
	
	var phase := _visual_time * 2.0 + cell.x * 0.7 + cell.y * 0.5
	var drift := sin(phase) * 2.0
	
	var ripple_a := rect.position + Vector2(7 + drift, 10)
	var ripple_b := rect.position + Vector2(16 - drift, 23)
	draw_line(ripple_a, ripple_a + Vector2(10, 0), Color(0.80, 0.96, 0.93, 0.35), 1.0, true)
	draw_line(ripple_b, ripple_b + Vector2(7, 0), Color(0.80, 0.96, 0.93, 0.18), 1.0, true)
	
	for direction in BogWorld.DIRECTIONS:
		var neighbor := cell + direction
		if BogWorld.in_bounds(neighbor):
			var neighbor_i := BogWorld.index_of(neighbor)
			if world.water[neighbor_i] > 0.01 and not world.blocks_water(neighbor_i):
				continue
		
		var edge := rect.get_center() + Vector2(direction) * 15.0
		var tangent := Vector2(-direction.y, direction.x) * 14.0
		draw_line(
			edge - tangent,
			edge + tangent,
			Color(0.72, 0.91, 0.79, 0.35),
			1.0, true
		)
	
	var base := i * BogWorld.DIRECTIONS.size()
	var flow_vec := Vector2(
		world.outgoing_flow[base + 0] - world.outgoing_flow[base + 1],
		world.outgoing_flow[base + 2] - world.outgoing_flow[base + 3]
	)
	var mag := flow_vec.length()
	if mag > 0.002:
		var dir := flow_vec / mag
		var perp := Vector2(-dir.y, dir.x)
		var slide := fmod(_visual_time * 1.4 + float((cell.x + cell.y) % 3) * 0.33, 1.0)
		var tip := rect.get_center() + dir * (-6.0 + slide * 12.0)
		var chevron_col := Color(0.86, 0.99, 0.96, clampf(mag * 12.0, 0.20, 0.72))
		draw_line(tip, tip - dir * 4.5 + perp * 3.5, chevron_col, 1.5, true)
		draw_line(tip, tip - dir * 4.5 - perp * 3.5, chevron_col, 1.5, true)
		
 
func _draw_vine(c: Vector2, i: int) -> void:
	var vine := world.vines[i]
	if vine == BogWorld.Vine.NONE:
		return
	
	var growth := clampf(world.vine_age[i] / world.config.grow_seconds, 0.0, 1.0)
	var stress := clampf(world.submerged_time[i] / world.config.drown_seconds, 0.0, 1.0)
	
	draw_circle(c + Vector2(0, 2), 10.0, Color(0, 0, 0, 0.22))
	
	var leaf_color := Color("#7da85b").lerp(Color("#b86c47"), stress)
	var leaf_radius := 4.0 + growth * 1.5
	if vine == BogWorld.Vine.RIPE:
		leaf_radius = 5.5
		leaf_color = Color("#63914c")
	
	for offset: Vector2 in [
		Vector2(-4, 1), Vector2(4, 1),
		Vector2(-2, -4), Vector2(3, -4)
	]:
		draw_circle(c + offset, leaf_radius, leaf_color, true, -1.0, true)
	
	if vine == BogWorld.Vine.RIPE:
		for offset: Vector2 in [
			Vector2(-4, -2), Vector2(4, 2),
			Vector2(-2, -4), Vector2(5, -3)
		]:
			draw_circle(c + offset, 3.2, Color("#bd3450"), true, -1.0, true)
			draw_circle(c + offset + Vector2(-0.8, -0.8), 1.0, Color("#f38d98"))
		return
	
	var flooded := world.is_flooded(i)
	var progress := stress if flooded else growth
	var ring_color := Color("#ff8562") if flooded else Color("#c3e89a")
	var track_color := ring_color
	track_color.a = 0.22
	
	draw_arc(c, 12.5, -PI * 0.5, PI * 1.5, 24, track_color, 1.5, true)
	
	if progress > 0.005:
		draw_arc(
			c, 12.5,
			-PI * 0.5,
			-PI * 0.5 + TAU * progress,
			16, ring_color, 2.0, true
		)
	
	if flooded:
		var warn_color := Color("#fff1bc")
		if stress >= 0.75:
			var flash := 0.5 + 0.5 * sin(_visual_time * 16.0)
			warn_color = Color("#ff8c2b").lerp(Color("#ff3333"), flash)
			draw_rect(Rect2(c - Vector2(15, 15), Vector2(30, 30)), Color("#ff5522", 0.35 + 0.35 * flash), false, 2.0)
		elif stress >= 0.5:
			warn_color = Color("#ff8c2b")
		draw_line(c + Vector2(0, -5), c + Vector2(0, 1), warn_color, 2.5, true)
		draw_circle(c + Vector2(0, 5), 1.5, warn_color)
		

func _draw_fixture(c: Vector2, i: int, fixture: int) -> void:
	match fixture:
		BogWorld.Fixture.RESERVOIR:
			draw_circle(c, 12.0, Color("#193c42"))
			draw_circle(c, 9.0, Color("#65c9cf"))
			draw_arc(c, 11.0, 0.0, TAU, 18, Color("#b3e4d7"), 2.0, true)
			draw_line(c + Vector2(-4, -2), c + Vector2(4, -2), Color("#e0fff2"), 2.0)
		
		BogWorld.Fixture.DRAIN:
			draw_circle(c, 11.0, Color("#87958b"))
			draw_circle(c, 8.0, Color("#12211e"))
			for offset in [-4, 0, 4]:
				draw_line(
					c + Vector2(offset, -6),
					c + Vector2(offset, 6),
					Color("#56645b"), 2.0
				)
		BogWorld.Fixture.GATE_CLOSED, BogWorld.Fixture.GATE_OPEN:
			draw_rect(Rect2(c + Vector2(-4, -14), Vector2(8, 6)), Color("#b28c5b"))
			draw_rect(Rect2(c + Vector2(-4, 8), Vector2(8, 6)), Color("#b28c5b"))
			
			if fixture == BogWorld.Fixture.GATE_CLOSED:
				draw_rect(Rect2(c + Vector2(-3, -9), Vector2(6, 18)), Color("#62452d"))
				draw_line(c + Vector2(0, -9), c + Vector2(0, 9), Color("#e7c48c"), 3.0)
			else:
				draw_line(c + Vector2(0, -9), c + Vector2(0, -6), Color("#e7c48c"), 3.0)
				draw_line(c + Vector2(0, 6), c + Vector2(0, 9), Color("#e7c48c"), 3.0)
		
		BogWorld.Fixture.COLLECTOR, BogWorld.Fixture.EXPRESS_COLLECTOR:
			var is_express := fixture == BogWorld.Fixture.EXPRESS_COLLECTOR
			draw_rect(Rect2(c + Vector2(-11, -8), Vector2(22, 20)), Color(0, 0, 0, 0.25))
			draw_rect(Rect2(c - Vector2(10, 10), Vector2(20, 20)), Color("#7a373f") if is_express else Color("#624a2c"))
			draw_rect(Rect2(c - Vector2(10, 10), Vector2(20, 20)), Color("#ffe27a") if is_express else Color("#edca7f"), false, 2.0)
			for offset in [-5, 0, 5]:
				draw_line(c + Vector2(-8, offset), c + Vector2(8, offset), Color("#e09f5a") if is_express else Color("#ad884b"), 1.5)
		
		BogWorld.Fixture.BOOM:
			draw_line(c + Vector2(-11, 9), c + Vector2(11, -9), Color("#58412d"), 3.0, true)
			
			for offset: Vector2 in [Vector2(-8, 6), Vector2.ZERO, Vector2(8, -6)]:
				draw_circle(c + offset + Vector2(0, 1), 4.5, Color(0, 0, 0, 0.25))
				draw_circle(c + offset, 3.8, Color("#ef9b4d"), true, -1.0, true)
				draw_circle(c + offset + Vector2(-1, -1), 1.2, Color("#ffe0a3"))
		BogWorld.Fixture.WHEEL_E, BogWorld.Fixture.WHEEL_S, BogWorld.Fixture.WHEEL_W, BogWorld.Fixture.WHEEL_N:
			var dir := Vector2(BogWorld.DIRECTIONS[BogWorld.wheel_dir_index(fixture)])
			var perp := Vector2(-dir.y, dir.x)
			var spin := _visual_time * 5.0 if world.water[i] > 0.02 else 0.0
			
			draw_circle(c, 11.5, Color("#263d42"))
			draw_arc(c, 11.5, 0.0, TAU, 16, Color("#98d1d6"), 2.0, true)
			
			for blade in range(4):
				var angle := spin + float(blade) * (PI * 0.5)
				var spoke := Vector2(cos(angle), sin(angle)) * 8.5
				draw_line(c - spoke, c + spoke, Color("#c99d66"), 2.0, true)
			
			var tip := c + dir * 9.0
			draw_line(c - dir * 5.0, tip, Color("#e4fff8"), 2.5, true)
			draw_line(tip, tip - dir * 4.5 + perp * 4.0, Color("#e4fff8"), 2.2, true)
			draw_line(tip, tip - dir * 4.5 - perp * 4.0, Color("#e4fff8"), 2.2, true)
			

func _berry_target(b_id: int, cell: Vector2i) -> Vector2:
	var angle := fmod(float(b_id) * 2.39996, TAU)
	var radius := 3.0 + float((b_id * 13) % 7)
	return cell_rect(cell).get_center() + Vector2(cos(angle), sin(angle)) * radius

func _draw_smooth_berry(b_id: int, cell: Vector2i, slot: int) -> void:
	var target := _berry_target(b_id, cell)
	var vis: Dictionary = _berry_visuals.get(b_id, {"pos": target, "age": 0.25})
	var p: Vector2 = vis["pos"]
	var age := float(vis["age"])
	var pop := clampf(age / 0.16, 0.25, 1.0)
	if age >= 0.12 and age < 0.22:
		pop = 1.15
	p.y += sin(_visual_time * 3.2 + float(b_id) * 0.9 + float(slot) * 0.3) * 1.3
	
	draw_circle(p + Vector2(0, 1.5), 4.1 * pop, Color(0, 0, 0, 0.25))
	draw_circle(p, 3.6 * pop, Color("#ed4264"), true, -1.0, true)
	draw_circle(p + Vector2(-1.0, -1.0) * pop, 1.1 * pop, Color("#ffd2d9"))

func set_preview_tool(tool: int) -> void:
	if _preview_tool == tool:
		return
	_preview_tool = tool
	queue_redraw()

func _draw_hover_preview(rect: Rect2) -> void:
	if _preview_tool == BogWorld.Tool.INSPECT:
		draw_rect(rect, Color.WHITE, false, 2.0)
		return
	
	var blocked := not world.tool_error(_preview_tool, hovered_cell).is_empty()
	var tint := Color("#ff8491") if blocked else Color("#91d97e")
	draw_rect(rect, tint, false, 2.0)
	
	if blocked:
		var corner := rect.position + Vector2(rect.size.x - 4.0, 4.0)
		draw_line(corner + Vector2(-3, -3), corner + Vector2(3, 3), tint, 2.0)
		draw_line(corner + Vector2(-3, 3), corner + Vector2(3, -3), tint, 2.0)
	
	var tag := ""
	var tag_color := Color("#ffe27a")
	if _preview_tool == BogWorld.Tool.ERASE:
		var refund := world.erase_refund(hovered_cell)
		if not blocked and refund > 0:
			tag = "+$%d" % refund
			tag_color = Color("#91d97e")
	else:
		var price := world.tool_price(_preview_tool, hovered_cell)
		if price > 0:
			tag = "-$%d" % price
			tag_color = Color("#ffe27a") if world.money >= price else Color("#ff8491")
		elif not blocked and _preview_tool in [BogWorld.Tool.GATE, BogWorld.Tool.WHEEL, BogWorld.Tool.PUMP]:
			tag = "Free"
			tag_color = Color("#b3e4d7")
	
	if not tag.is_empty():
		var font := get_theme_default_font()
		var size := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var pos := rect.position + Vector2((rect.size.x - size.x) * 0.5, -5.0 if hovered_cell.y > 0 else rect.size.y + 16.0)
		draw_rect(Rect2(pos + Vector2(-3, -11), size + Vector2(6, 14)), Color(0.05, 0.10, 0.08, 0.85))
		draw_string(font, pos, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tag_color)

func advance_visuals(elapsed: float) -> void:
	if world == null or elapsed <= 0.0:
		return
	
	_visual_time += elapsed
	var active_ids := {}
	var blend := clampf(elapsed * 11.0, 0.0, 1.0)
	for idx in range(world.berries.size()):
		var b_id := world.berry_ids[idx]
		active_ids[b_id] = true
		var target := _berry_target(b_id, world.berries[idx])
		if not _berry_visuals.has(b_id):
			_berry_visuals[b_id] = {"pos": cell_rect(world.berries[idx]).get_center(), "age": 0.0}
		var vis: Dictionary = _berry_visuals[b_id]
		vis["pos"] = (vis["pos"] as Vector2).lerp(target, blend)
		vis["age"] = float(vis["age"]) + elapsed
	
	for key in _berry_visuals.keys():
		if not active_ids.has(key):
			_berry_visuals.erase(key)
			
	
	queue_redraw()

func spawn_popup(cell: Vector2i, text: String, color: Color) -> void:
	if _popups.size() >= 32:
		_popups.pop_front()
	
	_popups.append({
		"position": cell_rect(cell).get_center(),
		"text": text,
		"color": color,
		"age": 0.0,
	})
	queue_redraw()

func advance_popups(delta: float) -> void:
	if _popups.is_empty() or delta <= 0.0:
		return
	
	for index in range(_popups.size() - 1, -1, -1):
		var age := float(_popups[index]["age"]) + delta
		_popups[index]["age"] = age
		
		if age >= 0.95:
			_popups.remove_at(index)
	
	queue_redraw()

func _draw_popups() -> void:
	var font: Font = get_theme_default_font()
	
	for popup: Dictionary in _popups:
		var age := float(popup["age"])
		var text := str(popup["text"])
		var position: Vector2 = popup["position"]
		var tint: Color = popup["color"]
		
		tint.a *= clampf(1.0 - age / 0.95, 0.0, 1.0)
		position.y -= 8.0 + age * 26.0
		position.x -= font.get_string_size(
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13
		).x * 0.5
		
		draw_string(
			font,
			position + Vector2(1, 1),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			Color(0, 0, 0, tint.a * 0.7)
			)
			
		draw_string(
			font,
			position,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			tint
		)
