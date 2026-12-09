extends Node2D
## Distant water, islands and clouds travel at independent camera speeds.
## All silhouettes are drawn at runtime; daylight follows the delivery route.
const W := 1152.0
const H := 648.0
var elapsed := 0.0
var warmth := 0.0
var morning := 0.0
var sky_gradient := GradientTexture2D.new()
var reflection_gradient := GradientTexture2D.new()
var sky_palette := Gradient.new()
var water_palette := Gradient.new()
var last_palette := -10.0
var distant := []
var islands := []
var waves := []
var stars := []
var clouds := []
var last_camera := Vector2.ZERO

func _ready() -> void:
	z_index=-100
	var rng := RandomNumberGenerator.new()
	rng.seed=3112007
	for i in 200:
		waves.append(Vector4(rng.randf_range(-2600,4000),rng.randf_range(0,400),rng.randf_range(3,45),rng.randf_range(0,TAU)))
	for i in 42:
		stars.append(Vector3(rng.randf_range(-260,1700),rng.randf_range(-2,224), rng.randf_range(.55,1.45)))
	for i in 10:
		var silhouette := PackedVector2Array()
		var span := rng.randf_range(140,355)
		var height := rng.randf_range(10,37)
		for j in 31:
			var t := float(j)/30.0
			var y := -pow(sin(t*PI),.75)*height*(1+.3*sin(t*7+i)+.18*sin(t*15+i))
			silhouette.append(Vector2(t*span,y+rng.randf_range(-1.4,1.4)))
		silhouette.append(Vector2(span,2)); silhouette.append(Vector2(0,2))
		islands.append({'x':i*333.0-420,'shape':silhouette,'span':span})
	for i in 8:
		var points := PackedVector2Array()
		var span := rng.randf_range(190,390)
		var h := rng.randf_range(22,65)
		for j in 59:
			var t := float(j)/58
			var bulb := pow(maxf(0,sin(PI*t)),.68)*(1+.29*cos(t*12.7+i)+.24*cos(t*24.2+i*1.7)+.11*cos(t*43+i))
			points.append(Vector2(t*span,-h*bulb))
		for j in range(18,-1,-1):
			var t := float(j)/18
			points.append(Vector2(t*span,4+5*sin(t*PI)+3*sin(t*14+i)))
		clouds.append({'x':i*423.0-415,'y':rng.randf_range(37,137),'shape':points,'h':h,'span':span})
	sky_gradient.gradient = sky_palette
	sky_gradient.fill_from=Vector2(.5,0); sky_gradient.fill_to=Vector2(.5,1)
	reflection_gradient.gradient=water_palette
	reflection_gradient.fill_from=Vector2(.5,0); reflection_gradient.fill_to=Vector2(.5,1)
	update_palette()

func update_palette() -> void:
	var m:=morning
	sky_palette.offsets=PackedFloat32Array([0.0,.38,.78,.96,1.0])
	sky_palette.colors=PackedColorArray([Color('#526d88').lerp(Color('#769eb4'),m),Color('#829ab0').lerp(Color('#a5c0c9'),m),Color('#bdbcc1').lerp(Color('#dbcdc1'),m),Color('#dfc1b8').lerp(Color('#eed3b6'),m),Color('#eddbbf').lerp(Color('#f3e3c5'),m)])
	water_palette.offsets=PackedFloat32Array([0,.11,.49,1]);water_palette.colors=PackedColorArray([Color('#b1bfc3').lerp(Color('#c0cccb'),m),Color('#809fae').lerp(Color('#92b4b9'),m),Color('#557f90').lerp(Color('#6e9b9f'),m),Color('#365f70').lerp(Color('#4f8289'),m)])
	last_palette=m

