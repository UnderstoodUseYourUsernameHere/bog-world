extends Control

const TOOL_HINTS := {
	BogWorld.Tool.INSPECT: "1: Inspect - Click any tile to inspect ti!",
	BogWorld.Tool.DIG: "2: Dig - $2 to carve a channel on soil.",
	BogWorld.Tool.GATE: "3: Gate - Usually $16 or something to build a gate, toggling is free.",
	BogWorld.Tool.PLANT: "4: Plant - $3 per plant.",
	BogWorld.Tool.BOOM: "5: Berry Net - $3. Lets water pass while blocking floating barries",
	BogWorld.Tool.ERASE: "6: ERASE - Remove fixture/vine, or fill a dry channel (Also gives you a %50 refund when erasing your builds).",
	BogWorld.Tool.PUMP: "7; Pump - Click ANY bed tile to pump that bed dry! Close any gates leading water into the beds before draining.",
	BogWorld.Tool.WHEEL: "8: Paddle wheel - $10. Pumps water and berries forward. Click again to rotate for freeeee!",
	BogWorld.Tool.BUILD_BED: "9: Build Bed - $6, carve new beds for cranBERRIES. (Needs expansion)",
	BogWorld.Tool.BUILD_LEVEE: "0: Build Levee - $2 Meant to seal your beds against seeping and it dams channels. (Needs expansion)",
	BogWorld.Tool.BUILD_COLLECTOR: "Express Collector - $35 for placing one on a channel, pays EXTRA per berry!! (Needs expansion)"
}

enum RunState { PLAYING, WON, LOST, SANDBOX }

var world := BogWorld.new()
var _active_tool: int = BogWorld.Tool.INSPECT
var _sim_accumulator := 0.0
var sim_speed := 0
var _last_play_speed := 1 
var _speed_before_upgrades := 0
var run_state: RunState = RunState.PLAYING
var season_left := BogWorld.SEASON_SECONDS
var sfx: BogAudio

@onready var board: BogBoard = $BogBoard
@onready var inspect_label: Label = $HUD/Inspect
@onready var score_label: Label = $HUD/ScoreLabel
@onready var tool_picker: OptionButton = $HUD/ToolPicker
@onready var tool_status: Label = $HUD/ToolStatus
@onready var btn_pause: Button = $HUD/SimControls/BtnPause
@onready var btn_save: Button = $Actions/BtnSave
@onready var btn_load: Button = $Actions/BtnLoad
@onready var btn_1x: Button = $HUD/SimControls/Btn1x
@onready var btn_4x: Button = $HUD/SimControls/Btn4x
@onready var btn_upgrades: Button = $Actions/BtnUpgrades
@onready var upgrade_overlay: Control = $UpgradeOverlay
@onready var upgrade_cash: Label = $UpgradeOverlay/Center/Panel/Margin/Content/UpgradeCash
@onready var btn_upgrade_pump: Button = $UpgradeOverlay/Center/Panel/Margin/Content/BtnUpgradePump
@onready var btn_upgrade_wheel: Button = $UpgradeOverlay/Center/Panel/Margin/Content/BtnUpgradeWheel
@onready var btn_upgrade_expand: Button = $UpgradeOverlay/Center/Panel/Margin/Content/BtnUpgradeExpand
@onready var btn_upgrade_auto: Button = $UpgradeOverlay/Center/Panel/Margin/Content/BtnUpgradeAuto
@onready var btn_close_upgrades: Button = $UpgradeOverlay/Center/Panel/Margin/Content/BtnCloseUpgrades

