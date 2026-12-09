extends RefCounted
## The same surveyed coastline stops the skiff, masks the shallows and interrupts radio sight lines.
const EXTENT := Vector2(2420,1580)
const HARBOR := Vector2(451,820)
const GARDEN := Vector2(1840,402)
const SPAWN := Vector2(490,845)
const PORTS := [HARBOR,GARDEN]
const SPAN := 455.0
const CAPACITY := 4
const SURVEY := [
	[Vector2(-75,640),Vector2(506,475),.32,0],
	[Vector2(2000,-40),Vector2(485,418),1.10,1],
	[Vector2(1074,634),Vector2(240,198),2.05,2],
	[Vector2(1430,1015),Vector2(110,117),1.64,3],
	[Vector2(737,1235),Vector2(130,84),.99,4],
	[Vector2(1920,1200),Vector2(128,195),2.27,5],
	[Vector2(775,275),Vector2(128,94),.16,6],
	[Vector2(2300,790),Vector2(87,203),1.76,7]]
var shores: Array[PackedVector2Array]=[]
var buoys: Array[Vector2]=[]
var edges: Array[Vector2i]=[]
var online: Array[int]=[]
var connected := false
var first_link := false
var surveyed := false
var sea_time := 0.0
var station_replies := 0

func _init(saved: Dictionary={}) -> void:
	for spec in SURVEY:
		var loop:=PackedVector2Array()
		for i in 49:
			var a:=TAU*i/49.0
			var radius:float=1.0+.087*sin(3*a+spec[2])+.062*sin(7*a+spec[2]*3)+.022*sin(15*a-spec[2]*2)
			loop.append(spec[0]+Vector2(cos(a)*spec[1].x,sin(a)*spec[1].y)*radius)
		shores.append(loop)
	var saved_buoys: Variant=saved.get('buoys',[])
	if saved_buoys is Array:
		for pair in saved_buoys:
			if pair is Array and pair.size()==2 and buoys.size()<CAPACITY and numeric(pair[0]) and numeric(pair[1]):
				var position:=Vector2(pair[0],pair[1])
				if water_at(position,17) and nearest_buoy(position,60)<0: buoys.append(position)
	first_link=saved.get('first_link',false)==true
	surveyed=saved.get('surveyed',false)==true
	sea_time=float(saved.time) if numeric(saved.get('time')) else 0.0
	station_replies=clampi(int(saved.get('replies',0)),0,999) if numeric(saved.get('replies')) else 0
	rebuild_network()

func numeric(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))

func water_at(point: Vector2,clearance: float=0.0) -> bool:
	if not Rect2(Vector2(30,24),EXTENT-Vector2(60,48)).has_point(point): return false
	for i in shores.size():
		var centre: Vector2=SURVEY[i][0]; var dimensions: Vector2=SURVEY[i][1]
		if absf(point.x-centre.x)>dimensions.x*1.24+clearance or absf(point.y-centre.y)>dimensions.y*1.24+clearance: continue
		var shore:=shores[i]
		if Geometry2D.is_point_in_polygon(point,shore): return false
		if clearance>0:
			for j in shore.size():
				if Geometry2D.get_closest_point_to_segment(point,shore[j],shore[(j+1)%shore.size()]).distance_squared_to(point)<clearance*clearance: return false
	return true

func clear_line(a: Vector2,b: Vector2) -> bool:
	for shore in shores:
		for j in shore.size():
			if Geometry2D.segment_intersects_segment(a,b,shore[j],shore[(j+1)%shore.size()]) != null: return false
	return true

func points() -> Array[Vector2]:
	var points_list:Array[Vector2]=[HARBOR,GARDEN]
	points_list.append_array(buoys)
	return points_list

func rebuild_network() -> void:
	var nodes:=points();edges.clear();online=[0]
	for i in nodes.size():
		for j in range(i+1,nodes.size()):
			if nodes[i].distance_to(nodes[j])<=SPAN and clear_line(nodes[i],nodes[j]): edges.append(Vector2i(i,j))
	var cursor:=0
	while cursor<online.size():
		var index:=online[cursor];cursor+=1
		for edge in edges:
			var other:=edge.y if edge.x==index else (edge.x if edge.y==index else -1)
			if other>=0 and not online.has(other):online.append(other)
	connected=online.has(1)
	if connected: first_link=true

func nearest_buoy(point: Vector2,radius: float) -> int:
	var nearest:=-1;var gap:=radius
	for i in buoys.size():
		var distance:=point.distance_to(buoys[i]);if distance<gap:nearest=i;gap=distance
	return nearest

func place_or_retrieve(point:Vector2) -> String:
	var found:=nearest_buoy(point,63)
	if found>=0:
		buoys.remove_at(found);rebuild_network();return '收回了浮标，可到别处重新落锚。'
	if buoys.size()>=CAPACITY:return '四枚浮标都在水上。驶近一枚，按 B 收回。'
	if not water_at(point,17):return '水太浅，往外划一点再落锚。'
	for port in PORTS:
		if point.distance_to(port)<82:return '岸站已有天线。把浮标带到航道中间。'
	var was_online:=connected
	buoys.append(point);rebuild_network()
	if connected and not was_online:
		station_replies+=1
		return '花房收到岸站的呼叫了。两边的灯同时亮起。'
	return '浮标收到上游信号，灯亮了。' if online.has(buoys.size()+1) else '浮标已经落锚，等着另一盏灯靠近。'

func docks_at(point: Vector2) -> int:
	for i in PORTS.size():
		if point.distance_to(PORTS[i])<87:return i
	return -1

func current_at(point: Vector2) -> Vector2:
	var phase:=point.y*.002+sea_time*.037
	var flow:=Vector2(cos(phase)*8,sin(point.x*.0021-phase*.62)*10)
	for i in [2,3,4]:
		var r:Vector2=point-SURVEY[i][0];var edge:float=SURVEY[i][1].x
		var falloff:=clampf(1-absf(r.length()-edge)/180,0,1)
		flow+=r.normalized().orthogonal()*falloff*18
	return flow

func save_data() -> Dictionary:
	var packed: Array=[]
	for buoy in buoys:packed.append([buoy.x,buoy.y])
	return {'buoys':packed,'first_link':first_link,'surveyed':surveyed,'time':sea_time,'replies':station_replies}
