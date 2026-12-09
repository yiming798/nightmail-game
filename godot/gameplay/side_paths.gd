extends Node2D
## Physical roof tiles, a maintenance catwalk below the pier and the headland aerial.
## Collisions and visible walkable surfaces are built from the same points.
var geometry := StaticBody2D.new()
var roof := PackedVector2Array()
var ladders: Array = []
var stations := {}
var reply_light := .45
var available := true
var anim := 0.0
const PLANK := Color('#a3967a')
const LIGHT := Color('#d8c7a1')
const IRON := Color('#61776f')
const RUBBER := Color('#3e5758')
const TEAL := Color('#779990')
const TILE := Color('#af7c63')

func _ready() -> void:
	z_index=1
	var world=get_parent()
	var street: Node = world.village
	if street.has_method('roof_route'):
		roof=street.roof_route()
	else:
		roof=PackedVector2Array([Vector2(190,-230),Vector2(308,-292),Vector2(454,-230)])
	add_child(geometry)
	var right:=roof[-1]
	var roof_ladder:=right.x+7.0
	var roof_peak:=roof[0]
	for vertex in roof:
		if vertex.y<roof_peak.y: roof_peak=vertex
	stations={'roof':roof_peak,'cable':Vector2(1128,121),'aerial':Vector2(3272,-163)}
	ladders=[ladder(roof_ladder,right.y,world.floor_y(roof_ladder)),ladder(926,world.floor_y(926),121),ladder(1226,world.floor_y(1226),121)]
	for i in range(1,roof.size()): add_segment(roof[i-1],roof[i])
	add_segment(right,Vector2(right.x+24,right.y))
	add_segment(Vector2(915,121),Vector2(1240,121))
	add_segment(Vector2(3170,-122),Vector2(3229,-122))
	add_segment(Vector2(3232,-163),Vector2(3322,-163))

func ladder(x: float, a: float, b: float) -> Dictionary:
	return {'x':x,'top': minf(a,b),'bottom':maxf(a,b)}

func set_available(value: bool) -> void:
	available=value
	visible=value
	geometry.collision_layer=1 if value else 0

func add_segment(a: Vector2,b: Vector2) -> void:
	var segment:=SegmentShape2D.new()
	segment.a=a;segment.b=b
	var collision:=CollisionShape2D.new()
	collision.shape=segment
	collision.one_way_collision = true
	collision.one_way_collision_margin=4.0
	geometry.add_child(collision)

func ladder_near(feet: Vector2) -> Dictionary:
	if not available: return {}
	for item in ladders:
		if absf(feet.x-float(item.x))<28 and feet.y>float(item.top)-8 and feet.y<float(item.bottom)+9:
			return item
	return {}

func _process(delta: float) -> void:
	anim+=delta
	if visible: queue_redraw()

func poly(vertices: Array,color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(vertices),color)

