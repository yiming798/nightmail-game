extends Node2D

const Listening = preload('res://gameplay/listening.gd')
const Dial = preload('res://ui/radio_dial.gd')
const Terminal = preload('res://ui/station_terminal.gd')
const Receiver = preload('res://sound/receiver.gd')
const Bay = preload('res://bay/inner_bay.gd')
const Journey = preload('res://gameplay/journey.gd')
const Village = preload('res://art/village_art.gd')
const Horizon = preload('res://art/shoremood.gd')
const Courier = preload('res://art/courier_art.gd')
const Mailroom = preload('res://art/mailroom.gd')
const SidePaths = preload('res://gameplay/side_paths.gd')
const Props = preload('res://art/route_objects.gd')
const FieldBook = preload('res://ui/field_book.gd')
const SAVE := 'user://coast-night-v1.json'
const PROFILE := [Vector2(-800,-54),Vector2(115,-54),Vector2(550,-54),Vector2(840,24),Vector2(1250,24),Vector2(1510,-25),Vector2(1650,-54),Vector2(1938,-54),Vector2(2180,6),Vector2(2570,6),Vector2(2810,-58),Vector2(3070,-85),Vector2(3600,-85)]
var journey
var bay
var resume_at_sea := {}
var network_read:=false
var listening
var dial
var terminal
var receiver
var return_to_terminal := false
var last_music_contact := -10.0
var village
var room
var props
var avatar
var side_paths
var climbing := {}
var hud
var body := CharacterBody2D.new()
var camera := Camera2D.new()
var outdoor_terrain := StaticBody2D.new()
var indoor_floor := StaticBody2D.new()
var bridge_body := StaticBody2D.new()
var atmosphere := AudioStreamPlayer.new()
var effects: Array[AudioStreamPlayer] = []
var clips := {}
var glaze := ShaderMaterial.new()
var voice := 0
var boards: int = 0
var indoors := false
var muted := false
var playing := false
var facing := 1.0
var auto_save := 0.0
var last_step := 0.0
var jump_buffer := 0.0
var coyote := 0.0
var use_throwaway_save := false
var return_to_book := false
var hand_left := 0.0
var started_once := false

func floor_y(x: float) -> float:
	for i in range(1,PROFILE.size()):
		var b: Vector2 = PROFILE[i]
		if x <= b.x:
			var a: Vector2 = PROFILE[i-1]
			return lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,x),0.0,1.0))
	return PROFILE[-1].y

func _ready() -> void:
	use_throwaway_save = '--test-run' in OS.get_cmdline_user_args()
	var record := load_progress()
	journey = Journey.new(record.get('journey',{}))
	var radio_save:Variant=record.get('listening',{})
	listening=Listening.new(radio_save if radio_save is Dictionary else {})
	var bay_save:Variant=record.get('bay',{})
	bay=Bay.new()
	bay.prepare(bay_save if bay_save is Dictionary else {})
	add_child(bay)
	bay.docked.connect(return_from_bay)
	bay.changed.connect(store_progress)
	bay.sounded.connect(func(cue:String):sound(cue,-19))
	if bay_save is Dictionary and bay_save.get('at_sea',false)==true:resume_at_sea=bay_save
	network_read=record.get('network_read',false)==true
	boards = journey.state.bridge.boards
	var sky := Horizon.new()
	sky.name = 'Horizon'
	add_child(sky)
	village = Village.new()
	add_child(village)
	props = Props.new()
	add_child(props)
	side_paths=SidePaths.new()
	add_child(side_paths)
	listening.configure_locations(side_paths.stations)
	room = Mailroom.new()
	room.z_index = -15
	add_child(room)
	setup_physics()
	setup_input()
	setup_sound()
	setup_pigment()
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	hud = FieldBook.new()
	layer.add_child(hud)
	dial=Dial.new()
	layer.add_child(dial)
	dial.size=Vector2(360,252)
	dial.position=Vector2(765,91)
	dial.command.connect(radio_action)
	terminal=Terminal.new()
	layer.add_child(terminal)
	terminal.closed.connect(close_terminal)
	terminal.chosen_reply.connect(reply_to_station)
	terminal.read_message.connect(func(id: String):
		terminal.hide()
		show_entry(id,false)
		return_to_terminal=true)
	receiver=Receiver.new()
	add_child(receiver)
	hud.start_requested.connect(begin)
	hud.journal_requested.connect(open_book)
	hud.close_requested.connect(close_panel)
	hud.action_requested.connect(use_nearby)
	hud.entry_requested.connect(read_by_index)
	hud.sound_requested.connect(toggle_sound)
	muted = record.get('muted',false) == true
	hud.is_muted = muted
	var restored := not record.is_empty()
	hud.resumed = restored
	var inside: bool = record.get('indoors',false) == true
	var x := float(record.get('x',244.0))
	if not is_finite(x) or (not inside and x>2250 and x<2505) or (not inside and x>2500 and boards<3):
		x = 2200.0
	set_location(inside,x)
	if not inside and record.has('y'):
		var altitude:=float(record.y)
		if is_finite(altitude) and altitude>=-325 and altitude<=128 and not (x>2255 and x<2505):
			body.position.y=altitude
	camera.enabled = true
	add_child(camera)
	camera.position = camera_goal()
	get_window().focus_exited.connect(lost_focus)
	update_display()

