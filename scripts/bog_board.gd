class_name BogBoard
extends Control

const CELL_PX := 32
const GROUND_COLORS: Array[Color] = [
	Color("#8b704d"), # SOIL
	Color("#505b59"), # LEVEE (weird word)
	Color("#304951"),  # This is like the channel floor and not the water itself
	Color("#795044"), # BED!! 
]

var world: BogWorld

func bind_world(model: BogWorld) -> void:
	world = model
	queue_redraw()

static func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell * CELL_PX), Vector2(CELL_PX, CELL_PX))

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
			_draw_marks(rect.get_center(), world.vines[i], world.fixtures[i])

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
