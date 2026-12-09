extends Node2D
## A cutaway of the former cable office. Origin is the surface of the floor.
var mail_taken := false
var replied := false
var time := 0.0
const INK := Color('#3c4a4f')
const PLUM := Color('#74756e')
const WOOD := Color('#927b64')
const SHELL := Color('#d8d0bd')
const TRIM := Color('#527478')
const PAPER := Color('#eee5d0')
var _redraw_clock := 0.0
var _last_taken := false
var _last_replied := false

func poly(points: Array, pigment: Color) -> void:
	var vertices := PackedVector2Array()
	for i in range(0, points.size(), 2):
		vertices.append(Vector2(points[i], points[i + 1]))
	draw_colored_polygon(vertices, pigment)

func block(x: float, y: float, w: float, h: float, pigment: Color) -> void:
	draw_rect(Rect2(x,y,w,h),pigment)

func line(a: Vector2, b: Vector2, pigment: Color, width: float = 1.2) -> void:
	draw_line(a,b,pigment,width,true)

func strokes(points: Array, pigment: Color, width: float = 1.0) -> void:
	var vertices := PackedVector2Array()
	for i in range(0, points.size(), 2):
		vertices.append(Vector2(points[i],points[i + 1]))
	draw_multiline(vertices,pigment,width,true)

func oval(at: Vector2, radii: Vector2, pigment: Color) -> void:
	draw_set_transform(at,0,radii / 20.0)
	draw_circle(Vector2.ZERO,20,pigment)
	draw_set_transform(Vector2.ZERO)

func _process(delta: float) -> void:
	time = fmod(time + delta, 120.0)
	_redraw_clock += delta
	if _redraw_clock >= 0.12 or mail_taken != _last_taken or replied != _last_replied:
		_redraw_clock = 0.0
		_last_taken = mail_taken
		_last_replied = replied
		queue_redraw()

func _architecture() -> void:
	block(-400,-960,1900,1850,Color('#34464d'))
	poly([-65,3,-64,-281,37,-378,332,-429,723,-390,866,-284,871,3],SHELL)
	poly([-65,-281,37,-378,337,-427,725,-388,860,-286,708,-344,339,-384,46,-338],Color('#a39689'))
	poly([-63,-266,46,-339,337,-384,709,-345,865,-267,865,-254,704,-333,337,-373,51,-327,-63,-250],Color('#c0b5a0'))
	poly([-62,-246,72,-318,69,-20,-64,-1],Color('#c6c3b2'))
	poly([50,-325,326,-373,276,-297,36,-215],Color('#e6ddc6'))
	poly([706,-334,865,-257,869,-2,819,-1,813,-226],Color('#c9c7b6'))
	poly([-65,-248,70,-331,68,-301,-65,-211],PLUM)
	line(Vector2(-63,-246),Vector2(68,-326),Color('#bab8a3'),1.4)
	poly([315,-421,335,-426,345,-383,328,-379],WOOD)
	line(Vector2(318,-417),Vector2(330,-383),Color('#b7a286'),1.4)
	poly([713,-384,862,-289,866,-266,707,-360],PLUM)
	line(Vector2(714,-382),Vector2(860,-288),Color('#c2b4a0'),1.3)
	strokes([92,-294,116,-298,227,-267,245,-270,397,-276,414,-277,602,-239,625,-237,701,-290,718,-285,796,-64,809,-65],Color('#bab8a6'),0.85)
	poly([252,-109,262,-112,260,-42,244,-38],Color(0.57,0.59,0.54,0.05))
	poly([677,-208,690,-207,687,-183,674,-186],Color(0.57,0.59,0.54,0.05))
	poly([-65,-14,868,-14,870,0,-65,1],Color('#969b8d'))
	line(Vector2(-63,-14),Vector2(866,-14),Color('#e3dac4'),1.1)
	line(Vector2(-63,-2),Vector2(866,-2),Color('#626f69'),1.4)
	poly([478,-277,533,-277,663,-12,345,-12],Color(1,0.89,0.65,0.022))
	poly([486,-276,526,-276,614,-20,397,-20],Color(1,0.91,0.69,0.035))
	poly([493,-273,520,-273,566,-29,445,-29],Color(1,0.91,0.7,0.035))

