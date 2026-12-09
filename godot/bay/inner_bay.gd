extends Node2D
signal docked(index:int)
signal changed
signal sounded(cue:String)
const Waters=preload('res://bay/waters.gd')
const IslandArt=preload('res://bay/island_art.gd')
const Skiff=preload('res://bay/skiff.gd')
const Marks=preload('res://bay/marks.gd')
const Chart=preload('res://bay/chart.gd')
var water
var boat
var signals_at_sea
var display
var camera:Camera2D
var color_map:=ShaderMaterial.new()
var is_active:=false
var initialized:=false
var save_timer:=0.0
var signal_time:=0.0
var camera_center:=Vector2.ZERO

func prepare(saved:Dictionary) -> void:
	water=Waters.new(saved)
	position=Vector2(6200,0)
	visible=false
	set_physics_process(false)

func build() -> void:
	if initialized:return
	initialized=true
	var base:=Polygon2D.new()
	base.polygon=PackedVector2Array([Vector2(-700,-510),Vector2(3150,-510),Vector2(3150,2120),Vector2(-700,2120)])
	color_map.shader=preload('res://bay/tidal_water.gdshader')
	base.material=color_map;add_child(base)
	var islands:=IslandArt.new();islands.waters=water;add_child(islands)
	var obstacles:=StaticBody2D.new();obstacles.collision_layer=16;obstacles.collision_mask=8
	add_child(obstacles)
	for outline in water.shores:
		var coast:=CollisionPolygon2D.new()
		coast.polygon=outline
		obstacles.add_child(coast)
	add_bounds(obstacles)
	boat=Skiff.new();boat.position=water.SPAWN;add_child(boat)
	signals_at_sea=Marks.new();signals_at_sea.sea=water;signals_at_sea.boat=boat
	add_child(signals_at_sea)
	camera=Camera2D.new()
	camera.enabled=false;camera.zoom=Vector2(.95,.95);add_child(camera)
	var canvas:=CanvasLayer.new();canvas.layer=6;add_child(canvas)
	display=Chart.new();display.water=water;display.boat=boat;canvas.add_child(display)
	display.chart_toggled.connect(toggle_chart)
	display.buoy_used.connect(fold_buoy)
	display.dock_requested.connect(dock)
	display.resume_requested.connect(func(): display.paused=false)

func add_bounds(obstacles:StaticBody2D) -> void:
	var r:=Rect2(Vector2(28,22),water.EXTENT-Vector2(56,44))
	var corners:=[r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
	for i in 4:
		var collision:=CollisionShape2D.new();var edge:=SegmentShape2D.new()
		edge.a=corners[i];edge.b=corners[(i+1)%4];collision.shape=edge;obstacles.add_child(collision)

func sail_from(port:int,restore:Dictionary={}) -> void:
	build()
	is_active=true;visible=true;process_mode=Node.PROCESS_MODE_INHERIT
	display.visible=true;display.chart_open=false;display.paused=false
	boat.position=water.SPAWN if port==0 else water.GARDEN+Vector2(0,48)
	boat.heading=1.12 if port==0 else 3.85;boat.velocity=Vector2.ZERO;boat.sail=.38
	var saved_pos:=Vector2(float(restore.get('x',0)),float(restore.get('y',0))) if water.numeric(restore.get('x')) and water.numeric(restore.get('y')) else Vector2.ZERO
	if water.water_at(saved_pos,15):
		boat.position=saved_pos
		if water.numeric(restore.get('heading')):boat.heading=wrapf(restore.heading,-PI,PI)
		if water.numeric(restore.get('sail')):boat.sail=clampf(restore.sail,0,1)
	boat.wake.clear();camera.enabled=true;camera.make_current();camera.position=boat.position
	set_physics_process(true)
	display.inform('A / D 掌舵，W / S 张收帆，空格划桨。M 展开航路图。',9)
	water.surveyed=true

func dock() -> void:
	var port:int=water.docks_at(boat.position)
	if port<0:
		display.inform('靠近图上标记的港口或花房渡口，再系缆上岸。')
		return
	is_active=false;visible=false;camera.enabled=false;display.visible=false
	set_physics_process(false)
	process_mode=Node.PROCESS_MODE_DISABLED
	docked.emit(port)

func fold_buoy() -> void:
	if display.paused or display.chart_open:return
	var previous:bool=water.first_link
	var text:String=water.place_or_retrieve(boat.position)
	display.inform(text,6)
	sounded.emit('letter' if not previous and water.first_link else 'water')
	changed.emit()

func toggle_chart() -> void:
	if display.paused:return
	display.chart_open=not display.chart_open
	signals_at_sea.chart_preview=not display.chart_open

func keyboard(event:InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):return
	var k:Key=event.physical_keycode
	if display.paused:
		if k in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]:display.paused=false
		return
	if k==KEY_M or (k==KEY_ESCAPE and display.chart_open):toggle_chart();return
	if display.chart_open:return
	match k:
		KEY_B:fold_buoy()
		KEY_E:dock()
		KEY_SPACE:
			if boat.row():sounded.emit('water')
		KEY_ESCAPE:display.paused=true;changed.emit()

func _physics_process(delta:float) -> void:
	if not is_active or display.chart_open or display.paused:return
	water.sea_time+=delta
	color_map.set_shader_parameter('flow_time',fmod(water.sea_time,4096))
	var helm:=Input.get_axis('coast_left','coast_right')
	var sheet:=Input.get_axis('coast_descend','coast_rise')
	boat.navigate(delta,helm,sheet,water.current_at(boat.position))
	camera.position=camera.position.lerp(boat.position+boat.velocity*.46,1-exp(-delta*3.8))
	save_timer+=delta
	if save_timer>=5:save_timer=0;changed.emit()

func save_data() -> Dictionary:
	var save:Dictionary=water.save_data()
	if is_active:save.merge({'at_sea':true,'x':boat.position.x,'y':boat.position.y,'heading':boat.heading,'sail':boat.sail})
	return save