func setup_pigment() -> void:
	var paper := CanvasLayer.new()
	paper.layer = 2
	add_child(paper)
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glaze.shader = preload('res://art/paper.gdshader')
	surface.material = glaze
	paper.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup_physics() -> void:
	add_child(outdoor_terrain)
	add_child(indoor_floor)
	add_child(bridge_body)
	for interval in [Vector2(-150,2260),Vector2(2500,3550)]:
		var x: float = interval.x
		while x < interval.y:
			var nx := minf(x+20,interval.y)
			add_surface(outdoor_terrain,Vector2(x,floor_y(x)),Vector2(nx,floor_y(nx)))
			x = nx
	add_surface(bridge_body,Vector2(2258,floor_y(2260)),Vector2(2502,floor_y(2500)))
	add_surface(indoor_floor,Vector2(-60,0),Vector2(870,0))
	var collider := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 10
	capsule.height = 43
	collider.shape = capsule
	collider.position = Vector2(0,-21.5)
	body.add_child(collider)
	body.floor_snap_length = 9
	body.floor_constant_speed = true
	body.z_index = 7
	add_child(body)
	avatar = Courier.new()
	body.add_child(avatar)

func add_surface(parent: StaticBody2D, a: Vector2, b: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var segment := SegmentShape2D.new()
	segment.a = a
	segment.b = b
	collision.shape = segment
	parent.add_child(collision)

func set_location(inside: bool, at_x: float) -> void:
	indoors = inside
	climbing.clear()
	side_paths.set_available(not inside)
	body.collision_mask=1
	room.visible = inside
	village.visible = not inside
	props.visible = not inside
	outdoor_terrain.collision_layer = 0 if inside else 1
	indoor_floor.collision_layer = 1 if inside else 0
	bridge_body.collision_layer = 1 if not inside and boards == 3 else 0
	var x := clampf(at_x,-24,829) if inside else clampf(at_x,62,3350)
	body.position = Vector2(x,-1 if inside else floor_y(x)-1)
	body.velocity = Vector2.ZERO
	jump_buffer = 0
	coyote = 0
	camera.position = camera_goal()
	village.postoffice_open = inside
	atmosphere.volume_db = -32 if inside else -21

func camera_goal() -> Vector2:
	if indoors:
		return Vector2(402,-154)
	var lead := facing*63.0 if playing else 110.0
	var base := floor_y(body.position.x)
	var height := base+clampf((body.position.y-base)*.77,-210,88)
	return Vector2(clampf(body.position.x+lead,465,3030),height-120)

func setup_input() -> void:
	var bindings := {'left':[KEY_A,KEY_LEFT],'right':[KEY_D,KEY_RIGHT],'jump':[KEY_SPACE,KEY_W,KEY_UP],'use':[KEY_E],'run':[KEY_SHIFT],'book':[KEY_J,KEY_TAB],'back':[KEY_ESCAPE],'go':[KEY_ENTER,KEY_KP_ENTER],'rise':[KEY_UP,KEY_W],'descend':[KEY_DOWN,KEY_S]}
	for id in bindings:
		var action_name := StringName('coast_'+id)
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for key in bindings[id]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action_name,event)

func setup_sound() -> void:
	for name_id in ['tideline','station','stamp','letter','wood','water','step']:
		var path := 'res://sound/%s.wav'%name_id
		if ResourceLoader.exists(path):
			clips[name_id] = load(path)
	add_child(atmosphere)
	if clips.has('tideline'):
		atmosphere.stream = clips.tideline
		atmosphere.finished.connect(func():
			if playing and not muted: atmosphere.play())
	for i in 5:
		var effect := AudioStreamPlayer.new()
		add_child(effect)
		effects.append(effect)