@onready var btn_restart: Button = $Actions/BtnRestart
@onready var start_overlay: Control = $StartOverlay
@onready var btn_easy: Button = $StartOverlay/Center/Panel/Margin/Content/DifficultyRow/BtnEasy
@onready var btn_normal: Button = $StartOverlay/Center/Panel/Margin/Content/DifficultyRow/BtnNormal
@onready var btn_hard: Button = $StartOverlay/Center/Panel/Margin/Content/DifficultyRow/BtnHard
@onready var end_overlay: Control = $EndOverlay
@onready var result_title: Label = $EndOverlay/Center/Panel/Margin/Content/ResultTitle
@onready var result_stats: Label = $EndOverlay/Center/Panel/Margin/Content/ResultStats
@onready var result_restart: Button = $EndOverlay/Center/Panel/Margin/Content/BtnRestart
@onready var result_sandbox: Button = $EndOverlay/Center/Panel/Margin/Content/BtnSandbox
@onready var result_next_season: Button = $EndOverlay/Center/Panel/Margin/Content/BtnNextSeason
@onready var map_picker: OptionButton = $StartOverlay/Center/Panel/Margin/Content/MapPicker
@onready var start_title: Label = $StartOverlay/Center/Panel/Margin/Content/StartTitle
@onready var start_body: Label = $StartOverlay/Center/Panel/Margin/Content/StartBody
@onready var result_next_map: Button = $EndOverlay/Center/Panel/Margin/Content/BtnNextMap
@onready var hotbar: HBoxContainer = $Hotbar
var _hotbar_buttons: Array[Button] = []

func _ready() -> void:
	if _run_has_ended():
		return
	
	board.bind_world(world)
	sfx = BogAudio.new()
	add_child(sfx)
	board.cell_pressed.connect(_on_cell_pressed)
	board.cell_dragged.connect(_on_cell_dragged)
	board.gate_quick_toggled.connect(_on_gate_quick_toggled)
	tool_picker.add_item("1. Inspect", BogWorld.Tool.INSPECT)
	tool_picker.add_item("2. Dig channel", BogWorld.Tool.DIG)
	tool_picker.add_item("3. Sluice gate", BogWorld.Tool.GATE)
	tool_picker.add_item("4. Plant vine", BogWorld.Tool.PLANT)
	tool_picker.add_item("5. Place Berry Net", BogWorld.Tool.BOOM)
	tool_picker.add_item("6. Erase", BogWorld.Tool.ERASE)
	tool_picker.add_item("7. Pump bed", BogWorld.Tool.PUMP)
	tool_picker.add_item("8. Paddle Wheel ($10)", BogWorld.Tool.WHEEL)
	tool_picker.add_item("9. Build bed ($6)", BogWorld.Tool.BUILD_BED)
	tool_picker.add_item("0. Build Levee ($2)", BogWorld.Tool.BUILD_LEVEE)
	tool_picker.add_item("Express Collector ($35)", BogWorld.Tool.BUILD_COLLECTOR)
	
	tool_picker.select(0)
	tool_picker.item_selected.connect(_on_tool_selected)
	_build_hotbar()
	_on_tool_selected(0)
	btn_pause.pressed.connect(_set_sim_speed.bind(0))
	btn_1x.pressed.connect(_set_sim_speed.bind(1))
	btn_4x.pressed.connect(_set_sim_speed.bind(4))
	_update_inspector()
	btn_upgrades.pressed.connect(_toggle_upgrades)
	btn_close_upgrades.pressed.connect(_close_upgrades)
	btn_upgrade_pump.pressed.connect(_on_buy_pump)
	btn_upgrade_wheel.pressed.connect(_on_buy_wheel)
	btn_upgrade_expand.pressed.connect(_on_buy_expand)
	btn_upgrade_auto.pressed.connect(_on_buy_or_toggle_auto)
	upgrade_overlay.hide()
	btn_restart.pressed.connect(_restart_run)
	btn_save.pressed.connect(_on_save_pressed)
	btn_load.pressed.connect(_on_load_pressed)
	result_next_season.pressed.connect(_start_next_season)
	result_restart.pressed.connect(_restart_run)
	result_sandbox.pressed.connect(_continue_sandbox)
	end_overlay.hide()
	btn_easy.pressed.connect(_on_start_difficulty.bind("easy"))
	btn_normal.pressed.connect(_on_start_difficulty.bind("normal"))
	btn_hard.pressed.connect(_on_start_difficulty.bind("hard"))
	start_overlay.show()
	_update_status()
	for control: Control in [
		tool_picker, btn_pause, btn_1x, btn_4x,
		btn_upgrades, btn_upgrade_pump, btn_upgrade_wheel,
		btn_upgrade_expand, btn_upgrade_auto, btn_close_upgrades,
		btn_save, btn_load, btn_restart, result_restart, result_sandbox, btn_normal, btn_hard, btn_easy,
		result_next_season, map_picker, result_next_map
	]:
		control.focus_mode = Control.FOCUS_NONE
	for idx in range(BogMaps.MAPS.size()):
		var m: Dictionary = BogMaps.MAPS[idx]
		map_picker.add_item(str(m["title"]), idx)
	map_picker.select(0)
	map_picker.item_selected.connect(_on_map_selected)
	_on_map_selected(0)
	result_next_map.pressed.connect(_start_next_map)

