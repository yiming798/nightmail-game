extends Control
## The operator reads the local spool on an offline workstation.
signal closed
signal chosen_reply(id: String)
signal read_message(id: String)
var font: Font = preload('res://type/NotoSansCJKsc-Regular.otf')
var entries: Array=[]
var replies: Array=[]
var contacts: Dictionary={}
var current_reply: String=''
var tab:=0
var row:=0
var elapsed:=0.0
var hits: Array=[]
const PHOSPHOR:=Color('#bccfb9')
const DARK:=Color('#203d39')
const DIM:=Color('#87a08e')
const CASE:=Color('#c5c4b6')
const COPPER:=Color('#b18a6c')

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	hide()

func load_session(messages: Array, options: Array, online: Dictionary, previous: String) -> void:
	entries=messages
	replies=options
	contacts=online
	current_reply=previous
	tab=0;row=0;elapsed=0
	show();queue_redraw()

func _process(dt: float) -> void:
	if visible:
		elapsed+=dt
		queue_redraw()

func line(at: Vector2,text: String,px: int=17,ink: Color=PHOSPHOR) -> void:
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func options() -> Array:
	return entries if tab==1 else (replies if tab==2 else [])

func select_row(index:int) -> void:
	var items:=options()
	if index<0 or index>=items.size():return
	if tab==1:read_message.emit(items[index].id)
	elif tab==2:chosen_reply.emit(items[index].id)

func input_key(code:int) -> void:
	match code:
		KEY_ESCAPE,KEY_J,KEY_TAB: closed.emit()
		KEY_LEFT,KEY_A: tab=posmod(tab-1,3);row=0
		KEY_RIGHT,KEY_D: tab=posmod(tab+1,3);row=0
		KEY_UP,KEY_W: row=maxi(0,row-1)
		KEY_DOWN,KEY_S: row=mini(maxi(0,options().size()-1),row+1)
		KEY_ENTER,KEY_KP_ENTER,KEY_E:select_row(row)
	queue_redraw()

func key_label(at: Vector2, caption: String, width: float) -> void:
	draw_rect(Rect2(at,Vector2(width,22)),Color(DIM,.4),false,.8)
	draw_string(font,at+Vector2(0,15),caption,HORIZONTAL_ALIGNMENT_CENTER,width,12,PHOSPHOR)

func row_focus(rect: Rect2, active: bool) -> void:
	if active or rect.has_point(get_local_mouse_position()):
		draw_rect(rect,Color('#345149') if active else Color('#294740'))
	if active:
		draw_rect(rect,Color(PHOSPHOR,.4),false,.8)
		draw_line(rect.position+Vector2(0,4),rect.position+Vector2(0,rect.size.y-4),COPPER,2)
	else:
		draw_line(rect.position+Vector2(0,rect.size.y),rect.end,Color(DIM,.15),.8)

