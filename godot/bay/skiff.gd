extends CharacterBody2D
## The bow points along local -Y; the sheet and hull move independently.
var sail:=.0
var wind:=Vector2(.85,.42).normalized()
var heading:=1.2
var clock:=0.0
var pull:=0.0
var pitch:=0.0
var wake:Array[Vector2]=[]
var wake_time:=0.0
var collision_bump:=0.0

func _ready() -> void:
	var shell:=CollisionShape2D.new()
	var shape:=CircleShape2D.new();shape.radius=12.0
	shell.shape=shape;add_child(shell)
	collision_layer=8;collision_mask=16;motion_mode=MOTION_MODE_FLOATING
	z_index=5

func row() -> bool:
	if pull>.18:return false
	pull=1.0
	velocity+=Vector2.from_angle(heading-PI*.5)*28
	return true

func navigate(dt:float,helm:float,sheet:float,flow:Vector2) -> void:
	clock+=dt;pull=maxf(0,pull-dt*1.4)
	sail=clampf(sail+sheet*dt*.8,0,1)
	var forward:=Vector2.from_angle(heading-PI*.5)
	var speed_ratio:=clampf(velocity.length()/130,0,1)
	heading+=helm*lerpf(1.37,1.86,speed_ratio)*dt
	var tangent:=forward.orthogonal()
	var tail:=forward.dot(wind)
	var trim:=.43+.57*(1+tail)*.5
	var speed:=15.0+sail*155.0*trim+pull*40.0
	var target:=forward*speed+flow+wind*sail*5
	velocity=velocity.lerp(target,1-exp(-dt*(.58+1.5*(1-sail))))
	pitch=lerpf(pitch,tangent.dot(wind)*sail,1-exp(-dt*3))
	move_and_slide()
	if get_slide_collision_count()>0:collision_bump=clock
	rotation=heading
	wake_time+=dt
	if wake_time>.11:
		wake_time=0.0
		wake.push_front(global_position-forward*15)
		if wake.size()>26:wake.pop_back()
	queue_redraw()

func poly(points:Array,color:Color,edge:Color=Color.TRANSPARENT,width:float=1.05) -> void:
	var p:=PackedVector2Array();for i in range(0,points.size(),2):p.append(Vector2(points[i],points[i+1]))
	draw_colored_polygon(p,color)
	if edge.a>0:p.append(p[0]);draw_polyline(p,edge,width,true)

