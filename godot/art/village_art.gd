extends Node2D
## A continuous native Godot coastal set, drawn from original vector shapes.
## Only required parent API: floor_y(x: float) and boards: int (0...3).
## The world origin is the walking surface. No image/background assets are used.

@export var postoffice_open: bool = false
@export var lighthouse_lit: bool = false

const INK := Color("#4b5757")
const DEEP := Color("#314e61")
const SKY := Color("#a4b8c5")
const SEA := Color("#527e8c")
const FOAM := Color("#d4e0d6")
const WHITE := Color("#ece8d7")
const WALL := Color("#dedbc6")
const SHADE := Color("#adb4a0")
const ROOF := Color("#a56e5a")
const ROOF_LIGHT := Color("#cc9a75")
const TEAL := Color("#4d7979")
const GOLD := Color("#c4ac7e")
const EARTH := Color("#a29983")
const POSTAL_X := 320.0
const POSTAL_W := 212.0
const POSTAL_H := 184.0
var _time: float = 0.0
var _harbor_height: float = 0.0
var _harbor_tension: float = 0.0
var _harbor_phase: String = "idle"
var _garden_broadcast: bool = false
var _west_growth: float = 0.0
var _east_growth: float = 0.0
var _west_watered: bool = false
var _east_watered: bool = false
var _signal_angle: float = -30.0
var _signal_target: float = 18.0
var _signal_lock: float = 0.0
var art_draw_count: int = 0
var art_draw_total_usec: int = 0
var art_draw_max_usec: int = 0
var art_draw_last_usec: int = 0

func apply_state(state: Dictionary) -> void:
	# Optional visual input; the artwork never changes gameplay state.
	var harbor: Dictionary = state.get("harbor", {})
	_harbor_height = clampf(float(harbor.get("height",0.0)),0.0,1.0)
	_harbor_tension = clampf(float(harbor.get("tension",0.0)),0.0,1.0)
	_harbor_phase = str(harbor.get("phase","idle"))
	var garden: Dictionary = state.get("garden", {})
	_garden_broadcast = bool(garden.get("broadcast",false))
	var beds: Dictionary = garden.get("beds", {})
	var west: Dictionary = beds.get("west", {})
	var east: Dictionary = beds.get("east", {})
	_west_growth = clampf(float(west.get("growth",0.0)),0.0,1.0)
	_east_growth = clampf(float(east.get("growth",0.0)),0.0,1.0)
	_west_watered = bool(west.get("watered",false))
	_east_watered = bool(east.get("watered",false))
	var signal_state: Dictionary = state.get("signal", {})
	_signal_angle = clampf(float(signal_state.get("angle",-30.0)),-45.0,45.0)
	_signal_target = float(signal_state.get("target",18.0))
	_signal_lock = clampf(float(signal_state.get("lock",0.0)),0.0,1.0)
	lighthouse_lit = bool(signal_state.get("complete",false))

class PaintLayer:
	extends Node2D
	var artist
	var section: String
	var cached: ArrayMesh
	func _draw() -> void:
		artist._paint_layer(self,section)

class TrianglePen:
	extends RefCounted
	var vertices := PackedVector3Array()
	var pigments := PackedColorArray()
	var transform := Transform2D.IDENTITY
	var failed_polygons: int = 0
	func _vertex(point: Vector2, color: Color) -> void:
		var p := transform*point
		vertices.append(Vector3(p.x,p.y,0))
		pigments.append(color)
	func _triangle(a: Vector2,b: Vector2,c: Vector2,ca: Color,cb: Color,cc: Color) -> void:
		_vertex(a,ca); _vertex(b,cb); _vertex(c,cc)
	func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,ca: Color,cb: Color,cc: Color,cd: Color) -> void:
		_triangle(a,b,c,ca,cb,cc); _triangle(a,c,d,ca,cc,cd)
	func draw_colored_polygon(points: PackedVector2Array,color: Color) -> void:
		var indices := Geometry2D.triangulate_polygon(points)
		if indices.is_empty():
			failed_polygons += 1
			return
		for i in indices: _vertex(points[i],color)
		var colors := PackedColorArray()
		colors.resize(points.size())
		colors.fill(color)
		_feather(points,colors)
	func _feather(points: PackedVector2Array,colors: PackedColorArray) -> void:
		var area := 0.0
		for i in points.size():
			var p := points[i]
			var q := points[(i+1)%points.size()]
			area += p.cross(q)
		for i in points.size():
			var next := (i+1)%points.size()
			var a := points[i]
			var b := points[next]
			var normal := (b-a).normalized().orthogonal()*(.6 if area>0 else -.6)
			_quad(a,b,b+normal,a+normal,colors[i],colors[next],Color(colors[next],0),Color(colors[i],0))
	func draw_polygon(points: PackedVector2Array,colors: PackedColorArray) -> void:
		var indices := Geometry2D.triangulate_polygon(points)
		if indices.is_empty():
			failed_polygons += 1
			return
		for i in indices: _vertex(points[i],colors[i])
		_feather(points,colors)
	func draw_line(a: Vector2,b: Vector2,color: Color,width: float = 1.0,antialiased: bool = false) -> void:
		if a.distance_squared_to(b) < .0001: return
		var normal := (b-a).normalized().orthogonal()
		var half := maxf(.25,width*.5)
		var n := normal*half
		_quad(a+n,b+n,b-n,a-n,color,color,color,color)
		if antialiased:
			var outer := normal*(half+.6)
			var clear := Color(color.r,color.g,color.b,0)
			_quad(a+outer,b+outer,b+n,a+n,clear,clear,color,color)
			_quad(a-n,b-n,b-outer,a-outer,color,color,clear,clear)
	func draw_polyline(points: PackedVector2Array,color: Color,width: float = 1.0,antialiased: bool = false) -> void:
		for i in range(1,points.size()):
			draw_line(points[i-1],points[i],color,width,antialiased)
	func draw_circle(center: Vector2,radius: float,color: Color) -> void:
		if radius < .05: return
		var count := clampi(int(ceil(radius*1.6)),12,48)
		for i in range(count):
			var a := TAU*float(i)/float(count)
			var b := TAU*float(i+1)/float(count)
			_triangle(center,center+Vector2(cos(a),sin(a))*radius,center+Vector2(cos(b),sin(b))*radius,color,color,color)
	func draw_arc(center: Vector2,radius: float,begin: float,end: float,count: int,color: Color,width: float = 1.0,antialiased: bool = false) -> void:
		var points := PackedVector2Array()
		for i in range(count):
			var a := lerpf(begin,end,float(i)/float(maxi(1,count-1)))
			points.append(center+Vector2(cos(a),sin(a))*radius)
		draw_polyline(points,color,width,antialiased)
	func draw_rect(rect: Rect2,color: Color) -> void:
		_quad(rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y),color,color,color,color)
	func draw_set_transform(position: Vector2,rotation: float = 0.0,scale: Vector2 = Vector2.ONE) -> void:
		transform = Transform2D(rotation,position).scaled_local(scale)
	func finish() -> ArrayMesh:
		var result := ArrayMesh.new()
		if vertices.is_empty(): return result
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = pigments
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return result

var _pen
var _layers: Dictionary = {}
var _last_boards: int = -1
var _last_door: bool = false
var _last_lamp: bool = false
var _tree_tick: float = 0.0
var art_layers: Dictionary = {}

func _ready() -> void:
	z_index = -20
	for section in ["Sky","BackHouses","Trees","Street","Ground","Contact","Harbor","Garden","Bridge","Lighthouse","Motion"]:
		var layer := PaintLayer.new()
		layer.name = section
		layer.artist = self
		layer.section = section
		_layers[section] = layer
		add_child(layer)

func _process(delta: float) -> void:
	_time += delta
	if _layers.is_empty(): return
	if _boards() != _last_boards:
		_last_boards = _boards()
		_invalidate("Bridge")
	if postoffice_open != _last_door:
		_last_door = postoffice_open
		_invalidate("Street")
	if lighthouse_lit != _last_lamp:
		_last_lamp = lighthouse_lit
		_invalidate("Lighthouse")
	_layers.Motion.queue_redraw()
	_tree_tick += delta
	if _tree_tick >= 1.0/30.0:
		_tree_tick = fmod(_tree_tick,1.0/30.0)
		_layers.Trees.queue_redraw()
	if not get_parent().has_node("Horizon"): _layers.Sky.queue_redraw()

func _invalidate(section: String) -> void:
	if _layers.has(section):
		_layers[section].cached = null
		_layers[section].queue_redraw()

func invalidate_art() -> void:
	for section in _layers: _invalidate(section)

func _paint_layer(canvas: PaintLayer,section: String) -> void:
	var started := Time.get_ticks_usec()
	var is_static := section not in ["Sky","Trees","Motion"]
	if is_static and canvas.cached != null:
		if canvas.cached.get_surface_count() > 0: canvas.draw_mesh(canvas.cached,null)
		return
	var pen := TrianglePen.new() if is_static else null
	_pen = pen if is_static else canvas
	_render_section(section)
	if is_static:
		canvas.cached = pen.finish()
		if canvas.cached.get_surface_count() > 0: canvas.draw_mesh(canvas.cached,null)
		if pen.failed_polygons > 0: push_error("Art triangulation failures in "+section+": "+str(pen.failed_polygons))
	art_draw_last_usec = Time.get_ticks_usec()-started
	art_draw_total_usec += art_draw_last_usec
	art_draw_max_usec = maxi(art_draw_max_usec,art_draw_last_usec)
	art_draw_count += 1
	if not art_layers.has(section): art_layers[section] = {"paints":0,"total_usec":0,"vertices":0}
	art_layers[section].paints += 1
	art_layers[section].total_usec += art_draw_last_usec
	if is_static: art_layers[section].vertices = pen.vertices.size()

