extends SceneTree
## Native integration route: no player teleports or direct Journey mutations.
## Godot --headless --fixed-fps 60 --path godot --script res://gameplay/coast_route_test.gd -- --test-run
var coast
var failures := 0
var assertions := 0
var held: Dictionary = {}
var total_frames := 0
var capture_dir := ''

func _init() -> void:
	if not "--test-run" in OS.get_cmdline_user_args():
		push_error("Refusing to run route test without --test-run: user saves must remain isolated.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with('--frames='): capture_dir = arg.trim_prefix('--frames=')
	call_deferred("_run")

func _run() -> void:
	if not capture_dir.is_empty():
		root.unfocusable = true
		await process_frame
	coast = load("res://coast.tscn").instantiate()
	root.add_child(coast)
	current_scene = coast
	await _frames(8)
	_check(coast.hud.mode == "title", "the native title screen is the real starting point")
	await _tap(KEY_ENTER)
	_check(coast.playing and coast.hud.mode == "route", "Enter begins the actual scene")
	await _walk_to(320.0)
	await _tap(KEY_E)
	_check(coast.indoors, "door E enters a separate physical mailroom")
	_check(coast.indoor_floor.collision_layer == 1 and coast.outdoor_terrain.collision_layer == 0, "indoor floor replaces outdoor collisions")
	await _walk_to(550.0)
	await _tap(KEY_E)
	_check(coast.journey.state.mail.taken and coast.hud.mode == "letter", "desk E takes mail and opens the actual handover letter")
	await _tap(KEY_E)
	_check(coast.hud.mode == "route", "E folds away the open letter")
	await _tap(KEY_J)
	_check(coast.hud.mode == "book", "J opens the readable journal")
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_check(coast.hud.mode == "letter" and coast.hud.page_title == "给花房 · 一封没有催促的信", "keyboard selects and opens the second letter")
	await _tap(KEY_ESCAPE)
	_check(coast.hud.mode == "book", "Esc from a journal letter returns to the journal")
	await _clear_overlays()
	await _walk_to(770.0)
	await _tap(KEY_E)
	_check(not coast.indoors and coast.outdoor_terrain.collision_layer == 1, "exit door restores the outdoor physical route")
	print("ROUTE: indoor entry, mail and keyboard journal checked")

	await _walk_to(740.0)
	await _tap(KEY_E)
	_check(coast.journey.state.inventory.wood == 1, "actual shore pickup enters inventory")
	await _walk_to(1050.0)
	await _tap(KEY_E)
	_check(coast.journey.state.activity == "harbor", "nearby harbor prompt opens the rope activity")
	_set_key(KEY_E, true)
	await _frames(310)
	_set_key(KEY_E, false)
	_check(coast.journey.state.harbor.slips > 0 and not coast.journey.state.harbor.recovered, "real held E produces a recoverable rope slip")
	await _haul_with_keys()
	_check(coast.journey.state.harbor.recovered, "pull and release keyboard rhythm lifts the wet letter")
	_check(coast.journey.state.mail.delivered.has("fisher"), "fisher delivery follows the physical rope challenge")
	_check(coast.journey.state.inventory.wood == 2, "net salvage contributes one genuine bridge material")
	await _walk_to(1420.0)
	await _tap(KEY_E)
	_check(coast.journey.state.inventory.wood == 3, "shore and harbor material routes combine")
	print("ROUTE: harbor challenge and material collection checked")

	await _walk_to(2230.0)
	_check(coast.bridge_body.collision_layer == 0, "unrepaired gap has no invisible floor")
	await _snap('bridge-0')
	await _try_unfinished_bridge()
	for n in range(3):
		await _tap(KEY_E)
		_check(coast.journey.state.bridge.boards == n + 1, "E builds one visible bridge segment")
		_check(coast.bridge_body.collision_layer == (1 if n == 2 else 0), "bridge physics follows completion state")
		await _snap('bridge-%d' % (n + 1))
		if n < 2: await _try_unfinished_bridge()
	_check(coast.journey.state.inventory.wood == 0, "three repairs cost exactly three materials")
	await _walk_to(2600.0)
	_check(coast.body.position.x > 2500.0 and coast.body.is_on_floor(), "the courier physically walks over the repaired span")
	await _walk_to(3040.0)
	await _tap(KEY_E)
	_check(coast.journey.state.activity == "signal", "lighthouse E exposes its actual aiming controls")
	var origin: float = coast.body.position.x
	_set_key(KEY_RIGHT, true)
	for _i in range(180):
		await _frames(1)
		if coast.journey.state.signal.angle >= 17.5:
			break
	_set_key(KEY_RIGHT, false)
	await _frames(160)
	_check(coast.journey.state.signal.complete, "directional input aligns and holds the lighthouse beam")
	_check(absf(coast.body.position.x - origin) < 3.0, "aiming input turns the mirror without walking off the tower")
	_check(coast.journey.state.mail.delivered.has("keeper"), "lighthouse delivery is unlocked through actual controls")
	await _snap('lighthouse-complete')
	print("ROUTE: fall recovery, bridge crossing and lighthouse checked")

	await _walk_to(1540.0, true)
	await _tap(KEY_E)
	_check(coast.journey.state.inventory.water == 2, "well interaction fills the two-use water can")
	await _walk_to(1685.0)
	await _tap(KEY_E)
	await _walk_to(1750.0)
	await _tap(KEY_E)
	await _walk_to(1845.0)
	await _tap(KEY_E)
	_check(coast.journey.state.garden.broadcast, "flower house radio broadcasts its letter")
	_check(coast.journey.state.garden.beds.west.watered and coast.journey.state.garden.beds.east.watered, "two separate physical flower beds receive water")
	await _walk_to(1050.0)
	await _frames(1100)
	_check(coast.journey.state.garden.bloomed, "plants finish growing while the courier is elsewhere")
	_check(coast.journey.state.mail.delivered.size() == 3 and not coast.journey.state.finished, "three deliveries still require the final desk reply")
	await _walk_to(320.0, true)
	await _tap(KEY_E)
	await _walk_to(550.0)
	await _tap(KEY_E)
	_check(coast.journey.state.finished and coast.hud.mode == "letter", "the real return trip to the desk sends and opens the final reply")
	_check(coast.hud.page_title == "凌晨三点以后 · 已发出的回信", "ending presents the saved reply rather than a placeholder")
	await _snap('ending-reply')
	await _tap(KEY_E)
	await _walk_to(770.0)
	await _tap(KEY_E)
	_check(not coast.indoors and coast.journey.state.finished, "completed world remains physically revisitable")
	_check(coast.use_throwaway_save, "integration run never writes the player's save")
	_release_all()
	print("COAST ROUTE TEST: %d assertions, %d failures, %d physical frames" % [assertions, failures, total_frames])
	coast.queue_free()
	coast = null
	await _frames(3)
	# Audio playback cleanup uses wall time even with accelerated fixed-fps tests.
	var audio_deadline := Time.get_ticks_msec() + 100
	while Time.get_ticks_msec() < audio_deadline:
		await process_frame
	call_deferred("quit", 1 if failures > 0 else 0)

func _snap(id: String) -> void:
	if capture_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(capture_dir.path_join(id + '.png')) == OK, 'captured native viewport ' + id)