func _floor() -> void:
	poly([-65,-2,866,-3,942,46,-116,54],Color('#b1a088'))
	poly([-116,55,942,46,942,65,-116,72],Color('#797b6e'))
	poly([-62,0,866,-1,881,8,-74,12],Color('#bcb09a'))
	var seams := PackedVector2Array()
	for i in 18:
		var x := -63.0 + i * 54
		seams.append(Vector2(x,0))
		seams.append(Vector2(x + (x - 421) * 0.13,50))
	draw_multiline(seams,Color('#918573'),1.0,true)
	strokes([-89,26,902,20,-114,54,940,46],Color('#827d6d'),1.1)
	strokes([-55,27,120,26,176,25,348,24,405,24,576,23,633,22,806,21],Color('#d1bea0'),0.75)
	strokes([28,7,34,17,180,35,183,46,354,5,356,15,513,29,516,41,682,4,686,13,807,29,816,40],Color('#9e917a'),0.8)
	oval(Vector2(528,12),Vector2(145,13),Color(1,0.89,0.65,0.035))
	oval(Vector2(510,9),Vector2(98,8),Color(1,0.91,0.71,0.04))

func _window() -> void:
	poly([72,-59,72,-214,86,-246,114,-267,158,-273,195,-260,221,-222,225,-53,234,-47,69,-45],Color(0.24,0.31,0.31,0.12))
	poly([67,-60,69,-214,85,-249,113,-268,155,-274,191,-265,211,-243,220,-217,219,-60],Color('#7d8279'))
	poly([74,-63,76,-212,91,-244,116,-261,155,-268,187,-257,205,-239,214,-213,214,-64],Color('#c5c4ae'))
	poly([81,-69,83,-210,96,-237,119,-253,154,-259,181,-250,198,-233,207,-208,206,-68],Color('#b8c6ca'))
	poly([83,-210,112,-219,143,-216,172,-224,207,-218,207,-174,82,-169],Color('#a7b7be'))
	poly([82,-180,113,-191,143,-191,167,-196,190,-189,207,-193,207,-158,82,-149],Color('#899fa9'))
	poly([82,-150,207,-160,206,-69,81,-70],Color('#658d98'))
	poly([82,-133,116,-146,127,-141,139,-145,164,-141,207,-150,207,-138,82,-123],Color('#84a5ad'))
	var glints := PackedVector2Array()
	for i in 6:
		var x := 88.0 + fmod(i * 29.0 + time * 1.3, 99.0)
		var y := -115.0 + i * 6
		glints.append(Vector2(x,y))
		glints.append(Vector2(x + 9,y))
	draw_multiline(glints,Color('#b0c3c0'),1.0,true)
	poly([83,-210,96,-237,119,-253,139,-257,138,-69,126,-69,128,-247,105,-231,95,-206,94,-74,83,-73],Color(0.91,0.91,0.81,0.1))
	block(138,-259,10,193,Color('#42676e'))
	block(139,-257,3,190,Color('#a0b1aa'))
	block(81,-174,126,8,Color('#42676e'))
	line(Vector2(82,-174),Vector2(206,-174),Color('#b9c4b5'),1.4)
	line(Vector2(207,-208),Vector2(207,-71),Color('#36565e'),2.0)
	line(Vector2(81,-211),Vector2(81,-73),Color('#ece4cf'),1.7)
	poly([63,-58,222,-61,233,-51,66,-47],Color('#8e8d7b'))
	poly([65,-65,221,-68,232,-59,57,-54],Color('#c1b398'))
	line(Vector2(65,-65),Vector2(218,-68),Color('#ede1c5'),1.4)
	line(Vector2(60,-54),Vector2(232,-59),Color('#9e947f'),1.1)
	poly([79,-55,137,-57,349,-3,218,0],Color(0.87,0.9,0.83,0.17))
	poly([151,-58,208,-59,435,-8,366,-5],Color(0.88,0.92,0.85,0.13))
	poly([218,0,349,-3,393,9,253,14],Color(0.89,0.93,0.85,0.13))

func _shelves() -> void:
	poly([272,-222,390,-221,391,-111,277,-108],Color(0.22,0.28,0.28,0.13))
	block(265,-227,122,111,Color('#78796b'))
	block(267,-227,118,4,Color('#c4b294'))
	for r in 3:
		for c in 4:
			var x := 272 + c * 28
			var y := -219 + r * 33
			block(x,y,23,26,Color('#646d63'))
			block(x + 2,y + 3,21,23,Color('#92907c'))
			if (r + c) % 3 != 1:
				poly([x+2,y+23,x+3,y+15,x+18,y+12,x+21,y+24],PAPER)
				line(Vector2(x+4,y+16),Vector2(x+12,y+20),Color('#b7ae96'),0.65)
	strokes([268,-191,383,-191,268,-158,383,-158,268,-125,383,-125],Color('#b1a78c'),1.0)
	poly([415,-229,455,-232,460,-171,419,-172],Color(0.25,0.29,0.27,0.12))
	poly([412,-231,452,-235,457,-175,416,-175],PAPER)
	poly([446,-178,457,-185,457,-175],Color('#cec4aa'))
	strokes([419,-219,445,-220,419,-210,439,-211,420,-201,445,-202,420,-192,435,-192],Color('#a2a18b'),1.0)
	draw_circle(Vector2(432,-230),1.7,Color('#927b61'))