func _render_section(section: String) -> void:
	match section:
		"Sky":
			if not get_parent().has_node("Horizon"): _draw_sky_sea()
		"BackHouses":
			_house(72,90,158,7,false,40)
			_house(178,75,179,8,false,39)
			_house(462,96,174,5,false,36)
			_house(605,78,150,7,false,30)
			_house(794,76,117,8,false,26)
		"Trees":
			_tree(97,218,172,0)
			_tree(758,158,151,1)
			_tree(1394,187,160,2)
			_tree(2024,174,160,3)
			_tree(2780,143,155,4)
			_tree(1900,172,144,2)
		"Street":
			_house(POSTAL_X,POSTAL_W,POSTAL_H,0,true)
			_house(548,108,146,2,false)
			_house(736,132,107,3,false)
			_house(-46,218,291,10,false)
		"Ground":
			_ground_strip(-750,2260)
			_ground_strip(2500,4300)
		"Contact": _ground_contacts()
		"Harbor": _harbour()
		"Garden": _garden()
		"Bridge": _bridge()
		"Lighthouse": _lighthouse()
		"Motion":
			_draw_boat(_floor(1050))
			_draw_net_crane(_floor(1050))
			_draw_flower_bed(1685,_west_growth,_west_watered)
			_draw_flower_bed(1845,_east_growth,_east_watered)
			_draw_radio(1750,_floor(1750))
			_draw_signal_instrument(3040,_floor(3040))
			if lighthouse_lit: _oval(Vector2(3040,_floor(3040)-313),15,22,Color(1.0,.89,.58,.28))
			_draw_bridge_foam()
			_details()
			_near_house_laundry(-46,218,291,_floor(-46))

func _floor(x: float) -> float:
	if get_parent() and get_parent().has_method("floor_y"):
		return float(get_parent().floor_y(x))
	return 0.0

func _boards() -> int:
	if not get_parent():
		return 0
	var value = get_parent().get("boards")
	return clampi(int(value) if value != null else 0, 0, 3)

func roof_route() -> PackedVector2Array:
	# These are the post office's actual front ridge, back ridge and eave edges.
	var top := _floor(POSTAL_X)-POSTAL_H
	var depth := POSTAL_W*.24
	var ridge := Vector2(POSTAL_X-POSTAL_W*.09,top-POSTAL_H*.25)
	return PackedVector2Array([
		Vector2(POSTAL_X-POSTAL_W*.5-10,top+3),
		ridge+Vector2(-3,-7),
		ridge+Vector2(depth+5,-depth*.35-4),
		Vector2(POSTAL_X+POSTAL_W*.5+depth+12,top-depth*.35-8)
	])

func _hash(n: float) -> float:
	return fposmod(sin(n * 127.1 + 311.7) * 43758.5453, 1.0)

func _poly(points: Array, fill: Color, edge: Color = Color.TRANSPARENT, width: float = 1.6) -> void:
	var p := PackedVector2Array(points)
	if p.size() < 3:
		return
	var signed_area := 0.0
	for i in range(p.size()):
		var next := p[(i+1)%p.size()]
		signed_area += p[i].x*next.y-next.x*p[i].y
	if absf(signed_area) < .1:
		return
	_pen.draw_colored_polygon(p, fill)
	if edge.a > 0.0:
		p.append(p[0])
		_pen.draw_polyline(p, edge, width, true)

func _line(points: Array, color: Color = INK, width: float = 1.6) -> void:
	_pen.draw_polyline(PackedVector2Array(points), color, width, true)

func _oval(center: Vector2, rx: float, ry: float, color: Color, edge: Color = Color.TRANSPARENT) -> void:
	if rx < .25 or ry < .25:
		return
	var points: Array = []
	for i in range(32):
		var a := TAU * float(i) / 32.0
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	_poly(points, color, edge)

func _soft(points: Array, amount: float = .28) -> Array:
	# Round only the corners of an uneven silhouette, preserving its long/short edges.
	var result: Array = []
	for i in range(points.size()):
		var current: Vector2 = points[i]
		var previous: Vector2 = points[(i+points.size()-1)%points.size()]
		var following: Vector2 = points[(i+1)%points.size()]
		var begin := current.lerp(previous,amount)
		var end := current.lerp(following,amount)
		for j in range(5):
			var t := float(j)/4.0
			result.append(begin*(1.0-t)*(1.0-t)+current*2.0*t*(1.0-t)+end*t*t)
	return result

func _cloud(x: float, y: float, scale_factor: float = 1.0) -> void:
	var drift := sin(_time * 0.025 + x) * 7.0
	var points: Array = []
	var shape := [Vector2(-95,18), Vector2(-83,3), Vector2(-61,-3), Vector2(-53,-24), Vector2(-30,-34), Vector2(-3,-29), Vector2(12,-47), Vector2(43,-44), Vector2(57,-30), Vector2(82,-21), Vector2(93,1), Vector2(125,9), Vector2(142,25), Vector2(97,31), Vector2(40,28), Vector2(-16,34), Vector2(-70,29)]
	for p in shape:
		points.append(Vector2(x + drift, y) + p * scale_factor)
	_poly(points, WHITE)
	_line([Vector2(x-64*scale_factor+drift,y+23*scale_factor),Vector2(x+12*scale_factor+drift,y+27*scale_factor),Vector2(x+74*scale_factor+drift,y+21*scale_factor)], Color("#d5dbce"), 3.0)

func _draw_sky_sea() -> void:
	var camera := get_viewport().get_camera_2d()
	var camera_x := camera.get_screen_center_position().x if camera else 0.0
	_pen.draw_rect(Rect2(-1800,-1200,7600,1800), SKY)
	# A broad clear sky and cloud silhouettes read before any local detail.
	_pen.draw_set_transform(Vector2(camera_x*.72,0))
	_cloud(-370,-330,1.7)
	_cloud(180,-330,1.6)
	_cloud(760,-395,1.35)
	_cloud(1430,-335,2.0)
	_cloud(2280,-420,1.8)
	_cloud(3020,-340,2.4)
	_cloud(3770,-420,1.6)
	_pen.draw_set_transform(Vector2.ZERO)
	_pen.draw_rect(Rect2(-1800,-184,7600,800), SEA)
	_pen.draw_rect(Rect2(-1800,-184,7600,43), Color("#4e8fa8"))
	_pen.draw_set_transform(Vector2(camera_x*.61,0))
	_poly([Vector2(-1800,-157),Vector2(-900,-168),Vector2(-560,-196),Vector2(-260,-174),Vector2(40,-157),Vector2(330,-173),Vector2(620,-166),Vector2(900,-146),Vector2(1300,-151),Vector2(1650,-178),Vector2(1900,-159),Vector2(2190,-142),Vector2(2530,-169),Vector2(2820,-151),Vector2(3340,-178),Vector2(3700,-166),Vector2(5800,-154),Vector2(5800,-128),Vector2(-1800,-128)], Color("#668a99"))
	# A few distant white houses are silhouettes, not another playable street.
	for i in range(24):
		var x := -780.0 + float(i) * 188.0 + _hash(i) * 37.0
		var y := -159.0 + sin(x * 0.007) * 11.0
		var w := 12.0 + _hash(i+6) * 14.0
		_poly([Vector2(x,y),Vector2(x+1,y-12),Vector2(x+w,y-14),Vector2(x+w,y)], Color("#d3d4bc"))
		_poly([Vector2(x-2,y-12),Vector2(x+w*0.45,y-20),Vector2(x+w+3,y-14)], Color("#937d78"))
	_pen.draw_set_transform(Vector2(camera_x*.18,0))
	for i in range(130):
		var x := -850.0 + _hash(i*3) * 5200.0
		var y := -125.0 + _hash(i*3+1) * 480.0
		var wave := sin(_time * 0.65 + i * 1.7) * 2.0
		var length := 9.0 + _hash(i+44) * 43.0
		_line([Vector2(x,y+wave),Vector2(x+length*0.55,y+wave-1.5),Vector2(x+length,y+wave)], Color(0.58,0.77,0.81,0.34), 1.5)
	_pen.draw_set_transform(Vector2(camera_x*.55,0))
	for i in range(9):
		var x := fposmod(float(i)*469.0 + _time*(5.0+i*0.3), 4900.0) - 650.0
		var y := -245.0 - _hash(i+120) * 110.0
		var wing := sin(_time*2.0+i) * 3.0
		_line([Vector2(x-8,y+wing),Vector2(x,y+3),Vector2(x+9,y+wing-1)], Color("#425b6b"), 1.7)
	_pen.draw_set_transform(Vector2.ZERO)

func _wash(points: Array, upper: Color, lower: Color) -> void:
	var vertices := PackedVector2Array(points)
	var colors := PackedColorArray()
	var top := vertices[0].y
	var bottom := top
	for p in vertices:
		top = minf(top,p.y)
		bottom = maxf(bottom,p.y)
	for p in vertices: colors.append(upper.lerp(lower,clampf((p.y-top)/maxf(1,bottom-top),0,1)))
	_pen.draw_polygon(vertices,colors)

func _ground_contacts() -> void:
	for spec in [Vector2(-46,218),Vector2(320,212),Vector2(548,108),Vector2(736,132),Vector2(1590,116),Vector2(3040,108),Vector2(3184,132)]:
		var x: float = spec.x
		var width: float = spec.y
		var a := Vector2(x-width*.47,_floor(x-width*.47)+1)
		var b := Vector2(x+width*.67,_floor(x+width*.67)+1)
		_wash([a,b,b+Vector2(27,19),a+Vector2(18,16)],Color(.24,.31,.30,.23),Color(.24,.31,.30,0))
	for x in [97.0,758.0,1394.0,2024.0,2780.0,1900.0]:
		_wash([Vector2(x-12,_floor(x)+1),Vector2(x+17,_floor(x)+1),Vector2(x+46,_floor(x)+13),Vector2(x+10,_floor(x)+12)],Color(.25,.34,.27,.24),Color(.25,.34,.27,0))

