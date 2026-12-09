extends Node2D
## The courier takes driftwood from the world. Residents stay at their place of work.
var elapsed := 0.0
const INK := Color('#515957')
const SKIN := Color('#bf9d86')
const LINEN := Color('#c9c4aa')

func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, 120.0 * PI)
	queue_redraw()

func shape(points: Array, pigment: Color, edge: Color = INK, width: float = 0.85) -> void:
	var verts := PackedVector2Array()
	for i in range(0, points.size(), 2):
		verts.append(Vector2(points[i], points[i + 1]))
	draw_colored_polygon(verts, pigment)
	if edge.a > 0:
		verts.append(verts[0])
		draw_polyline(verts, edge, width, true)

func _sleeve(a: Vector2, elbow: Vector2, hand: Vector2, pigment: Color) -> void:
	var cuff := hand.lerp(elbow, 0.23)
	var points := PackedVector2Array([a, a.lerp(elbow, 0.72), elbow, cuff])
	draw_polyline(points, INK, 5.6, true)
	draw_polyline(points, pigment, 4.1, true)
	draw_circle(elbow, 1.9, pigment)
	draw_circle(hand, 2.1, SKIN)
	var across := (hand - elbow).normalized().orthogonal() * 1.8
	draw_line(cuff - across, cuff + across, pigment.lerp(LINEN, 0.35), 1, true)

func _face(beard: bool = false) -> void:
	shape([-4.8,-43,2.4,-44.2,5,-41.2,7,-39.4,5.3,-38.5,4.2,-35.7,-1.8,-35.4,-4.8,-38], SKIN)
	shape([-4.8,-42,-1.8,-42.6,-1.2,-36,-4.4,-38], Color('#aa8f7b'), Color.TRANSPARENT)
	draw_circle(Vector2(-2.5,-39.2),1.4,SKIN)
	draw_circle(Vector2(3.4,-39.9),0.6,INK)
	if beard:
		shape([-2.5,-38.8,0.4,-37.5,5.4,-38,3.8,-34.1,-0.6,-33.9,-3.3,-36.7],Color('#b6b8aa'),Color.TRANSPARENT)
		draw_line(Vector2(0,-36.6),Vector2(2,-35.6),Color('#d0cdbc'),0.7,true)
	else:
		draw_line(Vector2(3,-36.9),Vector2(4.8,-37.3),Color('#8f786a'),0.6,true)

func _fisher() -> void:
	shape([-7,-33,-2,-35,6,-33.7,9,-24,8,-13,-8.5,-13.5,-9,-24],Color('#657d7d'))
	shape([-4.8,-31.5,4,-31.8,5.5,-17,-5.8,-17],Color('#788883'),Color.TRANSPARENT)
	shape([-4.5,-35,1,-35.8,5,-33.2,0.3,-30.6,-4,-32],LINEN,Color.TRANSPARENT)
	draw_line(Vector2(-4.6,-32),Vector2(-5,-22),Color('#b0b29b'),1.5,true)
	draw_line(Vector2(4.5,-32),Vector2(5,-22),Color('#b0b29b'),1.5,true)
	shape([-5.5,-25,5.5,-25,6.5,-13,-7,-13],Color('#526b70'))
	draw_line(Vector2(-2.8,-22.4),Vector2(3.2,-22.4),Color('#8e9e94'),0.8,true)
	draw_line(Vector2(-4.7,-15),Vector2(4.7,-15),Color('#7f9290'),0.7,true)
	_face(true)
	shape([-6.5,-42.2,-6,-46,-2.5,-48,3.7,-47.5,6,-45,7,-42.6],Color('#62706c'))
	draw_line(Vector2(-5.5,-43.5),Vector2(6.4,-43.6),Color('#94a093'),2.0,true)
	draw_line(Vector2(-3.6,-46.5),Vector2(2.6,-46.9),Color('#89978d'),0.7,true)
	_sleeve(Vector2(-6,-30),Vector2(-10,-24),Vector2(-10,-18.3),Color('#647b78'))
	_sleeve(Vector2(6,-29),Vector2(10,-25),Vector2(7.5,-21),Color('#728583'))
	for r in [4.0,5.7,7.3]:
		draw_arc(Vector2(-12,-12.4),r,-1.8,4.0,13,Color('#a79a7e'),1.05,true)
	draw_line(Vector2(-12,-19.2),Vector2(-10,-15),Color('#c3b394'),1.4,true)
	draw_line(Vector2(8,-21.5),Vector2(13,-26.6),Color('#b0ac91'),1.2,true)

