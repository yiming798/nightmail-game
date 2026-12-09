extends SceneTree
## Real-input integration test: every location is reached by walking, climbing or jumping.
## Godot --headless --fixed-fps 60 --path godot --script res://gameplay/shortwave_route_test.gd -- --test-run
var coast
var assertions := 0
var failures := 0
var frames := 0
var held := {}

func _init() -> void:
	if not "--test-run" in OS.get_cmdline_user_args():
		push_error("Pass --test-run to isolate the player's saves.")
		quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	coast = load("res://coast.tscn").instantiate()
	root.add_child(coast)
	current_scene = coast
	await _frames(8)
	await _tap(KEY_ENTER)
	_check(coast.playing and not coast.journey.state.mail.taken, "optional exploration starts from a fresh title without quest progress")
	var roof_ladder: Dictionary = coast.side_paths.ladders[0]
	await _walk(float(roof_ladder.x))
	_check(coast.listening.nearest(coast.body.position).is_empty(), "roof radio cannot be reached from the street below")
	await _climb(roof_ladder, true)
	_check(coast.body.position.y < -230.0 and coast.body.is_on_floor(), "right ladder reaches the actual roof collision surface")
	var roof: Vector2 = coast.side_paths.stations.roof
	await _walk(roof.x)
	_check(absf(coast.body.position.y - roof.y) < 8.0, "courier walks on the drawn roof ridge")
	await _tap(KEY_E)
	_check(coast.listening.state.active == "roof" and coast.dial.visible, "roof receiver opens its real tuning interface")
	await _tap(KEY_E)
	_check(not coast.indoors and coast.listening.state.active == "roof", "E while tuning cannot enter the postoffice beneath the player")
	await _tune(6.35)
	await _frames(210)
	_check(coast.listening.state.stations.roof.listened and coast.hud.mode == "letter", "fine tuning captures and opens the rooftop internet message")
	_check(not coast.journey.state.mail.taken, "shortwave capture does not silently take the main quest mailbag")
	await _tap(KEY_E)
	await _walk(240.0)
	_check(coast.nearest().is_empty(), "high roof position does not expose the ground-level postoffice hotspot")
	await _tap(KEY_E)
	_check(not coast.indoors, "pressing E above the door does not teleport indoors")
	await _walk(float(roof_ladder.x))
	await _climb(roof_ladder, false)
	_check(absf(coast.body.position.y - coast.floor_y(coast.body.position.x)) < 5.0, "roof descent returns to the same street")
	await _walk(320.0)
	await _tap(KEY_E)
	await _walk(550.0)
	await _tap(KEY_E)
	_check(coast.indoors and coast.journey.state.mail.taken, "normal mail pickup still works after a rooftop visit")
	await _tap(KEY_E)
	await _walk(770.0)
	await _tap(KEY_E)
	print("SHORTWAVE: physical rooftop, altitude safety and original mail pickup checked")

	await _walk(740.0)
	await _tap(KEY_E)
	_check(coast.journey.state.inventory.wood == 1, "normal wood pickup remains available")
	var cable_ladder: Dictionary = coast.side_paths.ladders[1]
	await _walk(float(cable_ladder.x))
	await _climb(cable_ladder, false)
	_check(coast.body.position.y > 110.0 and coast.body.is_on_floor(), "down input reaches the lower pier inspection walk")
	var cable: Vector2 = coast.side_paths.stations.cable
	await _walk(cable.x)
	await _tap(KEY_E)
	_check(coast.listening.state.active == "cable" and coast.journey.state.activity == "", "lower cable receiver does not activate the harbor rope above it")
	await _tune(9.70)
	await _frames(180)
	_check(coast.listening.state.stations.cable.parts.is_empty(), "correct frequency alone cannot finish the filter task")
	await _tap(KEY_F)
	await _frames(150)
	_check(coast.listening.state.stations.cable.parts == [0], "F low-pass captures just the first part")
	await _tap(KEY_F)
	await _frames(150)
	_check(coast.listening.state.stations.cable.listened and coast.hud.mode == "letter", "F high-pass completes and opens the second message")
	await _tap(KEY_E)
	var exit_ladder: Dictionary = coast.side_paths.ladders[2]
	await _walk(float(exit_ladder.x))
	await _climb(exit_ladder, true)
	_check(coast.body.position.y < 30.0 and coast.body.is_on_floor(), "other cable-room ladder returns physically to the pier")
	_check(not coast.journey.state.harbor.recovered, "optional cable task leaves the original wet-letter challenge untouched")
	print("SHORTWAVE: lower pier path and two distinct filter captures checked")

	for target in [1420.0, 1990.0]:
		await _walk(target)
		await _tap(KEY_E)
	_check(coast.journey.state.inventory.wood == 3, "wood collected on both sides of side path is retained")
	await _walk(2230.0)
	for _i in range(3):
		await _tap(KEY_E)
	_check(coast.journey.state.bridge.built and coast.journey.state.inventory.wood == 0, "original three-material bridge repair remains authoritative")
	await _walk(2600.0)
	_check(coast.body.is_on_floor(), "optional route uses the actual repaired bridge")
	await _walk(3154.0)
	_check(coast.listening.nearest(coast.body.position).is_empty(), "east receiver is not operable from the approach road")
	await _jump_to(3192.0)
	_check(absf(coast.body.position.y + 122.0) < 6.0 and coast.body.is_on_floor(), "first jump lands on the lower basalt shelf")
	await _jump_to(3266.0)
	_check(absf(coast.body.position.y + 163.0) < 6.0 and coast.body.is_on_floor(), "second jump reaches the actual aerial shelf")
	await _tap(KEY_E)
	_check(coast.listening.state.active == "aerial", "upper shelf E opens the pulse receiver")
	await _tune(12.12)
	var last_cycle := -1
	for _i in range(1100):
		await _frames(1)
		if coast.listening.state.stations.aerial.listened:
			break
		var view: Dictionary = coast.listening.view()
		if not view.is_empty() and view.pulse_open:
			var cycle := int(floor(float(coast.listening.state.time) / 4.0))
			if cycle != last_cycle:
				last_cycle = cycle
				await _tap(KEY_E)
	_check(coast.listening.state.stations.aerial.parts == [0, 1, 2] and coast.hud.mode == "letter", "three distinct lit pulses are recorded with real E presses")
	_check(coast.listening.reply_options().size() == 3, "all optional voices unlock terminal replies")
	_check(coast.journey.state.mail.delivered.is_empty() and not coast.journey.state.signal.complete, "aerial reception does not impersonate lighthouse delivery or its signal task")
	await _tap(KEY_E)
	print("SHORTWAVE: two physical rock jumps and three pulse recordings checked")

	await _walk(3040.0)
	await _tap(KEY_E)
	_check(coast.journey.state.activity == "signal" and coast.listening.state.active == "", "the original lighthouse control still opens independently")
	await _tap(KEY_ESCAPE)
	await _walk(320.0, true)
	await _tap(KEY_E)
	await _walk(550.0)
	await _tap(KEY_E)
	_check(coast.hud.mode == "terminal" and coast.terminal.visible, "real return to the desk opens native station terminal")
	await _tap(KEY_RIGHT)
	await _tap(KEY_RIGHT)
	_check(coast.terminal.tab == 2 and coast.terminal.options().size() == 3, "keyboard reaches the public reply board")
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_check(coast.listening.state.reply == "tide" and coast.hud.mode == "letter", "keyboard reply choice writes the tide response")
	_check(coast.hud.page_text.contains("窗外的海"), "personal reply is readable as actual prose")
	await _tap(KEY_ESCAPE)
	_check(coast.hud.mode == "terminal", "closing reply returns to the originating terminal")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_J)
	var wanted := -1
	for i in range(coast.hud.entries.size()):
		if coast.hud.entries[i].id == "shortwave_reply":
			wanted = i
	_check(wanted >= 0, "combined journal includes both main letters and optional reply")
	for _i in range(20):
		if coast.hud.selected == wanted:
			break
		await _tap(KEY_DOWN if coast.hud.selected < wanted else KEY_UP)
	await _tap(KEY_ENTER)
	_check(coast.hud.mode == "letter" and coast.hud.page_title == "写给频率另一端的回复", "reply can be reread through journal keyboard navigation")
	_check(coast.journey.state.mail.taken and coast.journey.state.bridge.built and coast.journey.state.mail.delivered.is_empty(), "all original progress survives the optional reply")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_J)
	await _walk(770.0)
	await _tap(KEY_E)
	_check(is_equal_approx(coast.side_paths.reply_light, 0.65), "chosen response reaches the actual world's lighting parameter")
	_check(coast.listening.ambience().pitch == 0.78, "chosen response exposes the matching audio pitch")
	_check(coast.use_throwaway_save, "route remains isolated from user progress")
	_release()
	print("SHORTWAVE ROUTE TEST: %d assertions, %d failures, %d physical frames" % [assertions, failures, frames])
	coast.queue_free()
	coast = null
	await _frames(3)
	# Audio playback cleanup uses wall time even with accelerated fixed-fps tests.
	var audio_deadline := Time.get_ticks_msec() + 100
	while Time.get_ticks_msec() < audio_deadline:
		await process_frame
	call_deferred("quit", 1 if failures > 0 else 0)