func _ground_strip(start: float, finish: float) -> void:
	var top: Array = []
	var rim: Array = []
	var x := start
	while x < finish:
		top.append(Vector2(x,_floor(x)))
		rim.append(Vector2(x,_floor(x)+12+sin(x*.031)*2))
		x += 16.0
	top.append(Vector2(finish,_floor(finish)))
	rim.append(Vector2(finish,_floor(finish)+12))
	var cliff := top.duplicate()
	cliff.append(Vector2(finish,600))
	cliff.append(Vector2(start,600))
	_wash(cliff,Color('#afa28b'),Color('#666e70'))
	var turf := top.duplicate()
	rim.reverse()
	turf.append_array(rim)
	_wash(turf,Color('#d5cdb1'),Color('#a8aa8b'))
	_line(top,Color('#ded8bf'),1.6)
	for layer in range(3):
		var upper: Array = []
		var lower: Array = []
		var px := start
		while px < finish:
			var offset := 48.0+float(layer)*88.0+sin(px*.009+layer)*16.0+sin(px*.027)*4.0
			upper.append(Vector2(px,_floor(px)+offset))
			lower.append(Vector2(px,_floor(px)+offset+18+sin(px*.012)*8))
			px += 28.0
		upper.append(Vector2(finish,_floor(finish)+48+layer*88))
		lower.append(Vector2(finish,_floor(finish)+69+layer*88))
		var shelf := upper.duplicate()
		lower.reverse()
		shelf.append_array(lower)
		_wash(shelf,Color(.82,.76,.64,.16),Color(.48,.54,.54,.06))
		_line(upper,Color(.85,.82,.69,.25),.9)
	var px := start+28.0
	var index := 0
	while px < finish-65:
		var width := 25.0+_hash(index+start)*76.0
		var py := _floor(px)+22+_hash(index+17)*39
		var height := 24.0+_hash(index+91)*44.0
		var rock := [Vector2(px,py+7),Vector2(px+width*.28,py),Vector2(px+width*.87,py+3),Vector2(px+width,py+height*.65),Vector2(px+width*.65,py+height),Vector2(px+4,py+height*.82)]
		_wash(_soft(rock,.15),Color(.81,.78,.66,.31),Color(.51,.55,.52,.13))
		_line([rock[0]+Vector2(2,0),rock[1]+Vector2(1,1),rock[2]-Vector2(2,0)],Color(.89,.85,.72,.32),1.1)
		if index%3 == 0:
			_line([Vector2(px+width*.8,py+9),Vector2(px+width*.72,py+height*.6),Vector2(px+width*.64,py+height*.72)],Color(.34,.42,.41,.22),.85)
		px += width+27+_hash(index+42)*54
		index += 1
	for i in range(int((finish-start)/48.0)):
		var sx := start+float(i)*48.0+_hash(i+start)*24
		var sy := _floor(sx)+3
		var length := 4+_hash(i+71)*13
		_line([Vector2(sx,sy),Vector2(sx+length,sy+.4)],Color(.47,.52,.41,.26),.8)
		if i%4 == 0:
			for leaf in range(4):
				var gx := sx+leaf*3.5
				_line([Vector2(gx,_floor(gx)+1),Vector2(gx-2,_floor(gx)-3-_hash(i+leaf)*5)],Color('#82916c'),.9)
		if i%5 == 0:
			_oval(Vector2(sx+12,sy+2),2.5,1.1,Color('#ded8bc'))

func _window(x: float, y: float, w: float = 29.0, h: float = 43.0, warm: bool = false) -> void:
	_wash([Vector2(x-w/2-7,y-h/2+5),Vector2(x+w/2+7,y-h/2+4),Vector2(x+w/2+15,y+h/2+15),Vector2(x-w/2+1,y+h/2+15)],Color(.29,.37,.35,.16),Color(.29,.37,.35,0))
	_poly([Vector2(x-w/2-3,y-h/2-2),Vector2(x+w/2+3,y-h/2-3),Vector2(x+w/2+2,y+h/2+3),Vector2(x-w/2-2,y+h/2+3)],Color('#c7c8b2'),Color('#6c7d70'),.85)
	_poly([Vector2(x-w/2,y-h/2),Vector2(x+w/2,y-h/2-1),Vector2(x+w/2-1,y+h/2),Vector2(x-w/2+1,y+h/2)],INK)
	_wash([Vector2(x-w/2+3,y-h/2+4),Vector2(x+w/2-3,y-h/2+3),Vector2(x+w/2-3,y+h/2-3),Vector2(x-w/2+3,y+h/2-3)],Color('#dcb57a') if warm else Color('#4d777c'),Color('#f0d7a0') if warm else Color('#829d95'))
	_poly([Vector2(x-w/2+4,y-h/2+5),Vector2(x-2,y-h/2+4),Vector2(x-w/2+4,y+6)],Color(1,.97,.83,.20))
	_pen.draw_line(Vector2(x,y-h/2+3),Vector2(x-1,y+h/2-2),WHITE,1.8,true)
	_pen.draw_line(Vector2(x-w/2+3,y+2),Vector2(x+w/2-2,y+1),WHITE,1.5,true)
	for side in [-1.0,1.0]:
		var sx: float = x+side*(w/2+8)
		var lean: float = side*1.5
		_wash([Vector2(sx-4,y-h/2-1),Vector2(sx+4,y-h/2-2),Vector2(sx+4+lean,y+h/2),Vector2(sx-4+lean,y+h/2+1)],TEAL.lightened(.15),TEAL.darkened(.09))
		_line([Vector2(sx-4,y-h/2-1),Vector2(sx-4+lean,y+h/2+1)],Color('#436463'),.85)
		for slat in range(5):
			var sy := y-h*.36+slat*h*.17
			_line([Vector2(sx-2,sy),Vector2(sx+2,sy-.5)],Color('#95b0a0'),.65)
	_poly([Vector2(x-w/2-7,y+h/2+2),Vector2(x+w/2+6,y+h/2+1),Vector2(x+w/2+10,y+h/2+5),Vector2(x-w/2-5,y+h/2+7)],Color('#d8d4b9'))
	_line([Vector2(x-w/2-5,y+h/2+7),Vector2(x+w/2+10,y+h/2+5)],Color('#8e9a85'),1.1)

func _roof(x: float, y: float, w: float, rise: float, variant: int = 0) -> void:
	var peak := x - w*.13 + float(variant%3)*w*.07
	_poly([Vector2(x-w/2-15,y+8),Vector2(peak,y-rise),Vector2(x+w/2+14,y+1),Vector2(x+w/2+10,y+13),Vector2(x-w/2-17,y+18)], ROOF, INK, 2.2)
	_poly([Vector2(peak,y-rise+3),Vector2(x+w/2+10,y+3),Vector2(x+w/2-2,y+8),Vector2(peak-5,y-rise+10)], ROOF_LIGHT)
	for i in range(4):
		var t := float(i+1)/5.0
		var left := Vector2(x-w/2-10,y+12).lerp(Vector2(peak,y-rise),t)
		var right := Vector2(x+w/2+8,y+6).lerp(Vector2(peak,y-rise),t)
		_line([left, left.lerp(right,.48)+Vector2(0,1.5),right], Color("#713e32"),1.1)
	_pen.draw_line(Vector2(x-w/2-16,y+18),Vector2(x+w/2+10,y+13),Color("#6d4036"),3.1,true)

