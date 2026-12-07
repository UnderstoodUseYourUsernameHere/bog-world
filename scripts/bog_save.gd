class_name BogSave
extends RefCounted

const SAVE_PATH := "user://bog_save.json"
const VERSION := 1

const LAYER_RULES := {
	"ground": [BogWorld.Ground.BED, true],
	"fixtures": [BogWorld.Fixture.EXPRESS_COLLECTOR, true],
	"vines": [BogWorld.Vine.RIPE, true],
	"water": [1_000_000.0, false],
	"vine_age": [10_000.0 + 1.0, false],
	"submerged_time": [10_000.0 + 1.0, false]
}

static func write_run(world: BogWorld, season_left: float, sandbox: bool) -> String:
	var berry_cells: Array = []
	for cell in world.berries:
		berry_cells.append([cell.x, cell.y])
	
	var data := {
		"map_id": world.map_id,
		"version": VERSION,
		"width": BogWorld.WIDTH,
		"height": BogWorld.HEIGHT,
		"ground": Array(world.ground),
		"active_event": world.active_event,
		"event_time_left": world.event_time_left,
		"event_cooldown": world.event_cooldown,
		"fixtures": Array(world.fixtures),
		"vines": Array(world.vines),
		"water": Array(world.water),
		"vine_age": Array(world.vine_age),
		"submerged_time": Array(world.submerged_time),
		"berries": berry_cells,
		"berry_tick": world.berry_tick,
		"berries_collected": world.berries_collected,
		"berries_lost": world.berries_lost,
		"money": world.money, 
		"pump_upgraded": world.pump_upgraded,
		"wheel_unlocked": world.wheel_unlocked,
		"expansion_unlocked": world.expansion_unlocked,
		"auto_sluice_unlocked": world.auto_sluice_unlocked,
		"auto_sluice_enabled": world.auto_sluice_enabled,
		"season_number": world.season_number,
		"season_quota": world.season_quota,
		"total_berries_collected": world.total_berries_collected,
		"difficulty": world.config.difficulty_id,
		"built_flags": Array(world.built_flags),
		"season_left": season_left,
		"sandbox": sandbox,
	}
	
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return "Save failed: %s" % error_string(FileAccess.get_open_error())
	
	file.store_string(JSON.stringify(data, "\t", true, true))
	file.flush()
	var write_error := file.get_error()
	file.close()
	
	if write_error != OK:
		return "Save failed: %s" % error_string(write_error)
	
	return ""

