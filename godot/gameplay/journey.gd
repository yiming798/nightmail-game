extends RefCounted
## Pure gameplay state. The scene owns movement, collision, presentation and disk I/O.
## x is the actor's world-space horizontal coordinate; actions always recheck range.

const SAVE_VERSION := 1
const HOTSPOTS := [
	{"id": "postoffice", "x": 320.0, "radius": 90.0, "label": "进邮局，看看值班桌", "kind": "desk"},
	{"id": "wood_0", "x": 740.0, "radius": 58.0, "label": "拾起漂流木", "kind": "wood"},
	{"id": "harbor", "x": 1050.0, "radius": 105.0, "label": "握住码头的网绳", "kind": "harbor"},
	{"id": "wood_1", "x": 1420.0, "radius": 58.0, "label": "拾起干木板", "kind": "wood"},
	{"id": "well", "x": 1540.0, "radius": 70.0, "label": "从井里打满水", "kind": "well"},
	{"id": "bed_west", "x": 1685.0, "radius": 65.0, "label": "看看西边的花盆", "kind": "bed"},
	{"id": "garden_radio", "x": 1750.0, "radius": 75.0, "label": "播送花房的旧信", "kind": "radio"},
	{"id": "bed_east", "x": 1845.0, "radius": 65.0, "label": "看看东边的花盆", "kind": "bed"},
	{"id": "wood_2", "x": 1990.0, "radius": 58.0, "label": "拾起旧篱笆的木料", "kind": "wood"},
	{"id": "wood_3", "x": 2150.0, "radius": 58.0, "label": "拾起桥头木板", "kind": "wood"},
	{"id": "bridge", "x": 2230.0, "radius": 95.0, "label": "给断桥铺一块木板", "kind": "bridge"},
	{"id": "signal", "x": 3040.0, "radius": 95.0, "label": "转动灯塔的信号镜", "kind": "signal"}
]

const ENTRIES := {
	"route": {"title": "值班桌上的交接条", "text": "林默：\n花房和灯塔的信在包里。给阿舟的那封滑进了港口网箱，我没赶在涨潮前捞上来。\n桥坏了，岸边的干木还能用。网箱里也常有海水带来的木料。\n送完后回这张桌子，告诉我他们近来怎么样。\n——上一班邮差"},
	"garden_letter": {"title": "给花房 · 一封没有催促的信", "text": "阿禾：\n你说花房太安静，我把去年大家念信的录音寄回来了。把收音机打开，再给窗边两盆花一点水。\n它们会长得很慢。你可以先去做别的事。\n我不问什么时候回来。等你种的花开了，就当我们见过面。\n——姐姐"},
	"keeper_letter": {"title": "给灯塔 · 岸上的灯还亮着", "text": "老岑：\n邮局换了新灯泡，你从海上也该看得见。把信号镜转向刻着小屋的那条白线，稳稳照一会儿，我们就知道你收到了。\n桥修好后下来喝茶。修不好，我就把茶送过去。\n——阿禾"},
	"harbor_letter": {"title": "网箱里的湿信", "text": "阿舟：\n那天你问我，船开走了，留下的人是不是就不算同行。\n当然算。有人认得岸上的灯，船才知道往哪里回来。\n等我下次进港，你还替我系第一根缆绳，好吗？\n——远航的朋友"},
	"fisher_reply": {"title": "阿舟的回话", "text": "阿舟把信摊在膝盖上，先擦干了自己的手。\n“我一直以为，是他忘了。”\n他把网箱里一根好木料递给你。\n“桥上用得着。还缺的话再来拉网。别一口气拉到底——绳子绷直了，就让它缓一缓。”"},
	"garden_reply": {"title": "花房里传来的声音", "text": "录音里的笑声比磁带的沙沙声还轻。两盆花朝窗边展开，阿禾把窗推开了一些。\n“原来那次她也录下来了。”\n她不再说什么时候回信，只拿来纸，坐在花旁边。"},
	"keeper_reply": {"title": "灯塔的回光", "text": "镜子里的亮线落上邮局的小屋标记，海面回了三下短光。\n老岑收起信：“你来的时候，桥响了吗？”\n你说响了。\n“那就好。好久没听到有人走过来了。”"},
	"reply": {"title": "凌晨三点以后 · 已发出的回信", "text": "上一班邮差：\n信都到了。\n阿舟留下了靠岸的缆绳。阿禾打开了花房的窗。老岑说，明天带茶下来。\n桥还会响，不过走得过去了。\n我把桌灯留着。下一封信来的时候，这里会有人。\n——林默"}
}