func _house(x: float, w: float, h: float, variant: int = 0, postal: bool = false, backset: float = 0.0) -> void:
	var y := _floor(x)-backset
	var left := x-w*.5
	var right := x+w*.5
	var top := y-h
	var depth := w*(.24+float(variant%3)*.065)
	var dy := -depth*.35
	var ridge := Vector2(x-w*.09,top-h*.25)
	var front_color := WHITE if variant%3 != 1 else Color('#e1ddc8')
	var side_color := Color('#aab6a6') if variant%2 == 0 else Color('#a4aea1')
	var line_color := Color('#667368')
	if backset > 0.0:
		front_color = front_color.lerp(Color("#babda8"),.28)
		side_color = side_color.lerp(Color("#a6b09f"),.25)
		line_color = Color("#707b6c")
	# An actual back edge, side wall, roof slope and front gable share this projection.
	_wash([Vector2(right-2,top),Vector2(right+depth,top+dy-4),Vector2(right+depth+4,y+dy),Vector2(right+2,y)],side_color.lightened(.06),side_color.darkened(.08))
	_line([Vector2(right+depth,top+dy-4),Vector2(right+depth+4,y+dy),Vector2(right+2,y)],line_color,.95)
	_poly([Vector2(right+depth*.55,top+dy*.5),Vector2(right+depth,top+dy-4),Vector2(right+depth+4,y+dy),Vector2(right+depth*.6,y+dy*.6)],Color(.43,.53,.48,.10))
	_wash([Vector2(left+2,y),Vector2(left-3,top+3),ridge,Vector2(right-2,top),Vector2(right+2,y)],front_color.lightened(.04),front_color.darkened(.065))
	_line([Vector2(left+2,y),Vector2(left-3,top+3),ridge,Vector2(right-2,top),Vector2(right+2,y)],line_color,.95)
	_wash([Vector2(left-3,top+4),ridge+Vector2(0,5),Vector2(right-2,top+5),Vector2(right-2,top+16),ridge+Vector2(0,18),Vector2(left-3,top+16)],Color(.31,.37,.33,.18),Color(.31,.37,.33,.02))
	# Roof recedes in depth instead of forming the same flat red triangle every time.
	_wash([ridge+Vector2(-3,-4),Vector2(right+8,top-2),Vector2(right+depth+12,top+dy-8),ridge+Vector2(depth+5,dy-4)],ROOF_LIGHT,ROOF.darkened(.08))
	_line([ridge+Vector2(-3,-4),Vector2(right+8,top-2),Vector2(right+depth+12,top+dy-8)],Color('#785e52'),1.05)
	_poly([ridge+Vector2(depth+5,dy-4),Vector2(right+depth+12,top+dy-8),Vector2(right+depth+8,top+dy-1),ridge+Vector2(depth+1,dy+2)],ROOF_LIGHT)
	_line([Vector2(left-10,top+6),ridge+Vector2(-3,-4),Vector2(right+8,top-2)],Color('#9c705b'),3.4)
	_line([Vector2(left-10,top+3),ridge+Vector2(-3,-7)],Color('#ddba8e'),1.4)
	for cap in range(6):
		var t := float(cap+1)/7.0
		var p := ridge.lerp(ridge+Vector2(depth+5,dy-4),t)
		_line([p+Vector2(-2,-2),p+Vector2(2,1)],Color('#e0b58a'),1.25)
	for row in range(4):
		var t := float(row+1)/5.0
		var a := ridge.lerp(Vector2(right+7,top),t)
		var b := (ridge+Vector2(depth+5,dy-3)).lerp(Vector2(right+depth+11,top+dy-5),t)
		_line([a,a.lerp(b,.45)+Vector2(0,1.3),b],Color("#793e31"),.85)
	for tile in range(3):
		var t := float(tile+1)/4.0
		var a := ridge.lerp(ridge+Vector2(depth+5,dy-3),t)
		var b := Vector2(right+7,top).lerp(Vector2(right+depth+11,top+dy-5),t)
		_line([a.lerp(b,.14),a.lerp(b,.5),b],Color("#c16a42"),.8)
	# A squat chimney belongs to one roof plane, not a repeated vertical exclamation.
	if variant%3 != 2 or postal:
		var cx := right+depth*.34
		_poly([Vector2(cx-9,top+dy*.42-6),Vector2(cx-10,top+dy*.42-45),Vector2(cx+7,top+dy*.42-47),Vector2(cx+9,top+dy*.42-11)],Color("#dfd3b5"),line_color,1.1)
		_poly([Vector2(cx+7,top+dy*.42-47),Vector2(cx+14,top+dy*.42-51),Vector2(cx+15,top+dy*.42-13),Vector2(cx+9,top+dy*.42-11)],SHADE)
		_pen.draw_line(Vector2(cx-12,top+dy*.42-46),Vector2(cx+15,top+dy*.42-50),Color("#a95e42"),4.2,true)
	# Uneven foundation courses and two limited areas of missing plaster.
	_poly([Vector2(left+2,y-13),Vector2(right+1,y-16),Vector2(right+2,y),Vector2(left+2,y)],Color("#b6aa88"))
	_poly([Vector2(left+13,y-50),Vector2(left+28,y-54),Vector2(left+34,y-48),Vector2(left+30,y-38),Vector2(left+16,y-39)],Color("#cfbd96"))
	_poly([Vector2(right-29,top+30),Vector2(right-15,top+26),Vector2(right-12,top+38),Vector2(right-23,top+41)],Color("#d6c7a7"))
	if backset == 0.0:
		# Damp follows a few roof and sill edges; most plaster remains quiet.
		_poly([Vector2(left+6,top+13),Vector2(left+15,top+8),Vector2(left+17,top+39),Vector2(left+12,top+65),Vector2(left+8,top+57)],Color(.65,.62,.49,.20))
		_poly([Vector2(right-14,top+9),Vector2(right-7,top+4),Vector2(right-5,top+63),Vector2(right-10,top+91),Vector2(right-13,top+44)],Color(.60,.58,.47,.17))
		_poly([Vector2(left+3,y-29),Vector2(left+24,y-33),Vector2(left+29,y-18),Vector2(left+43,y-14),Vector2(left+41,y-2),Vector2(left+3,y-3)],Color(.59,.58,.42,.17))
	for stone in range(4):
		var sx := left+7+float(stone)*w*.24
		_line([Vector2(sx,y-12),Vector2(sx-2,y-2)],Color("#90866b"),.8)
	# The side window is a foreshortened opening in the shaded side plane.
	var side_window := Vector2(right+depth*.55,y-h*.55+dy*.55)
	_poly([side_window+Vector2(-9,-19),side_window+Vector2(9,-25),side_window+Vector2(10,19),side_window+Vector2(-8,25)],Color("#476b6a"),line_color,1.1)
	_line([side_window+Vector2(0,-20),side_window+Vector2(1,22)],Color("#d2c6a4"),1.3)
	_line([side_window+Vector2(-8,1),side_window+Vector2(9,-4)],Color("#d2c6a4"),1.1)
	if postal:
		_window(x-w*.3,y-h*.61,33,49,true)
		_window(x+w*.28,y-h*.61,31,48,true)
		_poly([Vector2(x-w*.3-18,y-h*.61+27),Vector2(x-w*.3+22,y-h*.61+24),Vector2(x-w*.3+39,y-h*.61+41),Vector2(x-w*.3-4,y-h*.61+44)],Color("#c0b493"))
		_poly([Vector2(x+w*.28-17,y-h*.61+26),Vector2(x+w*.28+22,y-h*.61+25),Vector2(x+w*.28+34,y-h*.61+40),Vector2(x+w*.28-6,y-h*.61+41)],Color("#c0b493"))
		_poly([Vector2(x-24,y),Vector2(x-25,y-83),Vector2(x+23,y-85),Vector2(x+24,y)],Color("#334342"),line_color,1.6)
		if postoffice_open:
			_poly([Vector2(x-22,y-2),Vector2(x-23,y-81),Vector2(x+20,y-82),Vector2(x+21,y-2)],Color("#7d633f"))
			_poly([Vector2(x+19,y),Vector2(x+18,y-85),Vector2(x+40,y-76),Vector2(x+42,y+1)],TEAL,line_color,1.2)
			_poly([Vector2(x-22,y),Vector2(x+20,y),Vector2(x+53,y+16),Vector2(x-42,y+14)],Color(.95,.78,.47,.16))
		else:
			_poly([Vector2(x-22,y-2),Vector2(x-23,y-81),Vector2(x+20,y-82),Vector2(x+21,y-2)],TEAL)
			_poly([Vector2(x-15,y-75),Vector2(x+12,y-76),Vector2(x+13,y-47),Vector2(x-15,y-46)],Color("#d2ad69"),line_color,1)
			_pen.draw_line(Vector2(x-2,y-75),Vector2(x-1,y-47),WHITE,1.6,true)
			_pen.draw_circle(Vector2(x+13,y-29),2,GOLD)
		# Deep weathered canopy gives the post office its unique public entrance.
		_poly([Vector2(x-38,y-91),Vector2(x+31,y-94),Vector2(x+44,y-85),Vector2(x-44,y-81)],Color("#437676"),line_color,1.2)
		_poly([Vector2(x-44,y-81),Vector2(x+44,y-85),Vector2(x+43,y-77),Vector2(x-43,y-73)],Color("#355e65"),line_color,.9)
		_poly([Vector2(x-25,y-137),Vector2(x+25,y-139),Vector2(x+26,y-111),Vector2(x-26,y-109)],TEAL,line_color,1.2)
		_poly([Vector2(x-15,y-130),Vector2(x+15,y-131),Vector2(x+15,y-117),Vector2(x-15,y-116)],WHITE)
		_line([Vector2(x-14,y-129),Vector2(x,y-122),Vector2(x+14,y-130)],Color("#6d7565"),1)
		# Handrail and a worn side stair lead to the shaded service door.
		for step in range(4):
			var sx := right+depth*.32+step*8.0
			var sy := y+dy*.5+step*3.0
			_poly([Vector2(sx,sy-7),Vector2(sx+24,sy-12),Vector2(sx+25,sy-7),Vector2(sx,sy-2)],Color("#b4a27b"),Color("#82785e"),.8)
		for hinge in [-64.0,-17.0]:
			_pen.draw_line(Vector2(x-23,y+hinge),Vector2(x-14,y+hinge),Color('#789184'),1.4,true)
		_line([Vector2(x-15,y-41),Vector2(x-15,y-9),Vector2(x+12,y-9),Vector2(x+12,y-40)],Color('#89a293'),.8)
		_line([Vector2(x+49,y-109),Vector2(x+61,y-113),Vector2(x+63,y-101)],Color('#60746c'),1.7)
		_wash([Vector2(x+57,y-101),Vector2(x+69,y-101),Vector2(x+70,y-81),Vector2(x+56,y-80)],Color('#e8c28a'),Color('#eddaad'))
		_line([Vector2(x+56,y-101),Vector2(x+70,y-101),Vector2(x+70,y-81),Vector2(x+56,y-81),Vector2(x+56,y-101)],Color('#5f7164'),1.2)
		_pen.draw_line(Vector2(x+63,y-101),Vector2(x+63,y-81),Color('#708071'),.9,true)
		_poly([Vector2(x+54,y-101),Vector2(x+63,y-108),Vector2(x+72,y-101)],TEAL)
		_wash([Vector2(x+56,y-80),Vector2(x+70,y-81),Vector2(x+82,y-22),Vector2(x+44,y-22)],Color(1,.81,.45,.10),Color(1,.81,.45,0))
		_pot(left+20,y,12,true)
		_pot(right-17,y,16,false)
	else:
		if variant%3 == 0:
			# Low workshop: a single wide window, side door and striped awning.
			_window(x-w*.18,y-h*.57,39,31,false)
			_poly([Vector2(x+w*.13,y),Vector2(x+w*.12,y-66),Vector2(x+w*.37,y-67),Vector2(x+w*.38,y)],TEAL,line_color,1.1)
			_poly([Vector2(left-3,y-h*.83),Vector2(right-8,y-h*.85),Vector2(right+2,y-h*.64),Vector2(left-12,y-h*.62)],Color("#74958a"),line_color,1)
			for stripe in range(4):
				var sx := left+float(stripe)*w*.24
				_poly([Vector2(sx,y-h*.83),Vector2(sx+13,y-h*.835),Vector2(sx+7,y-h*.63),Vector2(sx-7,y-h*.625)],Color("#cfceac"))
			_line([Vector2(left-12,y-h*.62),Vector2(right+2,y-h*.64)],Color("#485e58"),2.2)
		else:
			_window(x-w*.22,y-h*.66,25,38,variant%2==1)
			if variant%2 == 0:
				_window(x+w*.24,y-h*.67,25,40,false)
			else:
				_window(x+w*.27,y-h*.39,19,27,false)
			var door_x := x-w*.02 if variant%2==0 else x-w*.2
			_poly([Vector2(door_x-14,y),Vector2(door_x-15,y-61),Vector2(door_x+14,y-63),Vector2(door_x+15,y)],TEAL,line_color,1.1)
			_pen.draw_line(Vector2(door_x,y-58),Vector2(door_x,y-3),Color("#36656b"),1,true)
			_pen.draw_circle(Vector2(door_x+9,y-25),1.5,GOLD)
			if variant%2 == 0:
				# One narrow iron balcony, with a cast shadow rather than a thick black box.
				var by := y-h*.38
				_poly([Vector2(left+12,by),Vector2(right-7,by-2),Vector2(right+7,by+13),Vector2(left+24,by+15)],Color("#b4aa88"))
				_line([Vector2(left+9,by-17),Vector2(right-5,by-20)],Color("#5d6559"),1.2)
				for bar in range(5):
					var bx := left+12+float(bar)*(w-20)/4.0
					_pen.draw_line(Vector2(bx,by-18),Vector2(bx+1,by+1),Color("#626957"),1,true)
				_line([Vector2(left+10,by+3),Vector2(right+2,by)],Color("#807b62"),3)
		if variant%3 == 1:
			_pot(right-17,y,12,true)
	if variant >= 10:
		_near_house_life(x,w,h,depth,y)
	elif postal:
		# Downpipe, cable box and old rain wash give the public building a history.
		_line([Vector2(right+7,top+9),Vector2(right+9,y-26),Vector2(right+16,y-17),Vector2(right+16,y-4)],Color("#788073"),2.2)
		for bracket in [top+42.0,y-64.0]:
			_pen.draw_line(Vector2(right+4,bracket),Vector2(right+12,bracket-1),Color("#58675f"),1,true)
		_poly([Vector2(right+22,y-h*.61),Vector2(right+37,y-h*.61-5),Vector2(right+38,y-h*.61+17),Vector2(right+23,y-h*.61+22)],Color("#8a9481"),Color("#6b7769"),.8)
		_line([Vector2(right+27,y-h*.61),Vector2(right+25,top+19),Vector2(right+3,top+10)],Color("#6a7567"),.9)
	# Setback houses sit on a terrace, with a visible return to the street level.
	if backset > 0.0:
		_poly([Vector2(left-2,y),Vector2(right+depth+4,y+dy),Vector2(right+depth+4,_floor(x)),Vector2(left-2,_floor(x))],Color("#b6aa8a"))
		_line([Vector2(left-2,y),Vector2(right+depth+4,y+dy)],Color("#d4c7a3"),3)