func _door() -> void:
	poly([732,0,729,-146,738,-156,801,-155,812,-146,812,1],INK)
	poly([725,-1,725,-145,735,-162,804,-160,817,-147,818,-1,811,-1,809,-145,800,-152,740,-152,734,-143,735,0],Color('#a7aa97'))
	line(Vector2(727,-143),Vector2(727,-3),Color('#ddd6bf'),1.8)
	line(Vector2(736,-158),Vector2(802,-156),Color('#dcd4bc'),1.4)
	poly([739,0,739,-143,797,-146,800,0],TRIM)
	poly([791,-143,797,-146,800,0,793,0],Color('#416268'))
	line(Vector2(742,-137),Vector2(742,-4),Color('#7c9692'),1.2)
	poly([746,-82,746,-131,788,-133,790,-83],Color('#3e6066'))
	poly([749,-86,749,-128,785,-130,787,-87],Color('#8fa6a4'))
	poly([750,-126,779,-128,752,-94],Color('#c2ccc0'))
	poly([749,-114,786,-122,786,-115,749,-105],Color(0.87,0.9,0.82,0.15))
	line(Vector2(749,-86),Vector2(787,-87),Color('#a9b6a9'),1.2)
	poly([747,-71,786,-72,787,-17,747,-16],Color('#486b70'))
	strokes([749,-68,784,-69,749,-68,749,-20],Color('#6f8d89'),1.0)
	block(782,-68,6,12,Color('#9c9676'))
	draw_circle(Vector2(786,-62),2.6,Color('#cebe93'))
	line(Vector2(785,-63),Vector2(789,-63),Color('#e1d0a5'),0.9)
	poly([733,0,809,0,816,5,730,6],Color('#c0b69b'))
	line(Vector2(734,1),Vector2(808,1),Color('#e0d7be'),1.1)
	poly([744,9,811,8,824,19,740,21],Color('#849287'))
	strokes([750,12,811,11,748,16,815,15],Color('#a5ac96'),0.9)

