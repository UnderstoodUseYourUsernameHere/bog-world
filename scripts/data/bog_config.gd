class_name BogConfig
extends Resource

@export var difficulty_id: String = "normal"
@export var display_name: String = "Normal"

@export_group("Economy")
@export var starting_cash: int = 50
@export var berry_sale_price: int = 5
@export var express_berry_price: int = 8
@export var refund_ratio: float = 0.5
@export var season_bonus_per_level: int = 25

@export_group("Tool Costs")
@export var cost_dig: int = 2
@export var cost_gate: int = 18
@export var cost_plant: int = 3
@export var cost_net: int = 3
@export var cost_wheel: int = 10
@export var cost_bed: int = 6
@export var cost_levee: int = 2
@export var cost_collector: int = 35

@export_group("Upgrade Costs")
@export var upgrade_pump_cost: int = 60
@export var upgrade_wheel_cost: int = 75
@export var upgrade_expansion_cost: int = 90
@export var upgrade_auto_sluice_cost: int = 120

@export_group("Crop & Season Timers")
@export var grow_seconds: float = 25.0
@export var drown_seconds: float = 20.0
@export var berries_per_vine: int = 4
@export var season_seconds: float = 300.0

@export_group("Quotas")
@export var starting_quota: int = 30
@export var quota_base_step: int = 49
@export var quota_step_growth: int = 20

static func load_preset(id: String) -> BogConfig:
	var path := "res://data/economy_%s.tres" % id
	if ResourceLoader.exists(path):
		var loaded := load(path) as BogConfig
		if loaded != null:
			return loaded
	
	var cfg := BogConfig.new()
	cfg.difficulty_id = id
	match id:
		"easy":
			cfg.display_name = "Easy"
			cfg.starting_cash = 80
			cfg.berry_sale_price = 6
			cfg.express_berry_price = 9
			cfg.season_bonus_per_level = 35
			cfg.grow_seconds = 18.0
			cfg.drown_seconds = 28.0
			cfg.season_seconds = 360.0
			cfg.starting_quota = 25
			cfg.quota_base_step = 35
			cfg.quota_step_growth = 15
		"hard":
			cfg.display_name = "Hard"
			cfg.starting_cash = 40
			cfg.berry_sale_price = 4
			cfg.express_berry_price = 7
			cfg.season_bonus_per_level = 20
			cfg.cost_gate = 20
			cfg.grow_seconds = 30.0
			cfg.drown_seconds = 16.0
			cfg.season_seconds = 240.0
			cfg.starting_quota = 40
			cfg.quota_base_step = 55
			cfg.quota_step_growth = 25
		_:
			cfg.difficulty_id = "normal"
			cfg.display_name = "Normal"
	return cfg