func _near_house_life(x: float,w: float,h: float,depth: float,y: float) -> void:
	var right := x+w*.5
	var top := y-h
	var door_x := x-w*.2
	var balcony_y := y-h*.38
	# A shaded low awning, a clothes rail, and an exterior service stair are grouped.
	_poly([Vector2(door_x-27,y-72),Vector2(door_x+25,y-74),Vector2(door_x+34,y-66),Vector2(door_x-32,y-62)],Color("#748d82"),Color("#5b6b5f"),1.1)
	_line([Vector2(door_x-32,y-62),Vector2(door_x+34,y-66)],Color("#405e5b"),3)
	# Long quiet rain marks beneath one missing gutter section on the gable.
	_poly([Vector2(x-23,top-18),Vector2(x-5,top-23),Vector2(x+7,top-8),Vector2(x+3,top+14),Vector2(x-1,top+43),Vector2(x-9,top+48),Vector2(x-17,top+20)],Color(.61,.59,.48,.12))
	_line([Vector2(right+3,top+10),Vector2(right+5,balcony_y-7),Vector2(right+13,balcony_y+2),Vector2(right+13,y-7)],Color("#7a8271"),2)
	# A small side door is in the same perspective plane as the stair and wall.
	var sx := right+depth*.56
	var sy := y-85
	_poly([Vector2(sx-9,sy),Vector2(sx-10,sy-43),Vector2(sx+8,sy-50),Vector2(sx+10,sy-7)],Color("#617c72"),Color("#667266"),1)
	for step in range(7):
		var px := sx+4+float(step)*7.0
		var py := sy+float(step)*12.0
		_poly([Vector2(px,py),Vector2(px+24,py-7),Vector2(px+26,py+1),Vector2(px+1,py+8)],Color("#beb296"),Color("#918a71"),.7)
	_line([Vector2(sx+22,sy-29),Vector2(sx+64,y-19)],Color("#6c796c"),1.2)
	for post in range(4):
		var t := float(post)/3.0
		var base := Vector2(sx+22,sy+2).lerp(Vector2(sx+64,y+7),t)
		_pen.draw_line(base,base-Vector2(0,30),Color("#6c796c"),1,true)
	# Ivy stays on the far lower corner; it does not cover the whole white facade.
	var vx := right+depth+2
	_line([Vector2(vx,y),Vector2(vx-7,y-35),Vector2(vx-3,y-67),Vector2(vx-12,y-92)],Color("#6b7750"),1.4)
	for i in range(8):
		var px := vx-5+sin(i*1.8)*7
		var py := y-9-i*10.0
		_oval(Vector2(px,py),5+float(i%2)*2,3,Color("#7a8a58"))

func _near_house_laundry(x: float,w: float,h: float,y: float) -> void:
	var balcony_y := y-h*.38
	for i in range(3):
		var cx := x+float(i)*24.0-8.0
		var wind := sin(_time*.7+i)*1.4
		_poly([Vector2(cx,balcony_y-12),Vector2(cx+17,balcony_y-13),Vector2(cx+17+wind,balcony_y+21),Vector2(cx+2+wind,balcony_y+23)],Color("#ccc4a6") if i%2 == 0 else Color("#879b91"),Color("#8a8e78"),.6)
		_line([Vector2(cx+8,balcony_y-10),Vector2(cx+9+wind,balcony_y+19)],Color(.4,.47,.42,.22),1)

func _pot(x: float,y: float,size: float,flowers: bool = false) -> void:
	_oval(Vector2(x+3,y+1),size,2.5,Color(.27,.36,.29,.19))
	_wash([Vector2(x-size,y-size*1.3),Vector2(x+size,y-size*1.3),Vector2(x+size*.7,y),Vector2(x-size*.65,y)],Color('#d7ac88'),Color('#a87965'))
	_line([Vector2(x+size,y-size*1.3),Vector2(x+size*.7,y),Vector2(x-size*.65,y)],Color('#857c65'),.8)
	_pen.draw_line(Vector2(x-size-1,y-size*1.25),Vector2(x+size+1,y-size*1.25),ROOF,3,true)
	_pen.draw_line(Vector2(x-size,y-size*1.4),Vector2(x+size,y-size*1.4),Color('#e6c49b'),1,true)
	_pen.draw_line(Vector2(x-size*.65,y-size),Vector2(x-size*.46,y-3),Color('#ecc8a2'),.9,true)
	for i in range(3):
		var px := x+float(i-1)*size*.55
		var py := y-size*(2.0+float(i%2)*.55)
		_pen.draw_line(Vector2(x,y-size*1.3),Vector2(px,py),Color("#4c6042"),2.0,true)
		_oval(Vector2(px-3,py+4),size*.45,size*.19,Color("#687b47"))
		if flowers:
			_oval(Vector2(px,py),4.5,4.1,Color("#d58b7b"))

func _tree(x: float, h: float, spread: float, variant: int = 0) -> void:
	var y := _floor(x)
	var sway := sin(_time*.38+x)*1.3
	_poly([Vector2(x-8,y),Vector2(x-4,y-h*.56),Vector2(x-11,y-h*.76),Vector2(x+1,y-h*.84),Vector2(x+9,y-h*.58),Vector2(x+5,y)],Color("#746047"),Color("#505440"),1.2)
	_line([Vector2(x+1,y-h*.39),Vector2(x-spread*.19,y-h*.61),Vector2(x-spread*.35,y-h*.76)],Color("#5b583e"),4)
	_line([Vector2(x+1,y-h*.54),Vector2(x+spread*.22,y-h*.75),Vector2(x+spread*.36,y-h*.83)],Color("#5b583e"),3)
	var center := Vector2(x+sway,y-h*.76)
	var raw := [Vector2(-.65,.05),Vector2(-.61,-.13),Vector2(-.48,-.2),Vector2(-.45,-.36),Vector2(-.24,-.42),Vector2(-.09,-.36),Vector2(.04,-.49),Vector2(.25,-.46),Vector2(.37,-.31),Vector2(.56,-.28),Vector2(.64,-.09),Vector2(.58,.05),Vector2(.42,.10),Vector2(.32,.23),Vector2(.12,.25),Vector2(-.08,.21),Vector2(-.26,.30),Vector2(-.47,.2),Vector2(-.51,.1)]
	var crown: Array = []
	for i in range(raw.size()):
		var p: Vector2 = raw[i]
		crown.append(center+Vector2(p.x*spread*(1.0+_hash(i+variant)*.045),p.y*h*.63))
	_poly(_soft(crown,.38),Color('#698875'),Color('#506d5d'),.9)
	var shadow := [center+Vector2(-spread*.59,0),center+Vector2(-spread*.31,-h*.035),center+Vector2(-spread*.09,h*.055),center+Vector2(spread*.17,h*.005),center+Vector2(spread*.54,-h*.02),center+Vector2(spread*.43,h*.095),center+Vector2(spread*.12,h*.155),center+Vector2(-spread*.14,h*.12),center+Vector2(-spread*.29,h*.18),center+Vector2(-spread*.48,h*.11)]
	_poly(_soft(shadow,.35),Color('#4e7563'))
	var light := [center+Vector2(-spread*.38,-h*.16),center+Vector2(-spread*.18,-h*.22),center+Vector2(-spread*.05,-h*.19),center+Vector2(spread*.11,-h*.29),center+Vector2(spread*.27,-h*.26),center+Vector2(spread*.39,-h*.12),center+Vector2(spread*.19,-h*.10),center+Vector2(spread*.05,-h*.06),center+Vector2(-spread*.14,-h*.12),center+Vector2(-spread*.3,-h*.07)]
	_poly(_soft(light,.43),Color("#8b9b61"))
	for i in range(14):
		var px := center.x-spread*.44+_hash(i+variant*23)*spread*.88
		var py := center.y-h*.20+_hash(i+variant*9+22)*h*.23
		var s := 4.0+_hash(i+91)*5.0
		var tone := Color('#abb58b') if i%3 == 0 else Color('#859a70')
		_poly([Vector2(px-s,py+1),Vector2(px-s*.25,py-3),Vector2(px+s*.45,py-2),Vector2(px+s,py+1),Vector2(px,py+3)],Color(tone,.48))
		if i%3 == 0:
			_line([Vector2(px-2,py+3),Vector2(px+4,py+4)],Color('#52775c'),.75)
	_line([Vector2(x-2,y-4),Vector2(x-1,y-h*.36),Vector2(x-7,y-h*.59)],Color('#b1a17b'),1.3)
	_line([Vector2(x+4,y-2),Vector2(x+3,y-h*.28)],Color('#536552'),1)
	_poly([Vector2(x-10,y),Vector2(x-4,y-9),Vector2(x+3,y-10),Vector2(x+11,y)],Color('#6e795b'))

