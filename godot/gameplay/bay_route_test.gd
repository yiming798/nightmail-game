extends SceneTree
## All route progress uses keyboard input. Reload uses an isolated JSON snapshot,
## fed through the production coast _ready/begin restoration path, never user files.
class ReloadedCoast:
	extends "res://coast.gd"
	var fixture: Dictionary = {}
	func load_progress() -> Dictionary:
		return fixture.duplicate(true)

var coast
var checks := 0
var failures := 0
var frames := 0
var held := {}
const ROUTE := [Vector2(720, 515), Vector2(1070, 300), Vector2(1490, 295)]

func _init() -> void:
	if not "--test-run" in OS.get_cmdline_user_args():
		push_error("Pass --test-run; the voyage must not touch player progress.")
		quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	coast = load("res://coast.tscn").instantiate()
	root.add_child(coast)
	current_scene = coast
	await _frames(8)
	_check(coast.bay.camera == null and not coast.bay.initialized, "unvisited bay allocates no orphan camera")
	await _tap(KEY_ENTER)
	await _walk(740.0)
	await _tap(KEY_E)
	_check(coast.journey.state.inventory.wood == 1, "shore wood is collected before the optional voyage")
	await _walk(860.0)
	_check(coast.nearest().id == "launch_harbor", "harbor jetty exposes the actual embark action")
	await _tap(KEY_E)
	_check(coast.bay.is_active and coast.hud.mode == "sailing", "E enters the native sailing scene")
	_check(coast.bay.camera != null and coast.bay.camera.get_parent() == coast.bay, "embark creates a camera owned by the bay scene")
	_check(not coast.body.visible and coast.bay.boat.visible, "sailing replaces the walker with the real skiff")
	_check(coast.bay.water.water_at(coast.bay.boat.position, 12.0), "ship starts with a safe physical hull position")
	await _tap(KEY_M)
	_check(coast.bay.display.chart_open, "M opens the actual navigational chart")
	var stopped_at: Vector2 = coast.bay.boat.position
	var stopped_heading: float = coast.bay.boat.heading
	_key(KEY_D, true)
	_key(KEY_W, true)
	await _tap(KEY_B)
	await _tap(KEY_E)
	await _frames(25)
	_release()
	_check(coast.bay.is_active and coast.bay.display.chart_open, "E cannot dock through the open chart even while within harbor range")
	_check(coast.bay.water.buoys.is_empty(), "B cannot place a buoy through the chart overlay")
	_check(coast.bay.boat.position.distance_to(stopped_at) < 0.01 and is_equal_approx(coast.bay.boat.heading, stopped_heading), "open chart pauses boat motion and steering")
	await _tap(KEY_M)
	_check(not coast.bay.display.chart_open and coast.bay.is_active, "closing chart returns to the same voyage")
	await _tap(KEY_SPACE)
	_check(coast.bay.boat.pull > 0.8, "Space performs a real rowing stroke")
	print("BAY ROUTE: embark, chart isolation and rowing checked")

	for i in range(ROUTE.size()):
		await _sail_to(ROUTE[i])
		await _tap(KEY_B)
		_check(coast.bay.water.buoys.size() == i + 1, "keyboard B anchors physical relay " + str(i + 1))
		print("BAY ANCHOR %d: %s" % [i + 1, coast.bay.boat.position])
	_check(coast.bay.water.connected, "real steering and three physical buoy drops connect the two stations")
	_check(_receipts() == 1, "first successful link adds exactly one readable bay reply")
	_check(not coast.journey.state.bridge.built and coast.journey.state.inventory.wood == 1, "buoy work cannot consume main wood or repair the bridge")
	await _tap(KEY_B)
	_check(coast.bay.water.buoys.size() == 2 and not coast.bay.water.connected, "retrieving a live relay physically breaks the network")
	_check(_receipts() == 1, "disconnecting retains the first received letter")
	await _tap(KEY_B)
	_check(coast.bay.water.buoys.size() == 3 and coast.bay.water.connected, "same buoy can be re-anchored without resource duplication")
	_check(_receipts() == 1, "reconnection does not unlock a second copy of the receipt")
	print("BAY ROUTE: navigation, three-buoy link and unique first receipt checked")

	await _tap(KEY_M)
	var save_position: Vector2 = coast.bay.boat.position
	var snapshot := {"journey": coast.journey.save_data(), "listening": coast.listening.save_data(), "bay": coast.bay.save_data(),
		"network_read": coast.network_read, "indoors": coast.indoors, "x": coast.body.position.x, "y": coast.body.position.y, "muted": coast.muted}
	var json_record: Dictionary = JSON.parse_string(JSON.stringify(snapshot))
	_release()
	coast.queue_free()
	await _frames(4)
	coast = ReloadedCoast.new()
	coast.fixture = json_record
	root.add_child(coast)
	current_scene = coast
	await _frames(8)
	_check(coast.hud.resumed and coast.hud.mode == "title", "JSON reload enters the native resume title")
	await _tap(KEY_ENTER)
	_check(coast.bay.is_active and coast.bay.boat.position.distance_to(save_position) < 15.0, "resume restores the actual sea location rather than a distant shore")
	_check(coast.bay.water.connected and coast.bay.water.buoys.size() == 3 and _receipts() == 1, "reload preserves the network and single receipt")
	await _sail_to(coast.bay.water.GARDEN + Vector2(-5, 35))
	_check(coast.bay.water.docks_at(coast.bay.boat.position) == 1, "skiff physically reaches the flower-house pier")
	await _tap(KEY_E)
	_check(not coast.bay.is_active and coast.hud.mode == "route" and coast.body.visible, "E returns from skiff to the walking scene")
	_check(absf(coast.body.position.x - 1919.0) < 5.0 and coast.body.position.x < 2260.0, "garden pier returns to main-island shore before the broken bridge")
	_check(not coast.journey.state.bridge.built and not coast.journey.state.signal.complete, "voyage cannot bypass bridge or lighthouse progression")
	_check(not coast.bay.save_data().has("at_sea"), "docked snapshot cannot reopen an obsolete sea session")
	await _tap(KEY_E)
	_check(coast.bay.is_active and coast.bay.boat.position.distance_to(coast.bay.water.GARDEN) < 70.0, "departing again starts at the shore just visited")
	await _tap(KEY_E)
	_check(not coast.bay.is_active and coast.body.position.x < 2260.0, "second return still cannot transport to east island")
	print("BAY ROUTE: JSON resume, first garden return and repeat departure checked")

	await _tap(KEY_J)
	var entry_index := -1
	for i in range(coast.hud.entries.size()):
		if coast.hud.entries[i].id == "bay_reply": entry_index = i
	_check(entry_index >= 0, "first bay reply appears in normal onshore journal")
	for _i in range(24):
		if coast.hud.selected == entry_index: break
		await _tap(KEY_DOWN if coast.hud.selected < entry_index else KEY_UP)
	await _tap(KEY_ENTER)
	_check(coast.hud.mode == "letter" and coast.hud.page_title == "花房岸站 / 第一次接通", "bay reply can be opened with ordinary journal keyboard controls")
	_check(coast.network_read and _receipts() == 1, "reading marks the sole receipt read without duplicating it")
	_check(coast.journey.state.inventory.wood == 1 and coast.journey.state.mail.delivered.is_empty(), "optional voyage leaves all original quest resources and letters intact")
	_check(coast.use_throwaway_save, "both native scene instances kept player files isolated")
	_release()
	print("BAY ROUTE TEST: %d assertions, %d failures, %d physical frames" % [checks, failures, frames])
	coast.queue_free()
	coast = null
	await _frames(3)
	# Audio playback cleanup uses wall time even with accelerated fixed-fps tests.
	var audio_deadline := Time.get_ticks_msec() + 100
	while Time.get_ticks_msec() < audio_deadline:
		await process_frame
	call_deferred("quit", 1 if failures > 0 else 0)