var state: Dictionary
var _events: Array = []

func _init(saved: Dictionary = {}) -> void:
	reset()
	if not saved.is_empty():
		load_data(saved)

func reset() -> void:
	state = {
		"version": SAVE_VERSION, "time": 0.0, "activity": "", "finished": false,
		"inventory": {"wood": 0, "water": 0}, "gathered": {},
		"mail": {"taken": false, "delivered": []},
		"harbor": {"height": 0.0, "tension": 0.0, "phase": "idle", "cooldown": 0.0,
			"recovered": false, "hauls": 0, "slips": 0, "tide": 0.5},
		"garden": {"broadcast": false, "bloomed": false, "beds": {
			"west": {"watered": false, "growth": 0.0}, "east": {"watered": false, "growth": 0.0}}},
		"bridge": {"boards": 0, "built": false},
		"signal": {"angle": -30.0, "target": 18.0, "lock": 0.0, "complete": false},
		"journal_ids": [], "read_ids": []
	}
	_events.clear()

func hotspots() -> Array:
	var result: Array = []
	for original in HOTSPOTS:
		var id: String = original.id
		if id.begins_with("wood_") and state.gathered.get(id, false):
			continue
		var point: Dictionary = original.duplicate()
		match id:
			"postoffice":
				point.label = "读值班桌上的交接条" if not state.mail.taken else ("在电脑前回复来信" if state.mail.delivered.size() == 3 else "回邮局翻看信件")
				if state.finished:
					point.label = "重读已经发出的回信"
			"harbor":
				point.label = "继续拉网：按住 E，绷紧时松手" if state.activity == "harbor" else ("再拉一网木料" if state.harbor.recovered else "拉起装着湿信的网箱")
			"well":
				point.label = "把水壶重新打满" if state.inventory.water < 2 else "水壶已经满了"
			"garden_radio":
				point.label = "重听花房的旧信" if state.garden.broadcast else "在收音机上播送花房的信"
			"bed_west", "bed_east":
				var bed: Dictionary = state.garden.beds[_bed_key(id)]
				point.label = "看看已经盛开的花" if bed.growth >= 1.0 else ("看看正在长大的花" if bed.watered else "给这盆花浇水")
			"bridge":
				point.label = "走上修好的桥" if state.bridge.built else "铺木板 %d / 3（带着 %d 根木料）" % [state.bridge.boards, state.inventory.wood]
			"signal":
				point.label = "重读灯塔的回话" if state.signal.complete else "转动信号镜，对准小屋刻线"
		result.append(point)
	return result

func nearest(player_x: float) -> Dictionary:
	if not is_finite(player_x):
		return {}
	var best: Dictionary = {}
	var distance := INF
	for point in hotspots():
		var d: float = absf(player_x - float(point.x))
		if d <= float(point.radius) and d < distance:
			best = point
			distance = d
	return best