func _climb(ladder: Dictionary, up: bool) -> void:
	var key: int = KEY_UP if up else KEY_DOWN
	var target: float = float(ladder.top) if up else float(ladder.bottom)
	_key(key, true)
	var reached := false
	for _i in range(500):
		await _frames(1)
		if coast.climbing.is_empty() and ((up and coast.body.position.y <= target + 1.0) or (not up and coast.body.position.y >= target - 2.0)):
			reached = true
			break
	_key(key, false)
	await _frames(16)
	_check(reached and coast.climbing.is_empty(), "climbed to ladder end %.1f (actual %.1f)" % [target, coast.body.position.y])

func _jump_to(target: float) -> void:
	_key(KEY_RIGHT, true)
	_key(KEY_SPACE, true)
	await _frames(2)
	_key(KEY_SPACE, false)
	for _i in range(100):
		await _frames(1)
		if coast.body.position.x >= target - 5.0:
			break
	_key(KEY_RIGHT, false)
	await _frames(40)

func _tune(target: float) -> void:
	var entered_at: Vector2 = coast.body.position
	for _i in range(600):
		if coast.listening.state.active == "":
			break
		var current: float = coast.listening.view().frequency
		var difference := target - current
		if absf(difference) < 0.002:
			break
		_key(KEY_A, difference < 0.0)
		_key(KEY_D, difference > 0.0)
		_key(KEY_SHIFT, absf(difference) < 0.035)
		await _frames(1)
	_key(KEY_A, false)
	_key(KEY_D, false)
	_key(KEY_SHIFT, false)
	_check(coast.body.position.distance_to(entered_at) < 3.0, "tuning controls do not walk off the physical listening place")

func _walk(target: float, running: bool = false) -> void:
	var right: bool = coast.body.position.x < target
	var direction: int = KEY_RIGHT if right else KEY_LEFT
	_key(KEY_SHIFT, running)
	_key(direction, true)
	var reached := false
	for _i in range(2600):
		await _frames(1)
		if (right and coast.body.position.x >= target - 4.0) or (not right and coast.body.position.x <= target + 4.0):
			reached = true
			break
	_key(direction, false)
	_key(KEY_SHIFT, false)
	await _frames(18)
	_check(reached and absf(coast.body.position.x - target) < 35.0, "walked to x=%.0f (actual %s)" % [target, coast.body.position])
	if not reached:
		print("SHORTWAVE BLOCK: mode=%s radio=%s main=%s climbing=%s" % [coast.hud.mode, coast.listening.state.active, coast.journey.state.activity, coast.climbing])

func _tap(key: int) -> void:
	_key(key, true)
	await _frames(2)
	_key(key, false)
	await _frames(2)

func _key(key: int, pressed: bool) -> void:
	if held.get(key, false) == pressed:
		return
	held[key] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func _release() -> void:
	for key in held.keys():
		_key(key, false)

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame
		frames += 1

func _check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
