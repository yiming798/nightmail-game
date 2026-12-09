extends Control
## Native HUD and the station operator's folding notebook.
signal start_requested
signal journal_requested
signal sound_requested
signal action_requested
signal entry_requested(index: int)
signal close_requested

var mode := "title"
var region := "北汐邮局"
var clock := "03:17"
var objective := "走进邮局，查看桌上的终端。"
var climb_hint := ""
var prompt := ""
var notice := ""
var notice_left := 0.0
var entries: Array = []
var selected := 0
var deliveries := 0
var activity := ""
var stats := ""
var instruction := ""
var meter := 0.0
var second_meter := 0.0
var is_muted := false
var resumed := false
var page_text := ""
var page_title := ""
var hot: Array = []
var normal: Font = preload('res://type/NotoSansCJKsc-Regular.otf')
var serif: Font = preload('res://type/NotoSerifCJKsc-Regular.otf')
var mono: Font = ThemeDB.fallback_font
const CREAM := Color('#f1ecdc')
const INK := Color('#294849')
const BLUE := Color('#476d70')
const RED := Color('#a76f58')
const DIM := Color('#70807b')
const RULE := Color('#c9c6b3')

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

func _process(delta: float) -> void:
	notice_left = maxf(0.0, notice_left-delta)
	queue_redraw()

func inform(message: String, duration: float = 4.5) -> void:
	if not message.strip_edges().is_empty():
		notice = message
		notice_left = duration

func label(at: Vector2, caption: String, pixels: int, color: Color, font: Font = null) -> void:
	draw_string(normal if font == null else font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

func paragraph(at: Vector2, caption: String, max_width: int, pixels: int, color: Color, font: Font = null) -> void:
	draw_multiline_string(normal if font == null else font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, max_width, pixels, -1, color, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)

func button(rect: Rect2, caption: String, id: String, bg: Color, fg: Color, pixels: int = 17) -> void:
	var hovered := rect.has_point(get_local_mouse_position())
	draw_rect(rect, bg.lightened(.07) if hovered else bg)
	draw_rect(rect,Color(fg,.22),false,1)
	if hovered:
		draw_line(rect.position+Vector2(1,rect.size.y-1),rect.end-Vector2(1,1),RED,2)
	draw_string(normal, rect.position+Vector2(0,rect.size.y*.5+pixels*.36),caption,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pixels,fg)
	hot.append([rect,id])

func keycap(at: Vector2, caption: String, width: float = 28.0, tint: Color = CREAM) -> void:
	var rect := Rect2(at,Vector2(width,22))
	draw_rect(rect,Color(tint,.07))
	draw_rect(rect,Color(tint,.34),false,1)
	draw_string(normal,at+Vector2(0,15),caption,HORIZONTAL_ALIGNMENT_CENTER,width,12,tint)

func postal_mark(at: Vector2, radius: float, tint: Color) -> void:
	draw_arc(at,radius,0,TAU,48,tint,1,true)
	draw_arc(at,radius-3.0,.25,PI+2.6,40,Color(tint,.48),.7,true)
	var envelope := Rect2(at-Vector2(radius*.49,radius*.31),Vector2(radius*.98,radius*.62))
	draw_rect(envelope,tint,false,.9)
	draw_line(envelope.position,at+Vector2(0,2),tint,.9,true)
	draw_line(Vector2(envelope.end.x,envelope.position.y),at+Vector2(0,2),tint,.9,true)

func paper(rect: Rect2) -> void:
	var p := rect.position
	var s := rect.size
	draw_rect(Rect2(p+Vector2(5,8),s),Color(INK,.17))
	draw_rect(Rect2(p+Vector2(2,3),s),Color('#d8d4c3'))
	var edge := PackedVector2Array([p+Vector2(0,1),p+Vector2(s.x*.34,0),p+Vector2(s.x-1,1),p+Vector2(s.x,s.y-2),p+Vector2(s.x*.65,s.y),p+Vector2(1,s.y-1)])
	draw_colored_polygon(edge,CREAM)
	draw_line(p+Vector2(2,2),p+Vector2(s.x-2,2),Color('#faf7ed'),1)
	draw_line(p+Vector2(2,s.y-2),p+Vector2(s.x-2,s.y-1),RULE,.8,true)
	for i in 145:
		var at := p+Vector2(8+fposmod(i*73.17,s.x-18),8+fposmod(i*47.31,s.y-18))
		draw_line(at,at+Vector2(1.5+float(i%4),.25),Color(INK,.035),.6,true)

func _gui_input(event: InputEvent) -> void:
	if mode == 'book' and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		selected = clampi(selected+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1),0,maxi(0,entries.size()-1))
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for item in hot:
			if item[0].has_point(event.position):
				match str(item[1]):
					'start': start_requested.emit()
					'journal': journal_requested.emit()
					'sound': sound_requested.emit()
					'act': action_requested.emit()
					'close': close_requested.emit()
					_: entry_requested.emit(int(item[1]))
				accept_event()
				return