func _gardener() -> void:
	shape([-6,-33,-2,-35,5,-33,7,-25,8,-15,-8,-15,-8,-26],Color('#9f8173'))
	shape([-4.5,-30,3,-30,4.4,-23,8,-10.2,-8.5,-10.5,-5.3,-23],Color('#819084'))
	draw_line(Vector2(-4.4,-32.5),Vector2(-3.7,-26),LINEN,1.1,true)
	draw_line(Vector2(3,-32.6),Vector2(2.6,-27),LINEN,1.1,true)
	shape([-3.8,-21,2.8,-21,2.3,-16,-2.7,-16],Color('#9ba58f'),Color.TRANSPARENT)
	draw_line(Vector2(-3.5,-20.5),Vector2(2.4,-20.5),LINEN,0.7,true)
	draw_line(Vector2(-5.5,-12.4),Vector2(5.4,-12.1),Color('#b1b7a0'),0.8,true)
	_face()
	shape([-4.8,-44.2,-1,-45.5,-2,-38,-5.6,-35.6,-6.4,-39],Color('#737263'),Color.TRANSPARENT)
	shape([-12,-42,-6.5,-44,-4.6,-48.6,3,-49,7,-44,12,-42.5,9.5,-40.5,-7,-40.7],Color('#b4a88a'))
	shape([-4.8,-45.2,5.2,-45,6.6,-43.3,-5.5,-43.2],Color('#8b8f7a'),Color.TRANSPARENT)
	draw_line(Vector2(-9.5,-41.7),Vector2(8.5,-41.8),Color('#d2c7a9'),0.9,true)
	draw_line(Vector2(-3.6,-47.5),Vector2(2.1,-47.9),Color('#d1c4a3'),0.75,true)
	_sleeve(Vector2(-6,-30),Vector2(-9,-25),Vector2(-10,-19),Color('#aa8c7b'))
	_sleeve(Vector2(5,-29),Vector2(9,-25),Vector2(11,-21),Color('#9f8173'))
	draw_arc(Vector2(-11.4,-17),3.8,PI,TAU,10,INK,1.1,true)
	shape([-16,-16,-8,-16,-7,-8,-15,-8.5],Color('#899c94'))
	shape([-15.5,-14,-20,-17,-21,-16,-17,-10,-15,-9],Color('#899c94'))
	draw_line(Vector2(-14.2,-14),Vector2(-14,-10),Color('#b8c1aa'),1.0,true)
	draw_line(Vector2(11,-22),Vector2(13,-17),Color('#9e8a6f'),2.0,true)
	shape([12,-18,15,-18,17,-12,14,-10.5,11.8,-14],Color('#a6afa3'))

