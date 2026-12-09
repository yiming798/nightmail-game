extends SceneTree
## Run: Godot --headless --path godot --script res://gameplay/journey_test.gd
const Journey = preload("res://gameplay/journey.gd")
var failures := 0
var assertions := 0

func _init() -> void:
	_test_discovery_and_distance()
	_test_haul_requires_release_and_recovers()
	_test_harbor_before_postoffice()
	_test_garden_world_progress()
	_test_bridge_material_routes()
	_test_signal_feedback_and_cancellation()
	_test_complete_routes()
	_test_save_roundtrip()
	_test_bad_save()
	_test_journal_and_event_idempotence()
	print("JOURNEY TESTS: %d assertions, %d failures" % [assertions, failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)

func _advance(game, seconds: float, x: float, controls: Dictionary = {}) -> Array:
	var events: Array = []
	for _i in range(int(ceil(seconds / 0.05))):
		events.append_array(game.step(0.05, x, controls))
	return events

func _haul(game) -> void:
	game.interact("harbor", 1050.0)
	var resting := false
	for _i in range(1000):
		if game.state.activity != "harbor":
			break
		if game.state.harbor.tension > 0.73:
			resting = true
		elif game.state.harbor.tension < 0.20:
			resting = false
		game.step(0.05, 1050.0, {"pull": not resting})
	_check(game.state.harbor.phase == "ready", "controlled pull/release lifts the cage")

func _garden(game) -> void:
	game.interact("well", 1540.0)
	game.interact("bed_west", 1685.0)
	game.interact("bed_east", 1845.0)
	game.interact("garden_radio", 1750.0)
	_advance(game, 18.1, 2140.0)

func _bridge(game) -> void:
	for id in ["wood_0", "wood_1", "wood_2"]:
		for point in game.hotspots():
			if point.id == id:
				game.interact(id, point.x)
	for _i in range(3):
		game.interact("bridge", 2230.0)

func _signal(game) -> void:
	game.interact("signal", 3040.0)
	for _i in range(8):
		game.action("signal_turn", 3040.0, 1.0)
	_advance(game, 2.5, 3040.0)

func _test_discovery_and_distance() -> void:
	var game = Journey.new()
	_check(game.hotspots().size() == 12, "all actionable world objects are discoverable")
	_check(game.nearest(740.0).id == "wood_0", "nearest identifies visible wood")
	_check(game.nearest(NAN).is_empty(), "invalid actor coordinate is rejected")
	_check(not game.interact("wood_0", 300.0).ok, "wood cannot be gathered at a distance")
	_check(not game.interact("invented", 300.0).ok, "unknown object does not mutate state")
	_check(game.interact("wood_0", 740.0).ok, "wood is gathered in reach")
	_check(not game.interact("wood_0", 740.0).ok and game.state.inventory.wood == 1, "wood reward is unique")
	_check(game.nearest(740.0).is_empty(), "gathered wood disappears from discoverable hotspots")

func _test_haul_requires_release_and_recovers() -> void:
	var game = Journey.new()
	game.interact("postoffice", 320.0)
	game.interact("harbor", 1050.0)
	var events := _advance(game, 20.0, 1050.0, {"pull": true})
	_check(game.state.harbor.slips > 0, "unbroken pulling causes visible slips")
	_check(not game.state.harbor.recovered, "holding one button forever cannot win the net challenge")
	_check(_count_events(events, "rope_slip") > 0, "slips expose feedback events")
	game.action("cancel", 1050.0)
	_haul(game)
	_check(game.state.harbor.recovered and game.state.mail.delivered.has("fisher"), "recovering the wet letter delivers it")
	_check(game.state.inventory.wood == 1, "first net awards one repair material")
	_haul(game)
	_check(game.state.inventory.wood == 2 and game.state.harbor.hauls == 2, "repeat challenge supplies alternative material")
	_check(game.state.mail.delivered.size() == 1, "repeat net does not duplicate a letter")
	game.interact("harbor", 1050.0)
	_advance(game, 1.0, 1050.0, {"pull": true})
	var height: float = game.state.harbor.height
	game.step(0.05, 1300.0, {"pull": true})
	_check(game.state.activity == "" and game.state.harbor.height == height, "walking away releases rope without remote lifting")
	_haul(game)
	_check(game.state.harbor.hauls == 3, "abandoned net remains recoverable")

func _test_harbor_before_postoffice() -> void:
	var game = Journey.new()
	_haul(game)
	_check(game.state.harbor.recovered and game.state.mail.delivered.is_empty(), "free exploration may recover lost mail before taking bag")
	game.interact("postoffice", 320.0)
	_check(game.state.mail.delivered == ["fisher"], "taking the bag reconciles the already recovered letter")

func _test_garden_world_progress() -> void:
	var game = Journey.new()
	_check(not game.interact("garden_radio", 1750.0).ok, "radio explains that its letter is at the postoffice")
	_check(not game.interact("bed_west", 1685.0).ok, "empty can cannot water")
	game.interact("well", 1540.0)
	game.interact("bed_west", 1685.0)
	game.interact("bed_west", 1685.0)
	_check(game.state.inventory.water == 1, "already watered bed consumes no duplicate water")
	_advance(game, 20.0, 320.0)
	_check(game.state.garden.beds.west.growth == 0.0, "water alone does not replace the letter broadcast")
	game.interact("postoffice", 320.0)
	game.interact("garden_radio", 1750.0)
	_advance(game, 19.0, 2230.0)
	_check(game.state.garden.beds.west.growth == 1.0, "wet flower grows while player is elsewhere")
	_check(not game.state.garden.bloomed, "one watered bed cannot complete the two-bed task")
	game.interact("bed_east", 1845.0)
	var events := _advance(game, 19.0, 1050.0)
	_check(game.state.garden.bloomed and game.state.mail.delivered.has("gardener"), "two blooms deliver the garden letter")
	_check(_count_events(events, "bloom") == 1, "bloom feedback occurs once")
	_check(_count_events(_advance(game, 20.0, 1050.0), "bloom") == 0, "offscreen growth does not retrigger completion")

func _test_bridge_material_routes() -> void:
	var game = Journey.new()
	_check(not game.interact("bridge", 2230.0).ok, "empty inventory cannot place a board")
	for n in range(3):
		_haul(game)
		game.interact("bridge", 2230.0)
		_check(game.state.bridge.boards == n + 1, "each repair places exactly one physical bridge segment")
		_check(game.state.bridge.built == (n == 2), "bridge complete only after the third segment")
		_check(game.state.inventory.wood == 0, "each bridge segment costs exactly one wood")
	game.interact("bridge", 2230.0)
	_check(game.state.inventory.wood == 0 and game.state.bridge.boards == 3, "revisiting repaired bridge consumes no materials")
	var collected = Journey.new()
	_bridge(collected)
	_check(collected.state.bridge.built and collected.state.harbor.hauls == 0, "shore collection provides an independent repair route")

func _test_signal_feedback_and_cancellation() -> void:
	var game = Journey.new()
	game.interact("postoffice", 320.0)
	_check(not game.interact("signal", 3040.0).ok, "lighthouse state cannot bypass missing bridge")
	_bridge(game)
	game.interact("signal", 3040.0)
	_advance(game, 5.0, 3040.0)
	_check(game.state.signal.lock == 0.0, "unturned signal beam does not charge")
	_check(not game.action("signal_turn", 0.0, 1.0).ok, "remote dial action is rejected")
	for _i in range(8):
		game.action("signal_turn", 3040.0, 1.0)
	_advance(game, 1.0, 3040.0)
	_check(game.state.signal.lock > 0.3 and not game.state.signal.complete, "alignment builds visible partial lock")
	game.action("signal_turn", 3040.0, -1.0)
	_advance(game, 1.0, 3040.0)
	_check(game.state.signal.lock == 0.0, "turning away visibly loses lock")
	game.action("cancel", 3040.0)
	_check(not game.action("signal_turn", 3040.0, 1.0).ok, "closed activity cannot turn the dial")
	game.interact("signal", 3040.0)
	game.action("signal_turn", 3040.0, 1.0)
	_advance(game, 2.5, 3040.0)
	_check(game.state.signal.complete and game.state.mail.delivered.has("keeper"), "steady correctly aimed beam delivers lighthouse letter")

func _test_complete_routes() -> void:
	for garden_first in [true, false]:
		var game = Journey.new()
		game.interact("postoffice", 320.0)
		if garden_first:
			_garden(game)
			_bridge(game)
			_signal(game)
			_haul(game)
		else:
			_haul(game)
			_bridge(game)
			_signal(game)
			_garden(game)
		_check(game.state.mail.delivered.size() == 3 and not game.state.finished, "letters are deliverable in different orders; desk reply still required")
		game.interact("postoffice", 320.0)
		_check(game.state.finished, "returning to the actual desk sends final reply")
		_haul(game)
		_check(game.state.finished and game.state.harbor.hauls == 2, "finished world still supports repeatable activity")

func _test_save_roundtrip() -> void:
	var game = Journey.new()
	game.interact("postoffice", 320.0)
	game.interact("wood_0", 740.0)
	game.interact("bridge", 2230.0)
	game.interact("well", 1540.0)
	game.interact("bed_west", 1685.0)
	game.interact("garden_radio", 1750.0)
	_advance(game, 6.0, 1750.0)
	game.interact("harbor", 1050.0)
	_advance(game, 1.0, 1050.0, {"pull": true})
	game.read_entry("garden_letter")
	var restored = Journey.new(JSON.parse_string(JSON.stringify(game.save_data())))
	_check(restored.state.bridge.boards == 1 and not restored.state.bridge.built, "partially built bridge survives JSON save")
	_check(restored.state.garden.beds.west.growth > 0.3, "growing flowers retain elapsed progress")
	_check(restored.state.harbor.height > 0.1 and restored.state.activity == "", "net progress survives while held input is cleared")
	_check(restored.state.read_ids.has("garden_letter"), "read letters stay read")
	_haul(restored)
	_check(restored.state.harbor.recovered, "saved partial net can finish")
	_advance(restored, 15.0, 320.0)
	_check(restored.state.garden.beds.west.growth == 1.0, "restored plants continue growing")

func _test_bad_save() -> void:
	var game = Journey.new({"version": 1, "inventory": {"wood": -900, "water": "infinite"},
		"bridge": {"boards": 1, "built": true}, "mail": {"taken": true, "delivered": ["fisher", "gardener", "keeper"]},
		"garden": {"broadcast": true, "bloomed": true, "beds": {"west": {"growth": 999, "watered": false}}},
		"harbor": {"height": NAN, "tension": "oops"}, "signal": {"complete": true, "angle": INF},
		"finished": true, "activity": "signal", "journal_ids": ["reply"], "read_ids": ["reply", "fake"]})
	_check(game.state.inventory == {"wood": 0, "water": 0}, "bad inventory values become safe defaults")
	_check(not game.state.bridge.built and game.state.bridge.boards == 1, "bridge built flag is derived from actual boards")
	_check(not game.state.garden.bloomed and game.state.garden.beds.west.growth == 0.0, "dry plant cannot retain fake growth")
	_check(not game.state.signal.complete and not game.state.finished, "inconsistent completion cannot skip world prerequisites")
	_check(game.state.mail.delivered.is_empty(), "deliveries are rebuilt from world state")
	_check(game.state.activity == "" and game.state.harbor.height == 0.0, "bad saves cannot restore active input or nonfinite physics state")
	_check(game.read_entry("reply").is_empty(), "unearned journal text stays locked")
	var wrong_version = Journey.new({"version": 77, "inventory": {"wood": 99}})
	_check(wrong_version.state.inventory.wood == 0, "unknown save version starts safely")
	game.step(NAN, 320.0)
	_check(is_finite(game.state.time), "nonfinite dt does not corrupt state")
	var before: float = game.state.time
	game.step(1000.0, 320.0)
	_check(is_equal_approx(game.state.time - before, 0.1), "suspended frame cannot skip entire challenges")

func _test_journal_and_event_idempotence() -> void:
	var game = Journey.new()
	_check(game.journal().is_empty(), "journal does not reveal future letters")
	game.interact("postoffice", 320.0)
	_check(game.journal().size() == 3, "taking bag exposes route and two complete letters")
	var entry: Dictionary = game.read_entry("garden_letter")
	_check(entry.text.contains("两盆花") and not entry.unread, "rereadable letter explains the spatial task")
	entry.text = "external modification"
	_check(not game.read_entry("garden_letter").text.contains("external"), "journal results cannot mutate story definitions")
	var first: Array = game.step(0.05, 320.0)
	_check(_count_events(first, "journal") == 3, "new letter notification is emitted once each")
	game.interact("postoffice", 320.0)
	_check(_count_events(game.step(0.05, 320.0), "journal") == 0, "desk revisit does not duplicate unread notifications")

func _count_events(events: Array, type: String) -> int:
	var count := 0
	for event in events:
		if event.type == type:
			count += 1
	return count