func _harbour() -> void:
	var y := _floor(1050.0)
	# This dock is part of the same walking line; water is visibly beneath it.
	_pen.draw_rect(Rect2(855,y+10,390,590-y),SEA)
	for x in range(880,1240,72):
		var fy := _floor(float(x))
		_poly([Vector2(x-5,fy-10),Vector2(x+5,fy-10),Vector2(x+9,fy+104),Vector2(x-2,fy+108)],Color("#68553c"),INK,1.7)
	for x in range(856,1245,19):
		var fy := _floor(float(x))
		_wash([Vector2(x,fy-2),Vector2(x+17,fy-1),Vector2(x+17,fy+11),Vector2(x,fy+13)],Color('#c3b597'),Color('#8f8c75'))
		_line([Vector2(x+1,fy+12),Vector2(x+16,fy+10)],Color('#66746b'),.9)
		_pen.draw_line(Vector2(x+4,fy+2),Vector2(x+14,fy+1),Color('#e0ceb0'),.8,true)
		_pen.draw_circle(Vector2(x+3,fy+6),.9,Color('#637068'))
		_pen.draw_circle(Vector2(x+14,fy+6),.9,Color('#637068'))
	# Mooring ropes and working boats establish a harbour, without fake hotspots.
	_line([Vector2(899,y-9),Vector2(940,y+34),Vector2(1008,y+39)],Color("#c9b68c"),2.0)
	_house(1165,104,113,3,false)
	for i in range(4):
		var px := 1210.0+i*10.0
		_oval(Vector2(px,y-7),5,8,Color("#cb7653"))
	_line([Vector2(1102,y-35),Vector2(1121,y-21),Vector2(1154,y-35)],Color("#d4c79e"),1.8)

func _draw_boat(y: float) -> void:
	var bob := sin(_time*.8)*2.5
	_oval(Vector2(1030,y+76+bob*.4),55,5,Color(.23,.38,.41,.18))
	_wash([Vector2(967,y+43+bob),Vector2(1078,y+39+bob),Vector2(1062,y+67+bob),Vector2(994,y+72+bob)],Color('#cfb894'),Color('#998873'))
	_line([Vector2(967,y+43+bob),Vector2(994,y+72+bob),Vector2(1062,y+67+bob),Vector2(1078,y+39+bob)],Color('#5b706b'),1.2)
	_poly([Vector2(972,y+47+bob),Vector2(1072,y+44+bob),Vector2(1068,y+51+bob),Vector2(982,y+55+bob)],TEAL)
	_line([Vector2(989,y+59+bob),Vector2(1025,y+61+bob),Vector2(1066,y+57+bob)],Color('#e3caa5'),1)
	_line([Vector2(997,y+66+bob),Vector2(1031,y+66+bob),Vector2(1062,y+63+bob)],Color('#847965'),.75)
	_pen.draw_line(Vector2(1010,y+42+bob),Vector2(1017,y-33+bob),Color('#758074'),2.6,true)
	_pen.draw_line(Vector2(1011,y+42+bob),Vector2(1018,y-33+bob),Color('#c9b697'),.8,true)
	_wash([Vector2(1016,y-31+bob),Vector2(1013,y+31+bob),Vector2(1054,y+27+bob)],Color('#f0e8d1'),Color('#b5bfaa'))
	_line([Vector2(1016,y-31+bob),Vector2(1030,y+17+bob),Vector2(1054,y+27+bob)],Color('#92a28f'),.8)
	_line([Vector2(1018,y-29+bob),Vector2(1054,y+27+bob),Vector2(1060,y+47+bob)],Color('#d7c6a4'),1)
	for band in range(3):
		_pen.draw_line(Vector2(1008,y+37+bob+band*2),Vector2(1014,y+37+bob+band*2),Color('#e0c7a1'),.85,true)

func _draw_net_crane(y: float) -> void:
	var pole_x := 1026.0
	var pulley := Vector2(1122,y-142)
	_poly([Vector2(pole_x-7,y),Vector2(pole_x-6,y-164),Vector2(pole_x+5,y-167),Vector2(pole_x+9,y)],Color("#6a563b"),INK,2)
	_poly([Vector2(pole_x-12,y-157),Vector2(1136,y-151),Vector2(1134,y-140),Vector2(pole_x-10,y-146)],Color("#9c8359"),INK,1.7)
	_pen.draw_line(Vector2(pole_x+4,y-95),Vector2(1102,y-144),Color("#5c503b"),5,true)
	_oval(pulley,8,8,Color('#8d9d89'),Color('#50685e'))
	_pen.draw_arc(pulley,5,0,TAU,18,Color('#c4bea0'),1,true)
	_pen.draw_circle(pulley,1.9,Color('#54695f'))
	_pen.draw_line(Vector2(pole_x-3,y-157),Vector2(pole_x,y-5),Color('#b7a17b'),1.4,true)
	_pen.draw_line(Vector2(pole_x-8,y-151),Vector2(1133,y-147),Color('#cbb68b'),1.3,true)
	for joint in [Vector2(pole_x,y-148),Vector2(pole_x+2,y-98),Vector2(1097,y-146)]:
		_pen.draw_circle(joint,3.4,Color('#66776b'))
		_pen.draw_circle(joint+Vector2(-.7,-.6),1.1,Color('#c5c6a4'))
	for brace in [-15.0,-29.0]:
		_pen.draw_line(Vector2(pole_x-5,y+brace),Vector2(pole_x+7,y+brace),Color('#617366'),3,true)
	var rope_color := Color("#d2c19a")
	if _harbor_tension > .9:
		rope_color = Color("#cd6245")
	elif _harbor_tension > .72:
		rope_color = Color("#d99b54")
	var shake := sin(_time*34.0)*maxf(0.0,_harbor_tension-.5)*4.0
	var box_y := lerpf(y+111.0,y-36.0,_harbor_height)
	_line([Vector2(1045,y-48),Vector2(pole_x+6,y-137),pulley,Vector2(1122+shake,box_y-20)],rope_color,2.4)
	_oval(Vector2(1045,y-48),12,12,Color("#8a7959"),INK)
	var crank_angle := _time*3.5 if _harbor_phase == "hauling" else _harbor_height*8.0
	_pen.draw_line(Vector2(1045,y-48),Vector2(1045+cos(crank_angle)*17,y-48+sin(crank_angle)*17),Color("#d0b988"),3,true)
	_pen.draw_circle(Vector2(1045+cos(crank_angle)*17,y-48+sin(crank_angle)*17),3,INK)
	var bx := 1122.0+shake
	_poly([Vector2(bx-27,box_y-4),Vector2(bx,box_y-22),Vector2(bx+28,box_y-3),Vector2(bx+25,box_y+34),Vector2(bx-24,box_y+35)],Color(0.31,0.42,0.39,.64),Color("#4a5e50"),1.8)
	_poly([Vector2(bx-23,box_y+1),Vector2(bx+22,box_y),Vector2(bx+20,box_y+29),Vector2(bx-21,box_y+30)],Color("#a48c5e"),INK,1.3)
	for i in range(4):
		var px := bx-24+i*15.0
		_line([Vector2(px,box_y),Vector2(px+16,box_y+34)],Color("#dfcda0"),1)
		_line([Vector2(px+9,box_y),Vector2(px-7,box_y+34)],Color("#dfcda0"),1)
	for row in range(3):
		_pen.draw_line(Vector2(bx-25,box_y+7+row*10),Vector2(bx+24,box_y+7+row*10),Color("#d5c494"),1,true)
	if _harbor_height > .55:
		_poly([Vector2(bx-11,box_y+8),Vector2(bx+10,box_y+6),Vector2(bx+12,box_y+19),Vector2(bx-9,box_y+21)],WHITE,INK,.8)
		_line([Vector2(bx-10,box_y+9),Vector2(bx+1,box_y+15),Vector2(bx+9,box_y+7)],ROOF,1.0)
	if _harbor_height < .35:
		_line([Vector2(bx-39,y+130),Vector2(bx-11,y+132),Vector2(bx+7,y+129),Vector2(bx+40,y+131)],FOAM,1.9)