func _draw() -> void:
	hits.clear()
	var p:=(size-Vector2(756,485))*.5
	draw_rect(Rect2(Vector2.ZERO,size),Color(.09,.17,.18,.72))
	draw_rect(Rect2(p+Vector2(6,9),Vector2(756,485)),Color(DARK,.34))
	draw_rect(Rect2(p,Vector2(756,485)),CASE)
	draw_line(p+Vector2(2,2),p+Vector2(754,2),Color('#e3e1d4'),1)
	draw_line(p+Vector2(2,482),p+Vector2(754,482),Color('#969e91'),1)
	draw_rect(Rect2(p+Vector2(13,14),Vector2(730,440)),Color('#7d8a7c'))
	draw_rect(Rect2(p+Vector2(17,18),Vector2(722,433)),Color('#172e2b'))
	draw_rect(Rect2(p+Vector2(22,23),Vector2(712,422)),DARK)
	for i in 105:
		draw_line(p+Vector2(23,24+i*4),p+Vector2(733,24+i*4),Color(PHOSPHOR,.018),.6)
	line(p+Vector2(43,58),'北汐本地网  /  BBS-03',23)
	line(p+Vector2(568,54),'03:17  ·  LOCAL',13,DIM)
	draw_line(p+Vector2(43,71),p+Vector2(711,71),Color(DIM,.3),.8)
	for i in 3:
		var r:=Rect2(p+Vector2(43+i*178,84),Vector2(158,31))
		if tab==i or r.has_point(get_local_mouse_position()):
			draw_rect(r,Color('#345149') if tab==i else Color('#294740'))
		line(r.position+Vector2(12,22),['线路状态','收件目录','公共留言板'][i],15,PHOSPHOR if tab==i else DIM)
		if tab==i:
			draw_line(r.position+Vector2(1,31),r.end-Vector2(1,0),PHOSPHOR,1.2)
		hits.append([r,'tab',i])
	var close:=Rect2(p+Vector2(643,84),Vector2(69,31))
	if close.has_point(get_local_mouse_position()):draw_rect(close,Color('#345149'))
	draw_rect(close,Color(DIM,.4),false,.8)
	draw_string(font,close.position+Vector2(0,22),'下线',HORIZONTAL_ALIGNMENT_CENTER,close.size.x,14,PHOSPHOR)
	hits.append([close,'exit',0])
	if tab==0:
		line(p+Vector2(46,162),'值班记录   /   本机缓存',18)
		line(p+Vector2(46,203),'上行链路在 03:17 中断。镇上的分站仍可接收本地留言。',16)
		draw_line(p+Vector2(46,225),p+Vector2(709,225),Color(DIM,.22),.8)
		var names:Dictionary={'fisher':'港务站 / 阿舟','gardener':'花房 / 阿禾','keeper':'东岬站 / 老岑'}
		for i in 3:
			var id: String=names.keys()[i]
			var y:=256+i*40
			var received:bool=contacts.get(id,false)
			draw_arc(p+Vector2(53,y-6),3.5,0,TAU,16,PHOSPHOR if received else DIM,1,true)
			if received:draw_circle(p+Vector2(53,y-6),2,PHOSPHOR)
			line(p+Vector2(69,y),names[id],16)
			line(p+Vector2(558,y),'回执已到' if received else '等待回执',14,PHOSPHOR if received else DIM)
			draw_line(p+Vector2(46,y+13),p+Vector2(709,y+13),Color(DIM,.12),.8)
	elif tab==1:
		var start:=maxi(0,row-5)
		for i in range(start,mini(start+6,entries.size())):
			var r:=Rect2(p+Vector2(43,137+(i-start)*39),Vector2(665,35))
			row_focus(r,i==row)
			line(r.position+Vector2(12,24),'>' if i==row else '%02d'%(i+1),13,DIM)
			line(r.position+Vector2(46,24),str(entries[i].title),16)
			hits.append([r,'row',i])
		line(p+Vector2(632,385),'%02d / %02d'%[mini(row+1,entries.size()),entries.size()],12,DIM)
	else:
		if replies.is_empty():
			line(p+Vector2(46,163),'北汐留声板   /   等待接收',19)
			line(p+Vector2(46,216),'旧接收机分布在邮局屋顶、码头下层和东岬岩架。',16)
			line(p+Vector2(46,253),'听齐三个频带，给另一端留点什么。',16)
		else:
			line(p+Vector2(46,158),'给还醒着的人留一条回复。',19)
			for i in replies.size():
				var r:=Rect2(p+Vector2(43,182+i*51),Vector2(665,41))
				row_focus(r,i==row)
				line(r.position+Vector2(13,27),('●  ' if replies[i].id==current_reply else '›  ')+str(replies[i].label),16)
				hits.append([r,'row',i])
	draw_line(p+Vector2(43,395),p+Vector2(711,395),Color(DIM,.3),.8)
	key_label(p+Vector2(44,408),'← →',38)
	line(p+Vector2(91,424),'切换栏目',13,DIM)
	key_label(p+Vector2(226,408),'↑ ↓',38)
	line(p+Vector2(273,424),'选择',13,DIM)
	key_label(p+Vector2(376,408),'Enter',44)
	line(p+Vector2(429,424),'打开',13,DIM)
	key_label(p+Vector2(541,408),'Esc',34)
	line(p+Vector2(584,424),'下线',13,DIM)
	for i in 6:
		draw_line(p+Vector2(29+i*8,465),p+Vector2(29+i*8,472),Color('#879184'),1)
	for x in [15,741]:
		draw_circle(p+Vector2(x,470),2.1,Color('#8c9688'))
		draw_line(p+Vector2(x-1.3,470),p+Vector2(x+1.3,470),Color('#dcdaca'),.7)
	draw_circle(p+Vector2(710,469),4,Color('#7e8c7e'))
	draw_circle(p+Vector2(710,469),2.4,PHOSPHOR if fmod(elapsed,2)<1.7 else DIM)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for hit in hits:
			if hit[0].has_point(event.position):
				if hit[1]=='tab':tab=hit[2];row=0
				elif hit[1]=='row':row=hit[2];select_row(row)
				else:closed.emit()
				accept_event();queue_redraw();return
