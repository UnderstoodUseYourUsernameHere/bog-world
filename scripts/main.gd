extends Control

var world := BogWorld.new()

@onready var board: BogBoard = $BogBoard
@onready var inspect_label: Label = $HUD/Inspect

func _ready() -> void:
	board.bind_world(world)
	board.cell_pressed.connect(_on_cell_pressed)

func _on_cell_pressed(cell: Vector2i) -> void:
	var i := BogWorld.index_of(cell)
	inspect_label.text = "Cell (%d, %d)\nGround: %s\nFixture: %s\nVine: %s" % [
		cell.x,
		cell.y,
		BogWorld.Ground.find_key(world.ground[i]),
		BogWorld.Fixture.find_key(world.fixtures[i]),
		BogWorld.Vine.find_key(world.vines[i])
	]