func _desk() -> void:
	poly([407,-2,654,-2,691,12,439,15],Color(0.22,0.28,0.26,0.09))
	oval(Vector2(414,2),Vector2(16,3),Color(0.24,0.29,0.26,0.17))
	oval(Vector2(654,2),Vector2(17,3),Color(0.24,0.29,0.26,0.2))
	poly([402,-50,414,-50,414,0,404,0],WOOD)
	poly([411,-49,416,-49,414,0,411,0],Color('#766e5c'))
	poly([645,-53,659,-52,657,0,647,0],Color('#797562'))
	line(Vector2(648,-47),Vector2(649,-3),Color('#aa9a7d'),1.4)
	poly([413,-18,647,-20,647,-15,414,-13],Color('#8e836c'))
	line(Vector2(415,-18),Vector2(645,-20),Color('#b5a487'),1.1)
	block(418,-48,100,29,Color('#847661'))
	block(423,-44,91,21,Color('#a29377'))
	line(Vector2(424,-44),Vector2(513,-44),Color('#cbbb99'),1.2)
	block(453,-37,19,4,Color('#726c59'))
	line(Vector2(456,-36),Vector2(469,-36),Color('#c0ad85'),1.3)
	strokes([427,-28,447,-28,479,-27,505,-28],Color('#b7a488'),0.7)
	poly([401,-64,659,-66,670,-52,396,-48],Color('#b2a084'))
	poly([396,-48,670,-52,669,-45,397,-41],Color('#89785f'))
	line(Vector2(397,-48),Vector2(669,-52),Color('#d0bc97'),1.3)
	strokes([411,-56,450,-57,457,-58,488,-58,589,-57,628,-59,637,-60,656,-60],Color('#927f65'),0.75)
	poly([435,-65,487,-66,490,-61,433,-60],Color(0.27,0.3,0.27,0.13))
	poly([432,-71,469,-72,478,-66,439,-64],Color('#d4cbb4'))
	poly([434,-74,469,-74,475,-68,441,-66],PAPER)
	strokes([435,-73,454,-69,454,-69,469,-73,459,-68,466,-68],Color('#a8a38a'),0.75)
	draw_arc(Vector2(465,-71),2.1,0.0,TAU,10,Color('#9f8373'),0.7,true)
	poly([480,-69,493,-69,494,-64,479,-64],Color('#697970'))
	block(483,-74,7,5,Color('#927d61'))
	draw_circle(Vector2(486.5,-75),3.0,Color('#b3a181'))
	poly([502,-68,587,-69,600,-61,512,-58],Color(0.21,0.29,0.28,0.18))
	poly([502,-69,505,-123,514,-131,584,-129,593,-122,590,-69],Color('#c6c4ad'))
	poly([514,-131,584,-129,593,-122,580,-123,516,-125,505,-120],Color('#ded7be'))
	poly([581,-123,593,-122,590,-69,578,-71],Color('#969e90'))
	poly([509,-73,512,-117,519,-120,574,-119,579,-114,577,-76],Color('#4f6363'))
	poly([516,-80,517,-113,572,-113,570,-80],Color('#426c6d'))
	poly([518,-111,553,-111,519,-94],Color(0.75,0.86,0.77,0.1))
	var phosphor := Color('#b9c8ad') if replied else Color('#98b8aa')
	strokes([523,-106,552,-106,523,-100,544,-100,523,-94,560,-94,523,-88,548,-88],phosphor,1.0)
	if replied:
		draw_polyline(PackedVector2Array([Vector2(558,-86),Vector2(562,-83),Vector2(568,-91)]),Color('#d0d4b0'),1.1,true)
	elif fmod(time,1.2) < 0.8:
		block(523,-83,4,1.5,Color('#cdd0a7'))
	strokes([584,-113,584,-107,584,-103,584,-97,584,-93,584,-87],Color('#697e76'),1.0)
	draw_circle(Vector2(583,-77),1.3,Color('#b6c5a0') if replied else Color('#bcae83'))
	poly([506,-67,573,-68,585,-61,499,-60],Color('#d3ccb4'))
	poly([499,-60,585,-61,584,-58,501,-57],Color('#969c8b'))
	strokes([511,-65,516,-65,520,-65,525,-65,529,-65,534,-65,538,-65,543,-65,547,-65,552,-65,556,-65,561,-65,515,-62,553,-62],Color('#899586'),1.0)
	if not mail_taken:
		oval(Vector2(622,-64),Vector2(19,2.5),Color(0.25,0.29,0.25,0.16))
		draw_arc(Vector2(620,-88),8,PI,TAU,14,Color('#776956'),2.7,true)
		draw_arc(Vector2(620,-88),8,PI,TAU,14,Color('#c9b796'),1.1,true)
		poly([606,-69,605,-89,635,-90,639,-68],Color('#a57960'))
		poly([630,-89,635,-90,639,-68,632,-69],Color('#866954'))
		poly([605,-89,635,-90,634,-83,607,-81],Color('#c29876'))
		line(Vector2(608,-87),Vector2(631,-88),Color('#debf98'),0.9)
		line(Vector2(609,-72),Vector2(633,-72),Color('#c5a27d'),0.8)
		block(617,-83,4,6,Color('#dac6a0'))
	if replied:
		poly([451,-82,476,-82,479,-76,454,-75],PAPER)
		draw_arc(Vector2(469,-79),2.5,0,TAU,12,Color('#ad8770'),0.8,true)
		line(Vector2(455,-79),Vector2(462,-79),Color('#9da28b'),0.8)

func _pendant() -> void:
	line(Vector2(505,-404),Vector2(505,-298),Color('#5f6a64'),1.5)
	poly([477,-279,489,-297,520,-298,534,-279],TRIM)
	poly([481,-281,491,-295,500,-295,496,-281],Color('#80928a'))
	poly([518,-296,534,-279,524,-279,513,-295],Color('#45656a'))
	oval(Vector2(505,-278),Vector2(28,3.7),Color('#b1ae8e'))
	oval(Vector2(505,-276),Vector2(14,5),Color(1,0.87,0.63,0.1))
	draw_circle(Vector2(505,-276),4.1,Color('#e9d5a3'))
	line(Vector2(479,-279),Vector2(532,-279),Color('#d7cba6'),1.1)

func _draw() -> void:
	_architecture()
	_floor()
	_window()
	_shelves()
	_door()
	_desk()
	_pendant()