func sound(cue: String, gain: float = -12.0) -> void:
	if muted or not clips.has(cue): return
	var effect := effects[voice%effects.size()]
	voice+=1
	effect.pitch_scale=1.0
	effect.stream = clips[cue]
	effect.volume_db = gain
	effect.play()

func toggle_sound() -> void:
	muted = not muted
	hud.is_muted = muted
	if muted:
		atmosphere.stop()
		for effect in effects: effect.stop()
	elif playing:
		atmosphere.play()
	store_progress()

func begin() -> void:
	playing = true
	started_once = true
	hud.mode = 'route'
	if not muted: atmosphere.play()
	sound('station')
	if not resume_at_sea.is_empty():
		launch_skiff(0,resume_at_sea)
		resume_at_sea={}
		return
	if not journey.state.mail.taken:
		hud.inform('← → 行走　　E 进门　　空格 跳跃　　J 手记',7)

func lost_focus() -> void:
	if bay!=null and bay.is_active:
		bay.display.paused=true
		store_progress()
		return
	if playing and hud.mode == 'route':
		hud.mode = 'pause'
		body.velocity.x = 0
		avatar.speed = 0
		store_progress()

func _input(event: InputEvent) -> void:
	if hud == null: return
	if event is InputEventKey and event.echo: return
	if hud.mode == 'title':
		if event.is_action_pressed('coast_go') or event.is_action_pressed('coast_use'): begin()
		return
	if not playing: return
	if bay.is_active:
		bay.keyboard(event)
		return
	if hud.mode=='terminal':
		if event is InputEventKey and event.pressed: terminal.input_key(event.physical_keycode)
		return
	if hud.mode=='route' and listening.state.active!='' and event is InputEventKey and event.pressed:
		if event.physical_keycode==KEY_ESCAPE: radio_action('cancel'); return
		if event.physical_keycode==KEY_F: radio_action('filter'); return
		if event.physical_keycode==KEY_E:
			if listening.state.active=='aerial': radio_action('record')
			return
	if event.is_action_pressed('coast_back'):
		if hud.mode != 'route': close_panel()
		elif journey.state.activity != '':
			hud.inform(journey.action('cancel',body.position.x).message)
		else: hud.mode = 'pause'
		return
	if event.is_action_pressed('coast_book'):
		if hud.mode == 'book' or hud.mode == 'letter':
			hud.mode = 'route'
		else: open_book()
		return
	if hud.mode == 'book' and event is InputEventKey and event.pressed:
		if event.physical_keycode in [KEY_UP,KEY_W,KEY_DOWN,KEY_S] and not hud.entries.is_empty():
			var delta_row := 1 if event.physical_keycode in [KEY_DOWN,KEY_S] else -1
			hud.selected = clampi(hud.selected+delta_row,0,hud.entries.size()-1)
		elif event.is_action_pressed('coast_go') or event.is_action_pressed('coast_use'):
			read_by_index(hud.selected)
		return
	if hud.mode == 'pause' and event.is_action_pressed('coast_go'): close_panel()
	if hud.mode == 'letter' and (event.is_action_pressed('coast_go') or event.is_action_pressed('coast_use')): close_panel()
	elif hud.mode == 'route':
		if event.is_action_pressed('coast_jump'): jump_buffer = .14
		if event.is_action_pressed('coast_use'): use_nearby()

func nearest() -> Dictionary:
	if indoors:
		if absf(body.position.x-550)<=83: return {'id':'desk','label':'查看值班终端'}
		if absf(body.position.x-770)<=62: return {'id':'exit','label':'推门回到街上'}
		return {}
	if absf(body.position.y-floor_y(body.position.x))<18:
		if absf(body.position.x-860)<38:return {'id':'launch_harbor','label':'解缆，开小艇出海'}
		if absf(body.position.x-1919)<31:return {'id':'launch_garden','label':'从花房渡口出航'}
	var station: Dictionary=listening.nearest(body.position)
	if not station.is_empty(): return station
	if absf(body.position.y-floor_y(body.position.x))>37:
		return {}
	var found: Dictionary = journey.nearest(body.position.x)
	if found.get('id','') == 'postoffice': found.label = '推开邮局的门'
	return found