func _on_cell_pressed(cell: Vector2i) -> void:
	if _run_has_ended():
		return
	
	if _active_tool != BogWorld.Tool.INSPECT:
		var reason := world.apply_tool(_active_tool, cell)
		tool_status.text = "Tile updated!" if reason.is_empty() else reason
		_play_tool_sfx(_active_tool, reason.is_empty())
	
	_update_status()
	_update_inspector()

func _on_tool_selected(item_index: int) -> void:
	if _run_has_ended():
		return
	_active_tool = tool_picker.get_item_id(item_index)
	tool_status.text = str(TOOL_HINTS[_active_tool])
	board.set_preview_tool(_active_tool)
	
	if _active_tool == BogWorld.Tool.PUMP and world.pump_upgraded:
		tool_status.text = "7: Smart pump - Automatically closes adjacent gates before pumping water out of beds"
	_update_hotbar()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	
	if event.keycode == KEY_R:
		_restart_run()
		return
	
	if event.keycode == KEY_M:
		sfx.muted = not sfx.muted
		tool_status.text = "Audio MUTEDDDDD (M)" if sfx.muted else "Audio unmuted bro!!!!! (M)"
		return
	
	if _run_has_ended():
		return
	
	if start_overlay.visible:
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_on_start_difficulty(world.config.difficulty_id)
		return
	
	if upgrade_overlay.visible:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_U:
			_close_upgrades()
		return
	
	if event.keycode == KEY_ESCAPE and _active_tool != BogWorld.Tool.INSPECT:
		tool_picker.select(0)
		_on_tool_selected(0)
		return
	
	if event.keycode == KEY_U:
		_toggle_upgrades()
		return
	
	if event.keycode == KEY_SPACE:
		_set_sim_speed(_last_play_speed if sim_speed == 0 else 0)
		return
	
	if event.keycode == KEY_TAB:
		_set_sim_speed(4 if sim_speed != 4 else 1)
		get_viewport().set_input_as_handled()
		return
	
	var idx := -1
	if event.keycode == KEY_0:
		idx = 9
	elif event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
		idx = 10
	elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
		idx = int(event.keycode) - int(KEY_1)
	
	if idx >= 0 and idx < tool_picker.item_count:
		tool_picker.select(idx)
		_on_tool_selected(idx)
	

func _process(delta: float) -> void:
	board.advance_popups(delta)
	var heard_collect := false
	var heard_lost := false
	for event: Dictionary in world.events:
		var text := str(event["text"])
		board.spawn_popup(event["cell"], text, event["color"])
		if text.begins_with("+"):
			heard_collect = true
		else:
			heard_lost = true
	
	world.events.clear()
	
	if heard_collect:
		sfx.play("collect", 0.08)
	if heard_lost:
		sfx.play("lost", 0.06)
	if _run_has_ended() or sim_speed == 0:
		return
	
	_sim_accumulator += delta * float(sim_speed)
	
	var steps := 0
	while _sim_accumulator >= BogWorld.TICK_SECONDS and steps < 24:
		_sim_accumulator -= BogWorld.TICK_SECONDS
		
		world.step_water()
		world.step_crops()
		
		world.berry_tick += 1
		if world.berry_tick >= BogWorld.BERRY_STEP_TICKS:
			world.berry_tick = 0
			world.step_berries()
		
		world.step_auto_sluice()
		var weather_change := world.step_weather()
		if weather_change == "started":
			_on_weather_started()
		elif weather_change == "ended":
			tool_status.text = "Weather returned to... NORMAL!"
		steps += 1
		
		if run_state == RunState.PLAYING:
			season_left = maxf(0.0, season_left - BogWorld.TICK_SECONDS)
			
			if world.berries_collected >= world.season_quota:
				_finish_run(true)
			elif season_left <= 0.0:
				_finish_run(false)
		
		if _run_has_ended():
			_sim_accumulator = 0.0
			break
	
	_sim_accumulator = minf(_sim_accumulator, BogWorld.TICK_SECONDS)
	
	if steps > 0:
		_update_status()
		_update_inspector()
		board.queue_redraw()
	
	
	if not _run_has_ended():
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
				var remaining := maxf(0.0, world.config.drown_seconds - world.submerged_time[i])
				crop_status = "DROWNING: %.1fs remaining!" % remaining
			else:
				var remaining := maxf(0.0, world.config.grow_seconds - world.vine_age[i])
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

