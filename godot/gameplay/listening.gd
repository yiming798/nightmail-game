extends RefCounted
## Optional shortwave memories. No dependency on the delivery journey.
## The scene supplies real reachable station coordinates and owns input/audio.

const VERSION := 1
const STATIONS := {
	"roof": {"label": "屋顶 · 匿名树洞", "min": 5.8, "max": 6.8, "target": 6.35,
		"kind": "fine", "radius": 76.0, "position": Vector2(520, -220)},
	"cable": {"label": "旧缆房 · 断线重连", "min": 9.2, "max": 10.2, "target": 9.70,
		"kind": "filter", "radius": 76.0, "position": Vector2(1100, 130)},
	"aerial": {"label": "东岬天线 · 明天还在", "min": 11.6, "max": 12.6, "target": 12.12,
		"kind": "pulse", "radius": 76.0, "position": Vector2(3220, -210)}
}
const ORDER := ["roof", "cable", "aerial"]
const MESSAGES := {
	"roof": {"title": "匿名树洞 / 03:08", "text": "匿名用户 1847：\n有人知道，把最后一个聊天窗口关掉以后，那个“在线”的小绿点去了哪儿？\n我每晚回来看看。没事，今天也只是报个平安。\n【这条留言没有显示阅读人数。】"},
	"cable": {"title": "断线重连 / 未发送的两行", "text": "昵称「还在输入」：\n刚才话没说完。我不是不回你——\n是宿舍楼跳闸了。等灯亮，我把这句补上。你不用一直等在屏幕前。\n【两段声音来自同一条断开的连接。】"},
	"aerial": {"title": "明天还在 / 三次呼叫", "text": "北汐本地聊天室：\n有人还醒着吗？\n没人回也没关系，我把明早的天气留在这里：晴，适合晒被子。\n明天见。\n【最后三个字，被发送了三次。】"}
}
const FRAGMENTS := {
	"cable": ["刚才话没说完。我不是不回你——", "是宿舍楼跳闸了。等灯亮，我把这句补上。你不用一直等在屏幕前。"],
	"aerial": ["有人还醒着吗？", "明早晴，适合晒被子。", "明天见。"]
}
const REPLIES := {
	"lamp": {"label": "留一句：我这里还亮着", "text": "我这里还亮着。你晚些来，也能找到这一页。", "pitch": 1.12, "light": 1.0, "wave": "steady"},
	"tide": {"label": "回一段窗外的潮声", "text": "我不知道该说什么，录了一会儿窗外的海。听到这里，就算我们一起坐过一会儿。", "pitch": 0.78, "light": 0.65, "wave": "tide"},
	"quiet": {"label": "留白，让对方明天再来", "text": "这一页先不填满。明天来的时候，还能接着写。", "pitch": 0.0, "light": 0.25, "wave": "quiet"}
}

var state: Dictionary
var _locations: Dictionary = {}
var _events: Array = []

func _init(saved: Dictionary = {}) -> void:
	for id in ORDER:
		_locations[id] = STATIONS[id].position
	_reset()
	if not saved.is_empty():
		load_data(saved)

func _reset() -> void:
	state = {"version": VERSION, "time": 0.0, "active": "", "stations": {}, "read_ids": [], "reply": ""}
	for id in ORDER:
		state.stations[id] = {"frequency": float(STATIONS[id].min), "filter": "off", "progress": 0.0,
			"parts": [], "part_progress": [0.0, 0.0], "listened": false, "last_cycle": -1}
	_events.clear()

func configure_locations(locations: Dictionary) -> void:
	for id in ORDER:
		var point: Variant = locations.get(id)
		if point is Vector2 and point.is_finite():
			_locations[id] = point

func hotspots() -> Array:
	var result: Array = []
	for id in ORDER:
		result.append({"id": id, "label": STATIONS[id].label + (" · 重听" if state.stations[id].listened else " · 收听"),
			"position": _locations[id], "radius": STATIONS[id].radius, "kind": "shortwave"})
	return result

