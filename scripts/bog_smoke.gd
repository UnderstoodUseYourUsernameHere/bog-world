extends SceneTree

var failures := 0

func _init() -> void:
	var world := BogWorld.new()
	
	_expect(world.ground.size() == 384, "Expected 384 ground cells.")
	_expect(world.fixtures.size() == 384, "Expected 384 fixture cells.")
	_expect(world.vines.size() == 384, "Expected 384 vine cells.")
	_expect(world.vines.count(BogWorld.Vine.RIPE) == 8, "Expected eight ripe vines.")
	_expect(world.vines.count(BogWorld.Vine.YOUNG) == 8, "Expected eight young vines.")
	
	var landmarks := {
		Vector2i(2, 7): BogWorld.Fixture.RESERVOIR,
		Vector2i(6, 4): BogWorld.Fixture.GATE_CLOSED,
		Vector2i(13, 4): BogWorld.Fixture.GATE_OPEN,
		Vector2i(6, 11): BogWorld.Fixture.GATE_CLOSED,
		Vector2i(13, 11): BogWorld.Fixture.GATE_CLOSED,
		Vector2i(20, 9): BogWorld.Fixture.COLLECTOR,
		Vector2i(22, 7): BogWorld.Fixture.DRAIN
	}
	
	for cell: Vector2i in landmarks:
		var i := BogWorld.index_of(cell)
		_expect(world.fixtures[i] == landmarks[cell], "Wrong fixture at %s." % [cell])
		_expect(world.ground[i] == BogWorld.Ground.CHANNEL, "Expected channel at %s." % [cell])
	
	if failures == 0:
		print("PASSSSSSSS: bog smoke tests!!!!!")
	quit(0 if failures == 0 else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