func _toggle_upgrades() -> void:
	if _run_has_ended():
		return
	if upgrade_overlay.visible:
		_close_upgrades()
		return
	
	_speed_before_upgrades = sim_speed
	_set_sim_speed(0)
	upgrade_overlay.show()
	_update_upgrades_ui()

func _apply_upgrades_result(reason: String, success_msg: String) -> void:
	tool_status.text = success_msg if reason.is_empty() else reason
	sfx.play("upgrade" if reason.is_empty() else "error")
	_update_status()
	board.queue_redraw()

func _on_buy_pump() -> void:
	if _run_has_ended():
		return
	_apply_upgrades_result(world.buy_pump_upgrade(), "Smart pump installed!")

func _on_buy_wheel() -> void:
	if _run_has_ended():
		return
	_apply_upgrades_result(world.buy_wheel_upgrade(), "Paddle Wheel unlocked (Key 8)!")

func _on_buy_expand() -> void:
	if _run_has_ended():
		return
	_apply_upgrades_result(world.buy_expansion_upgrade(), "Bog Expansion unlocked (Keys 9, 0, Collector + Remodel)!")

func _on_buy_or_toggle_auto() -> void:
	if _run_has_ended():
		return
	if world.auto_sluice_unlocked:
		world.auto_sluice_enabled = not world.auto_sluice_enabled
		tool_status.text = 'Auto-Sluice ONNN' if world.auto_sluice_enabled else "Auto-Sluice off :("
		_update_status()
		return
	_apply_upgrades_result(world.buy_auto_sluice_upgrade(), "Auto-Sluice installed and ON!")

func _update_upgrades_ui() -> void:
	upgrade_cash.text = "Cash: $%d" % world.money
	
	btn_upgrade_pump.disabled = world.pump_upgraded or world.money < world.config.upgrade_pump_cost
	btn_upgrade_pump.text = (
		"[OWNED] Smart Pump - Auto-closes bed gates when pumping"
		if world.pump_upgraded
		else "Smart Pump ($%d) - Auto closes bed getas when pumping" % world.config.upgrade_pump_cost
	)
	
	btn_upgrade_wheel.disabled = world.wheel_unlocked or world.money < world.config.upgrade_wheel_cost
	btn_upgrade_wheel.text = (
		"[OWNED] Paddle Wheel - Key 8 ($10), click to roatet"
		if world.wheel_unlocked
		else "Paddle Wheel ($%d) - Unlocks directional current boosters" % world.config.upgrade_wheel_cost
	)
	btn_upgrade_expand.disabled = world.expansion_unlocked or world.money < world.config.upgrade_expansion_cost
	btn_upgrade_expand.text = (
		"[OWNED] Bog Expansion - You get to build beds, levees, collectors, and remodeling, im not telling you what remodelling means!"
		if world.expansion_unlocked
		else "Bog Expansion ($%d) - Build new beds, levees, collectors," % world.config.upgrade_expansion_cost
	)
	if world.auto_sluice_unlocked:
		btn_upgrade_auto.disabled = false
		btn_upgrade_auto.text = (
			"Auto-Sluice: OIN - Click to pause automation"
			if world.auto_sluice_enabled
			else "Auto-Sluice: OFF - Click to resume automation" 
		)
	else:
		btn_upgrade_auto.disabled = world.money < world.config.upgrade_auto_sluice_cost
		btn_upgrade_auto.text = "Auto-Sluice ($%d) - Auto harvest & auto drain riope beds" % world.config.upgrade_auto_sluice_cost