func interact(id: String, player_x: float) -> Dictionary:
	if not _in_range(id, player_x):
		return _result(false, "走近一点，再伸手试试。")
	if id.begins_with("wood_"):
		if state.gathered.get(id, false):
			return _result(false, "这根木料已经收进包里了。")
		state.gathered[id] = true
		state.inventory.wood += 1
		_emit("collect", {"item": "wood", "id": id})
		return _result(true, "拾到一根干木料。桥头需要三根。")
	match id:
		"postoffice":
			if not state.mail.taken:
				state.mail.taken = true
				_unlock("route")
				_unlock("garden_letter")
				_unlock("keeper_letter")
				if state.harbor.recovered:
					_deliver("fisher", "fisher_reply")
				_emit("mailbag")
				return _result(true, "两封信放进邮包。阿舟的第三封落在港口网箱里。按 J 可随时读信。")
			if state.mail.delivered.size() == 3 and not state.finished:
				state.finished = true
				_unlock("reply")
				_emit("finish")
				return _result(true, "回信已经发出。海岸还在，你仍可以出门走走。")
			return _result(true, "回信已留在信册里。" if state.finished else "桌灯还亮着。信册里记着收件人的住处。")
		"harbor":
			if state.activity == "harbor":
				return _result(true, "按住 E 拉绳；张力接近红色就松手，网箱会慢慢下沉，绳子也会松下来。")
			state.activity = "harbor"
			if state.harbor.phase == "ready":
				state.harbor.height = 0.0
				state.harbor.tension = 0.0
			state.harbor.phase = "hauling"
			_emit("activity", {"id": "harbor"})
			return _result(true, "按住 E 拉，松开 E 缓绳。看网箱高度和绳子的张力；拉得太急会滑落。")
		"well":
			state.inventory.water = 2
			_emit("water", {"id": "well"})
			return _result(true, "水壶装满了，够浇两盆花。")
		"garden_radio":
			if not state.mail.taken:
				return _result(false, "收音机旁留着信封形的空位。先去邮局拿花房的信。")
			if not state.garden.broadcast:
				state.garden.broadcast = true
				_emit("broadcast")
			return _result(true, "录音响起来了。信里说：再给窗边两盆花一点水。你可以在花长大的时候去别处。")
		"bed_west", "bed_east":
			var key := _bed_key(id)
			var bed: Dictionary = state.garden.beds[key]
			if bed.watered:
				return _result(true, "花开了。她正坐在窗边写回信。" if bed.growth >= 1.0 else ("土已经湿了，等录音陪花醒来。" if not state.garden.broadcast else "花正朝窗口长大。你不必站在这里等。"))
			if state.inventory.water < 1:
				return _result(false, "壶里没水了。左边的井可以打水。")
			state.inventory.water -= 1
			bed.watered = true
			_emit("water", {"id": id})
			return _result(true, "水渗进泥土。" + ("叶子随录音轻轻晃动。" if state.garden.broadcast else "还缺花房信里的那段录音。"))
		"bridge":
			if state.bridge.built:
				return _result(true, "三块桥面都稳稳钉好了。灯塔就在对岸。")
			if state.inventory.wood < 1:
				return _result(false, "还需要木料。沿路可以拾，港口拉网也会带回木料。")
			state.inventory.wood -= 1
			state.bridge.boards += 1
			state.bridge.built = state.bridge.boards == 3
			_emit("build", {"boards": state.bridge.boards, "built": state.bridge.built})
			return _result(true, "桥接到对岸了。现在能亲自走过去。" if state.bridge.built else "桥板已吊起。还差 %d 根木料才能固定通行。" % (3 - state.bridge.boards))
		"signal":
			if not state.bridge.built:
				return _result(false, "先把断桥接好，才能把信平安带到灯塔。")
			if not state.mail.taken:
				return _result(false, "信号镜旁没有信。邮局桌上还有给灯塔的信。")
			if state.signal.complete:
				return _result(true, "海面仍有回光。老岑的回话已经收进信册。")
			state.activity = "signal"
			_emit("activity", {"id": "signal"})
			return _result(true, "用 A / D 或左右键转动镜子，对准小屋刻线；光稳住一会儿，岸上才看得见。E 或 Esc 放手。")
	return _result(false, "这里暂时没有能拿起的东西。")

func action(id: String, player_x: float, value: float = 0.0) -> Dictionary:
	if id == "cancel":
		state.activity = ""
		state.harbor.phase = "idle" if state.harbor.phase != "ready" else "ready"
		return _result(true, "暂时放手。进度会留着，随时可以回来。")
	if id == "signal_turn":
		if state.activity != "signal" or not _in_range("signal", player_x) or not is_finite(value):
			return _result(false, "要站在信号镜旁才能转动它。")
		state.signal.angle = clampf(float(state.signal.angle) + clampf(value, -1.0, 1.0) * 6.0, -45.0, 45.0)
		return _result(true, "镜子转动了一点。")
	return _result(false, "这个动作现在用不上。")

func step(delta: float, player_x: float, controls: Dictionary = {}) -> Array:
	var dt := clampf(delta, 0.0, 0.1) if is_finite(delta) else 0.0
	state.time += dt
	state.harbor.tide = 0.5 + 0.5 * sin(float(state.time) * 1.3)
	if state.activity != "" and not _in_range(state.activity, player_x):
		action("cancel", player_x)
		_emit("activity_left")
	if state.activity == "harbor":
		_step_harbor(dt, controls.get("pull", false) == true)
	elif state.activity == "signal":
		_step_signal(dt, controls)
	_step_garden(dt)
	var emitted: Array = _events.duplicate(true)
	_events.clear()
	return emitted

