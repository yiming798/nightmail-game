extends Node2D
## Static canvas commands are reused while the living water moves beneath the cliffs.
var waters
const INK := Color('#465653')
const OCHRE := Color('#bda58b')
const FOAM := Color('#bbc9ba')
const MOSS := Color('#98a58a')

func ring(points:PackedVector2Array,center:Vector2,scale_factor:Vector2,shift:=Vector2.ZERO) -> PackedVector2Array:
	var outline:=PackedVector2Array()
	for p in points:outline.append(center+(p-center)*scale_factor+shift)
	return outline

func stroke(points:PackedVector2Array,color:Color,width:float) -> void:
	var loop:=points.duplicate();loop.append(points[0]);draw_polyline(loop,color,width,true)

func face(points:Array,color:Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func soft_shape(at:Vector2,size:Vector2,seed_value:float) -> PackedVector2Array:
	var shape:=PackedVector2Array()
	for j in 28:
		var a:=TAU*j/28.0
		var r:=1.0+.065*sin(a*5+seed_value)+.045*cos(a*7-seed_value)
		shape.append(at+Vector2(cos(a),sin(a))*size*r)
	return shape

func grass(at:Vector2,size:float,k:int) -> void:
	draw_line(at+Vector2(-4,1)*size,at+Vector2(5,2)*size,Color('#788b77'),1.1,true)
	for j in 3:
		var root:=at+Vector2(j*2-2,0)*size
		var tip:=root+Vector2(-2+sin(k+j)*2,-3.5-j%2*2)*size
		draw_line(root,tip,Color('#afba96') if j==0 else Color('#718970'),.85*size,true)

func cottage(at:Vector2,k:int,scale_size:float) -> void:
	draw_set_transform(at,-.14+sin(k*2.77)*.17,Vector2.ONE*scale_size)
	face([Vector2(-20,8),Vector2(24,6),Vector2(50,18),Vector2(46,24),Vector2(-7,19)],Color(.27,.34,.30,.16))
	face([Vector2(-20,9),Vector2(31,1),Vector2(37,12),Vector2(20,17),Vector2(-18,13)],Color(.24,.30,.27,.22))
	face([Vector2(-19,-16),Vector2(20,-15),Vector2(19,13),Vector2(-18,9)],Color('#ece0c0'))
	face([Vector2(20,-15),Vector2(33,-23),Vector2(32,4),Vector2(19,13)],Color('#b6b7a2'))
	face([Vector2(20,-14),Vector2(33,-21),Vector2(32,-13),Vector2(20,-7)],Color('#959f8f'))
	face([Vector2(-19,-15),Vector2(20,-12),Vector2(20,-7),Vector2(-19,-11)],Color('#c5bba0'))
	face([Vector2(-18,5),Vector2(19,9),Vector2(19,13),Vector2(-18,9)],Color('#c1bd9f'))
	face([Vector2(19,9),Vector2(32,1),Vector2(32,4),Vector2(19,13)],Color('#939e8e'))
	draw_line(Vector2(-18,-10),Vector2(-17,5),Color('#f4e8cb'),1.1,true)
	draw_line(Vector2(19,-9),Vector2(19,12),Color('#a1a48e'),.8,true)
	draw_line(Vector2(-18,10),Vector2(19,14),Color('#64796c'),1.1,true)
	for j in 5:
		var x:float=-14+j*6.0
		draw_line(Vector2(x,6.5+(x+14)*.1),Vector2(x,9+(x+14)*.1),Color('#a0aa90'),.6,true)
	draw_line(Vector2(-16,-1),Vector2(-14,-1),Color('#dbd0b2'),.65,true)
	draw_line(Vector2(-3,4),Vector2(2,4.5),Color('#d6caae'),.65,true)
	face([Vector2(23,-9),Vector2(29,-12),Vector2(29,-4),Vector2(23,-1)],Color('#838f80'))
	face([Vector2(24,-8),Vector2(28,-10),Vector2(28,-5),Vector2(24,-3)],Color('#476669'))
	draw_line(Vector2(23,-1),Vector2(30,-5),Color('#d1caaa'),1.1,true)
	draw_rect(Rect2(-14,-6,11,11),Color('#f4e8c9'))
	draw_rect(Rect2(-13,-5,9,8),Color('#536d6b'))
	draw_rect(Rect2(-12,-4,7,6),Color('#799491'))
	face([Vector2(-12,-4),Vector2(-5,-4),Vector2(-12,1)],Color('#a5b9ab'))
	draw_line(Vector2(-8.5,-4),Vector2(-8.5,3),Color('#ddd5b8'),.9,true)
	draw_line(Vector2(-12,-.5),Vector2(-5,-.5),Color('#ddd5b8'),.8,true)
	draw_line(Vector2(-14,5),Vector2(-2,5.5),Color('#89937f'),1.8,true)
	draw_line(Vector2(-14,4),Vector2(-2,4.5),Color('#f0dfbb'),1.3,true)
	draw_rect(Rect2(4,-3,11,16),Color('#d0c5a7'))
	draw_rect(Rect2(6,-2,7,14),Color('#426562'))
	draw_rect(Rect2(7,-1,5,12),Color('#6d8b7d'))
	draw_line(Vector2(9,-1),Vector2(9,11),Color('#4f746c'),.7,true)
	draw_line(Vector2(7,1),Vector2(11,1),Color('#91a493'),.8,true)
	draw_circle(Vector2(11,6),.8,Color('#ccab71'))
	face([Vector2(4,12),Vector2(15,13),Vector2(17,16),Vector2(3,15)],Color('#bbb398'))
	draw_line(Vector2(3,15),Vector2(17,16),Color('#8b9781'),1,true)
	var ridge_a:=Vector2(-8,-30);var ridge_b:=Vector2(32,-27)
	var eave_a:=Vector2(-24,-15);var eave_b:=Vector2(18,-11)
	face([eave_b,ridge_b,Vector2(39,-21),Vector2(33,-16)],Color('#895e50'))
	draw_line(Vector2(19,-11),Vector2(37,-21),Color('#665a50'),2,true)
	face([eave_a,ridge_a,ridge_b,eave_b],Color('#b8785e'))
	for row in 3:
		var t0:=row/3.0;var t1:=(row+1)/3.0
		var left0:=ridge_a.lerp(eave_a,t0);var right0:=ridge_b.lerp(eave_b,t0)
		var left1:=ridge_a.lerp(eave_a,t1);var right1:=ridge_b.lerp(eave_b,t1)
		for col in 7:
			var u0:=col/7.0;var u1:=(col+1)/7.0
			var a:=left0.lerp(right0,u0);var b:=left0.lerp(right0,u1)
			var c:=left1.lerp(right1,u1);var d:=left1.lerp(right1,u0)
			face([a,b,c,d],Color('#a86755').lerp(Color('#cf9470'),.45+.26*sin(col*2.1+row*1.7+k)))
			draw_line(d+Vector2(.5,-.4),c+Vector2(-.4,-.4),Color('#d29b77'),.65,true)
			draw_line(a+Vector2(.3,.4),d,Color(.42,.29,.25,.35),.55,true)
	draw_line(eave_a+Vector2(0,1),eave_b+Vector2(0,1),Color('#675c50'),2.2,true)
	draw_line(eave_a,eave_b,Color('#d6a17e'),1.05,true)
	draw_line(ridge_a,ridge_b,Color('#e0af89'),2.1,true)
	for j in 6:
		var p:=ridge_a.lerp(ridge_b,(j+.5)/6.0)
		draw_line(p+Vector2(-.7,-1),p+Vector2(-1.3,1),Color('#a97058'),.7,true)
	face([Vector2(8,-27),Vector2(13,-26),Vector2(18,-23),Vector2(13,-23)],Color(.32,.28,.24,.22))
	face([Vector2(7,-34),Vector2(12,-33),Vector2(12,-25),Vector2(7,-26)],Color('#e6dbb9'))
	face([Vector2(12,-33),Vector2(15,-35),Vector2(15,-27),Vector2(12,-25)],Color('#a6ac94'))
	face([Vector2(6,-35),Vector2(10,-37),Vector2(16,-35),Vector2(12,-33)],Color('#e9dfc0'))
	draw_line(Vector2(9,-35),Vector2(13,-35),Color('#6c786b'),1.1,true)
	draw_line(Vector2(7,-30),Vector2(11,-29.5),Color('#c0b999'),.65,true)
	if k%2==0:
		face([Vector2(-18,7),Vector2(-12,7),Vector2(-13,12),Vector2(-17,11)],Color('#ac795d'))
		draw_line(Vector2(-18,7),Vector2(-12,7),Color('#d8aa7d'),1.3,true)
		draw_colored_polygon(soft_shape(Vector2(-15,5),Vector2(4,3),k),Color('#66816b'))
		draw_line(Vector2(-17,4),Vector2(-14,2),Color('#a4af82'),1,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func pine(at:Vector2,amount:float,k:int) -> void:
	draw_set_transform(at,0,Vector2.ONE*amount)
	draw_colored_polygon(soft_shape(Vector2(7,4),Vector2(15,5),k),Color(.25,.34,.29,.12))
	draw_colored_polygon(soft_shape(Vector2(2,2),Vector2(7,2.5),k),Color(.24,.31,.26,.22))
	face([Vector2(-2,-19),Vector2(1,-19),Vector2(2,2),Vector2(-1,3)],Color('#776d53'))
	draw_line(Vector2(-1,-16),Vector2(-.4,1),Color('#baad7d'),1,true)
	draw_line(Vector2(0,-11),Vector2(-7,-18),Color('#6b7156'),1.3,true)
	draw_line(Vector2(0,-8),Vector2(8,-17),Color('#6b7156'),1.2,true)
	var canopy:=soft_shape(Vector2(0,-20),Vector2(17,14),float(k))
	draw_colored_polygon(canopy,Color('#496f63'))
	stroke(canopy,Color('#577568'),.75)
	draw_colored_polygon(soft_shape(Vector2(-3,-23),Vector2(14,11),k+1.0),Color('#728d70'))
	draw_colored_polygon(soft_shape(Vector2(-7,-27),Vector2(9,6),k+2.0),Color('#95a27b'))
	draw_colored_polygon(soft_shape(Vector2(7,-21),Vector2(8,8),k+3.0),Color('#628569'))
	draw_colored_polygon(soft_shape(Vector2(-5,-15),Vector2(9,6),k+4.0),Color('#7c9674'))
	for j in 7:
		var a:=j*2.4+k;var p:=Vector2(cos(a)*11-2,sin(a)*9-22)
		draw_polyline(PackedVector2Array([p+Vector2(-2,.4),p+Vector2(-.3,-1),p+Vector2(2,-.4)]),Color('#a1b08a') if j%3==0 else Color('#527d65'),.85,true)
	draw_line(Vector2(2,-9),Vector2(5,-12),Color('#446c5b'),.9,true)
	grass(Vector2(-6,2),.65,k)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func cliff(coast:PackedVector2Array,top:PackedVector2Array,center:Vector2,k:int) -> void:
	for j in coast.size():
		var n:=(j+1)%coast.size()
		if coast[j].y<=center.y-14:continue
		var a:=top[j];var b:=top[n];var c:=coast[n];var d:=coast[j]
		var light:=.48+.22*sin(j*.73+k)+.12*(center.x-d.x)/maxf(1,center.distance_to(d))
		face([a,b,c,d],Color('#988980').lerp(OCHRE,light))
		var thickness:=absf((c-d).normalized().cross((a+b-c-d)*.5))
		if thickness<1.5:continue
		face([a.lerp(d,.2),b.lerp(c,.24),b.lerp(c,.34),a.lerp(d,.29)],Color(.83,.75,.61,.25))
		face([a.lerp(d,.79),b.lerp(c,.76),c,d],Color('#839183').lerp(Color('#788980'),.5+.3*sin(j*1.9)))
		face([a.lerp(d,.95),b.lerp(c,.94),c,d],Color('#637f76'))
		if j%3!=0:
			var split:=a.lerp(b,.38+.13*sin(j*2.1))
			var foot:=d.lerp(c,.46)
			var mid:=split.lerp(foot,.46)+Vector2(2,0)
			draw_polyline(PackedVector2Array([split,split.lerp(foot,.22)+Vector2(-1,1),mid,split.lerp(foot,.78)]),Color(.37,.38,.34,.31),1.15,true)
			draw_line(mid+Vector2(1.5,0),split.lerp(foot,.72)+Vector2(1.5,0),Color(.87,.79,.64,.38),.8,true)
		if j%2==0:
			draw_line(a.lerp(d,.54),b.lerp(c,.59),Color(.45,.44,.38,.25),.95,true)
			face([a,a.lerp(b,.76),a.lerp(b,.66).lerp(d.lerp(c,.66),.12),a.lerp(b,.35).lerp(d.lerp(c,.35),.18),a.lerp(d,.08)],Color('#85967a'))
		draw_line(d,c,Color(.24,.37,.35,.30),2.2,true)

func lookout(base:Vector2) -> void:
	face([base+Vector2(-13,1),base+Vector2(11,-2),base+Vector2(35,10),base+Vector2(9,12)],Color(.27,.33,.28,.19))
	face([base+Vector2(-13,0),base+Vector2(-8,-58),base+Vector2(6,-60),base+Vector2(12,2)],Color('#e5dbb9'))
	face([base+Vector2(2,-59),base+Vector2(6,-60),base+Vector2(12,2),base+Vector2(3,1)],Color('#afb59e'))
	face([base+Vector2(-13,-6),base+Vector2(11,-5),base+Vector2(12,2),base+Vector2(-13,0)],Color('#a5ac91'))
	for j in 5:
		var y:float=-10-j*8
		draw_line(base+Vector2(-10,y),base+Vector2(-5+j%2*7,y+.5),Color('#c4c4a6'),.7,true)
	face([base+Vector2(-13,-57),base+Vector2(-3,-70),base+Vector2(10,-61),base+Vector2(8,-56)],Color('#b57c60'))
	face([base+Vector2(-3,-70),base+Vector2(10,-61),base+Vector2(8,-56),base+Vector2(2,-58)],Color('#916b58'))
	draw_line(base+Vector2(-13,-56),base+Vector2(8,-55),Color('#797964'),2,true)
	draw_line(base+Vector2(-12,-58),base+Vector2(-3,-69),Color('#ddb087'),1.2,true)
	draw_rect(Rect2(base+Vector2(-4,-51),Vector2(7,10)),Color('#c3b998'))
	draw_rect(Rect2(base+Vector2(-3,-50),Vector2(5,7)),Color('#426669'))
	draw_line(base+Vector2(-3,-46),base+Vector2(2,-46),Color('#c5c6a6'),.8,true)
	draw_line(base+Vector2(-4,-41),base+Vector2(4,-41),Color('#ede1bf'),1.5,true)
	draw_rect(Rect2(base+Vector2(-4,-12),Vector2(7,13)),Color('#667e6e'))
	draw_line(base+Vector2(-3,-11),base+Vector2(-3,0),Color('#93a083'),1,true)

func dock(base:Vector2,p:Vector2) -> void:
	var dir:=(p-base).normalized();var side:=dir.orthogonal()
	var drop:=Vector2(1,5)
	face([base-side*13+drop,p-side*14+drop*1.8,p+side*15+drop*1.8,base+side*13+drop],Color(.16,.30,.32,.24))
	face([base-side*11,p-side*11,p-side*11+drop,base-side*11+drop],Color('#6e6f60'))
	face([base+side*11,p+side*11,p+side*11+drop,base+side*11+drop],Color('#746f5d'))
	for j in [0,8,17]:
		var at:=base.lerp(p,(j+.6)/18.0)
		for sign_value in [-1,1]:
			var post:Vector2=at+side*11*sign_value
			draw_line(post+Vector2(1,0),post+Vector2(2,12),Color('#526d62'),4.2,true)
			draw_line(post+Vector2(-.5,0),post+Vector2(0,8),Color('#9a9776'),1.3,true)
	for j in 18:
		var a:=base.lerp(p,j/18.0);var b:=base.lerp(p,(j+1)/18.0)
		face([a-side*10.7,b-side*10.7,b+side*10.7,a+side*10.7],Color('#a48d6e').lerp(Color('#c3ac83'),.45+.3*sin(j*2.4)))
		draw_line(a-side*10.7,a+side*10.7,Color('#6d7260'),1.15,true)
		draw_line(a-side*10+dir*1.5,a+side*10+dir*1.5,Color('#d0b996'),.75,true)
		var grain:=a.lerp(b,.62)
		draw_polyline(PackedVector2Array([grain-side*8,grain-side*2+dir*.7,grain+side*6]),Color(.39,.36,.27,.29),.65,true)
		if j%2==0:
			for sign_value in [-1,1]:draw_circle(a.lerp(b,.5)+side*8.3*sign_value,.65,Color('#727768'))
	draw_line(base-side*11,p-side*11,Color('#d4bd96'),1.25,true)
	draw_line(base+side*11,p+side*11,Color('#777763'),1.2,true)
	draw_line(p-side*11,p+side*11,Color('#dbbf96'),2,true)
	for sign_value in [-1,1]:
		var post:Vector2=p-dir*3+side*11*sign_value
		draw_line(post+Vector2(0,3),post+Vector2(0,-7),Color('#716d57'),4.2,true)
		draw_line(post+Vector2(-1,1),post+Vector2(-1,-7),Color('#b0a180'),1.3,true)
		draw_colored_polygon(soft_shape(post+Vector2(0,-7),Vector2(2.9,1.7),sign_value),Color('#d4bb8e'))
		draw_arc(post+Vector2(0,-1),2.6,0,PI,10,Color('#cbbd95'),1.15,true)
	var tower:=p+side*14
	draw_line(tower+Vector2(1,1),tower+Vector2(2,-31),INK,2.5,true)
	draw_line(tower,tower+Vector2(1,-31),Color('#aa9b76'),1,true)
	face([tower+Vector2(1,-31),tower+Vector2(19,-28),tower+Vector2(1,-20)],Color('#c89970'))
	face([tower+Vector2(2,-30),tower+Vector2(13,-28),tower+Vector2(2,-25)],Color('#e2c59a'))
	draw_circle(tower+Vector2(1,-32),1.8,Color('#d3b883'))

func _draw() -> void:
	if waters==null:return
	for i in waters.shores.size():
		var coast:PackedVector2Array=waters.shores[i]
		var center:Vector2=waters.SURVEY[i][0]
		draw_colored_polygon(ring(coast,center,Vector2(1.19,1.14)),Color(.39,.56,.57,.29))
		draw_colored_polygon(ring(coast,center,Vector2(1.115,1.075)),Color(.44,.61,.59,.43))
		draw_colored_polygon(ring(coast,center,Vector2(1.048,1.044)),Color('#9aaea0'))
		draw_colored_polygon(ring(coast,center,Vector2(1.018,1.018)),Color('#b3bea5'))
		draw_colored_polygon(coast,Color('#c6b496'))
		var clifftop:=ring(coast,center,Vector2(.94,.85),Vector2(-4,-16))
		cliff(coast,clifftop,center,i)
		draw_colored_polygon(clifftop,Color('#c2ba98'))
		var turf:=ring(clifftop,center,Vector2(.96,.95),Vector2(-1,-1))
		draw_colored_polygon(turf,MOSS)
		var decor:=RandomNumberGenerator.new();decor.seed=831+i*71
		var dim:Vector2=waters.SURVEY[i][1]
		for j in 22:
			var spot:=center+Vector2(decor.randf_range(-.82,.82)*dim.x,decor.randf_range(-.72,.61)*dim.y)
			var patch:=soft_shape(spot,Vector2(decor.randf_range(10,32),decor.randf_range(5,16)),j+i)
			var inside:=true
			for vertex in patch:
				if not Geometry2D.is_point_in_polygon(vertex,turf):inside=false;break
			if not inside:continue
			draw_colored_polygon(patch,Color(.73,.74,.55,.17) if j%3==0 else Color(.40,.53,.42,.10))
			if j%2==0:grass(spot,.8+decor.randf()*.4,j)
		for j in coast.size():
			var n:=(j+1)%coast.size()
			var outward:=(coast[j]-center).normalized()
			var next_out:=(coast[n]-center).normalized()
			if j%3!=1:
				var a:=coast[j]+outward*(4.5+sin(j)*1.5)
				var b:=coast[n]+next_out*5
				draw_polyline(PackedVector2Array([a,a.lerp(b,.48)+outward*1.5,a.lerp(b,.86)]),Color(FOAM,.64),1.1,true)
			if j%4==0:
				var a:=coast[j]+outward*13
				var b:=coast[n]+next_out*13
				draw_line(a.lerp(b,.1),a.lerp(b,.61),Color(.72,.79,.72,.25),1,true)
				var stone:=coast[j].lerp(clifftop[j],.075)
				draw_colored_polygon(soft_shape(stone+Vector2(1,1),Vector2(4,1.7),j),Color(.29,.40,.34,.25))
				face([stone+Vector2(-3,0),stone+Vector2(-1,-2),stone+Vector2(3,-1),stone+Vector2(4,1),stone+Vector2(-2,1)],Color('#c8c3a5'))
			if j%3==0:
				var lip:=clifftop[j].lerp(center,.035)
				grass(lip,.8,j+i)
				draw_line(clifftop[j].lerp(clifftop[n],.12),clifftop[j].lerp(clifftop[n],.69),Color('#d6caab'),1.1,true)
		var rng:=RandomNumberGenerator.new();rng.seed=307+i
		var features:Array=[]
		for j in (13 if i<3 else 6):
			var off:=Vector2(rng.randf_range(-.72,.72)*dim.x,rng.randf_range(-.6,.55)*dim.y)
			features.append({'at':center+off,'kind':'tree' if (i in [2,3,4,5,6,7] or j%3==0) else 'house','scale':rng.randf_range(.85,1.4),'j':j})
		features.sort_custom(func(a,b):return a.at.y<b.at.y)
		for feature in features:
			if feature.kind=='house':cottage(feature.at,feature.j,feature.scale)
			else:pine(feature.at,feature.scale,feature.j)
		if i==2:lookout(center+Vector2(45,17))
	for i in 2:
		var p:Vector2=waters.PORTS[i]
		var base:=Vector2(327,728) if i==0 else Vector2(1877,263)
		dock(base,p)