func _draw() -> void:
	var wobble:=sin(clock*1.4)*.55
	draw_set_transform(Vector2(3,4),.035,Vector2(1.13,1.05))
	poly([0,-25,9,-14,12,-1,10,16,5,22,-6,22,-11,14,-12,1,-8,-15],Color(.10,.24,.26,.28))
	draw_set_transform(Vector2(0,wobble),.025*sin(clock*1.7),Vector2.ONE)
	draw_polyline(PackedVector2Array([Vector2(-4,-23),Vector2(-10,-15),Vector2(-14,-3),Vector2(-14,7)]),Color(.71,.80,.73,.30),1.3,true)
	draw_polyline(PackedVector2Array([Vector2(5,-21),Vector2(11,-13),Vector2(14,-3)]),Color(.65,.78,.72,.23),1.2,true)
	poly([0,-27,8,-18,12,-6,12,9,8,20,0,25,-8,20,-12,8,-12,-6,-8,-18],Color('#a88769'),Color('#3b5556'),1.25)
	poly([-1,-26,7,-18,10,-6,10,9,7,19,0,23,-7,19,-11,8,-11,-6,-7,-18],Color('#e2c9a5'))
	draw_polyline(PackedVector2Array([Vector2(9,-13),Vector2(12,-4),Vector2(11,10),Vector2(7,20),Vector2(0,24)]),Color('#6a7160'),1.5,true)
	draw_polyline(PackedVector2Array([Vector2(-1,-25),Vector2(-7,-17),Vector2(-10,-5),Vector2(-10,8),Vector2(-7,17)]),Color('#f0dfbd'),1.1,true)
	poly([0,-22,7,-14,9,-5,9,9,6,17,0,20,-6,16,-8,8,-8,-5,-6,-14],Color('#6b6b55'),Color('#8e8065'),.8)
	poly([0,-20,5,-13,7,-4,7,9,4,16,0,18,-4,15,-6,7,-6,-4,-4,-13],Color('#b3926e'))
	poly([-6,-4,-4,-13,0,-20,0,18,-4,15,-6,7],Color('#bea17b'))
	for i in 3:
		var x:float=-4+i*4
		draw_line(Vector2(x,-12+absf(x)),Vector2(x,15-absf(x)*.3),Color('#907d60'),.7,true)
		draw_line(Vector2(x+.9,-7),Vector2(x+.6,4),Color('#d0b28a'),.6,true)
	for i in 4:
		var y:float=-5+i*6
		draw_polyline(PackedVector2Array([Vector2(-7,y-1),Vector2(-5,y+1),Vector2(5,y+1),Vector2(8,y-1)]),Color('#7c735a'),1.1,true)
	poly([-5,-14,5,-14,7,-10,-6,-10],Color('#c9a77e'),Color('#8b785e'),.6)
	draw_line(Vector2(-5,-14),Vector2(5,-14),Color('#e6c496'),1,true)
	draw_line(Vector2(-8,12),Vector2(8,12),Color('#756c55'),4.5,true)
	draw_line(Vector2(-8,11),Vector2(8,11),Color('#cfaf84'),3,true)
	draw_line(Vector2(-8,10),Vector2(8,10),Color('#e5c496'),.8,true)
	poly([-6,18,0,21,6,18,4,21,0,23,-4,21],Color('#cbb08a'))
	draw_line(Vector2(-4,19),Vector2(3,20),Color('#8b7e61'),.7,true)
	for point in [Vector2(-9,-4),Vector2(10,-4),Vector2(-7,15),Vector2(7,15)]:
		draw_circle(point,.65,Color('#66766b'))
	draw_arc(Vector2(0,-23),1.3,0,TAU,10,Color('#ac9468'),.75,true)
	draw_arc(Vector2(4,16),2,0,TAU,16,Color('#ddcba3'),.85,true)
	draw_arc(Vector2(4,16),1,0,TAU,12,Color('#cbbb93'),.7,true)
	draw_line(Vector2(5,18),Vector2(6,20),Color('#d3bf94'),.75,true)
	var spread:=lerpf(4,21,sail)
	var aft:=Vector2(spread,7+pitch*9)
	var tip:=Vector2(-2,-29-sail*11)
	var peak:=tip+Vector2(1,3);var tack:=Vector2(3,3)
	var belly:=tip.lerp(aft,.48)+Vector2(3,0)
	draw_line(Vector2(0,-23),tip,Color(.31,.38,.33,.58),.7,true)
	draw_line(tip,Vector2(-7,13),Color(.36,.40,.33,.47),.65,true)
	draw_line(Vector2(1,4),tip,Color('#4e6158'),2.6,true)
	draw_line(Vector2(.3,3),tip+Vector2(-.6,0),Color('#c4aa7c'),1.2,true)
	var cloth:=PackedVector2Array([peak,peak.lerp(tack,.5)+Vector2(-.2,0),tack,aft,belly])
	draw_colored_polygon(cloth,Color('#ede1bf'))
	draw_colored_polygon(PackedVector2Array([peak,tack,belly]),Color('#f6ebce'))
	draw_colored_polygon(PackedVector2Array([tack,aft,belly,tack.lerp(belly,.68)]),Color('#d3c9a7'))
	draw_colored_polygon(PackedVector2Array([peak.lerp(tack,.40),peak.lerp(aft,.37)+Vector2(1.2,0),peak.lerp(aft,.54)+Vector2(1.2,0),peak.lerp(tack,.57)]),Color('#b67b63'))
	draw_line(peak.lerp(tack,.48),peak.lerp(aft,.45)+Vector2(1.2,0),Color('#ce9777'),.7,true)
	cloth.append(peak);draw_polyline(cloth,Color('#a49d82'),.7,true)
	draw_polyline(PackedVector2Array([peak+Vector2(.4,1),peak.lerp(belly,.65),belly]),Color('#fff0d1'),.85,true)
	draw_line(peak.lerp(tack,.73),belly.lerp(aft,.43),Color('#bdb99b'),.65,true)
	draw_line(tack+Vector2(.7,-2),belly.lerp(aft,.65),Color('#e7ddba'),.8,true)
	draw_line(Vector2(2,4),aft,Color('#776e54'),1.7,true)
	draw_line(Vector2(2,3.4),aft+Vector2(0,-.6),Color('#c6ad7f'),.7,true)
	draw_line(aft,Vector2(4,13),Color('#cbbb94'),.75,true)
	draw_circle(aft,1.2,Color('#8d8a64'))
	draw_circle(tip,.95,Color('#dcc69c'))
	draw_line(Vector2(-.5,-4),Vector2(2,-4),Color('#d2c3a0'),1.2,true)
	draw_line(Vector2(-.4,-2),Vector2(2.2,-2),Color('#d2c3a0'),1.1,true)
	var oar:=Vector2(20+3*sin(clock),5+pull*16)
	var blade_tip:=oar+Vector2(4,3)
	var blade_side:=(blade_tip-Vector2(1,11)).normalized().orthogonal()*2.1
	draw_line(Vector2(1,11),oar,Color('#726b54'),3.1,true)
	draw_line(Vector2(1,10.5),oar+Vector2(0,-.5),Color('#c4a579'),1.8,true)
	var blade:=PackedVector2Array([oar-blade_side*.6,oar+blade_side*.7,blade_tip+blade_side,blade_tip+Vector2(1,1),blade_tip-blade_side])
	draw_colored_polygon(blade,Color('#d5b58a'))
	blade.append(blade[0]);draw_polyline(blade,Color('#8b8062'),.75,true)
	draw_line(oar,blade_tip,Color('#ac916b'),.7,true)
	draw_circle(Vector2(9,11),1.6,Color('#8e946f'))
	draw_circle(Vector2(9,11),.7,Color('#d4c297'))
	poly([-6,7,-2,5,1,8,2,14,-3,16,-7,13,-8,10],Color('#365c66'),Color('#3f5554'),.75)
	poly([-6,8,-3,7,-2,12,-5,13,-7,11],Color('#658a8b'))
	draw_line(Vector2(-5,15),Vector2(-3,18),Color('#535d50'),2,true)
	draw_line(Vector2(0,14),Vector2(1,17),Color('#535d50'),1.8,true)
	draw_line(Vector2(-1,9),Vector2(2,11),Color('#7a9690'),2.4,true)
	draw_circle(Vector2(2,11),1.2,Color('#d6b18a'))
	draw_circle(Vector2(-3,7),3.6,Color('#b28b6e'))
	draw_circle(Vector2(-3.7,6.3),2.8,Color('#e2c09a'))
	poly([-6,7,-4,9,-1,8,0,10,-4,11],Color('#bb8065'))
	draw_arc(Vector2(-3.6,4.8),3.7,PI,TAU,14,Color('#3f646d'),3,true)
	draw_line(Vector2(-7,5),Vector2(1,4),Color('#365763'),2.1,true)
	draw_line(Vector2(-6,3.5),Vector2(-2,2.6),Color('#78918b'),.8,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