func _step_harbor(dt: float, pulling: bool) -> void:
	var h: Dictionary = state.harbor
	if float(h.cooldown) > 0.0:
		h.cooldown = maxf(0.0, float(h.cooldown) - dt)
		h.phase = "cooldown"
		h.tension = maxf(0.0, float(h.tension) - dt * 0.45)
		return
	h.phase = "hauling"
	if pulling:
		h.height = minf(1.0, float(h.height) + dt * 0.16)
		h.tension += dt * (0.27 + 0.10 * float(h.tide))
		if h.tension >= 1.0:
			h.height = maxf(0.0, float(h.height) - 0.55)
			h.tension = 0.48
			h.cooldown = 0.85
			h.slips += 1
			_emit("rope_slip", {"height": h.height})
		elif h.height >= 1.0:
			_finish_haul()
	else:
		h.tension = maxf(0.0, float(h.tension) - dt * 0.58)
		h.height = maxf(0.0, float(h.height) - dt * 0.035)

func _finish_haul() -> void:
	state.harbor.height = 1.0
	state.harbor.phase = "ready"
	state.harbor.tension = 0.0
	state.harbor.hauls += 1
	state.activity = ""
	state.inventory.wood += 1
	if not state.harbor.recovered:
		state.harbor.recovered = true
		_unlock("harbor_letter")
		if state.mail.taken:
			_deliver("fisher", "fisher_reply")
	_emit("haul", {"hauls": state.harbor.hauls, "wood": 1})

func _step_signal(dt: float, controls: Dictionary) -> void:
	var direction := float(int(controls.get("signal_right", false) == true) - int(controls.get("signal_left", false) == true))
	state.signal.angle = clampf(float(state.signal.angle) + direction * 32.0 * dt, -45.0, 45.0)
	var aligned: bool = absf(float(state.signal.angle) - float(state.signal.target)) <= 4.0
	state.signal.lock = clampf(float(state.signal.lock) + dt * (1.0 / 2.4 if aligned else -0.6), 0.0, 1.0)
	if state.signal.lock >= 1.0:
		state.signal.complete = true
		state.activity = ""
		_deliver("keeper", "keeper_reply")
		_emit("signal_complete")

func _step_garden(dt: float) -> void:
	if not state.garden.broadcast or state.garden.bloomed:
		return
	var both_ready := true
	for key in ["west", "east"]:
		var bed: Dictionary = state.garden.beds[key]
		if bed.watered:
			bed.growth = minf(1.0, float(bed.growth) + dt / 18.0)
		if bed.growth < 1.0:
			both_ready = false
	if both_ready:
		state.garden.bloomed = true
		_deliver("gardener", "garden_reply")
		_emit("bloom")

func journal() -> Array:
	var result: Array = []
	for id in state.journal_ids:
		if ENTRIES.has(id):
			var entry: Dictionary = ENTRIES[id].duplicate()
			entry.id = id
			entry.unread = not state.read_ids.has(id)
			result.append(entry)
	return result

func read_entry(id: String) -> Dictionary:
	if not state.journal_ids.has(id) or not ENTRIES.has(id):
		return {}
	if not state.read_ids.has(id):
		state.read_ids.append(id)
	var entry: Dictionary = ENTRIES[id].duplicate()
	entry.id = id
	entry.unread = false
	return entry

func objective() -> String:
	if not state.mail.taken:
		return "去邮局值班桌前，带上还没送出的信。"
	if state.finished:
		return "回信已发出。再去看看醒过来的海岸，或留下这盏灯。"
	if state.mail.delivered.size() == 3:
		return "三封信都到了。回邮局电脑前，写下他们的近况。"
	return "把信带给海岸上的人。港口、花房与灯塔，可以自己决定先去哪一处。"

func save_data() -> Dictionary:
	var saved: Dictionary = state.duplicate(true)
	saved.activity = ""
	saved.harbor.phase = "ready" if saved.harbor.phase == "ready" else "idle"
	saved.harbor.cooldown = 0.0
	return saved