func _try_unfinished_bridge() -> void:
	var wood: int = coast.journey.state.inventory.wood
	var boards: int = coast.journey.state.bridge.boards
	_set_key(KEY_SHIFT, true)
	_set_key(KEY_RIGHT, true)
	await _tap(KEY_SPACE)
	var fell := false
	var rescued := false
	var crossed := false
	for _i in range(180):
		await _frames(1)
		crossed = crossed or coast.body.position.x >= 2500.0
		if coast.body.position.y > 65.0: fell = true
		if fell and coast.body.position.x < 2240.0 and coast.body.position.y < 35.0:
			rescued = true
			break
	_release_all()
	await _frames(16)
	_check(fell and rescued and not crossed, 'bridge %d/3 cannot be jumped across and returns the courier to shore' % boards)
	_check(coast.journey.state.inventory.wood == wood, 'fall recovery preserves remaining bridge resources')
	await _walk_to(2230.0)

func _haul_with_keys() -> void:
	var resting := false
	for _i in range(2200):
		if coast.journey.state.activity != "harbor":
			break
		if coast.journey.state.harbor.tension > 0.72:
			resting = true
		elif coast.journey.state.harbor.tension < 0.20:
			resting = false
		_set_key(KEY_E, not resting)
		await _frames(1)
	_set_key(KEY_E, false)
	await _frames(4)

func _walk_to(target: float, running: bool = false) -> void:
	if coast.hud.mode != "route":
		await _clear_overlays()
	var going_right: bool = coast.body.position.x < target
	var key: int = KEY_RIGHT if going_right else KEY_LEFT
	_set_key(KEY_SHIFT, running)
	_set_key(key, true)
	var arrived := false
	for _i in range(2400):
		await _frames(1)
		if (going_right and coast.body.position.x >= target - 4.0) or (not going_right and coast.body.position.x <= target + 4.0):
			arrived = true
			break
	_set_key(key, false)
	_set_key(KEY_SHIFT, false)
	await _frames(18)
	_check(arrived and absf(coast.body.position.x - target) < 35.0, "walked using physics to x=%.0f (actual %.1f)" % [target, coast.body.position.x])
	if not arrived:
		print("ROUTE BLOCK: mode=%s activity=%s position=%s" % [coast.hud.mode, coast.journey.state.activity, coast.body.position])

func _clear_overlays() -> void:
	for _i in range(4):
		if coast.hud.mode == "route":
			return
		await _tap(KEY_ESCAPE)

func _tap(key: int) -> void:
	_set_key(key, true)
	await _frames(2)
	_set_key(key, false)
	await _frames(2)

func _set_key(key: int, pressed: bool) -> void:
	if held.get(key, false) == pressed:
		return
	held[key] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func _release_all() -> void:
	for key in held.keys():
		_set_key(key, false)

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame
		total_frames += 1

func _check(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)