func _sail_to(target: Vector2) -> void:
	var arrived := false
	var collisions_before: float = coast.bay.boat.collision_bump
	for _i in range(4200):
		var ship = coast.bay.boat
		var offset: Vector2 = target - ship.position
		if offset.length() < 14.0:
			arrived = true
			break
		# A helmsman accounts for current momentum. This writes only real input keys.
		var aim: Vector2 = offset - ship.velocity * 0.35
		var desired: float = aim.angle() + PI * 0.5
		var error := wrapf(desired - ship.heading, -PI, PI)
		_key(KEY_A, error < -0.035)
		_key(KEY_D, error > 0.035)
		var wanted_sail := 0.65 if offset.length() > 180.0 and absf(error) < 0.7 else (0.22 if offset.length() > 65.0 else 0.0)
		_key(KEY_W, ship.sail < wanted_sail - 0.015)
		_key(KEY_S, ship.sail > wanted_sail + 0.015)
		_key(KEY_SPACE, offset.length() < 65.0 and absf(error) < 0.35 and ship.pull <= 0.18)
		await _frames(1)
	_release()
	_check(arrived, "real helm and sail reach waypoint %s (actual %s)" % [target, coast.bay.boat.position])
	_check(coast.bay.water.water_at(coast.bay.boat.position, 10.0), "ship remains outside solid reef at waypoint")
	_check(coast.bay.boat.collision_bump == collisions_before, "planned fairway does not require scraping through island collision")
	if not arrived:
		print("BAY BLOCK: heading=%.3f velocity=%s sail=%.3f" % [coast.bay.boat.heading, coast.bay.boat.velocity, coast.bay.boat.sail])

func _receipts() -> int:
	var count := 0
	for entry in coast.all_entries():
		if entry.id == "bay_reply": count += 1
	return count

func _walk(target: float) -> void:
	var right: bool = coast.body.position.x < target
	var key: int = KEY_RIGHT if right else KEY_LEFT
	_key(key, true)
	var arrived := false
	for _i in range(1800):
		await _frames(1)
		if (right and coast.body.position.x >= target - 4.0) or (not right and coast.body.position.x <= target + 4.0):
			arrived = true
			break
	_key(key, false)
	await _frames(18)
	_check(arrived and absf(coast.body.position.x - target) < 30.0, "walked to actual pier/pickup x=%.0f" % target)

func _tap(key: int) -> void:
	_key(key, true)
	await _frames(2)
	_key(key, false)
	await _frames(2)

func _key(key: int, pressed: bool) -> void:
	if held.get(key, false) == pressed: return
	held[key] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func _release() -> void:
	for key in held.keys(): _key(key, false)

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame
		frames += 1

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