func _draw() -> void:
	hot.clear()
	match mode:
		'terminal': return
		'title': draw_title()
		'book': draw_book()
		'pause': draw_pause()
		'letter': draw_letter()
		_: draw_route()

func draw_title() -> void:
	for i in 100:
		var alpha := .88 * pow(1.0-float(i)/100,1.6)
		draw_rect(Rect2(i*8,0,8,size.y),Color(.09,.18,.20,alpha))
	postal_mark(Vector2(85,108),22,Color('#d2c3a5'))
	label(Vector2(122,113),'北 汐 通 信 局     /     夜 班',14,CREAM)
	draw_line(Vector2(64,158),Vector2(348,158),Color(CREAM,.3),.8)
	draw_line(Vector2(64,158),Vector2(110,158),Color('#c49678'),1.5)
	label(Vector2(58,257),'凌晨三点',65,CREAM,serif)
	label(Vector2(58,337),'的互联网',65,CREAM,serif)
	label(Vector2(65,380),'NORTH TIDES   /   03:17 AM',14,Color('#d7c8ac'),mono)
	button(Rect2(64,440,232,50),'接着送信    →' if resumed else '接过夜班    →','start',CREAM,INK,18)
	keycap(Vector2(64,510),'Enter',49)
	label(Vector2(126,526),'进入',13,CREAM)
	label(Vector2(65,size.y-36),'北汐邮路',13,Color(CREAM,.72),serif)

