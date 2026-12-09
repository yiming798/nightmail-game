extends Control
signal chart_toggled
signal buoy_used
signal dock_requested
signal resume_requested
var water
var boat
var chart_open:=false
var paused:=false
var message:=''
var message_left:=0.0
var font:Font=preload('res://type/NotoSansCJKsc-Regular.otf')
var serif:Font=preload('res://type/NotoSerifCJKsc-Regular.otf')
var buttons:=[]
const INK:=Color('#294849')
const PAPER:=Color('#f1ecdc')
const OXIDE:=Color('#a76f58')
const BRASS:=Color('#c4a180')
const RULE:=Color('#c6c9b9')

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_PASS

func inform(text:String,seconds:=5.0) -> void:
	message=text;message_left=seconds

func _process(delta:float) -> void:
	message_left=maxf(0,message_left-delta);queue_redraw()

func label(at:Vector2,text:String,px:int=16,tint:Color=PAPER,typeface:Font=null) -> void:
	draw_string(font if typeface==null else typeface,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func button(r:Rect2,text:String,id:String,bg:Color=INK,fg:Color=PAPER) -> void:
	var hovered:=r.has_point(get_local_mouse_position())
	draw_rect(r,bg.lightened(.07) if hovered else bg)
	draw_rect(r,Color(fg,.22),false,.8)
	if hovered:draw_line(r.position+Vector2(1,r.size.y-1),r.end-Vector2(1,1),OXIDE,2)
	draw_string(font,r.position+Vector2(0,r.size.y*.5+5.4),text,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,15,fg)
	buttons.append([r,id])

func keycap(at:Vector2,text:String,width:float=28,tint:Color=PAPER) -> void:
	draw_rect(Rect2(at,Vector2(width,22)),Color(tint,.07))
	draw_rect(Rect2(at,Vector2(width,22)),Color(tint,.34),false,.8)
	draw_string(font,at+Vector2(0,15),text,HORIZONTAL_ALIGNMENT_CENTER,width,12,tint)

func action_button(r:Rect2,key:String,text:String,id:String) -> void:
	button(r,'',id,Color(INK,.88))
	keycap(r.position+Vector2(10,10),key,27)
	label(r.position+Vector2(49,27),text,15)

func _draw() -> void:
	buttons.clear()
	if water==null or boat==null:return
	if paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.7))
		var center:=size*.5
		draw_arc(center+Vector2(0,-107),20,0,TAU,40,BRASS,.9,true)
		draw_line(center+Vector2(-10,-107),center+Vector2(10,-107),BRASS,1)
		draw_line(center+Vector2(0,-117),center+Vector2(0,-97),BRASS,1)
		draw_string(serif,center+Vector2(-160,-32),'停在潮声里',HORIZONTAL_ALIGNMENT_CENTER,320,33,PAPER)
		draw_line(center+Vector2(-107,-6),center+Vector2(107,-6),Color(PAPER,.27),.8)
		var r:=Rect2(center+Vector2(-107,17),Vector2(214,46))
		button(r,'','resume',PAPER,INK)
		label(r.position+Vector2(23,30),'继续行船',17,INK)
		keycap(r.position+Vector2(139,12),'Enter',49,INK)
		return
	if chart_open:
		draw_chart();return
	var shade:=Color(INK,.88)
	draw_rect(Rect2(26,24,244,42),shade)
	draw_line(Vector2(26,24),Vector2(62,24),BRASS,1.4)
	label(Vector2(40,52),'北汐内湾',18,PAPER,serif)
	draw_line(Vector2(129,36),Vector2(129,53),Color(PAPER,.28),.8)
	label(Vector2(143,51),'浮标   %d / 4'%(4-water.buoys.size()),14,Color('#d8c9ad'))
	var chart_button:=Rect2(size.x-159,24,133,38)
	button(chart_button,'','chart',shade)
	label(chart_button.position+Vector2(12,25),'航路图',15)
	keycap(chart_button.position+Vector2(96,8),'M',25)
	var origin:=Vector2(26,size.y-70)
	draw_rect(Rect2(origin,Vector2(348,44)),shade)
	label(origin+Vector2(13,28),'帆',15)
	for i in 8:
		draw_rect(Rect2(origin+Vector2(42+i*8,24-i*.9),Vector2(4,7+i*.9)),BRASS if i<ceili(boat.sail*8) else Color(PAPER,.2))
	keycap(origin+Vector2(122,11),'W / S',43)
	label(origin+Vector2(174,28),'张收帆',13)
	keycap(origin+Vector2(232,11),'A / D',43)
	label(origin+Vector2(285,28),'掌舵',13)
	var port:int=water.docks_at(boat.position)
	if port!=-1:
		action_button(Rect2(size.x-263,size.y-68,237,42),'E','靠岸 · '+('南岸港口' if port==0 else '花房渡口'),'dock')
	else:
		action_button(Rect2(size.x-249,size.y-68,223,42),'B','收回近旁浮标' if water.nearest_buoy(boat.position,63)>=0 else '布放通信浮标','buoy')
	if message_left>0:
		var width:=minf(size.x-110,font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+44)
		var r:=Rect2((size.x-width)*.5,84,width,36)
		draw_rect(Rect2(r.position+Vector2(1,3),r.size),Color(INK,.15))
		draw_rect(r,PAPER)
		draw_line(r.position,r.position+Vector2(0,36),OXIDE,2)
		draw_string(font,r.position+Vector2(0,24),message,HORIZONTAL_ALIGNMENT_CENTER,width,15,INK)

