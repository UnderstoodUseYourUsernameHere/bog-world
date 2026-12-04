extends Control

const TOOL_HINTS := {
	BogWorld.Tool.INSPECT: "1: Inspect - Click any tile to inspect ti!",
	BogWorld.Tool.DIG: "2: Dig - $2 to build a soil tile.",
	BogWorld.Tool.GATE: "3: Gate - $8 to build a gate, toggling is free.",
	BogWorld.Tool.PLANT: "4: Plant - $3 per plant.",
	BogWorld.Tool.BOOM: "5: Boom - $4. Lets water pass while blocking floating barries",
	BogWorld.Tool.ERASE: "6: ERASE - Remove fixture/vine, or fill a dry channel.",
	BogWorld.Tool.PUMP: "7; Pump - Click ANY bed tile to pump that bed dry! Close any gates leading water into the beds before draining."
}

var world := BogWorld.new()
var _active_tool: int = BogWorld.Tool.INSPECT
var _sim_accumulator := 0.0
var sim_speed := 1

@onready var board: BogBoard = $BogBoard
@onready var inspect_label: Label = $HUD/Inspect
@onready var score_label: Label = $HUD/ScoreLabel
@onready var tool_picker: OptionButton = $HUD/ToolPicker
@onready var tool_status: Label = $HUD/ToolStatus
@onready var btn_pause: Button = $HUD/SimControls/BtnPause
@onready var btn_1x: Button = $HUD/SimControls/Btn1x
@onready var btn_4x: Button = $HUD/SimControls/Btn4x
@onready var btn_pump_upgrade: Button = $Actions/BtnPumpUpgrade

func _ready() -> void:
	board.bind_world(world)
	board.cell_pressed.connect(_on_cell_pressed)
	tool_picker.add_item("1. Inspect", BogWorld.Tool.INSPECT)
	tool_picker.add_item("2. Dig channel", BogWorld.Tool.DIG)
	tool_picker.add_item("3. Sluice gate", BogWorld.Tool.GATE)
	tool_picker.add_item("4. Plant vine", BogWorld.Tool.PLANT)
	tool_picker.add_item("5. Place boom", BogWorld.Tool.BOOM)
	tool_picker.add_item("6. Erase", BogWorld.Tool.ERASE)
	tool_picker.add_item("7. Pump bed", BogWorld.Tool.PUMP)
	
	tool_picker.select(0)
	tool_picker.item_selected.connect(_on_tool_selected)
	_on_tool_selected(0)
	btn_pause.pressed.connect(func(): sim_speed = 0)
	btn_1x.pressed.connect(func(): sim_speed = 1)
	btn_4x.pressed.connect(func(): sim_speed = 4)
	_update_inspector()
	btn_pump_upgrade.pressed.connect(_on_pump_upgrade_pressed)
	_update_status()

func _on_cell_pressed(cell: Vector2i) -> void:
	if _active_tool != BogWorld.Tool.INSPECT:
		var reason := world.apply_tool(_active_tool, cell)
		tool_status.text = "Tile updated!" if reason.is_empty() else reason
	
	_update_status()
	_update_inspector()

func _on_tool_selected(item_index: int) -> void:
	_active_tool = tool_picker.get_item_id(item_index)
	tool_status.text = str(TOOL_HINTS[_active_tool])
	board.set_preview_tool(_active_tool)
	
	if _active_tool == BogWorld.Tool.PUMP and world.pump_upgraded:
		tool_status.text = "7: Smart pump - Automatically closes adjacent gates before pumping water out of beds"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var idx := int(event.keycode) - int(KEY_1)
		if idx >= 0 and idx < tool_picker.item_count:
			tool_picker.select(idx)
			_on_tool_selected(idx)

func _process(delta: float) -> void:
	_sim_accumulator += delta * sim_speed
	
	var steps := 0
	while _sim_accumulator >= BogWorld.TICK_SECONDS and steps < 24:
		_sim_accumulator -= BogWorld.TICK_SECONDS
		world.step_water()
		world.step_crops()
		world.berry_tick += 1
		if world.berry_tick >= BogWorld.BERRY_STEP_TICKS:
			world.berry_tick = 0
			world.step_berries()
		steps += 1
	
	_sim_accumulator = minf(_sim_accumulator, BogWorld.TICK_SECONDS)
	if steps > 0:
		_update_status()
		_update_inspector()
		board.queue_redraw()
	board.advance_visuals(delta * float(sim_speed))

func _update_inspector() -> void:
	var cell := board.selected_cell
	if cell == BogWorld.NO_CELL:
		inspect_label.text = "Select a tile to inspect!"
		return
	
	var i := BogWorld.index_of(cell)
	var crop_status := "No vine?!"
	
	match world.vines[i]:
		BogWorld.Vine.YOUNG:
			if world.is_flooded(i):
				var remaining := maxf(0.0, BogWorld.DROWN_SECONDS - world.submerged_time[i])
				crop_status = "DROWNING: %.1fs remaining!" % remaining
			else:
				var remaining := maxf(0.0, BogWorld.GROW_SECONDS - world.vine_age[i])
				crop_status = "Growing: %.1fs until RIPE!" % remaining
		
		BogWorld.Vine.RIPE:
			crop_status = "RIPE: flood to release your precious cranberries!"
	
	inspect_label.text = "Cell (%d, %d)\n%s / %s\nWater: %.2f\n%s" % [
		cell.x,
		cell.y,
		BogWorld.Ground.find_key(world.ground[i]),
		BogWorld.Fixture.find_key(world.fixtures[i]),
		world.water[i],
		crop_status
	]

func _on_pump_upgrade_pressed() -> void:
	var reason := world.buy_pump_upgrade()
	tool_status.text = "Smart pump installed!" if reason.is_empty() else reason
	_update_status()
	board.queue_redraw()

func _update_status() -> void:
	score_label.text = "Cash: $%d\nHarvest: %d / 30\nLost: %d   Loose: %d" % [
		world.money,
		world.berries_collected,
		world.berries_lost,
		world.berries.size()
	]
	
	btn_pump_upgrade.disabled = world.pump_upgraded or world.money < BogWorld.PUMP_UPGRADE_COST
	btn_pump_upgrade.text = (
		"Smart pump installed"
		if world.pump_upgraded
		else "Smart pump ($%d)" % BogWorld.PUMP_UPGRADE_COST
	)
 