func draw_route() -> void:
	var shade := Color(INK,.88)
	var region_width := maxf(218,normal.get_string_size(region,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+111)
	draw_rect(Rect2(26,24,region_width,42),shade)
	draw_line(Vector2(26,24),Vector2(62,24),Color('#c49678'),1.4)
	label(Vector2(40,51),clock,15,Color('#d8c9ad'),mono)
	draw_line(Vector2(99,36),Vector2(99,53),Color(CREAM,.28),.8)
	label(Vector2(113,52),region,16,CREAM,serif)
	var journal := Rect2(size.x-161,24,135,38)
	button(journal,'','journal',shade,CREAM,15)
	label(journal.position+Vector2(12,25),'邮差手记',15,CREAM)
	keycap(journal.position+Vector2(101,8),'J',23)
	if not climb_hint.is_empty() and activity.is_empty():
		draw_rect(Rect2(26,size.y-62,126,36),shade)
		if climb_hint.begins_with('↑ ↓'):
			keycap(Vector2(35,size.y-55),'↑ ↓',38)
			label(Vector2(84,size.y-38),climb_hint.trim_prefix('↑ ↓').strip_edges(),14,CREAM)
		else:
			label(Vector2(38,size.y-38),climb_hint,14,CREAM)
	if not prompt.is_empty() and activity.is_empty():
		var w := minf(720,normal.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+77)
		var r := Rect2((size.x-w)*.5,size.y-70,w,42)
		button(r,'','act',shade,CREAM,16)
		keycap(r.position+Vector2(10,10),'E',27)
		label(r.position+Vector2(49,27),prompt,16,CREAM)
	if notice_left>0 and not notice.is_empty() and activity.is_empty():
		var w := minf(size.x-120,normal.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+44)
		var r := Rect2((size.x-w)*.5,84,w,36)
		draw_rect(Rect2(r.position+Vector2(1,3),r.size),Color(INK,.15))
		draw_rect(r,CREAM)
		draw_line(r.position,r.position+Vector2(0,r.size.y),RED,2)
		draw_string(normal,r.position+Vector2(0,24),notice,HORIZONTAL_ALIGNMENT_CENTER,w,15,INK)
	if not activity.is_empty():
		var x := 26.0
		var y := size.y-145.0
		draw_rect(Rect2(x,y,402,119),shade)
		draw_line(Vector2(x,y),Vector2(x+36,y),RED,1.5)
		var hint := instruction
		if instruction.begins_with('按住 E'):
			label(Vector2(x+14,y+27),'按住',14,CREAM)
			keycap(Vector2(x+48,y+10),'E',25)
			hint = instruction.trim_prefix('按住 E').strip_edges()
			label(Vector2(x+84,y+27),hint,14,CREAM)
		elif instruction.begins_with('← →'):
			keycap(Vector2(x+14,y+10),'← →',42)
			hint = instruction.trim_prefix('← →').strip_edges()
			label(Vector2(x+66,y+27),hint,14,CREAM)
		else:
			label(Vector2(x+14,y+27),hint,14,CREAM)
		for i in 2:
			var yy := y+45+i*18
			var amount := clampf(meter if i==0 else second_meter,0,1)
			draw_rect(Rect2(x+14,yy,374,4),Color(CREAM,.15))
			draw_rect(Rect2(x+14,yy,374*amount,4),Color('#c49c7e') if i==0 else Color('#abc0b7'))
		label(Vector2(x+14,y+94),stats,13,CREAM)
		keycap(Vector2(x+323,y+80),'Esc',34)
		label(Vector2(x+368,y+96),'退',12,CREAM)

func paper_rect() -> Rect2:
	return Rect2((size.x-830)*.5,(size.y-494)*.5,830,494)

func draw_book() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.64))
	var p := paper_rect().position
	paper(paper_rect())
	draw_rect(Rect2(p+Vector2(-4,4),Vector2(5,486)),RED)
	draw_rect(Rect2(p+Vector2(9,3),Vector2(299,487)),Color('#e9e5d6'))
	for i in 10:
		var alpha := .075*(1.0-float(i)/10)
		draw_rect(Rect2(p+Vector2(309+i,3),Vector2(1,487)),Color(INK,alpha))
	draw_line(p+Vector2(312,12),p+Vector2(312,481),Color('#b9bcae'),.8)
	for y in [47,247,447]:
		draw_line(p+Vector2(308,y-4),p+Vector2(317,y+3),Color('#b6aa8f'),1,true)
	label(p+Vector2(34,57),'夜班手记',31,INK,serif)
	label(p+Vector2(35,86),'NORTH TIDES  /  '+clock,12,DIM,mono)
	draw_line(p+Vector2(34,105),p+Vector2(281,105),RULE,.8)
	paragraph(p+Vector2(34,137),objective,246,17,INK)
	draw_line(p+Vector2(34,232),p+Vector2(281,232),RULE,.8)
	label(p+Vector2(34,260),'已送出的信     %d / 3'%deliveries,15,RED)
	keycap(p+Vector2(34,295),'← →',43,INK)
	label(p+Vector2(85,312),'或',13,DIM)
	keycap(p+Vector2(106,295),'A D',36,INK)
	label(p+Vector2(152,312),'行走',14,DIM)
	keycap(p+Vector2(34,329),'Shift',43,INK)
	label(p+Vector2(86,346),'快跑',14,DIM)
	keycap(p+Vector2(156,329),'空格',36,INK)
	label(p+Vector2(202,346),'跳跃',14,DIM)
	keycap(p+Vector2(34,363),'E',26,INK)
	label(p+Vector2(71,380),'操作',14,DIM)
	keycap(p+Vector2(156,363),'J',26,INK)
	label(p+Vector2(193,380),'收起手记',14,DIM)
	button(Rect2(p+Vector2(34,417),Vector2(135,35)),'声音  '+('关' if is_muted else '开'),'sound',BLUE,CREAM,14)
	label(p+Vector2(270,474),'01',11,DIM,mono)
	label(p+Vector2(345,57),'收到的信',25,INK,serif)
	button(Rect2(p+Vector2(735,28),Vector2(65,31)),'收起','close',Color('#e5e4d7'),INK,13)
	draw_line(p+Vector2(345,80),p+Vector2(798,80),RULE,.8)
	var offset := 99.0
	if entries.is_empty():
		postal_mark(p+Vector2(563,211),25,Color(DIM,.38))
		paragraph(p+Vector2(345,281),'邮局桌上的终端还亮着。',421,18,DIM,serif)
	var start_index := maxi(0,selected-7)
	for i in range(start_index,mini(start_index+8,entries.size())):
		var e: Dictionary = entries[i]
		var r := Rect2(p+Vector2(344,offset),Vector2(446,37))
		var active := i==selected
		if active or r.has_point(get_local_mouse_position()):
			draw_rect(r,Color('#dde2d8') if active else Color('#e7e8dc'))
		if active:
			draw_line(r.position+Vector2(0,5),r.position+Vector2(0,32),RED,2)
		label(r.position+Vector2(12,24),'%02d'%(i+1),12,RED if active else DIM,mono)
		var caption := str(e.get('title','信件'))
		var pixels := 15
		while pixels>12 and normal.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>375:
			pixels-=1
		label(r.position+Vector2(43,25),caption,pixels,INK)
		if e.get('unread',false):
			draw_circle(r.position+Vector2(435,19),2.4,RED)
		draw_line(r.position+Vector2(10,37),r.end,Color(RULE,.64),.8)
		hot.append([r,str(i)])
		offset+=39
	if entries.size()>8:
		var track := p+Vector2(803,99)
		draw_line(track,track+Vector2(0,310),Color(RULE,.6),2)
		var thumb := 310.0*8.0/entries.size()
		draw_line(track+Vector2(0,(310-thumb)*start_index/(entries.size()-8)),track+Vector2(0,(310-thumb)*start_index/(entries.size()-8)+thumb),DIM,2)
	draw_line(p+Vector2(345,441),p+Vector2(798,441),RULE,.8)
	keycap(p+Vector2(345,452),'↑ ↓',34,DIM)
	label(p+Vector2(387,468),'选择',12,DIM)
	keycap(p+Vector2(430,452),'Enter',44,DIM)
	label(p+Vector2(484,468),'打开',12,DIM)
	label(p+Vector2(715,470),'%02d / %02d'%[mini(selected+1,entries.size()),entries.size()],12,DIM,mono)

