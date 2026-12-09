extends Control
## A pocket receiver; pointer controls mirror the keyboard tuning loop.
signal command(id: String)
var tuning := 0.0
var fine := false
var data := {}
var feedback := ''
var font: Font = preload('res://type/NotoSansCJKsc-Regular.otf')
var serif: Font = preload('res://type/NotoSerifCJKsc-Regular.otf')
var hits: Dictionary = {}
const INK := Color('#294849')
const PANEL := Color('#dedcce')
const DIAL := Color('#294a46')
const GOLD := Color('#c39b78')
const MILK := Color('#f1ecdc')

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	hide()

func sync(state: Dictionary) -> void:
	data=state
	visible=not data.is_empty()
	if not visible:
		tuning=0
		fine=false
	queue_redraw()

func text(at: Vector2,s: String,px: int,ink: Color,face: Font = null) -> void:
	draw_string(font if face==null else face,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func knob(at: Vector2,dir: int) -> void:
	var rect:=Rect2(at-Vector2(25,25),Vector2(50,50))
	draw_circle(at+Vector2(0,2),20,Color(INK,.18))
	draw_circle(at,19,INK)
	draw_circle(at,16,Color('#7d8274') if rect.has_point(get_local_mouse_position()) else Color('#697668'))
	draw_arc(at,16,PI,TAU,24,Color(MILK,.55),.9,true)
	for i in 9:
		var angle_tick:=PI*.7+i*PI*.2
		draw_line(at+Vector2.from_angle(angle_tick)*17,at+Vector2.from_angle(angle_tick)*19,Color(MILK,.27),.7,true)
	var angle:=lerpf(-2.4,.5,inverse_lerp(float(data.min),float(data.max),float(data.frequency)))
	draw_line(at+Vector2.from_angle(angle)*10,at+Vector2.from_angle(angle)*14,GOLD,1.7,true)
	hits['left' if dir<0 else 'right']=rect

func keycap(at: Vector2,caption: String,width: float,active: bool=false) -> void:
	draw_rect(Rect2(at,Vector2(width,20)),Color(GOLD,.23) if active else Color(INK,.035))
	draw_rect(Rect2(at,Vector2(width,20)),Color(INK,.32),false,.8)
	draw_string(font,at+Vector2(0,14),caption,HORIZONTAL_ALIGNMENT_CENTER,width,11,INK)

func _draw() -> void:
	if data.is_empty(): return
	hits.clear()
	var w:=size.x
	draw_rect(Rect2(3,5,w-5,size.y-6),Color(INK,.28))
	draw_rect(Rect2(0,0,w-5,size.y-6),PANEL)
	draw_rect(Rect2(1,1,w-7,size.y-8),Color(INK,.22),false,.8)
	draw_line(Vector2(2,2),Vector2(w-8,2),MILK,1)
	draw_line(Vector2(17,40),Vector2(w-23,40),Color(INK,.16),.8)
	for i in 42:
		var at:=Vector2(9+fposmod(i*47.31,w-25),7+fposmod(i*31.71,size.y-22))
		draw_line(at,at+Vector2(2.5,.2),Color(INK,.04),.6,true)
	text(Vector2(19,29),data.title,18,INK,serif)
	keycap(Vector2(w-71,12),'Esc',30)
	text(Vector2(w-33,27),'×',15,INK)
	hits.close=Rect2(w-78,5,67,34)
	draw_rect(Rect2(16,47,w-38,81),Color('#a6aea0'))
	draw_rect(Rect2(18,49,w-42,77),DIAL)
	draw_line(Vector2(19,50),Vector2(w-25,50),Color('#183b36'),1)
	var left:=32.0;var width:=w-70.0
	for i in 41:
		var xx:=left+width*i/40.0
		var line_size:=12 if i%5==0 else 5
		draw_line(Vector2(xx,88),Vector2(xx,88+line_size),Color('#9caf9f'),.8,true)
	var fraction:=inverse_lerp(float(data.min),float(data.max),float(data.frequency))
	var needle:=left+fraction*width
	draw_line(Vector2(needle,82),Vector2(needle,104),GOLD,1.6,true)
	draw_circle(Vector2(needle,82),1.8,GOLD)
	text(Vector2(30,73),'%.3f MHz'%float(data.frequency),18,MILK)
	var progress:=int(data.progress*100)
	text(Vector2(w-130,72),'收录  %d%%'%progress,13,Color('#c6d0b8'))
	text(Vector2(31,119),'%.1f'%float(data.min),10,Color('#b6c5b4'))
	text(Vector2(w-62,119),'%.1f'%float(data.max),10,Color('#b6c5b4'))
	var strength:float=data.strength
	for i in 12:
		var bar_h:=2+i*.55
		draw_rect(Rect2(133+i*7,119-bar_h,4,bar_h),GOLD if i<float(strength)*12 else Color('#506b60'))
	knob(Vector2(48,157),-1);knob(Vector2(103,157),1)
	text(Vector2(43,162),'−',15,MILK);text(Vector2(98,162),'+',15,MILK)
	keycap(Vector2(140,138),'A / D',48)
	text(Vector2(198,153),'调频',13,INK)
	keycap(Vector2(140,163),'Shift',48,fine or Input.is_physical_key_pressed(KEY_SHIFT))
	text(Vector2(198,178),'细调',13,INK)
	for i in 7:
		draw_line(Vector2(w-71+i*5,144),Vector2(w-71+i*5,171),Color(INK,.15),1)
	var details: String=data.fragment
	if data.id=='aerial':
		details='E  录下这次呼叫' if data.pulse_open else '等呼叫灯亮起，按 E 录音'
	elif data.id=='cable':
		var filters:Dictionary={'off':'关闭','high':'高通','low':'低通'}
		details='F  切换滤波   ·   '+str(filters[data.filter])
	elif details.is_empty(): details='找最清楚的频率，松手听一会儿。'
	if data.id in ['aerial','cable']:
		var r:=Rect2(16,188,w-39,28)
		draw_rect(r,Color(INK,.07) if r.has_point(get_local_mouse_position()) else Color(INK,.035))
		draw_rect(r,Color(INK,.17),false,.8)
		hits['record' if data.id=='aerial' else 'filter']=r
		if data.id=='aerial':
			draw_circle(Vector2(w-36,202),4.5,Color('#7a8a75'))
			draw_circle(Vector2(w-36,202),3,GOLD if data.pulse_open else Color('#596e5f'))
	text(Vector2(23,207),details.left(25),13,INK)
	if not feedback.is_empty(): text(Vector2(20,236),feedback.left(27),12,Color('#916c58'))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:
			tuning=0
			return
		for id in hits:
			if hits[id].has_point(event.position):
				if id=='left' or id=='right': tuning=-1 if id=='left' else 1
				else: command.emit('cancel' if id=='close' else id)
				accept_event()
				return