func draw_chart() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,.62))
	var p:=(size-Vector2(924,567))*.5
	draw_rect(Rect2(p+Vector2(5,7),Vector2(924,567)),Color(INK,.24))
	draw_rect(Rect2(p+Vector2(2,3),Vector2(924,567)),Color('#d4d3c2'))
	var paper_edge:=PackedVector2Array([p+Vector2(0,1),p+Vector2(923,0),p+Vector2(924,564),p+Vector2(592,567),p+Vector2(1,566)])
	draw_colored_polygon(paper_edge,PAPER)
	draw_line(p+Vector2(2,2),p+Vector2(922,2),Color('#faf7ed'),1)
	for i in 165:
		var grain:=p+Vector2(8+fposmod(i*71.73,904),8+fposmod(i*43.37,547))
		draw_line(grain,grain+Vector2(2.5,.2),Color(INK,.035),.6,true)
	label(p+Vector2(28,43),'北汐内湾 · 通信航路图',26,INK,serif)
	var close:=Rect2(p+Vector2(789,17),Vector2(108,33))
	button(close,'','chart',Color('#e2e4d7'),INK)
	label(close.position+Vector2(13,23),'收起',14,INK)
	keycap(close.position+Vector2(71,6),'M',24,INK)
	var map_rect:=Rect2(p+Vector2(28,68),Vector2(673,465))
	draw_rect(map_rect.grow(4),Color('#a5b3a8'),false,.8)
	draw_rect(map_rect,Color('#b4c8c7'))
	var factor:=.261
	var origin:=map_rect.position+Vector2(18,20)
	for i in 10:
		var xx:=origin.x+i*66
		draw_line(Vector2(xx,map_rect.position.y),Vector2(xx,map_rect.end.y),Color(INK,.10),.7)
		draw_line(Vector2(xx,map_rect.position.y-4),Vector2(xx,map_rect.position.y),Color(INK,.3),.8)
		draw_line(Vector2(xx,map_rect.end.y),Vector2(xx,map_rect.end.y+4),Color(INK,.3),.8)
	for i in 6:
		var yy:=origin.y+i*80
		draw_line(Vector2(map_rect.position.x,yy),Vector2(map_rect.end.x,yy),Color(INK,.10),.7)
		draw_line(Vector2(map_rect.position.x-4,yy),Vector2(map_rect.position.x,yy),Color(INK,.3),.8)
		draw_line(Vector2(map_rect.end.x,yy),Vector2(map_rect.end.x+4,yy),Color(INK,.3),.8)
	var clip:=PackedVector2Array([map_rect.position,Vector2(map_rect.end.x,map_rect.position.y),map_rect.end,Vector2(map_rect.position.x,map_rect.end.y)])
	for shore in water.shores:
		var outline:=PackedVector2Array()
		for v in shore:outline.append(origin+v*factor)
		for shape in Geometry2D.intersect_polygons(outline,clip):
			draw_colored_polygon(shape,Color('#e0ddca'))
			var coast_line:PackedVector2Array=shape.duplicate()
			coast_line.append(coast_line[0])
			draw_polyline(coast_line,Color('#91a298'),.85,true)
	var fold_x:=map_rect.position.x+map_rect.size.x*.5
	draw_line(Vector2(fold_x-1,p.y+59),Vector2(fold_x-1,p.y+544),Color(INK,.045),2)
	draw_line(Vector2(fold_x+1,p.y+59),Vector2(fold_x+1,p.y+544),Color(PAPER,.22),1)
	var compass:=map_rect.position+Vector2(46,43)
	draw_arc(compass,12,0,TAU,32,Color(INK,.45),.7,true)
	draw_line(compass-Vector2(18,0),compass+Vector2(18,0),Color(INK,.55),.8)
	draw_line(compass-Vector2(0,19),compass+Vector2(0,16),Color(INK,.55),.8)
	draw_colored_polygon(PackedVector2Array([compass-Vector2(0,16),compass+Vector2(3,0),compass-Vector2(3,0)]),INK)
	label(compass+Vector2(-5,-23),'北',11,INK,serif)
	var nodes:Array[Vector2]=water.points()
	for edge in water.edges:
		var a:=origin+nodes[edge.x]*factor;var b:=origin+nodes[edge.y]*factor
		draw_dashed_line(a,b,Color('#52796c') if water.online.has(edge.x) else Color('#8b998b'),1.3,5,true,true)
	var current:Vector2=origin+boat.position*factor
	for i in 96:
		var a:Vector2=current+Vector2.from_angle(i*TAU/96)*water.SPAN*factor
		var b:Vector2=current+Vector2.from_angle((i+1)*TAU/96)*water.SPAN*factor
		if map_rect.has_point(a) and map_rect.has_point(b):draw_line(a,b,Color(INK,.27),1,true)
	for i in nodes.size():
		var at:=origin+nodes[i]*factor
		if i<2:
			draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),PAPER)
			draw_rect(Rect2(at-Vector2(4,4),Vector2(8,8)),INK)
			label(at+Vector2(10,17),'港口' if i==0 else '花房',14,INK)
		else:
			draw_circle(at,6,PAPER)
			draw_circle(at,4,OXIDE if water.online.has(i) else Color('#778c81'))
	var f:=Vector2.from_angle(boat.heading-PI/2)
	draw_circle(current,9,Color(PAPER,.65))
	draw_colored_polygon(PackedVector2Array([current+f*8,current-f*5+f.orthogonal()*5,current-f*5-f.orthogonal()*5]),OXIDE)
	var aside:=p+Vector2(724,102)
	label(aside,'岸站回执',22,INK,serif)
	draw_line(aside+Vector2(0,17),aside+Vector2(169,17),RULE,.8)
	label(aside+Vector2(0,49),'● 已接通' if water.connected else '○ 尚未接通',16,INK if water.connected else OXIDE)
	var help:='把港口的信号接到花房。船上备了四枚浮标，落锚与回收都用 B。\n\n图中的圆是通信距离。相邻浮标之间要看得见，礁屿会挡住信号。\n\n空格划桨，靠岸按 E。'
	draw_multiline_string(font,aside+Vector2(0,96),help,HORIZONTAL_ALIGNMENT_LEFT,169,15,-1,INK,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	draw_line(aside+Vector2(0,371),aside+Vector2(169,371),RULE,.8)
	label(aside+Vector2(0,398),'浮标   %d / 4'%(4-water.buoys.size()),14,INK)
	for i in 4:
		var at:=aside+Vector2(117+i*15,393)
		draw_arc(at,3.5,0,TAU,16,OXIDE if i<4-water.buoys.size() else Color(INK,.22),1,true)
		if i<4-water.buoys.size():draw_circle(at,1.5,OXIDE)
	label(p+Vector2(29,554),'北汐通信局  /  内湾',11,Color('#728277'),serif)
	label(p+Vector2(875,550),'01',11,Color('#728277'))

func _gui_input(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		for b in buttons:
			if b[0].has_point(e.position):
				match str(b[1]):
					'chart':chart_toggled.emit()
					'buoy':buoy_used.emit()
					'dock':dock_requested.emit()
					'resume':resume_requested.emit()
				accept_event();return