func draw_letter() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.64))
	var p := Vector2((size.x-644)*.5,(size.y-514)*.5)
	paper(Rect2(p,Vector2(644,514)))
	draw_line(p+Vector2(23,25),p+Vector2(23,491),Color(RED,.12),.8)
	label(p+Vector2(44,51),'北 汐 邮 路',14,RED)
	postal_mark(p+Vector2(573,43),19,Color(RED,.58))
	draw_line(p+Vector2(44,75),p+Vector2(598,75),RULE,.8)
	var title_size := 30
	while title_size>22 and serif.get_string_size(page_title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x>554:
		title_size-=1
	label(p+Vector2(44,130),page_title,title_size,INK,serif)
	paragraph(p+Vector2(44,177),page_text,553,18,INK,serif)
	draw_line(p+Vector2(44,436),p+Vector2(599,436),Color(RULE,.7),.8)
	label(p+Vector2(44,478),'北汐通信局',12,DIM,serif)
	button(Rect2(p+Vector2(456,455),Vector2(143,36)),'收好这封信','close',BLUE,CREAM,15)

func draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.73))
	var cx := size.x*.5
	postal_mark(Vector2(cx,177),24,Color('#c9b79b'))
	draw_string(serif,Vector2(cx-180,256),'夜班暂歇',HORIZONTAL_ALIGNMENT_CENTER,360,39,CREAM)
	draw_line(Vector2(cx-107,281),Vector2(cx+107,281),Color(CREAM,.27),.8)
	button(Rect2(cx-107,306,214,46),'','close',CREAM,INK)
	label(Vector2(cx-73,336),'继续走',17,INK)
	keycap(Vector2(cx+29,318),'Enter',49,INK)
	button(Rect2(cx-107,368,214,42),'翻开手记','journal',Color(INK,.5),CREAM,16)