func nearest(position: Vector2) -> Dictionary:
	if not position.is_finite():
		return {}
	var result: Dictionary = {}
	var closest := INF
	for point in hotspots():
		var distance: float = position.distance_to(point.position)
		if distance <= float(point.radius) and distance < closest:
			closest = distance
			result = point
	return result

func interact(id: String, position: Vector2) -> Dictionary:
	if not _in_range(id, position):
		return _result(false, "要站到天线或收音机旁，才能接上这段频率。")
	state.active = id
	_emit("station_enter", {"id": id})
	if state.stations[id].listened:
		return _result(true, "这条声音已经留在手记里。这里仍能听见它。")
	return _result(true, _instruction(id))

func action(id: String, position: Vector2) -> Dictionary:
	if id == "cancel":
		state.active = ""
		return _result(true, "拔下耳机。听见的片段都留着。")
	var station_id: String = state.active
	if station_id.is_empty() or not _in_range(station_id, position):
		return _result(false, "已经离开收音机，不能远处调台。")
	var station: Dictionary = state.stations[station_id]
	if id == "filter" and station_id == "cable":
		var sequence := ["off", "low", "high"]
		station.filter = sequence[(sequence.find(station.filter) + 1) % 3]
		_emit("filter", {"id": station_id, "filter": station.filter})
		return _result(true, {"off": "滤波关闭，两路声音又叠在一起。", "low": "低通打开，低处的人声清楚起来。", "high": "高通打开，细细的回声露了出来。"}[station.filter])
	if id == "record" and station_id == "aerial":
		if station.listened:
			return _result(true, "三次呼叫都已经记下。按 J 可以重读。")
		if not _tuned(station_id):
			return _result(false, "这段频率只有风声。先左右调到信号最清楚的宽峰。")
		if not _pulse_open():
			return _result(false, "这次只有静电。等指示灯亮起时再按 E；已记下的句子不会丢。")
		var cycle := int(floor(float(state.time) / 4.0))
		if station.last_cycle == cycle:
			return _result(false, "这轮呼叫已经录下了，等下一次亮灯。")
		station.last_cycle = cycle
		var part: int = station.parts.size()
		station.parts.append(part)
		station.progress = float(station.parts.size()) / 3.0
		_emit("fragment", {"id": station_id, "part": part, "text": FRAGMENTS.aerial[part]})
		if station.parts.size() == 3:
			_complete(station_id)
		return _result(true, "录到一句：“%s”" % FRAGMENTS.aerial[part])
	return _result(false, "这台设备不需要这个动作。")

func step(delta: float, position: Vector2, controls: Dictionary = {}) -> Array:
	var dt := clampf(delta, 0.0, 0.1) if is_finite(delta) else 0.0
	state.time += dt
	var id: String = state.active
	if not id.is_empty() and not _in_range(id, position):
		state.active = ""
		_emit("station_left", {"id": id})
		id = ""
	if not id.is_empty():
		var station: Dictionary = state.stations[id]
		var tune := _number(controls.get("tune"), 0.0, -1.0, 1.0)
		var speed := 0.045 if controls.get("fine", false) == true else 0.32
		station.frequency = clampf(float(station.frequency) + tune * speed * dt, float(STATIONS[id].min), float(STATIONS[id].max))
		if not station.listened:
			if id == "roof":
				station.progress = clampf(float(station.progress) + dt * (1.0 / 3.2 if _tuned(id) else -0.45), 0.0, 1.0)
				if station.progress >= 1.0:
					_complete(id)
			elif id == "cable" and _tuned(id) and station.filter != "off":
				var part := 0 if station.filter == "low" else 1
				if not station.parts.has(part):
					station.part_progress[part] = minf(1.0, float(station.part_progress[part]) + dt / 2.3)
					if station.part_progress[part] >= 1.0:
						station.parts.append(part)
						_emit("fragment", {"id": id, "part": part, "text": FRAGMENTS.cable[part]})
				station.progress = (float(station.part_progress[0]) + float(station.part_progress[1])) / 2.0
				if station.parts.size() == 2:
					_complete(id)
	var events: Array = _events.duplicate(true)
	_events.clear()
	return events

