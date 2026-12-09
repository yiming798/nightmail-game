extends SceneTree
## Survey/network tests use the exact coastline polygons consumed by the native skiff.
const Waters = preload("res://bay/waters.gd")
const NORTH := [Vector2(720, 515), Vector2(1070, 300), Vector2(1490, 295)]
const SOUTH := [Vector2(800, 875), Vector2(1220, 910), Vector2(1590, 720)]
var failures := 0
var checks := 0

func _init() -> void:
	_test_survey_and_docks()
	_test_route(NORTH, "north")
	_test_route(SOUTH, "south")
	_test_route_tolerance()
	_test_obstruction_and_span()
	_test_retrieval_and_capacity()
	_test_first_receipt_stays_unique()
	_test_save_and_bad_data()
	print("BAY NETWORK TESTS: %d assertions, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func _test_survey_and_docks() -> void:
	var sea = Waters.new()
	_check(sea.shores.size() == Waters.SURVEY.size(), "collision shoreline includes every rendered surveyed island")
	_check(sea.water_at(Waters.SPAWN, 17.0), "initial boat spawn has hull clearance in actual water")
	_check(sea.water_at(Waters.HARBOR), "harbor pier endpoint is outside solid land")
	_check(sea.water_at(Waters.GARDEN), "garden pier endpoint is outside solid land")
	_check(sea.docks_at(Waters.SPAWN) == 0, "initial boat is in reach of the harbor dock")
	for port in Waters.PORTS:
		var safe_approaches := 0
		for i in range(24):
			var point: Vector2 = port + Vector2.from_angle(TAU * float(i) / 24.0) * 60.0
			if sea.water_at(point, 17.0):
				safe_approaches += 1
		_check(safe_approaches >= 4, "dock has several hull-safe water approach angles at " + str(port))
	_check(sea.docks_at(Vector2(1074, 634)) == -1, "central scenic island is not an exit to the coast level")
	_check(sea.docks_at(Vector2(2300, 790)) == -1, "eastern scenic island is not a third travel destination")
	_check(Waters.PORTS.size() == 2, "bay exposes only harbor and garden return docks")
	_check(not sea.water_at(Vector2(-1, 800)) and not sea.water_at(Vector2(2500, 800)), "survey bounds stop travel beyond the mapped sea")
	_check(not sea.water_at(Vector2(NAN, 200)), "nonfinite position is not navigable water")
	var minimum_buoys := int(ceil(Waters.HARBOR.distance_to(Waters.GARDEN) / Waters.SPAN)) - 1
	_check(minimum_buoys == 3, "station distance proves fewer than three buoys cannot bridge the bay")
	print("BAY SURVEY: direct separation %.1f, span %.1f, mathematical minimum %d buoys" % [Waters.HARBOR.distance_to(Waters.GARDEN), Waters.SPAN, minimum_buoys])

func _test_route(route: Array, name: String) -> void:
	var sea = Waters.new()
	var nodes: Array = [Waters.HARBOR]
	nodes.append_array(route)
	nodes.append(Waters.GARDEN)
	var maximum_span := 0.0
	var route_length := 0.0
	for point in route:
		_check(sea.water_at(point, 17.0), name + " buoy has 17px hull clearance: " + str(point))
		for port in Waters.PORTS:
			_check(point.distance_to(port) >= 82.0, name + " buoy stays outside shore antenna exclusion")
		sea.place_or_retrieve(point)
	_check(sea.buoys.size() == route.size(), name + " route is accepted through ordinary anchor interactions")
	for i in range(1, nodes.size()):
		var a: Vector2 = nodes[i - 1]
		var b: Vector2 = nodes[i]
		var distance := a.distance_to(b)
		maximum_span = maxf(maximum_span, distance)
		route_length += distance
		_check(distance <= Waters.SPAN, name + " successive antennas remain in range")
		_check(sea.clear_line(a, b), name + " transmission segment avoids every real reef")
	_check(sea.connected and sea.online.has(1), name + " route reaches the garden station")
	_check(sea.first_link and sea.station_replies == 1, name + " first successful link emits one reply")
	_check(route.size() <= Waters.CAPACITY, name + " route fits the available physical buoy stock")
	# Signals and skiffs have different sizes. Check a hull-safe sailing line as well.
	var sailing: Array = [Waters.SPAWN]
	sailing.append_array(route)
	sailing.append(Waters.GARDEN + Vector2(-5, 35))
	for i in range(1, sailing.size()):
		_check(_navigable_segment(sea, sailing[i - 1], sailing[i]), name + " route can be sailed with hull clearance, leg " + str(i))
	print("BAY ROUTE %s: %s; total %.1f, longest link %.1f, spare buoys %d" % [name, str(route), route_length, maximum_span, Waters.CAPACITY - route.size()])

func _navigable_segment(sea, a: Vector2, b: Vector2) -> bool:
	var steps := int(ceil(a.distance_to(b) / 8.0))
	for n in range(steps + 1):
		if not sea.water_at(a.lerp(b, float(n) / float(maxi(1, steps))), 17.0):
			return false
	return true

func _test_route_tolerance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 317
	for route in [NORTH, SOUTH]:
		var connected_runs := 0
		for _trial in range(60):
			var sea = Waters.new()
			for original in route:
				sea.place_or_retrieve(original + Vector2(rng.randf_range(-18, 18), rng.randf_range(-18, 18)))
			if sea.connected:
				connected_runs += 1
		_check(connected_runs >= 48, "practical route tolerates ordinary +/-18px placement imprecision")
		print("BAY TOLERANCE: %d / 60 independently perturbed routes connected" % connected_runs)

func _test_obstruction_and_span() -> void:
	var sea = Waters.new()
	var west := Vector2(1270, 1015)
	var east := Vector2(1590, 1015)
	_check(sea.water_at(west, 17.0) and sea.water_at(east, 17.0), "occlusion test antennas stand in water on opposite reef sides")
	_check(west.distance_to(east) < Waters.SPAN, "occluded antennas would connect by distance alone")
	sea.place_or_retrieve(west)
	sea.place_or_retrieve(east)
	_check(not sea.clear_line(west, east) and not _has_edge(sea, 2, 3), "reef intersection blocks signal despite short distance")
	var far = Waters.new()
	far.place_or_retrieve(Vector2(600, 1000))
	far.place_or_retrieve(Vector2(1100, 1000))
	_check(far.buoys.size() == 2, "range test places two legal water antennas")
	_check(far.clear_line(far.buoys[0], far.buoys[1]), "range test line is free of land")
	_check(not _has_edge(far, 2, 3), "unobstructed antennas farther than 455px do not link")
	for i in range(Waters.SURVEY.size()):
		_check(not sea.water_at(Waters.SURVEY[i][0]), "surveyed land centre cannot hold a boat or buoy")
	var before: int = sea.buoys.size()
	sea.place_or_retrieve(Vector2(1074, 634))
	_check(sea.buoys.size() == before, "anchoring on a reef cannot create a buoy")

func _test_retrieval_and_capacity() -> void:
	var sea = Waters.new()
	for point in NORTH:
		sea.place_or_retrieve(point)
	sea.place_or_retrieve(NORTH[1])
	_check(sea.buoys.size() == 2 and not sea.connected, "retrieving a needed relay actually breaks the chain")
	_check(sea.first_link, "prior successful connection remains recorded after rearranging")
	sea.place_or_retrieve(NORTH[1] + Vector2(8, 5))
	_check(sea.connected and sea.buoys.size() == 3, "recovered relay can be placed elsewhere to repair the route")
	sea.place_or_retrieve(Vector2(700, 1030))
	_check(sea.buoys.size() == 4, "fourth buoy remains available for exploratory detours")
	sea.place_or_retrieve(Vector2(400, 1250))
	_check(sea.buoys.size() == 4, "a fifth anchor command cannot mint another buoy")
	for _i in range(30):
		sea.place_or_retrieve(Vector2(700, 1030))
	_check(sea.buoys.size() == 4, "repeated same-place retrieve/replace cycles conserve buoy stock")
	var saved_before: Array = sea.save_data().buoys.duplicate(true)
	sea.place_or_retrieve(Vector2(INF, 100))
	_check(sea.save_data().buoys == saved_before, "bad anchor coordinates cannot corrupt a full network")
	var empty = Waters.new()
	empty.place_or_retrieve(Waters.HARBOR)
	empty.place_or_retrieve(Waters.GARDEN)
	_check(empty.buoys.is_empty(), "shore station antennas cannot be duplicated with a buoy")

func _test_save_and_bad_data() -> void:
	var sea = Waters.new()
	for point in SOUTH:
		sea.place_or_retrieve(point)
	sea.sea_time = 123.5
	sea.surveyed = true
	var saved: Dictionary = sea.save_data()
	var restored = Waters.new(JSON.parse_string(JSON.stringify(saved)))
	_check(restored.connected and restored.buoys == sea.buoys, "JSON reload reconstructs links from actual saved water geometry")
	_check(restored.first_link and restored.surveyed and is_equal_approx(restored.sea_time, 123.5), "survey and prior success survive serialization")
	saved.buoys.clear()
	_check(sea.buoys.size() == 3, "exported save cannot mutate the live buoy collection")
	var bad = Waters.new({"buoys": [[NAN, 200], [1074, 634], [720, 515], [720, 515], [1070, 300], [1490, 295], [600, 1100], [700, 1100], "bad", [1]],
		"connected": true, "edges": [[0, 1]], "online": [0, 1], "time": "yesterday", "replies": -900})
	_check(bad.buoys.size() <= Waters.CAPACITY, "corrupt save cannot exceed available physical buoys")
	_check(bad.sea_time == 0.0 and bad.station_replies == 0, "bad clock and reward counters are sanitized")
	for buoy in bad.buoys:
		_check(buoy.is_finite() and bad.water_at(buoy, 17.0), "loaded buoy is finite and stands in actual navigable water")
	_check(bad.buoys.count(Vector2(720, 515)) == 1, "duplicate saved anchors collapse to one physical buoy")
	var forged = Waters.new({"buoys": [], "connected": true, "online": [0, 1], "edges": [[0, 1]]})
	_check(not forged.connected and forged.edges.is_empty(), "stored connection claims cannot replace a physically valid network")
	var tide: Vector2 = restored.current_at(Waters.SPAWN)
	_check(tide.is_finite() and tide.length() < 60.0, "surveyed currents remain finite and slower than a typical skiff")

func _test_first_receipt_stays_unique() -> void:
	var sea = Waters.new()
	var unlocks := 0
	for point in NORTH:
		var before: bool = sea.first_link
		sea.place_or_retrieve(point)
		if not before and sea.first_link:
			unlocks += 1
	for _i in range(8):
		var before: bool = sea.first_link
		sea.place_or_retrieve(NORTH[2])
		sea.place_or_retrieve(NORTH[2])
		if not before and sea.first_link:
			unlocks += 1
	_check(unlocks == 1 and sea.connected, "only the first successful connection unlocks the unique receipt")
	var restored = Waters.new(JSON.parse_string(JSON.stringify(sea.save_data())))
	_check(restored.first_link, "reloading retains the receipt unlock without issuing another one")
	restored.place_or_retrieve(NORTH[2])
	_check(restored.first_link and not restored.connected, "disconnecting does not delete the already received letter")

func _has_edge(sea, a: int, b: int) -> bool:
	return sea.edges.has(Vector2i(a, b)) or sea.edges.has(Vector2i(b, a))