func _keeper() -> void:
	shape([-6.5,-34,-1,-36,5,-34.5,7,-26,9,-8.5,1,-8,-1,-10,-8,-8.5,-8.7,-22],Color('#656f70'))
	shape([-6.3,-32,-3.5,-32.7,-3,-13,-6.4,-11],Color('#7c8986'),Color.TRANSPARENT)
	shape([-3.5,-35,0,-33,3.2,-35,4,-30,0,-25.5,-4.5,-31],Color('#b4b5a3'),Color.TRANSPARENT)
	shape([-5.7,-33,-2.7,-28,-0.5,-26,-3,-23.5,-6,-30],Color('#4f6468'),Color.TRANSPARENT)
	shape([4,-33,1,-28,-0.5,-26,2.8,-23,6,-30],Color('#788784'),Color.TRANSPARENT)
	draw_line(Vector2(0,-25),Vector2(0,-11),Color('#4c5e60'),0.9,true)
	for y in [-24.0,-19.0,-14.0]:
		draw_circle(Vector2(1.6,y),0.65,Color('#b9ab89'))
	draw_line(Vector2(3,-17),Vector2(6.2,-17.5),Color('#a2aaa0'),0.8,true)
	_face(true)
	shape([-6.5,-43,-6,-47,-2.3,-48.6,4.5,-48,6.5,-44.5,9,-43.3,8,-42,-4.7,-42],Color('#526568'))
	draw_line(Vector2(-4.9,-44),Vector2(5.6,-44),Color('#a4a28d'),0.9,true)
	draw_line(Vector2(-3.9,-47),Vector2(2.8,-47.5),Color('#84918a'),0.8,true)
	_sleeve(Vector2(-6,-31),Vector2(-9,-24),Vector2(-6.6,-21),Color('#606f70'))
	_sleeve(Vector2(6,-30),Vector2(11,-24),Vector2(13,-21),Color('#74817d'))
	draw_arc(Vector2(13,-17.8),3.2,PI,TAU,10,Color('#8b826b'),1,true)
	shape([9.4,-16.5,16.6,-16.5,17,-8.5,9,-8.5],Color('#8e866f'))
	shape([10.9,-15,15.2,-15,15.5,-10,10.7,-10],Color('#c5b58d'),Color.TRANSPARENT)
	draw_line(Vector2(12.9,-15),Vector2(13,-10),Color('#e0ce9f'),1.0,true)
	draw_line(Vector2(8.8,-8.5),Vector2(17.3,-8.5),INK,1.6,true)

func resident(x: float, role: int) -> void:
	var floor_at: float = get_parent().floor_y(x)
	draw_set_transform(Vector2(x + 1,floor_at + 0.5),0,Vector2(1,0.16))
	draw_circle(Vector2.ZERO,12,Color(0.23,0.29,0.29,0.12))
	draw_set_transform(Vector2(x,floor_at),0,Vector2.ONE)
	draw_line(Vector2(-3.5,-15),Vector2(-5,-3.5),Color('#5a6665'),4.6,true)
	draw_line(Vector2(3.5,-14),Vector2(4.5,-3.5),Color('#5a6665'),4.6,true)
	shape([-7.5,-6,-3,-6,-2,-2,0,-1,0,0,-8,0],Color('#63655a'))
	shape([2,-5.5,6,-5.5,7,-2,10,-1,10,0,1.5,0],Color('#727264'))
	draw_line(Vector2(-7,-1),Vector2(-1,-1),Color('#929382'),0.7,true)
	draw_line(Vector2(2.4,-1),Vector2(8,-1),Color('#a4a18a'),0.7,true)
	var breath := sin(elapsed * 1.5 + role * 1.9) * 0.3
	draw_set_transform(Vector2(x,floor_at + breath),0,Vector2.ONE)
	match role:
		0: _fisher()
		1: _gardener()
		2: _keeper()
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _draw() -> void:
	var root = get_parent()
	if root.journey == null:
		return
	for spot in root.journey.hotspots():
		if spot.kind != 'wood':
			continue
		var x: float = spot.x
		draw_set_transform(Vector2(x,root.floor_y(x)),0,Vector2.ONE)
		shape([-18,-1,-13,-4,17,-7,20,-3,0,2],Color(0.22,0.27,0.25,0.17),Color.TRANSPARENT)
		shape([-17,-2,-13,-9,10,-14,18,-11,12,-5,-7,0],Color('#ad987c'))
		shape([-17,-2,-7,0,12,-5,18,-11,13,-10,-6,-4],Color('#89785f'),Color.TRANSPARENT)
		shape([-13,-9,10,-14,16,-11,9,-11,-12,-6],Color('#c7b597'),Color.TRANSPARENT)
		draw_polyline(PackedVector2Array([Vector2(-10,-5.8),Vector2(-3,-7.3),Vector2(2,-9.2),Vector2(11,-11)]),Color('#81715b'),0.8,true)
		draw_line(Vector2(-5,-3.5),Vector2(8,-7.1),Color('#b9a58a'),0.8,true)
		draw_line(Vector2(-12,-8),Vector2(-15,-3.5),Color('#766d5c'),0.9,true)
		draw_arc(Vector2(4.8,-9.4),1.8,0.2,5.4,9,Color('#908064'),0.7,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	resident(1082,0)
	resident(1786,1)
	resident(3105,2)