func use_nearby() -> void:
	if hud.mode != 'route': return
	if listening.state.active!='': return
	if journey.state.activity == 'signal':
		hud.inform(journey.action('cancel',body.position.x).message)
		return
	if journey.state.activity == 'harbor': return
	var near := nearest()
	if near.is_empty() or not body.is_on_floor(): return
	match str(near.id):
		'launch_harbor','launch_garden':
			launch_skiff(0 if near.id=='launch_harbor' else 1)
		'roof','cable','aerial':
			listening.interact(near.id,body.position)
			dial.feedback=''
			sound('station')
		'postoffice':
			set_location(true,737)
			facing=-1
			hud.inform('桌边那台终端，光标还在闪。')
			sound('wood',-18)
		'exit':
			set_location(false,333)
			sound('wood',-18)
		'desk':
			var first: bool = not journey.state.mail.taken
			var already_finished: bool=journey.state.finished
			var result: Dictionary = journey.interact('postoffice',320)
			hud.inform(result.message)
			if first: show_entry('route',false)
			elif journey.state.finished and not already_finished: show_entry('reply',false)
			else: open_terminal()
		_:
			var result: Dictionary = journey.interact(near.id,body.position.x)
			hud.inform(result.message)
	store_progress()
	update_display()

func launch_skiff(port:int,restore:Dictionary={}) -> void:
	if indoors or bay.is_active: return
	hud.hide()
	for item in [village,props,side_paths,body,get_node('Horizon')]:item.hide()
	bay.sail_from(port,restore)
	hud.mode='sailing'
	store_progress()

func return_from_bay(port:int) -> void:
	set_location(false,860 if port==0 else 1919)
	get_node('Horizon').show();body.show();hud.show()
	camera.enabled=true;camera.make_current()
	hud.mode='route'
	hud.inform('船绳系好了，潮水还在船底轻轻响。')
	update_display();store_progress()

func all_entries() -> Array:
	var entries:Array=journey.journal()+listening.journal()
	if bay.water.first_link:
		entries.append({'id':'bay_reply','title':'花房岸站 / 第一次接通','text':'北汐邮局，这里是花房。刚才有一串小灯顺着海面亮起来，我试了试话筒，竟然听见了你们窗外的钟。\n\n浮标是你放的吧？今晚下雨之前，我会把话筒拿到窗边，让你们也听听雨。\n——阿禾','unread':not network_read})
	return entries

func radio_action(id: String) -> void:
	var result: Dictionary=listening.action(id,body.position)
	dial.feedback=str(result.message)
	if id=='cancel':
		dial.sync({})
		receiver.dial({},false)

func open_terminal() -> void:
	var online: Dictionary={}
	for id in journey.state.mail.delivered: online[id]=true
	hud.mode='terminal'
	terminal.load_session(all_entries(),listening.reply_options(),online,listening.state.reply)

func close_terminal() -> void:
	terminal.hide()
	hud.mode='route'
	store_progress()

func reply_to_station(id: String) -> void:
	var at_desk:bool=indoors and absf(body.position.x-550)<=83
	var result:Dictionary=listening.reply(id,at_desk)
	if result.ok:
		terminal.hide()
		show_entry('shortwave_reply',false)
		return_to_terminal=true
		store_progress()

func open_book() -> void:
	hud.entries = all_entries()
	hud.selected = clampi(hud.selected,0,maxi(0,hud.entries.size()-1))
	hud.objective = journey.objective()
	hud.mode = 'book'
	dial.sync({})
	receiver.dial({},false)
	avatar.speed = 0

func read_by_index(index: int) -> void:
	if index>=0 and index<hud.entries.size(): show_entry(hud.entries[index].id,true)

func show_entry(id: String, from_book: bool) -> void:
	return_to_terminal=false
	var entry: Dictionary = listening.read_entry(id) if id.begins_with('shortwave_') else journey.read_entry(id)
	if id=='bay_reply' and bay.water.first_link:
		entry=all_entries().back()
		network_read=true
	if entry.is_empty(): return
	return_to_book = from_book
	hud.page_title = entry.title
	hud.page_text = entry.text
	hud.mode = 'letter'
	sound('letter')

func close_panel() -> void:
	if hud.mode=='letter' and return_to_terminal:
		return_to_terminal=false
		open_terminal()
	elif hud.mode=='letter' and return_to_book: open_book()
	else: hud.mode = 'route'
	store_progress()