func _update_status() -> void:
	var time_text := "--" if run_state == RunState.SANDBOX else _format_time(season_left)
	var mode_tag := "Sandbox" if run_state == RunState.SANDBOX else "Season %d" % world.season_number
	score_label.text =  "%s: %d  /  %d\nCash: $%d   Time:  %s\nLost: %d   Loose: %d" % [
		mode_tag,
		world.berries_collected,
		world.season_quota,
		world.money,
		time_text, 
		world.berries_lost,
		world.berries.size()
	]
	
	if world.active_event != BogWorld.WeatherEvent.NONE:
		var ev_name := "Rainstorm" if world.active_event == BogWorld.WeatherEvent.RAINSTORM else ("Jam 2x!" if world.active_event == BogWorld.WeatherEvent.JAM_FESTIVAL else "Dry Spell")
		score_label.text += "\nEvent: %s (%ds)" % [ev_name, ceili(world.event_time_left)]
	
	var ended := _run_has_ended()
	
	btn_save.disabled = ended
	btn_load.disabled = ended  or not FileAccess.file_exists(BogSave.SAVE_PATH)
	tool_picker.disabled = ended
	btn_pause.disabled = ended
	btn_1x.disabled = ended 
	btn_4x.disabled = ended
	
	btn_pause.text = "Paused" if sim_speed == 0 else "Pause"
	btn_1x.text = "[1x]" if sim_speed == 1 else "1x"
	btn_4x.text = "[4x]" if sim_speed == 4 else "4x"
	
	btn_upgrades.disabled = ended 
	btn_upgrades.text = "Upgrades (!)" if (not ended and world.has_affordable_upgrade()) else "Upgrades"
	if upgrade_overlay.visible:
		_update_upgrades_ui()
	_update_hotbar()

func _run_has_ended() -> bool:
	return run_state == RunState.WON or run_state == RunState.LOST

func _set_sim_speed(speed: int) -> void:
	if _run_has_ended():
		return 
	
	sim_speed = speed
	if speed > 0:
		_last_play_speed = speed
	
	if speed == 0:
		_sim_accumulator = 0.0
	
	_update_status()

func _format_time(value: float) -> String:
	var seconds := ceili(maxf(0.0, value))
	var minutes := floori(float(seconds) / 60.0)
	return "%d:%02d" % [minutes, seconds % 60]

func _finish_run(won: bool) -> void:
	if _run_has_ended():
		return
	
	run_state = RunState.WON if won else RunState.LOST
	sim_speed = 0
	
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.hovered_cell = BogWorld.NO_CELL
	board.queue_redraw()
	
	var base_bonus := world.config.season_bonus_per_level * world.season_number
	var eff_bonus := _season_efficiency_bonus()
	
	result_title.text = (
		"Season %d quota met!"
		if won
		else "Season %d over"
	) % world.season_number
	
	result_stats.text = "Season harvest: %d  /  %d\nLifetime collected: %d\nLost:  %d  Cash:  $%d\nTime remaining: %s" % [
		world.berries_collected,
		world.season_quota,
		world.total_berries_collected,
		world.berries_lost,
		world.money,
		_format_time(season_left)
	]
	result_next_season.visible = won
	result_next_season.text = "Start Season  %d  (+$%d + $%d bonus)" % [
		world.season_number + 1,
		base_bonus,
		eff_bonus 
	]
	
	var next_id := BogMaps.next_map_id(world.map_id)
	result_next_map.visible = won and not next_id.is_empty()
	if result_next_map.visible:
		result_next_map.text = "Next Map: %s" % BogMaps.get_map(next_id)["title"]
	
	sfx.play("win" if won else "lose")
	upgrade_overlay.hide()
	end_overlay.show()
	_update_status()

func _continue_sandbox() -> void:
	run_state = RunState.SANDBOX
	_sim_accumulator = 0.0
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	end_overlay.hide()
	
	_set_sim_speed(1)
	tool_status.text = "Sandbox: no deadliness! Just keep growing... growing... The farm must grow"