func _garden() -> void:
	var y := _floor(1770.0)
	# Plot sprouts and harvestables belong to gameplay nodes in front of this set.
	for x in range(1645,1900,25):
		var fy := _floor(float(x))
		_poly([Vector2(x,fy-4),Vector2(x-1,fy-45),Vector2(x+4,fy-50),Vector2(x+9,fy-44),Vector2(x+8,fy-3)],Color("#a8a082"),INK,1.0)
	_line([Vector2(1642,y-32),Vector2(1903,y-31)],Color("#8d8265"),4)
	_house(1590,116,119,4,false)
	# A low garden wall gives the plots a place, rather than an empty flat patch.
	_poly([Vector2(1670,y-3),Vector2(1672,y-17),Vector2(1870,y-15),Vector2(1874,y-1)],Color("#a99c77"),INK,1.2)
	for i in range(10):
		_pen.draw_line(Vector2(1680+i*19,y-15),Vector2(1678+i*19,y-3),Color("#827856"),1,true)
	_pot(1626,_floor(1626),16,false)
	_draw_well(1540,_floor(1540))

func _draw_flower_bed(x: float, growth: float, watered: bool) -> void:
	var y := _floor(x)
	_oval(Vector2(x+2,y+1),23,3,Color(.28,.34,.30,.18))
	_wash([Vector2(x-24,y-17),Vector2(x+25,y-16),Vector2(x+19,y-1),Vector2(x-18,y)],Color('#d6a780'),Color('#a47762'))
	_line([Vector2(x-23,y-16),Vector2(x-18,y),Vector2(x+19,y-1),Vector2(x+25,y-16)],Color('#8a7e66'),.9)
	_oval(Vector2(x,y-18),25,7,Color('#5a6854') if watered else Color('#94896d'),Color('#aa8467'))
	for speck in range(7):
		_pen.draw_circle(Vector2(x-18+speck*6,y-18+sin(speck*2)*2),.7,Color('#c1aa7e'))
	_pen.draw_line(Vector2(x-18,y-12),Vector2(x-14,y-4),Color('#e4bd94'),1.1,true)
	_pen.draw_line(Vector2(x-26,y-18),Vector2(x+26,y-17),ROOF,3.4,true)
	for i in range(3):
		var sx := x+float(i-1)*11.0
		var length := 7.0+growth*(42.0+float(i%2)*12.0)
		var sway := sin(_time*1.3+i)*growth*2.0
		var tip := Vector2(sx+sway,y-22-length)
		_line([Vector2(sx,y-21),Vector2(sx-2,y-21-length*.55),tip],Color("#526d3e"),2.0+growth)
		if growth > .1:
			_oval(Vector2(sx-6,y-24-length*.45),5+growth*5,2+growth*2,Color("#6e8849"))
			_oval(Vector2(sx+5,y-24-length*.68),4+growth*4,2+growth*2,Color("#8a9955"))
		if growth > .72:
			var petal_scale := clampf((growth-.72)/.28,0.0,1.0)
			for p in range(5):
				var a := float(p)*TAU/5.0
				_oval(tip+Vector2(cos(a),sin(a))*5.0*petal_scale,4.8*petal_scale,4.2*petal_scale,Color("#dc9a7f") if i%2 else Color("#ead1a2"),Color("#ad7d60"))
			_pen.draw_circle(tip,2.7*petal_scale,GOLD)
	if watered:
		_line([Vector2(x-11,y-19),Vector2(x-2,y-20)],Color("#9caa95"),1.3)

func _draw_radio(x: float,y: float) -> void:
	for side in [-1.0,1.0]:
		_pen.draw_line(Vector2(x+side*24,y),Vector2(x+side*22,y-25),Color("#756042"),4.0,true)
	_poly([Vector2(x-33,y-28),Vector2(x+34,y-27),Vector2(x+34,y-21),Vector2(x-32,y-22)],Color("#ae9263"),INK,1)
	_wash([Vector2(x-24,y-55),Vector2(x+24,y-54),Vector2(x+25,y-28),Vector2(x-25,y-29)],Color('#c6aa80'),Color('#9f8c70'))
	_line([Vector2(x-24,y-55),Vector2(x+24,y-54),Vector2(x+25,y-28),Vector2(x-25,y-29),Vector2(x-24,y-55)],Color('#617569'),1.05)
	_pen.draw_line(Vector2(x-21,y-53),Vector2(x+21,y-52),Color('#e1c69a'),.9,true)
	for screw in [Vector2(x-21,y-52),Vector2(x+21,y-51),Vector2(x-22,y-32),Vector2(x+22,y-31)]:
		_pen.draw_circle(screw,.8,Color('#5a7064'))
	_poly([Vector2(x-19,y-49),Vector2(x-2,y-49),Vector2(x-2,y-33),Vector2(x-19,y-33)],Color("#5c614b"),INK,.9)
	for row in range(4):
		_pen.draw_line(Vector2(x-17,y-46+row*3),Vector2(x-4,y-46+row*3),Color("#998b62"),.8,true)
	_pen.draw_rect(Rect2(x+2,y-49,18,5),Color("#d4bc7b"))
	_pen.draw_circle(Vector2(x+8,y-35),3,Color("#dfcb95"))
	_pen.draw_circle(Vector2(x+18,y-35),2.5,Color("#dfcb95"))
	_pen.draw_line(Vector2(x+16,y-55),Vector2(x+24,y-82),INK,1.4,true)
	if _garden_broadcast:
		_pen.draw_circle(Vector2(x+18,y-46),1.5,Color("#f6d885"))
		for i in range(2):
			var radius := 10.0+fposmod(_time*8.0+i*10.0,20.0)
			_pen.draw_arc(Vector2(x+24,y-46),radius,-.6,.6,14,Color(.9,.79,.5,.35),1.2,true)

func _draw_well(x: float,y: float) -> void:
	_wash([Vector2(x-24,y),Vector2(x-25,y-35),Vector2(x+24,y-36),Vector2(x+26,y)],Color('#c1c0a7'),Color('#8e9d8c'))
	_line([Vector2(x-24,y-33),Vector2(x-24,y),Vector2(x+26,y),Vector2(x+24,y-34)],Color('#657e71'),.95)
	for row in range(3):
		var sy := y-28+row*10
		_pen.draw_line(Vector2(x-23,sy),Vector2(x+24,sy),Color('#e0d9bc'),.8,true)
		for stone in range(3):
			var sx := x-20+stone*16+float(row%2)*7
			if sx < x+23: _pen.draw_line(Vector2(sx,sy+1),Vector2(sx-1,sy+8),Color('#7c907d'),.8,true)
	_oval(Vector2(x,y-35),25,7,Color('#dbd3b3'),Color('#809482'))
	_oval(Vector2(x,y-35),17,4,Color('#3f6972'))
	_pen.draw_arc(Vector2(x-1,y-35),12,0,PI,16,Color('#739999'),.9,true)
	for side in [-1.0,1.0]:
		_pen.draw_line(Vector2(x+side*22,y-34),Vector2(x+side*22,y-83),Color("#75664a"),4.0,true)
	_pen.draw_line(Vector2(x-27,y-76),Vector2(x+27,y-77),Color("#75664a"),4,true)
	_pen.draw_line(Vector2(x,y-76),Vector2(x,y-43),Color("#d7c39a"),1.5,true)
	_poly([Vector2(x-8,y-47),Vector2(x+8,y-47),Vector2(x+6,y-35),Vector2(x-6,y-35)],Color("#82928c"),INK,1)
	_roof(x,y-83,62,15,0)

func _bridge() -> void:
	var left_y := _floor(2260.0)
	var right_y := _floor(2500.0)
	var count := _boards()
	# Only built sections exist. Ropes stop with the same segment as the planks.
	# Until the final lash is secured these sections hang from the bank ropes.
	# They deliberately do not look like a traversable horizontal floor.
	if count < 3:
		for section in range(count):
			var origin := Vector2(2274,left_y+24) if section == 0 else Vector2(2468,right_y+91)
			var angle := 1.08 if section == 0 else -1.08
			var rope_anchor := Vector2(2255,left_y-31) if section == 0 else Vector2(2505,right_y-31)
			var end := origin+Vector2(cos(angle),sin(angle))*76.0
			_line([rope_anchor,origin+Vector2(0,-5)],Color("#a08d61"),2.3)
			_line([rope_anchor,end+Vector2(0,-3)],Color("#a08d61"),1.7)
			_pen.draw_set_transform(origin,angle)
			for plank in range(6):
				var px := float(plank)*13.0
				_wash([Vector2(px,0),Vector2(px+11.8,0),Vector2(px+12.2,8),Vector2(px-.4,9)],Color('#cebc94'),Color('#9b967a'))
				_line([Vector2(px,1),Vector2(px-.4,9),Vector2(px+12.2,8)],Color('#65796e'),.85)
				_pen.draw_line(Vector2(px+2,3),Vector2(px+10,3),Color('#e0cfaa'),.75,true)
				_pen.draw_circle(Vector2(px+3,6),.8,Color('#586f63'))
			_line([Vector2(0,7),Vector2(78,7)],Color("#6b563c"),2.0)
			_pen.draw_set_transform(Vector2.ZERO)
	for i in range(3 if count == 3 else 0):
		var x1 := 2260.0+float(i)*80.0
		var x2 := x1+80.0
		var y1 := lerpf(left_y,right_y,float(i)/3.0)
		var y2 := lerpf(left_y,right_y,float(i+1)/3.0)
		for p in range(6):
			var px := lerpf(x1,x2,float(p)/6.0)
			var py := lerpf(y1,y2,float(p)/6.0)
			_wash([Vector2(px,py),Vector2(px+12.5,py-.5),Vector2(px+13,py+9),Vector2(px-.5,py+10)],Color('#d2c39f') if p%2 else Color('#c4b58f'),Color('#959278'))
			_line([Vector2(px,py),Vector2(px-.5,py+10),Vector2(px+13,py+9)],Color('#627467'),.8)
			_pen.draw_line(Vector2(px+3,py+2),Vector2(px+10,py+2),Color('#e4d5b2'),.75,true)
			_pen.draw_circle(Vector2(px+3,py+6),.8,Color('#607060'))
			_pen.draw_circle(Vector2(px+10,py+6),.8,Color('#607060'))
		_line([Vector2(x1,y1-28),Vector2((x1+x2)*.5,(y1+y2)*.5-23),Vector2(x2,y2-28)],Color("#776549"),2.5)
		_line([Vector2(x1,y1+8),Vector2(x2,y2+8)],Color("#6b563c"),4)
	for x in [2254.0,2506.0]:
		var y := _floor(x)
		_poly([Vector2(x-4,y-42),Vector2(x+5,y-42),Vector2(x+8,y+55),Vector2(x-3,y+56)],Color("#786248"),INK,1.8)
		_oval(Vector2(x+1,y-42),6,3,Color("#c2a77b"),INK)
	if count == 0:
		_line([Vector2(2257,left_y-28),Vector2(2265,left_y+13),Vector2(2271,left_y+37),Vector2(2268,left_y+52)],Color('#a49673'),2.2)
	for post_x in [2254.0,2506.0]:
		var post_y := _floor(post_x)
		for knot in range(3):
			_pen.draw_line(Vector2(post_x-4,post_y-31+knot*2),Vector2(post_x+6,post_y-32+knot*2),Color('#d4c09a'),1.3,true)
		_pen.draw_line(Vector2(post_x-1,post_y-23),Vector2(post_x+1,post_y+41),Color('#baaa83'),1.1,true)