static func read_run() -> Dictionary:
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {"error": "No save fioole found"}
	
	if file.get_length() > 2_000_000:
		file.close()
		return {"error": "Save file is unexpectreddly large?"}
	
	var text := file.get_as_text()
	file.close()
	
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {"error": "Save contains invalid JSON"}
	
	if typeof(parser.data) != TYPE_DICTIONARY:
		return {"error": "Invalid save format!"}
	
	var data: Dictionary = parser.data
	
	if (
		data.get("version") != VERSION
		or data.get("width") != BogWorld.WIDTH
		or data.get("height") != BogWorld.HEIGHT
	):
		return {"error": "Save is from an incompatible version or map"}
	
	var count := BogWorld.WIDTH * BogWorld.HEIGHT
	
	for key: String in LAYER_RULES:
		var rule: Array = LAYER_RULES[key]
		var values: Variant = data.get(key)
		
		if typeof(values) != TYPE_ARRAY:
			return {"error": "Missing save layer: %s" % key}
		if values.size() != count:
			return {"error": "Invalid value in save_layer: %s" % key}
		
		for value: Variant in values:
			if not _valid_number(value, float(rule[0]), bool(rule[1])):
				return {"error": "Invalid value in save layer: %s" % key}
	
	for key: String in ["money", "berries_collected", "berries_lost"]:
		if not _valid_number(data.get(key), 1_000_000_000.0, true):
			return {"error": "Invalid saved counter: %s" % key}
	
	if not _valid_number(data.get("berry_tick"), BogWorld.BERRY_STEP_TICKS - 1, true):
		return {"error": "Invalid saved berry timer"}
	
	if not _valid_number(data.get("season_left"), 10_000.0, false):
		return {"error": "Invalid saved season timer!"}
	
	if typeof(data.get("pump_upgraded")) != TYPE_BOOL:
		return {"error": "Invalid saved pump state!"}
	
	if typeof(data.get("sandbox")) != TYPE_BOOL:
		return {"error": "Invalid saved session mode"}
	
	var saved_wheel: Variant = data.get("wheel_unlocked", false)
	var saved_expansion: Variant = data.get("expansion_unlocked", false)
	var saved_auto_unlocked: Variant= data.get("auto_sluice_unlocked", false)
	var saved_auto_enabled: Variant = data.get("auto_sluice_enabled", false)
	if (
		typeof(saved_wheel) != TYPE_BOOL
		or typeof(saved_expansion) != TYPE_BOOL
		or typeof(saved_auto_unlocked) != TYPE_BOOL
		or typeof(saved_auto_enabled) != TYPE_BOOL
	):
		return {"error": "Invalid saved upgrade state!"}
	
	if bool(saved_auto_enabled) and not bool(saved_auto_unlocked):
		return {"error": "Auto-sluice cannot be enabled whuele locked"}
	
	var saved_season: Variant = data.get("season_number", 1)
	var saved_quota: Variant = data.get("season_quota", BogWorld.HARVEST_QUOTA)
	var saved_total: Variant = data.get(
		"total_berries_collected",
		data["berries_collected"]
	)
	
	if not _valid_number(saved_season, 10_000_0, true) or int(saved_season) < 1:
		return {"error": "Invalid saved season number"}
	if not _valid_number(saved_quota, 1_000_000_000.0, true) or int(saved_quota) < 1:
		return {"error": "Invalid saved season quota!"}
	if not _valid_number(saved_total, 1_000_000_000.0, true):
		return {"error": "Invalid saved lifetime harvest"}
	if int(saved_total) < int(data["berries_collected"]):
		return {"error": "Lifetime harvest cannot be smaller than season harvest bro!"}
	var saved_diff: Variant = data.get("difficulty", "normal")
	if typeof(saved_diff) != TYPE_STRING or not str(saved_diff) in ["easy", "normal", "hard"]:
		return {"error": "Invalid saved difficulty!"}
	var saved_map: Variant = data.get("map_id", "twin_beds")
	if typeof(saved_map) != TYPE_STRING:
		return {"error": "Invalid saved map ID!"}
	var raw_flags: Variant = data.get("built_flags", [])
	if typeof(raw_flags) != TYPE_ARRAY:
		return {"error": "Invalid saved build flags!!!!!!!!!!"}
	if raw_flags.size() == count:
		for f_val: Variant in raw_flags:
			if not _valid_number(f_val, 3.0, true):
				return {"error": "Invalid value in saved build flags"}
	
	var raw_berries: Variant = data.get("berries")
	if typeof(raw_berries) != TYPE_ARRAY:
		return {"error": "Missing saved berries"}
	if raw_berries.size() > 10_000:
		return {"error": "WAY too many saved berries"}
	
	var restored_berries: Array[Vector2i] = []
	for pair: Variant in raw_berries:
		if typeof(pair) != TYPE_ARRAY:
			return {"error": "Invalid saved berry position!"}
		if pair.size() != 2:
			return {"error": "Invalid saved berry position"}
		if (
			not _valid_number(pair[0], BogWorld.WIDTH - 1, true)
			or not _valid_number(pair[1], BogWorld.HEIGHT - 1, true)
		):
			return {"error": "Saved berry is... outside the board?"}
		
		restored_berries.append(Vector2i(int(pair[0]), int(pair[1])))
	
	var restored := BogWorld.new(BogConfig.load_preset(str(saved_diff)), str(saved_map))
	restored.ground = PackedByteArray(data["ground"])
	restored.fixtures = PackedByteArray(data["fixtures"])
	restored.vines = PackedByteArray(data["vines"])
	restored.water = PackedFloat32Array(data["water"])
	restored.vine_age = PackedFloat32Array(data["vine_age"])
	restored.submerged_time = PackedFloat32Array(data["submerged_time"])
	
	restored.berries = restored_berries
	restored.berry_tick = int(data["berry_tick"])
	restored.berries_collected = int(data["berries_collected"])
	restored.berries_lost = int(data["berries_lost"])
	restored.money = int(data["money"])
	restored.pump_upgraded = bool(data["pump_upgraded"])
	
	restored.wheel_unlocked = bool(saved_wheel)
	restored.expansion_unlocked = bool(saved_expansion)
	restored.auto_sluice_unlocked = bool(saved_auto_unlocked)
	restored.auto_sluice_enabled = bool(saved_auto_enabled)
	restored.season_number = int(saved_season)
	restored.season_quota = int(saved_quota)
	restored.total_berries_collected = int(saved_total)
	for idx in range(restored_berries.size()):
		restored.berry_ids.append(idx + 1)
	restored._next_berry_id = restored_berries.size() + 1
	if raw_flags.size() == count:
		restored.built_flags = PackedByteArray(raw_flags)
	restored.active_event = clampi(int(data.get("active_event", 0)), 0, 3)
	restored.event_time_left = maxf(0.0, float(data.get("event_time_left", 0.0)))
	restored.event_cooldown = maxf(5.0, float(data.get("event_cooldown", 50.0)))
	
	restored.outgoing_flow.fill(0.0)
	
	return {
		"world": restored,
		"season_left": float(data["season_left"]),
		"sandbox": bool(data["sandbox"])
	}

static func _valid_number(value: Variant, maximum: float, whole: bool) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	
	var number := float(value)
	
	if not is_finite(number) or number < 0.0 or number > maximum:
		return false
	
	return not whole or number == floorf(number)