func _restart_run() -> void:
	get_tree().reload_current_scene()

func _on_save_pressed() -> void:
	if _run_has_ended():
		return
	
	var reason := BogSave.write_run(
		world,
		season_left,
		run_state == RunState.SANDBOX
	)
	tool_status.text = "Run saved" if reason.is_empty() else reason
	_update_status()

func _on_load_pressed() -> void:
	if _run_has_ended():
		return
	
	var loaded := BogSave.read_run()
	if loaded.has("error"):
		tool_status.text = str(loaded["error"])
		return
	
	world = loaded["world"]
	season_left = float(loaded["season_left"])
	run_state = RunState.SANDBOX if bool(loaded["sandbox"]) else RunState.PLAYING
	
	sim_speed = 0
	_sim_accumulator = 0.0
	
	board.selected_cell = BogWorld.NO_CELL
	board.hovered_cell = BogWorld.NO_CELL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.bind_world(world)
	end_overlay.hide()
	start_overlay.hide()
	upgrade_overlay.hide()
	
	var inspect_index := tool_picker.get_item_index(BogWorld.Tool.INSPECT)
	tool_picker.select(inspect_index)
	_on_tool_selected(inspect_index)
	
	_update_status()
	_update_inspector()
	tool_status.text = "Loaded and paused! choose eith3r 1x spd or 4x"
	
	if run_state == RunState.PLAYING:
		if world.berries_collected >= world.season_quota:
			_finish_run(true)
		elif season_left <= 0.0:
			_finish_run(false)

func _on_cell_dragged(cell: Vector2i) -> void:
	if _run_has_ended():
		return
	
	if _active_tool in [BogWorld.Tool.DIG, BogWorld.Tool.PLANT, BogWorld.Tool.BOOM, BogWorld.Tool.ERASE, BogWorld.Tool.BUILD_BED, BogWorld.Tool.BUILD_LEVEE]:
		var reason := world.apply_tool(_active_tool, cell)
		if reason.is_empty():
			tool_status.text = "Tile updated!"
			sfx.play("place", 0.08)
	
	_update_status()
	_update_inspector()

func _on_gate_quick_toggled(cell: Vector2i) -> void:
	if _run_has_ended():
		return
	
	var fixture := world.fixtures[BogWorld.index_of(cell)]
	if fixture == BogWorld.Fixture.GATE_CLOSED or fixture == BogWorld.Fixture.GATE_OPEN:
		world.apply_tool(BogWorld.Tool.GATE, cell)
		tool_status.text = "Gate toggled!"
		sfx.play("gate", 0.05)
	
	elif BogWorld.is_wheel(fixture):
		world.apply_tool(BogWorld.Tool.WHEEL, cell)
		tool_status.text = "Paddle Wheel ROTETD!"
		sfx.play("place", 0.08)
	
	_update_status()
	_update_inspector()

func _start_next_season() -> void:
	if run_state != RunState.WON:
		return
	
	world.advance_season(_season_efficiency_bonus())
	season_left = world.config.season_seconds
	run_state = RunState.PLAYING
	_sim_accumulator = 0.0
	
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	end_overlay.hide()
	
	_set_sim_speed(1)
	tool_status.text = "Season %d started. Collect %d berries." % [
		world.season_number,
		world.season_quota
	]

func _play_tool_sfx(tool: int, ok: bool) -> void:
	if not ok:
		sfx.play("error")
		return
	
	match tool:
		BogWorld.Tool.GATE:
			sfx.play("gate", 0.05)
		BogWorld.Tool.PUMP:
			sfx.play("pump", 0.04)
		_:
			sfx.play("place", 0.08)

func _close_upgrades() -> void:
	if not upgrade_overlay.visible:
		return
	upgrade_overlay.hide()
	if _speed_before_upgrades > 0:
		_set_sim_speed(_speed_before_upgrades)
	else:
		_update_status()