func load_data(saved: Dictionary) -> void:
	reset()
	if int(_number(saved.get("version"), 0.0, 0.0, 100.0)) != SAVE_VERSION:
		return
	state.time = _number(saved.get("time"), 0.0, 0.0, 100000000.0)
	var inventory := _dictionary(saved.get("inventory"))
	state.inventory.wood = int(_number(inventory.get("wood"), 0.0, 0.0, 9999.0))
	state.inventory.water = int(_number(inventory.get("water"), 0.0, 0.0, 2.0))
	var collected := _dictionary(saved.get("gathered"))
	for point in HOTSPOTS:
		if point.id.begins_with("wood_") and collected.get(point.id) == true:
			state.gathered[point.id] = true
	var mail := _dictionary(saved.get("mail"))
	state.mail.taken = mail.get("taken") == true
	var harbor := _dictionary(saved.get("harbor"))
	state.harbor.recovered = harbor.get("recovered") == true
	state.harbor.hauls = int(_number(harbor.get("hauls"), 0.0, 0.0, 999999.0))
	state.harbor.slips = int(_number(harbor.get("slips"), 0.0, 0.0, 999999.0))
	state.harbor.height = _number(harbor.get("height"), 0.0, 0.0, 1.0)
	state.harbor.tension = _number(harbor.get("tension"), 0.0, 0.0, 0.95)
	if harbor.get("phase") == "ready" and state.harbor.hauls > 0:
		state.harbor.phase = "ready"
	var garden := _dictionary(saved.get("garden"))
	state.garden.broadcast = garden.get("broadcast") == true and state.mail.taken
	var beds := _dictionary(garden.get("beds"))
	for key in ["west", "east"]:
		var bed := _dictionary(beds.get(key))
		state.garden.beds[key].watered = bed.get("watered") == true
		if state.garden.beds[key].watered and state.garden.broadcast:
			state.garden.beds[key].growth = _number(bed.get("growth"), 0.0, 0.0, 1.0)
	state.garden.bloomed = state.garden.beds.west.growth >= 1.0 and state.garden.beds.east.growth >= 1.0
	var bridge := _dictionary(saved.get("bridge"))
	state.bridge.boards = int(_number(bridge.get("boards"), 0.0, 0.0, 3.0))
	state.bridge.built = state.bridge.boards == 3
	var signal_data := _dictionary(saved.get("signal"))
	state.signal.angle = _number(signal_data.get("angle"), -30.0, -45.0, 45.0)
	state.signal.lock = _number(signal_data.get("lock"), 0.0, 0.0, 1.0)
	state.signal.complete = signal_data.get("complete") == true and state.mail.taken and state.bridge.built
	if state.signal.complete:
		state.signal.lock = 1.0
	# Derived deliveries prevent inconsistent saves from bypassing actual world changes.
	if state.mail.taken:
		_unlock("route")
		_unlock("garden_letter")
		_unlock("keeper_letter")
	if state.harbor.recovered:
		_unlock("harbor_letter")
		if state.mail.taken:
			_deliver("fisher", "fisher_reply")
	if state.garden.bloomed:
		_deliver("gardener", "garden_reply")
	if state.signal.complete:
		_deliver("keeper", "keeper_reply")
	state.finished = saved.get("finished") == true and state.mail.delivered.size() == 3
	if state.finished:
		_unlock("reply")
	var read_ids: Variant = saved.get("read_ids", [])
	if read_ids is Array:
		for id in read_ids:
			if id is String and state.journal_ids.has(id) and not state.read_ids.has(id):
				state.read_ids.append(id)
	_events.clear()

func _in_range(id: String, player_x: float) -> bool:
	if not is_finite(player_x):
		return false
	for point in HOTSPOTS:
		if point.id == id:
			return absf(player_x - float(point.x)) <= float(point.radius)
	return false

func _bed_key(id: String) -> String:
	return "west" if id == "bed_west" else "east"

func _deliver(recipient: String, entry_id: String) -> void:
	if not state.mail.delivered.has(recipient):
		state.mail.delivered.append(recipient)
		_unlock(entry_id)
		_emit("delivery", {"recipient": recipient})

func _unlock(id: String) -> void:
	if not state.journal_ids.has(id):
		state.journal_ids.append(id)
		_emit("journal", {"id": id})

func _emit(type: String, detail: Dictionary = {}) -> void:
	var event: Dictionary = detail.duplicate()
	event.type = type
	_events.append(event)

func _result(ok: bool, message: String) -> Dictionary:
	return {"ok": ok, "message": message}

func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

func _number(value: Variant, fallback: float, low: float, high: float) -> float:
	if not (value is int or value is float):
		return fallback
	var number := float(value)
	return clampf(number, low, high) if is_finite(number) else fallback