func _draw_bridge_foam() -> void:
	# Foam against the deep gap reads as water and keeps the break legible.
	for i in range(4):
		var px := 2300.0+i*43.0
		_line([Vector2(px,75+sin(_time+i)*2),Vector2(px+26,74+sin(_time+i)*2)],FOAM,2)

func _lighthouse() -> void:
	var x := 3040.0
	var y := _floor(x)
	# A tall, slightly leaning landmark anchors the eastern skyline.
	_wash([Vector2(x-54,y),Vector2(x-36,y-273),Vector2(x+30,y-279),Vector2(x+58,y)],Color('#f1ecdb'),Color('#c2c9b6'))
	_line([Vector2(x-54,y),Vector2(x-36,y-273),Vector2(x+30,y-279),Vector2(x+58,y)],Color('#718477'),1.2)
	_poly([Vector2(x+15,y-277),Vector2(x+30,y-279),Vector2(x+58,y),Vector2(x+27,y)],Color(.44,.54,.48,.24))
	_line([Vector2(x-34,y-268),Vector2(x-50,y-8)],Color('#f0e7cc'),1.8)
	for course in range(11):
		var sy := y-19-course*23
		var radius := 49.0-course*1.6
		_line([Vector2(x-radius+4,sy),Vector2(x+radius-5,sy-2)],Color(.46,.56,.48,.20),.7)
		for block in range(3):
			var bx := x-radius+10+block*25+float(course%2)*9
			if bx < x+radius-7:
				_pen.draw_line(Vector2(bx,sy-1),Vector2(bx+1,sy-13),Color(.53,.62,.53,.21),.65,true)
	_poly([Vector2(x-56,y),Vector2(x-54,y-7),Vector2(x+58,y-7),Vector2(x+61,y)],Color('#9fab94'))
	_poly([Vector2(x-49,y-52),Vector2(x+52,y-55),Vector2(x+49,y-78),Vector2(x-47,y-74)],ROOF)
	_poly([Vector2(x-42,y-160),Vector2(x+41,y-164),Vector2(x+38,y-182),Vector2(x-40,y-180)],ROOF)
	_poly([Vector2(x-17,y),Vector2(x-17,y-64),Vector2(x+13,y-67),Vector2(x+16,y)],TEAL,INK,1.7)
	_window(x-2,y-119,18,29,true)
	_window(x-6,y-221,17,28,false)
	_poly([Vector2(x-49,y-276),Vector2(x+44,y-280),Vector2(x+44,y-289),Vector2(x-48,y-286)],Color("#716e5b"),INK,1.6)
	_poly([Vector2(x-29,y-288),Vector2(x-27,y-339),Vector2(x+24,y-342),Vector2(x+28,y-291)],Color("#e2c172") if lighthouse_lit else Color("#65888e"),INK,1.8)
	for px in [-24.0,-7.0,10.0,25.0]:
		_pen.draw_line(Vector2(x+px,y-339),Vector2(x+px+2,y-288),INK,2.1,true)
	_poly([Vector2(x-39,y-340),Vector2(x-4,y-365),Vector2(x+37,y-345),Vector2(x+35,y-338)],ROOF,INK,2)
	_pen.draw_line(Vector2(x-4,y-363),Vector2(x-4,y-382),INK,2,true)
	for i in range(8):
		var px := x-49+i*13.0
		_pen.draw_line(Vector2(px,y-277),Vector2(px,y-306),INK,1.5,true)
	_line([Vector2(x-52,y-304),Vector2(x+47,y-309)],INK,2)
	_house(3184,132,108,5,false)
	_pot(2998,y,16,true)

func _draw_signal_instrument(x: float,y: float) -> void:
	var origin := Vector2(x+8,y-313)
	var direction := deg_to_rad(_signal_angle)
	var opacity := .08+.14*_signal_lock if not lighthouse_lit else .23
	_pen.draw_polygon(PackedVector2Array([origin+Vector2(0,-8),origin+Vector2(cos(direction-.035),sin(direction-.035))*620.0,origin+Vector2(cos(direction+.035),sin(direction+.035))*620.0,origin+Vector2(0,8)]),PackedColorArray([Color(.99,.90,.65,opacity),Color(.99,.90,.65,opacity*.17),Color(.99,.90,.65,opacity*.17),Color(.99,.90,.65,opacity)]))
	# White calibration line and brass pointer share the exact puzzle angle.
	var dial := Vector2(x+16,y-29)
	_poly([dial+Vector2(-6,8),dial+Vector2(6,8),Vector2(dial.x+10,y),Vector2(dial.x-10,y)],Color("#7b6d4c"),INK,1.4)
	_oval(dial+Vector2(2,1),26,25,Color('#6b7b6c'))
	_oval(dial,25,25,Color('#c5b083'),Color('#6d806c'))
	_oval(dial,20,20,Color('#dcd0a9'),Color('#97a28b'))
	_pen.draw_arc(dial,23,-PI,0,28,Color('#edddb6'),1.2,true)
	for tick in range(9):
		var angle := deg_to_rad(-45+tick*11.25)
		var normal := Vector2(cos(angle),sin(angle))
		_pen.draw_line(dial+normal*16,dial+normal*(20 if tick%2 else 22),Color('#778774'),.8,true)
	_pen.draw_arc(dial,21,-PI*.26,PI*.26,24,Color('#7c886c'),.8,true)
	var target_direction := Vector2(cos(deg_to_rad(_signal_target)),sin(deg_to_rad(_signal_target)))
	_pen.draw_line(dial+target_direction*16,dial+target_direction*27,WHITE,3.4,true)
	_pen.draw_line(dial,dial+Vector2(cos(direction),sin(direction))*22,Color("#514b3b"),3.0,true)
	_pen.draw_circle(dial,3.5,Color("#e0c27b"))
	if _signal_lock > .0:
		_pen.draw_arc(dial,28,-PI/2,-PI/2+TAU*_signal_lock,40,Color("#e7cd83"),2.5,true)
	# The receiver is the pale small house across the water, with a visible mark.
	var target := origin+Vector2(410.0,tan(deg_to_rad(_signal_target))*410.0)
	_poly([target+Vector2(-31,18),target+Vector2(-22,8),target+Vector2(21,10),target+Vector2(39,20)],Color("#5d7b86"))
	_poly([target+Vector2(-16,13),target+Vector2(-16,-14),target+Vector2(13,-16),target+Vector2(15,13)],Color("#eee2bf"),Color("#596d72"),1)
	_poly([target+Vector2(-21,-13),target+Vector2(-4,-28),target+Vector2(18,-17)],Color("#9d6956"))
	_pen.draw_line(target+Vector2(-6,-5),target+Vector2(6,5),WHITE,3.7,true)
	if lighthouse_lit:
		_pen.draw_circle(target,5,Color("#f5d58e"))

func _details() -> void:
	# Uneven poles and loose clotheslines join houses into inhabited street groups.
	var y := _floor(620)
	_pen.draw_line(Vector2(560,y-157),Vector2(567,_floor(567)),Color("#665a40"),5,true)
	_pen.draw_line(Vector2(770,_floor(770)-139),Vector2(774,_floor(774)),Color("#665a40"),5,true)
	_line([Vector2(559,y-146),Vector2(620,y-127),Vector2(700,y-124),Vector2(771,_floor(770)-130)],Color("#4c5549"),1.6)
	for i in range(4):
		var px := 592.0+i*37.0
		var py := y-132.0+sin(float(i)) * 4.0
		var sway := sin(_time*.8+i)*2.0
		_poly([Vector2(px,py),Vector2(px+24,py+2),Vector2(px+24+sway,py+38),Vector2(px+sway,py+35)],WHITE if i%2==0 else Color("#789e9b"),Color("#5b6d66"),1)
	# One sagging utility run, with irregular anchors, joins the dense street group.
	var cable: Array = []
	var start := Vector2(79,_floor(79)-272)
	var finish := Vector2(471,_floor(471)-206)
	for i in range(22):
		var t := float(i)/21.0
		cable.append(start.lerp(finish,t)+Vector2(0,sin(t*PI)*27.0))
	_line(cable,Color("#69776c"),.9)
	for anchor in [start,finish]:
		_pen.draw_line(anchor,anchor+Vector2(0,11),Color("#657266"),1.3,true)
	# Reeds are sparse, clustered at edges. Most ground remains a quiet shape.
	for x in [54.0,82.0,815.0,1310.0,1390.0,2012.0,2174.0,2552.0,2740.0,3350.0]:
		var fy := _floor(x)
		for i in range(4):
			_line([Vector2(x+i*4,fy),Vector2(x+i*4-5,fy-10-_hash(x+i)*12)],Color("#5d7046"),1.7)