func _on_start_difficulty(difficulty_id: String) -> void:
	var map_id := str(BogMaps.MAPS[map_picker.selected]["id"])
	world = BogWorld.new(BogConfig.load_preset(difficulty_id), map_id)
	season_left = world.config.season_seconds
	run_state = RunState.PLAYING
	_sim_accumulator = 0.0
	board.selected_cell = BogWorld.NO_CELL
	board.bind_world(world)
	start_overlay.hide()
	sfx.play("gate")
	_set_sim_speed(1)
	_update_inspector()
	tool_status.text = "%s (%s) started!" % [BogMaps.get_map(map_id)["title"], world.config.display_name]

func _on_map_selected(idx: int) -> void:
	var m: Dictionary = BogMaps.MAPS[idx]
	start_title.text = str(m["title"])
	start_body.text = "%s:\n\"%s\"\n\nHotkeys: 1 - 0 and (-) - Tools | RightClick: Gate  |  Space: Pause  |  U: upgrades  | M: Mute  | R: Restart" % [
		str(m["speaker"]),
		str(m["story"])
	]

func _start_next_map() -> void:
	var next_id := BogMaps.next_map_id(world.map_id)
	if run_state != RunState.WON or next_id.is_empty():
		return
	
	var current_diff := world.config.difficulty_id
	world = BogWorld.new(BogConfig.load_preset(current_diff), next_id)
	season_left = world.config.season_seconds
	run_state = RunState.PLAYING
	_sim_accumulator = 0.0
	
	board.selected_cell = BogWorld.NO_CELL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.bind_world(world)
	end_overlay.hide()
	
	for idx in range(BogMaps.MAPS.size()):
		if str(BogMaps.MAPS[idx]["id"]) == next_id:
			map_picker.select(idx)
			_on_map_selected(idx)
			break
	
	_set_sim_speed(0)
	start_overlay.show()
	

func _season_efficiency_bonus() -> int:
	var speed_bonus := int(season_left / 15.0) * 2
	var neat_bonus := 15 if world.berries_lost == 0 else 0 
	return speed_bonus + neat_bonus

func _build_hotbar() -> void:
	var labels := [
		"1:Insp", "2:Dig", "3:Gate", "4:Plant", "5:Net",
		"6:Erase", "7:Pump", "8:Wheel", "9:Bed", "0:Levee", "-:Expr"
	]
	for idx in range(tool_picker.item_count):
		var btn := Button.new()
		btn.text = labels[idx] if idx < labels.size() else tool_picker.get_item_text(idx)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(_on_hotbar_pressed.bind(idx))
		hotbar.add_child(btn)
		_hotbar_buttons.append(btn)
	_update_hotbar()

func _on_hotbar_pressed(idx: int) -> void:
	if _run_has_ended():
		return
	tool_picker.select(idx)
	_on_tool_selected(idx)

func _update_hotbar() -> void:
	var ended := _run_has_ended()
	for idx in range(_hotbar_buttons.size()):
		var btn := _hotbar_buttons[idx]
		var tool_id := tool_picker.get_item_id(idx)
		var locked := (
			(tool_id == BogWorld.Tool.WHEEL and not world.wheel_unlocked)
			or (tool_id in [BogWorld.Tool.BUILD_BED, BogWorld.Tool.BUILD_LEVEE, BogWorld.Tool.BUILD_COLLECTOR] and not world.expansion_unlocked)
		)
		btn.disabled = ended or locked
		btn.modulate = Color("#ffe27a") if tool_id == _active_tool else (Color(0.6, 0.6, 0.6) if locked else Color.WHITE)

func _on_weather_started() -> void:
	sfx.play("upgrade")
	match world.active_event:
		BogWorld.WeatherEvent.RAINSTORM:
			tool_status.text = "EVENT: Spring Rainstorms! Beds are slowly filling with... RAINWAATTTETRTERTRET!"
		BogWorld.WeatherEvent.JAM_FESTIVAL:
			tool_status.text = "EVENT: JAMM Festival! Berry prices are DOUBLED for 22s! What is a jam festival? Why does it last less than it takes to drink a soda? Why are YOU so inquisitive?"
		BogWorld.WeatherEvent.DRY_SPELL:
			tool_status.text = "EVENT: DRYYY Spell! Reservoirs are weakened but vines grow 30% faster! This isnt realistic at all id ont think!"
