class_name BogBoard
extends Control

signal cell_pressed(cell: Vector2i)

const CELL_PX := 32
const GROUND_COLORS: Array[Color] = [
	Color("#8b704d"), # SOIL
	Color("#505b59"), # LEVEE (weird word)
	Color("#304951"),  # This is like the channel floor and not the water itself
	Color("#795044"), # BED!! 
]

var world: BogWorld
var hovered_cell := BogWorld.NO_CELL
var selected_cell := BogWorld.NO_CELL
var _preview_tool: int = BogWorld.Tool.INSPECT

func _ready() -> void:
	mouse_exited.connect(_set_hover.bind(BogWorld.NO_CELL))

func bind_world(model: BogWorld) -> void:
	world = model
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
		_set_hover(cell_at_local(event.position))
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
			return
		
		var cell := cell_at_local(event.position)
		if cell == BogWorld.NO_CELL:
			return
		
		selected_cell = cell
		_set_hover(cell)
		cell_pressed.emit(cell)
		queue_redraw()
		accept_event()

func _set_hover(cell: Vector2i) -> void:
	if cell != hovered_cell:
		hovered_cell = cell
		queue_redraw()

func _draw() -> void:
	if world == null:
		return
	
	draw_rect(Rect2(Vector2.ZERO, size), Color("#283233"))
	for y in range(BogWorld.HEIGHT):
		for x in range(BogWorld.WIDTH):
			var cell := Vector2i(x, y)
			var i := BogWorld.index_of(cell)
			var rect := cell_rect(cell)
			draw_rect(rect.grow(-1.0), GROUND_COLORS[world.ground[i]])
			var depth := world.water[i]
			if depth > 0.01:
				var shade := clampf(0.20 + depth * 0.45, 0.20, 0.82)
				draw_rect(rect.grow(-1.0), Color(0.22, 0.56, 0.88, shade))
			_draw_marks(rect.get_center(), world.vines[i], world.fixtures[i])
	
	for b_idx in range(world.berries.size()):
		var b_cell: Vector2i = world.berries[b_idx]
		var center := cell_rect(b_cell).get_center()
		var offset := Vector2(((b_idx % 3) - 1) * 5.0, ((int(b_idx /3) % 3) - 1) * 5.0)
		draw_circle(center + offset, 3.5, Color("#ff3b5c"))
	
	if selected_cell != BogWorld.NO_CELL:
		draw_rect(cell_rect(selected_cell).grow(-3.0), Color("#ffc75c"), false, 2.0)
	if hovered_cell != BogWorld.NO_CELL:
		_draw_hover_preview(cell_rect(hovered_cell).grow(-6.0))

func _draw_marks(c: Vector2, vine: int, fixture: int) -> void:
	match vine:
		BogWorld.Vine.YOUNG:
			draw_line(c + Vector2(0, 7), c + Vector2(0, -5), Color("#91d97e"), 3.0)
			draw_line(c, c + Vector2(6, -6), Color("#91d97e"), 3.0)
		BogWorld.Vine.RIPE:
			draw_circle(c + Vector2(-4, 1), 5.0, Color("#ec526c"))
			draw_circle(c + Vector2(4, 2), 4.0, Color("#ff8491"))
	match fixture:
		BogWorld.Fixture.RESERVOIR:
			draw_circle(c, 11.0, Color("#79dfeb"))
			draw_circle(c, 6.0, Color("#256780"))
		BogWorld.Fixture.DRAIN:
			draw_circle(c, 10.0, Color("#a2aeae"))
			draw_circle(c, 7.0, Color("#122024"))
		BogWorld.Fixture.GATE_CLOSED:
			draw_line(c + Vector2(0, -12), c + Vector2(0, 12), Color("#f0d4a2"), 5.0)
		BogWorld.Fixture.GATE_OPEN:
			draw_line(c + Vector2(0, -12), c + Vector2(0, -6), Color("#f0d4a2"), 5.0)
			draw_line(c + Vector2(0, 6), c + Vector2(0, 12), Color("#f0d4a2"), 5.0)
		BogWorld.Fixture.COLLECTOR:
			draw_rect(Rect2(c - Vector2(10, 8), Vector2(20, 16)), Color("#efbd62"), false, 3.0)
			draw_line(c - Vector2(5, 0), c + Vector2(5, 0), Color("#efbd62"), 2.0)
		BogWorld.Fixture.BOOM:
			var boom_color := Color("#f7aa65")
			draw_line(c + Vector2(-10, 8), c + Vector2(10, -8), boom_color, 3.0)
			draw_circle(c + Vector2(-9, 7), 3.0, boom_color)
			draw_circle(c + Vector2(9, -7), 3.0, boom_color)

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