func view() -> Dictionary:
	var id: String = state.active
	if id.is_empty():
		return {}
	var station: Dictionary = state.stations[id]
	var offset: float = absf(float(station.frequency) - float(STATIONS[id].target))
	var strength := clampf(1.0 - offset / (0.16 if id == "roof" else 0.24), 0.0, 1.0)
	var phase := fposmod(float(state.time), 4.0) / 4.0
	var actions: Array = [{"id": "cancel", "key": "Esc", "label": "放下耳机"}]
	var fragment := ""
	if id == "cable":
		actions.push_front({"id": "filter", "key": "F", "label": "切换滤波"})
		if station.filter != "off" and _tuned(id):
			fragment = FRAGMENTS.cable[0 if station.filter == "low" else 1]
	elif id == "aerial":
		actions.push_front({"id": "record", "key": "E", "label": "亮灯时记录"})
	elif station.progress > 0.1:
		fragment = "有人知道，把最后一个聊天窗口关掉以后……"
	return {"id": id, "title": STATIONS[id].label, "kind": STATIONS[id].kind,
		"frequency": station.frequency, "min": STATIONS[id].min, "max": STATIONS[id].max,
		"strength": strength, "noise": 1.0 - strength * (0.35 if id == "cable" and station.filter == "off" else 0.94),
		"filter": station.filter, "phase": phase, "pulse_open": _pulse_open() and _tuned(id),
		"progress": station.progress, "parts": station.parts.duplicate(), "listened": station.listened,
		"instruction": _instruction(id), "fragment": fragment, "actions": actions}

func journal() -> Array:
	var entries: Array = []
	for id in ORDER:
		if state.stations[id].listened:
			var entry: Dictionary = MESSAGES[id].duplicate()
			entry.id = "shortwave_" + id
			entry.unread = not state.read_ids.has(id)
			entries.append(entry)
	if not state.reply.is_empty():
		entries.append({"id": "shortwave_reply", "title": "写给频率另一端的回复", "text": REPLIES[state.reply].text, "unread": not state.read_ids.has("reply")})
	return entries

func read_entry(id: String) -> Dictionary:
	var short_id := id.trim_prefix("shortwave_")
	for entry in journal():
		if entry.id == "shortwave_" + short_id:
			if not state.read_ids.has(short_id):
				state.read_ids.append(short_id)
			entry.unread = false
			return entry
	return {}

func reply_options() -> Array:
	if not _all_listened():
		return []
	var options: Array = []
	for id in ["lamp", "tide", "quiet"]:
		options.append({"id": id, "label": REPLIES[id].label})
	return options

func reply(id: String, at_computer: bool) -> Dictionary:
	if not at_computer:
		return _result(false, "回邮局的电脑前，才能给这段频率写回复。")
	if not _all_listened() or not REPLIES.has(id):
		return _result(false, "先听完三处留言，再决定怎样回答。送信的路不必等它。")
	if state.reply != id:
		state.reply = id
		state.read_ids.erase("reply")
		_emit("reply", {"id": id, "text": REPLIES[id].text})
	return _result(true, "回复留在了频率里。回到天线旁，能听见海岸的一点变化。")

func ambience() -> Dictionary:
	if state.reply.is_empty():
		return {"mode": "unanswered", "pitch": 0.95, "light": 0.45, "wave": "waiting"}
	var option: Dictionary = REPLIES[state.reply]
	return {"mode": state.reply, "pitch": option.pitch, "light": option.light, "wave": option.wave}

func save_data() -> Dictionary:
	var saved: Dictionary = state.duplicate(true)
	saved.active = ""
	return saved

