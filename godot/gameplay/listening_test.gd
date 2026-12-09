extends SceneTree
const Listening = preload("res://gameplay/listening.gd")
var checks := 0
var failures := 0

func _init() -> void:
	_test_spatial_access()
	_test_roof_fine_control()
	_test_cable_filters()
	_test_pulse_timing()
	_test_reply_and_revisits()
	_test_save_and_bad_inputs()
	print("LISTENING TESTS: %d assertions, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)

func _position(id: String) -> Vector2:
	return Listening.STATIONS[id].position

func _advance(game, seconds: float, id: String, controls: Dictionary = {}) -> Array:
	var events: Array = []
	for _i in range(int(ceil(seconds / 0.05))):
		events.append_array(game.step(0.05, _position(id), controls))
	return events

func _tune(game, id: String) -> void:
	game.interact(id, _position(id))
	var target: float = Listening.STATIONS[id].target
	for _i in range(1000):
		var difference: float = target - float(game.state.stations[id].frequency)
		if absf(difference) < 0.003:
			break
		game.step(0.05, _position(id), {"tune": signf(difference), "fine": absf(difference) < 0.035})
	_check(absf(game.state.stations[id].frequency - target) < 0.003, "controls can tune to station " + id)

func _roof(game) -> void:
	_tune(game, "roof")
	_advance(game, 3.3, "roof")

func _cable(game) -> void:
	_tune(game, "cable")
	game.action("filter", _position("cable"))
	_advance(game, 2.4, "cable")
	game.action("filter", _position("cable"))
	_advance(game, 2.4, "cable")

func _aerial(game) -> void:
	_tune(game, "aerial")
	for _i in range(400):
		game.step(0.05, _position("aerial"))
		if game.view().pulse_open:
			game.action("record", _position("aerial"))
		if game.state.stations.aerial.listened:
			break

func _test_spatial_access() -> void:
	var game = Listening.new()
	_check(game.hotspots().size() == 3, "all three optional listening places are discoverable")
	_check(game.nearest(Vector2(520, 0)).is_empty(), "ground directly below roof cannot operate roof antenna")
	_check(not game.interact("roof", Vector2(520, 0)).ok, "2D height is checked for interaction")
	_check(game.nearest(_position("roof")).id == "roof", "platform position can reach rooftop receiver")
	game.configure_locations({"roof": Vector2(600, -300), "cable": Vector2(NAN, 0), "fake": Vector2.ZERO})
	_check(game.nearest(_position("roof")).is_empty(), "configured world position replaces old location")
	_check(game.interact("roof", Vector2(600, -300)).ok, "real level may configure a new platform position")
	game.step(0.05, Vector2(600, 0), {"tune": 1.0})
	_check(game.state.active == "", "leaving height range exits active radio")
	_check(not game.action("filter", _position("cable")).ok, "stale radio action cannot operate another station")
	_check(game.nearest(Vector2(INF, 0)).is_empty(), "invalid actor position never discovers a station")

func _test_roof_fine_control() -> void:
	var game = Listening.new()
	game.interact("roof", _position("roof"))
	game.step(0.05, _position("roof"), {"tune": 1.0})
	var coarse_change: float = game.state.stations.roof.frequency - Listening.STATIONS.roof.min
	var before: float = game.state.stations.roof.frequency
	game.step(0.05, _position("roof"), {"tune": 1.0, "fine": true})
	_check(coarse_change > (game.state.stations.roof.frequency - before) * 6.0, "fine control is materially slower than coarse tuning")
	_advance(game, 5.0, "roof")
	_check(not game.state.stations.roof.listened, "waiting off frequency cannot capture rooftop message")
	_tune(game, "roof")
	_check(game.view().strength > 0.9 and game.view().noise < 0.15, "correct tuning exposes clear strength and noise feedback")
	_advance(game, 1.0, "roof")
	_check(game.view().progress > 0.2 and game.view().progress < 1.0, "listening has visible partial progress")
	_advance(game, 0.8, "roof", {"tune": -1.0})
	_advance(game, 1.0, "roof")
	_check(game.view().progress < 0.1, "drifting off channel loses clarity rather than secretly completing")
	_tune(game, "roof")
	var events := _advance(game, 3.4, "roof")
	_check(game.state.stations.roof.listened and _count(events, "message") == 1, "stable tuning captures one complete message")
	_check(_count(_advance(game, 4.0, "roof"), "message") == 0, "repeated listening does not create duplicate notifications")
	_check(game.journal()[0].text.contains("在线"), "captured material is the internet message itself")

func _test_cable_filters() -> void:
	var game = Listening.new()
	_tune(game, "cable")
	_advance(game, 8.0, "cable")
	_check(game.state.stations.cable.parts.is_empty(), "frequency lock alone cannot solve the two-layer cable recording")
	var noise: float = game.view().noise
	game.action("filter", _position("cable"))
	_check(game.view().filter == "low" and game.view().noise < noise, "low-pass filter actually separates the noisy signal")
	_advance(game, 2.5, "cable")
	_check(game.state.stations.cable.parts == [0] and not game.state.stations.cable.listened, "first filter captures only the first half")
	game.action("cancel", _position("cable"))
	game.interact("cable", _position("cable"))
	_check(game.state.stations.cable.parts == [0], "leaving preserves the heard half")
	game.action("filter", _position("cable"))
	var events := _advance(game, 2.5, "cable")
	_check(game.state.stations.cable.listened and _count(events, "message") == 1, "second filter joins both halves into one journal entry")
	_check(game.journal().size() == 1, "two audio layers remain one human message")

func _test_pulse_timing() -> void:
	var game = Listening.new()
	_tune(game, "aerial")
	for _i in range(100):
		if not game.view().pulse_open:
			break
		game.step(0.05, _position("aerial"))
	_check(not game.action("record", _position("aerial")).ok, "recording in the dark pulse gives recoverable feedback")
	_check(game.state.stations.aerial.parts.is_empty(), "missed pulse consumes no progress")
	for _i in range(100):
		game.step(0.05, _position("aerial"))
		if game.view().pulse_open:
			break
	_check(game.action("record", _position("aerial")).ok, "lit pulse records a real fragment")
	_check(not game.action("record", _position("aerial")).ok and game.state.stations.aerial.parts.size() == 1, "button spam cannot duplicate one broadcast pulse")
	game.action("cancel", _position("aerial"))
	game.interact("aerial", _position("aerial"))
	_check(not game.action("record", _position("aerial")).ok, "reopening receiver does not reset pulse identity")
	_advance(game, 12.0, "aerial")
	_check(game.state.stations.aerial.parts.size() == 1, "missed later pulses do not erase previous sentence")
	_aerial(game)
	_check(game.state.stations.aerial.listened and game.state.stations.aerial.parts == [0, 1, 2], "three distinct pulses capture the whole message")

func _test_reply_and_revisits() -> void:
	var game = Listening.new()
	_check(game.reply_options().is_empty() and not game.reply("lamp", true).ok, "optional reply cannot be sent before hearing all voices")
	_aerial(game)
	_cable(game)
	_roof(game)
	_check(game.reply_options().size() == 3, "all three voices unlock a personal choice in any discovery order")
	_check(not game.reply("lamp", false).ok, "reply requires actual computer context")
	_check(game.reply("lamp", true).ok and game.ambience().light == 1.0, "leaving a lamp changes world response")
	var lamp_pitch: float = game.ambience().pitch
	game.reply("tide", true)
	_check(game.ambience().wave == "tide" and game.ambience().pitch < lamp_pitch, "tide response changes tone and motion, not delivery state")
	game.reply("quiet", true)
	_check(game.ambience().pitch == 0.0 and game.ambience().light > 0.0, "quiet response preserves visible signal without a tone")
	_check(game.journal().size() == 4, "journal contains three messages and the chosen reply")
	_check(game.read_entry("shortwave_cable").unread == false, "shortwave journal uses namespaced rereadable entries")
	game.interact("roof", _position("roof"))
	_check(game.view().listened, "revisiting a completed rooftop still exposes its signal")
	var events: Array = game.step(0.05, _position("roof"))
	_check(_count(events, "reply") == 3, "only actual choice changes emit reply events")
	game.reply("quiet", true)
	_check(_count(game.step(0.05, _position("roof")), "reply") == 0, "same reply again is idempotent")

func _test_save_and_bad_inputs() -> void:
	var game = Listening.new()
	_tune(game, "cable")
	game.action("filter", _position("cable"))
	_advance(game, 2.4, "cable")
	game.action("filter", _position("cable"))
	_advance(game, 0.7, "cable")
	var restored = Listening.new(JSON.parse_string(JSON.stringify(game.save_data())))
	_check(restored.state.active == "", "restoring a radio does not retain held input or lock movement")
	_check(restored.state.stations.cable.parts == [0] and restored.state.stations.cable.part_progress[1] > 0.2, "save retains whole and partial cable fragments")
	restored.interact("cable", _position("cable"))
	_advance(restored, 1.7, "cable")
	_check(restored.state.stations.cable.listened, "partial saved listening can finish normally")
	var bad = Listening.new({"version": 1, "active": "roof", "time": NAN, "reply": "lamp",
		"stations": {"roof": {"frequency": INF, "progress": "done", "listened": true},
			"cable": {"filter": "magic", "parts": [0, 1], "listened": true, "part_progress": [-1, "ready"]},
			"aerial": {"parts": [2, 2, 55], "last_cycle": 999}}, "read_ids": ["reply", "fake"]})
	_check(bad.state.active == "" and bad.state.time == 0.0, "corrupt active state and time are cleared")
	_check(bad.state.stations.roof.frequency == Listening.STATIONS.roof.min, "nonfinite frequency returns to a valid band")
	_check(not bad.state.stations.roof.listened and not bad.state.stations.cable.listened, "completion is derived from actual listening progress")
	_check(bad.state.stations.aerial.parts.is_empty(), "noncontiguous corrupted pulse fragments cannot skip an earlier sentence")
	_check(bad.state.reply == "" and bad.read_entry("shortwave_reply").is_empty(), "unearned reply is not restored")
	bad.step(NAN, Vector2.ZERO, {"tune": INF})
	_check(is_finite(bad.state.time), "bad frame input cannot poison the receiver clock")

func _count(events: Array, type: String) -> int:
	var count := 0
	for event in events:
		if event.type == type:
			count += 1
	return count