func _process(delta: float) -> void:
	elapsed+=delta
	var game=get_parent()
	if game.journey != null:
		var s: Dictionary=game.journey.state
		warmth=float(s.mail.delivered.size())/3*.72 + (.28 if s.finished else 0.0)
	morning=move_toward(morning,warmth,delta*.08)
	if absf(last_palette-morning)>.012: update_palette()
	queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if not is_instance_valid(cam): return
	var focus := cam.get_screen_center_position()
	# The draw frame is camera-sized while the painted layers shift with distance.
	var origin:=focus-Vector2(W,H)*.5
	draw_set_transform(origin,0,Vector2.ONE)
	var horizon := 286.0-(focus.y+170)*.12
	draw_texture_rect(sky_gradient,Rect2(-1,-1,W+2,horizon+5),false)
	draw_texture_rect(reflection_gradient,Rect2(-1,horizon,W+2,H-horizon+2),false)
	for s: Vector3 in stars:
		var sx:=fposmod(s.x-focus.x*.014,W+30)-15
		draw_circle(Vector2(sx,s.y),s.z,Color(.92,.91,.81,clampf(.65-s.y/400-morning*.7,0,.65)))
	var moon := Vector2(837-focus.x*.024,78-(focus.y+170)*.035)
	draw_arc(moon,14.0,-.99,1.94,32,Color(.99,.93,.79,.8*(1-morning)),2.3,true)
	for cloud in clouds:
		var x: float=cloud.x-focus.x*.075+sin(elapsed*.019+cloud.x)*4
		if x>W+15 or x+float(cloud.span)<-15: continue
		var baseline: float=cloud.y-(focus.y+170)*.055
		draw_set_transform(origin+Vector2(x,baseline),0,Vector2.ONE)
		var tones := PackedColorArray()
		for vertex in cloud.shape:
			var shade := clampf((vertex.y+float(cloud.h))/(float(cloud.h)+10),0,1)
			tones.append(Color('#e7d5c6').lerp(Color('#b4b9bf'),shade).lerp(Color('#ede1cf'),morning*.28))
		draw_polygon(cloud.shape,tones)
		draw_set_transform(origin+Vector2(x+8,baseline-2),0,Vector2(.94,.82))
		draw_colored_polygon(cloud.shape,Color(.95,.90,.81,.13))
	# Sea stacks and a sloping ridge break the far shoreline.
	for island in islands:
		var x: float=island.x-focus.x*.16
		if x>W+30 or x+float(island.span)<-30: continue
		draw_set_transform(origin+Vector2(x,horizon+2),0,Vector2.ONE)
		draw_colored_polygon(island.shape,Color('#8697a9').lerp(Color('#86a6b0'),morning))
	for i in 6:
		var x:= float(i)*413-90-focus.x*.235
		if x< -160 or x>W+90: continue
		var base:=origin+Vector2(x,horizon+14+8*sin(float(i)))
		draw_set_transform(base,0,Vector2(.8+.14*(i%3),.81+.16*(i%2)))
		var shape:=PackedVector2Array([Vector2(0,0),Vector2(9,-4),Vector2(15,-23),Vector2(21,-25),Vector2(24,-45),Vector2(32,-52),Vector2(39,-52),Vector2(43,-46),Vector2(48,-19),Vector2(61,-17),Vector2(68,-6),Vector2(83,1)])
		draw_colored_polygon(shape,Color('#7d8da0').lerp(Color('#83a0a8'),morning))
		draw_colored_polygon(PackedVector2Array([Vector2(24,-45),Vector2(32,-52),Vector2(39,-52),Vector2(35,-29),Vector2(29,-18),Vector2(23,-20)]),Color('#acacb2').lerp(Color('#bec0ad'),morning))
		draw_line(Vector2(-5,4),Vector2(90,4),Color('#b1c1c3'),1.4,true)
		for j in 4:
			var xx:=64+j*8
			draw_rect(Rect2(xx,-5-j%2*3,7,6),Color('#d8ccba'))
			draw_line(Vector2(xx,-5-j%2*3),Vector2(xx+7,-6-j%2*3),Color('#a77c75'),2)
	draw_set_transform(origin,0,Vector2.ONE)
	for wave: Vector4 in waves:
		var x:=fposmod(wave.x-focus.x*(.18+wave.y*.0009)+elapsed*(1+wave.y*.008),W+95)-48
		var y:=horizon+wave.y+sin(elapsed*.5+wave.w)*1.7
		var span:=wave.z*(.55+wave.y/450)
		var alpha:=.15+.15*(sin(wave.w+elapsed*.7)*.5+.5)
		draw_line(Vector2(x,y),Vector2(x+span,y-.8),Color(.8,.9,.85,alpha),1.0+wave.y/270,true)