func _physics_process(delta: float) -> void:
	if hud == null or not playing or hud.mode != 'route': return
	var direction := Input.get_axis('coast_left','coast_right')
	var busy: bool = journey.state.activity != '' or listening.state.active!=''
	if busy: direction = 0
	if absf(direction)>.1: facing = signf(direction)
	var speed := 270.0 if Input.is_action_pressed('coast_run') else 177.0
	var desired := direction*speed
	body.velocity.x = move_toward(body.velocity.x,desired,(1550.0 if direction==0 else 980.0)*delta)
	if body.is_on_floor(): coyote = .09
	else: coyote = maxf(0,coyote-delta)
	jump_buffer = maxf(0,jump_buffer-delta)
	if jump_buffer>0 and coyote>0 and not busy:
		body.velocity.y = -305
		jump_buffer = 0
		coyote = 0
	if move_on_ladder(delta):
		avatar.speed=0
	else:
		body.velocity.y = minf(780,body.velocity.y+985*delta)
		body.move_and_slide()
	body.position.x = clampf(body.position.x,-23,829) if indoors else clampf(body.position.x,60,3350)
	if body.position.y > 172 and not indoors:
		set_location(false,2210 if boards<3 else 2525)
		hud.inform('你攀着岸边的缆绳回到了石阶。')
	hand_left=maxf(0,hand_left-delta)
	avatar.facing=facing
	avatar.speed=body.velocity.x if body.is_on_floor() else 0.0
	if not climbing.is_empty():
		avatar.pose='climb'
		avatar.speed=Input.get_axis('coast_rise','coast_descend')*drag_speed()
	elif journey.state.activity=='harbor' and Input.is_action_pressed('coast_use'):
		avatar.pose='pull'
		avatar.facing=signf(1045-body.position.x) if absf(1045-body.position.x)>1 else -1
	elif journey.state.activity=='signal' or listening.state.active!='':
		avatar.pose='tune'
	elif not body.is_on_floor(): avatar.pose='jump'
	elif hand_left>0: avatar.pose='hand'
	else: avatar.pose='walk' 
	last_step += absf(body.velocity.x)*delta
	if body.is_on_floor() and last_step>75:
		last_step=0
		sound('step',-22)
	var controls := {'pull':Input.is_action_pressed('coast_use'),'signal_left':Input.is_action_pressed('coast_left'),'signal_right':Input.is_action_pressed('coast_right')}
	var events: Array = journey.step(delta,320.0 if indoors else body.position.x,controls)
	for event in events: handle_event(event)
	var tune:=clampf(Input.get_axis('coast_left','coast_right')+float(dial.tuning),-1,1)
	var radio_events:Array=listening.step(delta,Vector2(-600,-700) if indoors else body.position,{'tune':tune,'fine':Input.is_action_pressed('coast_run')})
	for event in radio_events:
		if event.type=='fragment':dial.feedback=event.text; sound('stamp',-19)
		if event.type=='message':
			radio_action('cancel')
			show_entry('shortwave_'+str(event.id),false)
			store_progress()
	camera.position = camera.position.lerp(camera_goal(),1-exp(-delta*4.2))
	auto_save+=delta
	if auto_save>=3:
		auto_save=0
		store_progress()
	update_display()

func move_on_ladder(delta: float) -> bool:
	if indoors or journey.state.activity != '' or listening.state.active!='': return false
	var vertical:=Input.get_axis('coast_rise','coast_descend')
	if climbing.is_empty():
		if absf(vertical)<.1: return false
		var near: Dictionary=side_paths.ladder_near(body.position)
		if near.is_empty(): return false
		if vertical<0 and body.position.y <= float(near.top)+1: return false
		if vertical>0 and body.position.y >= float(near.bottom)-1: return false
		climbing=near
		body.collision_mask=0
	var at_top: float=climbing.top
	var at_bottom: float=climbing.bottom
	body.position.x=climbing.x
	body.position.y=clampf(body.position.y+vertical*drag_speed()*delta,at_top-1,at_bottom-1)
	body.velocity=Vector2.ZERO
	jump_buffer=0.0
	if (vertical<0 and body.position.y<=at_top+.1) or (vertical>0 and body.position.y>=at_bottom-1.2):
		body.position.y=at_top-1 if vertical<0 else at_bottom-1
		climbing={}
		body.collision_mask=1
	return true

func drag_speed() -> float:
	return 143.0 if Input.is_action_pressed('coast_run') else 102.0

