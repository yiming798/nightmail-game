extends Node2D
var sea
var boat
var elapsed:=0.0
var chart_preview:=false

func _process(dt:float) -> void:
	elapsed+=dt;queue_redraw()

func oval(at:Vector2,radius:Vector2,color:Color) -> void:
	var points:=PackedVector2Array()
	for j in 24:
		var angle:=TAU*j/24.0
		points.append(at+Vector2(cos(angle),sin(angle))*radius)
	draw_colored_polygon(points,color)

func buoy(on:bool) -> void:
	oval(Vector2(1,6),Vector2(10,3),Color(.18,.34,.35,.26))
	oval(Vector2(0,6),Vector2(8,1.7),Color(.57,.70,.65,.28))
	var hull:=PackedVector2Array([Vector2(-7,1),Vector2(-5,-3),Vector2(5,-3),Vector2(8,1),Vector2(7,5),Vector2(3,7),Vector2(-4,6),Vector2(-7,4)])
	draw_colored_polygon(hull,Color('#a9755e'))
	hull.append(hull[0]);draw_polyline(hull,Color('#4c6a63'),.9,true)
	draw_colored_polygon(PackedVector2Array([Vector2(-7,2),Vector2(-2,4),Vector2(7,2),Vector2(7,5),Vector2(3,7),Vector2(-4,6)]),Color('#786f5b'))
	oval(Vector2(0,0),Vector2(7.4,3.2),Color('#c29871'))
	draw_arc(Vector2(0,0),5.6,PI*1.07,PI*1.93,16,Color('#e0bc8c'),1,true)
	draw_line(Vector2(-6,2),Vector2(-2,3.5),Color('#dfc6a0'),1.5,true)
	draw_line(Vector2(-2,3.5),Vector2(6,2),Color('#c4ba92'),1.4,true)
	draw_line(Vector2(-6,5),Vector2(-2,6),Color('#68887b'),1.2,true)
	draw_line(Vector2(-3,7),Vector2(6,6),Color('#9db8a5'),1,true)
	oval(Vector2(0,-1),Vector2(3.1,1.6),Color('#677e6e'))
	draw_line(Vector2(0,0),Vector2(0,-18),Color('#425e5b'),3,true)
	draw_line(Vector2(-.7,-1),Vector2(-.7,-16),Color('#b2a477'),1.1,true)
	draw_line(Vector2(-4,-1),Vector2(-1,-12),Color('#6a7d67'),.85,true)
	draw_line(Vector2(5,-1),Vector2(1,-12),Color('#637768'),.85,true)
	draw_line(Vector2(-1,-7),Vector2(1.4,-7),Color('#d1bb87'),1,true)
	draw_arc(Vector2(5,0),1.3,0,TAU,12,Color('#786f51'),.85,true)
	if on:
		draw_circle(Vector2(0,-17),7,Color(.90,.76,.45,.06))
		draw_circle(Vector2(0,-17),4.8,Color(.96,.82,.50,.10))
	draw_colored_polygon(PackedVector2Array([Vector2(-4,-21),Vector2(0,-24),Vector2(4,-21),Vector2(3,-20),Vector2(-3,-20)]),Color('#728b77'))
	draw_line(Vector2(-4,-21),Vector2(0,-23.4),Color('#baae7d'),.9,true)
	draw_rect(Rect2(-3.7,-20.5,7.4,8),Color('#526d60'))
	draw_rect(Rect2(-2.6,-19.7,5.2,6.2),Color('#e8cd86') if on else Color('#78958c'))
	draw_colored_polygon(PackedVector2Array([Vector2(-2.5,-19.5),Vector2(1.5,-19.5),Vector2(-2.5,-15)]),Color('#f4dfaa') if on else Color('#a4b7a4'))
	draw_line(Vector2(-3.4,-20),Vector2(-3.4,-13),Color('#b7a577'),.9,true)
	draw_line(Vector2(3.4,-20),Vector2(3.4,-13),Color('#8a8963'),.9,true)
	draw_line(Vector2(-4,-12.6),Vector2(4,-12.6),Color('#a19b70'),1.4,true)
	draw_circle(Vector2(0,-17),2.1,Color('#f8e7af') if on else Color('#90a69a'))
	draw_line(Vector2(-1,-18.2),Vector2(.1,-18.2),Color('#fff1c5') if on else Color('#b3c0a9'),.8,true)
	if on:
		draw_line(Vector2(-2,9),Vector2(4,9),Color(.81,.74,.49,.28),1,true)
		draw_line(Vector2(-.5,11),Vector2(2,11),Color(.81,.74,.49,.14),.85,true)

func draw_wake(wake:Array[Vector2]) -> void:
	if wake.size()<=2:return
	for i in range(1,wake.size()-1):
		var a:Vector2=to_local(wake[i]);var b:Vector2=to_local(wake[i+1])
		var before:Vector2=to_local(wake[i-1]);var after:Vector2=to_local(wake[mini(i+2,wake.size()-1)])
		var normal_a:=(b-before).normalized().orthogonal()
		var normal_b:=(after-a).normalized().orthogonal()
		var strength:=1.0-float(i)/wake.size()
		var spread:=3.2+i*.68
		draw_line(a,b,Color(.59,.73,.68,strength*.07),3.0*strength+1,true)
		for side in [-1,1]:
			var a_side:Vector2=a+normal_a*(spread+sin(i*.6)*.6)*side
			var b_side:Vector2=b+normal_b*(spread+.68+sin((i+1)*.6)*.6)*side
			draw_line(a_side,b_side,Color(.56,.71,.66,strength*.12),3.5*strength+1.2,true)
			var softness:=.76+.20*sin(i*.73+side)
			draw_line(a_side,b_side,Color(.77,.84,.74,strength*.36*softness),1.2*strength+.65,true)

func _draw() -> void:
	if sea==null or boat==null:return
	draw_wake(boat.wake)
	var nodes:Array[Vector2]=sea.points()
	for edge in sea.edges:
		var i:int=edge.x;var j:int=edge.y
		if not sea.online.has(i):continue
		var a:=nodes[i];var b:=nodes[j]
		var phase:=fmod(elapsed*.32+i*.17,1.)
		var packet:=a.lerp(b,phase)
		draw_circle(packet,3.1,Color(.88,.78,.50,.10))
		draw_circle(packet,1.8,Color(.92,.81,.53,.70))
		if chart_preview:draw_dashed_line(a,b,Color(.77,.83,.69,.32),1.2,12,true,true)
	for i in nodes.size():
		var p:Vector2=nodes[i]
		var on:bool=sea.online.has(i)
		var pulse:float=fmod(elapsed*.37+i*.2,1)
		for j in 2:
			var wave:=fmod(pulse+float(j)*.5,1)
			if on:draw_arc(p,9+wave*20,0,TAU,40,Color(.81,.86,.70,(1-wave)*.33),1.05,true)
		if i>=2:
			var y:=sin(elapsed*1.8+i)*1.6
			oval(p+Vector2(2,7),Vector2(11,3.2),Color(.21,.36,.36,.16))
			draw_set_transform(p+Vector2(0,y),.10*sin(elapsed+i),Vector2.ONE)
			buoy(on)
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if chart_preview:
		draw_arc(boat.position,sea.SPAN,0,TAU,100,Color(.83,.89,.75,.22),1.2,true)