func load_data(saved: Dictionary) -> void:
	_reset()
	if int(_number(saved.get("version"), 0.0, 0.0, 1000.0)) != VERSION:
		return
	state.time = _number(saved.get("time"), 0.0, 0.0, 100000000.0)
	var stations: Dictionary = saved.get("stations") if saved.get("stations") is Dictionary else {}
	for id in ORDER:
		var source: Dictionary = stations.get(id) if stations.get(id) is Dictionary else {}
		var station: Dictionary = state.stations[id]
		station.frequency = _number(source.get("frequency"), STATIONS[id].min, STATIONS[id].min, STATIONS[id].max)
		station.filter = source.get("filter", "off") if source.get("filter", "off") in ["off", "low", "high"] else "off"
		station.progress = _number(source.get("progress"), 0.0, 0.0, 1.0)
		if id == "cable":
			var progress: Variant = source.get("part_progress", [])
			if progress is Array:
				for n in range(mini(progress.size(), 2)):
					station.part_progress[n] = _number(progress[n], 0.0, 0.0, 1.0)
			for n in range(2):
				if station.part_progress[n] >= 1.0:
					station.parts.append(n)
			station.progress = (float(station.part_progress[0]) + float(station.part_progress[1])) / 2.0
			station.listened = station.parts.size() == 2
		elif id == "aerial":
			var parts: Variant = source.get("parts", [])
			if parts is Array:
				for n in range(3):
					if not parts.has(n):
						break
					station.parts.append(n)
			station.progress = float(station.parts.size()) / 3.0
			station.listened = station.parts.size() == 3
			station.last_cycle = int(_number(source.get("last_cycle"), -1.0, -1.0, floor(float(state.time) / 4.0)))
		else:
			station.listened = station.progress >= 1.0
	var reply_id: Variant = saved.get("reply", "")
	if reply_id is String and REPLIES.has(reply_id) and _all_listened():
		state.reply = reply_id
	var reads: Variant = saved.get("read_ids", [])
	if reads is Array:
		for id in reads:
			if id is String and not state.read_ids.has(id):
				if (ORDER.has(id) and state.stations[id].listened) or (id == "reply" and not state.reply.is_empty()):
					state.read_ids.append(id)
	_events.clear()

func _instruction(id: String) -> String:
	match id:
		"roof": return "A / D 粗调找人声，按住 Shift 细调。信号最清楚时松手，听完一句。"
		"cable": return "先调到人声。F 切换低通 / 高通：一条断线留言，分在两层声音里。"
		"aerial": return "调到呼叫频带。指示灯亮时按 E 记一句；每轮一次，共三句。错过可以再等。"
	return ""

func _tuned(id: String) -> bool:
	return absf(float(state.stations[id].frequency) - float(STATIONS[id].target)) <= (0.020 if id == "roof" else 0.080)

func _pulse_open() -> bool:
	var phase := fposmod(float(state.time), 4.0)
	return phase >= 0.8 and phase <= 1.8

func _all_listened() -> bool:
	for id in ORDER:
		if not state.stations[id].listened:
			return false
	return true

func _in_range(id: String, position: Vector2) -> bool:
	return STATIONS.has(id) and position.is_finite() and position.distance_to(_locations[id]) <= float(STATIONS[id].radius)

func _complete(id: String) -> void:
	if state.stations[id].listened:
		return
	state.stations[id].listened = true
	state.stations[id].progress = 1.0
	_emit("message", {"id": id, "title": MESSAGES[id].title, "text": MESSAGES[id].text})

func _emit(type: String, details: Dictionary = {}) -> void:
	var event: Dictionary = details.duplicate()
	event.type = type
	_events.append(event)

func _result(ok: bool, message: String) -> Dictionary:
	return {"ok": ok, "message": message}

func _number(value: Variant, fallback: float, low: float, high: float) -> float:
	if not (value is int or value is float):
		return fallback
	var number := float(value)
	return clampf(number, low, high) if is_finite(number) else fallback