func _draw() -> void:
	if not available or ladders.is_empty(): return
	var right:=roof[-1]
	draw_line(right+Vector2(-2,2),right+Vector2(26,2),PLANK,5,true)
	# A lower inspection gallery is slung from the jetty, clear of the mooring boat.
	for x in [925,974,1058,1150,1227]:
		var anchor:=Vector2(x,34)
		draw_line(anchor,Vector2(x+2,124),IRON,2.3,true)
		draw_line(Vector2(x-12,134),Vector2(x+2,122),IRON,2,true)
	draw_line(Vector2(914,125),Vector2(1240,125),IRON,7,true)
	for i in 19:
		var x:=914+i*17
		poly([Vector2(x,120),Vector2(x+16,119.5),Vector2(x+16,125),Vector2(x,125.5)],PLANK if i%3 else LIGHT)
		draw_line(Vector2(x+2,120.5),Vector2(x+14,120),Color('#dbcfad'),.8,true)
		draw_circle(Vector2(x+3,123),.7,IRON)
		draw_circle(Vector2(x+13,123),.7,IRON)
	# The aerial stands on a small basalt outcrop. These shelves can be jumped.
	poly([Vector2(3167,-122),Vector2(3229,-122),Vector2(3242,-83),Vector2(3150,-84)],Color('#998978'))
	poly([Vector2(3232,-163),Vector2(3322,-163),Vector2(3345,-84),Vector2(3212,-84)],Color('#b99978'))
	poly([Vector2(3232,-163),Vector2(3254,-154),Vector2(3247,-131),Vector2(3225,-106)],Color('#d5b693'))
	for item in ladders:
		var x:float=item.x;var top:float=item.top;var bottom:float=item.bottom
		for dx in [-8,8]:
			draw_line(Vector2(x+dx,top-13),Vector2(x+dx,bottom-1),IRON,3.1,true)
			draw_line(Vector2(x+dx-.8,top-12),Vector2(x+dx-.8,bottom-3),Color('#a8b5a0'),.8,true)
		var y:=bottom-9.0
		while y>top-4:
			draw_line(Vector2(x-8,y),Vector2(x+8,y-.3),Color('#748975'),3.3,true)
			draw_line(Vector2(x-8,y-.9),Vector2(x+8,y-1.2),LIGHT,1.6,true)
			draw_circle(Vector2(x-8,y),.9,Color('#e3d6b4'))
			draw_circle(Vector2(x+8,y),.9,Color('#e3d6b4'))
			y-=13
	for id in stations:
		draw_radio(stations[id],id)

func draw_radio(anchor: Vector2,id: String) -> void:
	var a:=anchor
	if id=='roof':
		draw_line(a+Vector2(-5,0),a+Vector2(-7,-47),IRON,2.5,true)
		draw_line(a+Vector2(-32,-38),a+Vector2(17,-47),IRON,2.3,true)
		for i in 5:
			var x:float=-29+i*10
			draw_line(a+Vector2(x,-44-i*1.5),a+Vector2(x+5,-32-i*1.5),IRON,1.8,true)
	elif id=='cable':
		poly([a+Vector2(-39,0),a+Vector2(-36,-43),a+Vector2(13,-48),a+Vector2(36,-34),a+Vector2(36,0)],Color('#526d72'))
		draw_line(a+Vector2(-42,-43),a+Vector2(14,-50),Color('#b08b6d'),4,true)
	else:
		draw_line(a+Vector2(-13,0),a+Vector2(-13,-77),IRON,3,true)
		draw_line(a+Vector2(-37,-2),a+Vector2(-13,-60),IRON,1,true)
		draw_line(a+Vector2(-13,-60),a+Vector2(19,-2),IRON,1,true)
		for i in 3:
			draw_line(a+Vector2(-30+i*4,-53-i*9),a+Vector2(5-i*4,-58-i*9),IRON,1.8,true)
	poly([a+Vector2(-15,1),a+Vector2(13,1),a+Vector2(20,5),a+Vector2(-10,5)],Color(.19,.29,.28,.24))
	poly([a+Vector2(-13,-16),a+Vector2(-10,-19),a+Vector2(13,-18),a+Vector2(14,0),a+Vector2(-13,0)],Color('#a6ac93'))
	draw_rect(Rect2(a+Vector2(-12,-16),Vector2(25,15)),RUBBER)
	draw_line(a+Vector2(-11,-17),a+Vector2(12,-17),Color('#dbccaa'),.8,true)
	draw_rect(Rect2(a+Vector2(-10,-14),Vector2(15,5)),TEAL)
	for tick in range(5):
		draw_line(a+Vector2(-8+tick*2.5,-13),a+Vector2(-8+tick*2.5,-11),Color('#cbd4b5'),.6,true)
	for slot in range(3):
		draw_line(a+Vector2(-9,-6+slot*1.8),a+Vector2(2,-6+slot*1.8),Color('#829a88'),.7,true)
	draw_circle(a+Vector2(8,-5),2,Color('#c1b48f'))
	draw_circle(a+Vector2(8,-11),2.4,Color('#506f62'))
	draw_circle(a+Vector2(8,-11),1.4+reply_light*.6,Color('#eed3a0').lerp(TEAL,(sin(anim*2)+1)*.23))
