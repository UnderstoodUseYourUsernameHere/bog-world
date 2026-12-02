extends Control

const TOOL_HINTS := {
	BogWorld.Tool.INSPECT: "1: Inspect - Click any tile to inspect ti!",
	BogWorld.Tool.DIG: "2: Dig - Carve a channel on any bare soil",
	BogWorld.Tool.GATE: "3: Gate - Place on a channel or click a gate to toggle",
	BogWorld.Tool.PLANT: "4: Plant - Plant young vines on an empty bed tile!",
	BogWorld.Tool.BOOM: "5: Boom - Lets water pass while blocking floating barries",
	BogWorld.Tool.ERASE: "6: ERASE - Remove fixture/vine, or fill a dry channel."
}

var world := BogWorld.new()
var _active_tool: int = BogWorld.Tool.INSPECT

@onready var board: BogBoard = $BogBoard
@onready var inspect_label: Label = $HUD/Inspect
@onready var tool_picker: OptionButton = $HUD/ToolPicker
@onready var tool_status: Label = $HUD/ToolStatus

func _ready() -> void:
	board.bind_world(world)
	board.cell_pressed.connect(_on_cell_pressed)
	tool_picker.add_item("1. Inspect", BogWorld.Tool.INSPECT)
	tool_picker.add_item("2. Dig channel", BogWorld.Tool.DIG)
	tool_picker.add_item("3. Sluice gate", BogWorld.Tool.GATE)
	tool_picker.add_item("4. Plant vine", BogWorld.Tool.PLANT)
	tool_picker.add_item("5. Place boom", BogWorld.Tool.BOOM)
	tool_picker.add_item("6. Erase", BogWorld.Tool.ERASE)
	
	tool_picker.select(0)
	tool_picker.item_selected.connect(_on_tool_selected)
	_on_tool_selected(0)

func _on_cell_pressed(cell: Vector2i) -> void:
	if _active_tool != BogWorld.Tool.INSPECT:
		var reason := world.apply_tool(_active_tool, cell)
		tool_status.text = "Tile updated!" if reason.is_empty() else reason
	
	var i := BogWorld.index_of(cell)
	inspect_label.text = "Cell (%d, %d)\nGround: %s\nFixture: %s\nVine: %s" % [
		cell.x,
		cell.y,
		BogWorld.Ground.find_key(world.ground[i]),
		BogWorld.Fixture.find_key(world.fixtures[i]),
		BogWorld.Vine.find_key(world.vines[i])
	]

func _on_tool_selected(item_index: int) -> void:
	_active_tool = tool_picker.get_item_id(item_index)
	tool_status.text = str(TOOL_HINTS[_active_tool])
	board.set_preview_tool(_active_tool)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var idx := int(event.keycode) - int(KEY_1)
		if idx >= 0 and idx < tool_picker.item_count:
			tool_picker.select(idx)
			_on_tool_selected(idx)