func handle_event(event: Dictionary) -> void:
	if event.type in ['collect','build','delivery','water','broadcast']:
		hand_left=.52
	match str(event.type):
		'collect','build': sound('wood')
		'water': sound('water')
		'broadcast': sound('station')
		'rope_slip': sound('wood'); hud.inform('绳子打滑了，松手缓一缓。')
		'haul': hud.inform('网箱靠岸了。湿信夹进了手记。' if event.hauls==1 else '网箱里又捞到一根结实的木料。',6); sound('stamp')
		'bloom': hud.inform('花房的窗开了，阿禾留了一封回信。',6); sound('letter')
		'signal_complete': hud.inform('海上传来三下回光，守灯人收到了信。',6); sound('letter')
		'finish': sound('station')
	if event.type in ['build','delivery','haul','bloom','finish','collect']: store_progress()

func update_display() -> void:
	var s: Dictionary = journey.state
	boards = s.bridge.boards
	bridge_body.collision_layer = 1 if not indoors and boards == 3 else 0
	var radio_view: Dictionary=listening.view()
	dial.sync(radio_view if hud.mode=='route' else {})
	receiver.dial(radio_view,not muted and hud.mode=='route')
	var answer: Dictionary=listening.ambience()
	side_paths.reply_light=answer.light
	if answer.mode!='unanswered' and not indoors and not listening.nearest(body.position).is_empty() and radio_view.is_empty() and s.time-last_music_contact>12:
		last_music_contact=s.time
		if answer.pitch>0 and not muted:
			var tone:=effects[voice%effects.size()]
			sound('station',-23)
			tone.pitch_scale=answer.pitch
	glaze.set_shader_parameter('morning',get_node('Horizon').morning)
	glaze.set_shader_parameter('indoor',1.0 if indoors else 0.0)
	glaze.set_shader_parameter('camera_offset',camera.position)
	village.apply_state(s)
	village.lighthouse_lit = s.signal.complete
	room.mail_taken = s.mail.taken
	room.replied = s.finished
	avatar.carrying_mail = s.mail.taken
	hud.deliveries = s.mail.delivered.size()
	hud.clock = '05:41' if s.finished else '%02d:%02d'%[3+int((17+int(s.time/12))/60),(17+int(s.time/12))%60]
	var x := body.position.x
	hud.region = '夜航邮局' if indoors else ('邮局街' if x<810 else ('南岸港口' if x<1475 else ('风信花房' if x<2070 else ('断潮桥' if x<2710 else '东岬灯塔'))))
	hud.prompt = '' if not radio_view.is_empty() else str(nearest().get('label',''))
	var access: Dictionary=side_paths.ladder_near(body.position)
	hud.climb_hint = '↑ ↓  爬梯' if not access.is_empty() else ''
	hud.activity = s.activity
	if s.activity == 'harbor':
		hud.instruction = '按住 E 收绳，张力过高时松手'
		hud.meter = s.harbor.tension
		hud.second_meter = s.harbor.height
		hud.stats = '绳索张力  %d%%      网箱高度  %d%%'%[int(100*hud.meter),int(100*hud.second_meter)]
	elif s.activity == 'signal':
		hud.instruction = '← → 转镜，对准小屋刻线 +18° 并稳住'
		hud.meter = (s.signal.angle+45.0)/90.0
		hud.second_meter = s.signal.lock
		hud.stats = '镜面  %+.0f°      回光  %d%%'%[s.signal.angle,int(100*s.signal.lock)]

func store_progress() -> void:
	if not started_once or use_throwaway_save: return
	var file := FileAccess.open(SAVE+'.tmp',FileAccess.WRITE)
	if file == null: return
	file.store_string(JSON.stringify({'journey':journey.save_data(),'listening':listening.save_data(),'bay':bay.save_data(),'network_read':network_read,'indoors':indoors,'x':body.position.x,'y':body.position.y,'muted':muted}))
	file.close()
	DirAccess.rename_absolute(SAVE+'.tmp',SAVE)

func load_progress() -> Dictionary:
	if use_throwaway_save or not FileAccess.file_exists(SAVE): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if parsed is Dictionary and parsed.get('journey') is Dictionary: return parsed
	return {}

func _exit_tree() -> void:
	if is_instance_valid(atmosphere):
		atmosphere.stop()
		atmosphere.stream=null
	for effect in effects:
		if is_instance_valid(effect):
			effect.stop()
			effect.stream=null
	clips.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and journey != null: store_progress()
