extends Node2D
## One 1280×720 virtual canvas. The same rectangles own paint and pointer
## hit testing. Capture mouse events before InteractionUI can re-lock it.
const Stock=preload("res://scripts/awakening/press_stock.gd")
const FACE="#0b191c"
const PLATE="#15292c"
const EDGE="#315156"
const INK="#f1efde"
const MINT="#95e3ce"
const SUB="#a1babc"
const GOLD="#ffcb71"
const BAD="#ff917b"
const SIZE=Vector2(746,576)
const FIT=Rect2(502,502,222,46)
const LOAD=Rect2(22,454,224,42)
const CLOSE=Rect2(638,16,86,32)
const TEXT={
	"left_arm":"Restores left hand and two-hand grip.",
	"right_arm":"Restores right hand and two-hand grip.",
	"grip":"Grip +250 N    /    Mass +2 kg",
	"left_leg":"Standard drive for walking and sprinting.",
	"right_leg":"Standard drive for walking and sprinting.",
	"lift_left":"Lift +18 kg    /    Mass +4 kg    /    Walk −0.30 m/s",
	"lift_right":"Lift +18 kg    /    Mass +4 kg    /    Walk −0.30 m/s",
	"ankle":"Quiet servo    /    Recovers 0.35 m/s on a rough ankle."
}
var service
var fraction:=0.
var pad:=[]
var mouse:=Vector2(-10,-10)
var origin:=Vector2.ZERO
var held:=""
var dragging:=false
var hot:=""
var ready_offer:=""
var row_data:=[]
var paint:=[]
var hovered_slot:=-1
var fonts:=ThemeDB.fallback_font

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree():
		cancel_drag()


func location() -> Vector2:
	var view:=get_viewport_rect().size
	return Vector2(24,maxf(0.,floorf((view.y-SIZE.y)*.5)))

static func drive(i:int) -> Rect2:
	return Rect2(22,94+45*i,224,41)

static func card(i:int) -> Rect2:
	return Rect2(267+232*(i%2),94+56*(i/2),225,50)

func update_board() -> void:
	position=location()
	pad=service.mill.nearby(service)
	row_data.clear()
	for kind in Stock.INDEX:
		var serial:String=service.ready_part(kind)
		var ready:bool=service.mill.ingredients(kind).size()==Stock.RECIPES[kind].size()
		var data:="Ready to make" if ready else "Needs stock"
		if serial!="": data="Hand feed" if service._carrier.has(serial) else "In rack"
		row_data.append([serial,ready,data])
	queue_redraw()

func cancel_drag() -> void:
	dragging=false
	held=""
	hot=""
	hovered_slot=-1
	queue_redraw()

func target(point:Vector2) -> String:
	for i in 8:
		if card(i).has_point(point): return Stock.INDEX[i]
	for i in 5:
		if drive(i).has_point(point): return "@"+str(i)
	if FIT.has_point(point): return "fit"
	if LOAD.has_point(point): return "load"
	if CLOSE.has_point(point): return "close"
	return ""

func pointer(event:InputEventMouse) -> void:
	mouse=event.position-position
	hot=target(mouse)
	hovered_slot=hot.substr(1).to_int() if hot.begins_with("@") else -1
	queue_redraw()
	if event is InputEventMouseMotion:
		if held in Stock.INDEX and mouse.distance_to(origin)>6.: dragging=true
		return
	if not event is InputEventMouseButton: return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		cancel_drag()
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		origin=mouse
		held=hot
		dragging=false
		if held in Stock.INDEX:
			service.choose(held)
			ready_offer=service.ready_part(held)
		if held=="fit": ready_offer=service.ready_part(service.pick)
		return
	var drop:=held
	var where:=hovered_slot
	var match_hit:=held==hot
	var previous_offer:=ready_offer
	cancel_drag()
	if (drop=="fit" or drop in Stock.INDEX) and service.ready_part(service.pick)!=previous_offer:
		service._message="Stock changed. Check the selected drive."
		service._refresh()
		return
	if drop in Stock.INDEX and where>=0:
		service.install_choice(service.SLOTS[where])
		return
	if not match_hit: return
	if drop=="close": service.release()
	elif drop=="fit": service.install_choice(service.SLOTS[service._selected])
	elif drop=="load": service.load_material(pad)
	elif where>=0: service.select_slot(where)

func _rect(r:Rect2,c:String) -> void:
	paint.append(["r",r.position.x,r.position.y,r.size.x,r.size.y,c])

func _box(x:float,y:float,w:float,h:float,c:String) -> void:
	_rect(Rect2(x,y,w,h),c)

func _txt(x:float,y:float,w:float,value:String,size_px:int,c:String,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	# Use real font metrics for long, custom design IDs.
	var natural:=fonts.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	var max_size:=size_px
	while natural>w and max_size>11:
		max_size-=1
		natural=fonts.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,max_size).x
	if natural>w:
		while value.length()>1 and fonts.get_string_size(value+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,max_size).x>w:
			value=value.left(-1)
		value+="…"
	paint.append(["t",x,y,w,value,max_size,c,align])

func _button(area:Rect2,key:String,label:String,enabled:bool) -> void:
	var tint:=MINT if enabled else "#24383b"
	if enabled and hot==key: tint="#b5f8e5"
	if key=="close": tint=EDGE if hot==key else PLATE
	_rect(area,tint)
	_txt(area.position.x+5,area.get_center().y+5,area.size.x-10,label,15,INK if key=="close" else FACE if enabled else SUB,HORIZONTAL_ALIGNMENT_CENTER)

func _icon(x:float,y:float,kind:String,c:String) -> void:
	# Section views of the drives. Rib counts and the reduction shell distinguish families.
	var tall:=kind.ends_with("leg") or kind.begins_with("lift")
	var h:=26 if tall else 14 if kind=="ankle" else 21
	var top:=y-h*.5
	_box(x-3,top-4,6,h+8,SUB)
	_box(x-9,top,18,h,EDGE)
	_box(x-9,top,18,3,c)
	for n in (4 if tall else 2): _box(x-7,top+5+n*4,14,2,SUB)
	_box(x-9,top+h-2,18,2,c)
	if kind.begins_with("lift"):
		for offset in [-13,10]: _box(x+offset,top+3,3,h-6,GOLD)
	if kind=="grip":
		for offset in [-11,7]: _box(x+offset,top+h-2,4,9,GOLD)
	if kind=="ankle": _box(x-13,y-2,26,4,c)

func _board() -> void:
	paint.clear()
	var s=service
	if not s or not s.docked: return
	if s.busy:
		_box(0,0,388,80,FACE)
		_txt(16,27,352,s._message,17,INK)
		_txt(16,54,222,"Esc   /   Abort and release",14,SUB)
		_txt(274,54,94,"%d%%" % int(fraction*100),16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		_box(0,76,388,4,EDGE)
		_box(0,76,388*fraction,4,GOLD)
		return
	var chosen:String=s.pick
	var selected:int=Stock.INDEX.find(chosen)
	if selected<0 or row_data.size()!=8: return
	var offer:Array=row_data[selected]
	var in_stock:bool=offer[0]!=""
	var totals:Dictionary=s.mill.counts()
	_box(5,6,SIZE.x,SIZE.y,"#00000077")
	_box(0,0,SIZE.x,SIZE.y,FACE)
	_box(0,0,7,54,GOLD)
	_txt(22,40,246,"Drive exchange",26,INK)
	_txt(267,38,325,"ICF–01    /    WAYFARER      •      DOCKED",14,MINT)
	_button(CLOSE,"close","Release",true)
	_box(22,62,702,1,EDGE)
	_txt(22,84,224,"INSTALLED",14,SUB)
	_txt(267,84,208,"PARTS LIBRARY",14,SUB)
	_txt(466,84,258,"Drag onto a matching drive",14,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		var r:=drive(i)
		var y:=r.position.y
		var serial:String=s.installed[s.SLOTS[i]]
		var status:String=s.condition[serial]
		var tint:=BAD if status=="offline" else GOLD if status=="rough" else MINT
		var match_drive:bool=s._selected==i
		_rect(r,"#234845" if match_drive else "#26383a" if hovered_slot==i else PLATE)
		_box(22,y,4,41,GOLD if match_drive else tint)
		_txt(34,y+17,119,Stock.NAMES[s._kind[serial]],15,INK)
		_txt(151,y+18,84,status.to_upper(),12,tint,HORIZONTAL_ALIGNMENT_RIGHT)
		_txt(34,y+34,195,serial,12,SUB)
		if dragging and (match_drive or hovered_slot==i):
			_box(22,y+39,224,2,GOLD if match_drive else BAD)
	for i in 8:
		var area:=card(i)
		var kind:String=Stock.INDEX[i]
		var info:Array=row_data[i]
		var tint:=MINT if info[0]!="" else GOLD if info[1] else SUB
		var here:=area.position
		_rect(area,GOLD if i==selected else EDGE if hot==kind else PLATE)
		_rect(area.grow(-1.5),"#2a3f3a" if i==selected else "#1d3537" if hot==kind else PLATE)
		_icon(here.x+24,here.y+24,kind,tint)
		_txt(here.x+47,here.y+21,170,Stock.NAMES[kind],16,INK)
		_txt(here.x+47,here.y+40,170,info[2],14,tint)
	_box(22,327,702,1,EDGE)
	_txt(22,351,224,"FEED BIN    /    %02d" % s.mill.bins.size(),14,MINT)
	_txt(22,377,224,"Place stock on the striped pad",14,INK)
	_txt(22,397,224,"or bring a piece with Shift + G.",14,INK)
	var load_title:="Load from pad  ·  %d" % pad.size() if pad else "No stock on pad"
	var feed_info:="Stock stays here until used."
	if pad:
		feed_info=Stock.MATERIALS[s.mill.articles[pad[0]]]
		if pad.size()>1: feed_info+="  +%d" % (pad.size()-1)
	_txt(22,435,224,feed_info,14,GOLD if pad else SUB)
	_button(LOAD,"load",load_title,not pad.is_empty())
	_txt(267,352,185,Stock.NAMES[chosen],18,INK)
	_txt(453,351,271,offer[0] if in_stock else "FABRICATION",14,MINT if in_stock else GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	_txt(267,378,457,TEXT[chosen],15,INK)
	_txt(267,404,457,"SPARE AVAILABLE   /   NO MATERIALS USED" if in_stock else "RECIPE    /    IN BIN  ·  REQUIRED",13,SUB)
	for n in 2:
		var recipe:String=Stock.RECIPES[chosen][n]
		var have:int=totals.get(recipe,0)
		var y:=428+n*26
		var c:=SUB if in_stock else MINT if have else BAD
		_box(267,y-9,7,7,c)
		_txt(282,y,244,Stock.MATERIALS[recipe],15,INK)
		_txt(542,y,180,"%d  /  1    %s" % [have,"" if in_stock else "Loaded" if have else "Missing"],14,c,HORIZONTAL_ALIGNMENT_RIGHT)
	_box(267,472,456,1,EDGE)
	_txt(267,494,450,"Return tray   %02d / 20" % s.tray.size()+("    ·    Last  "+s.tray.back() if s.tray else ""),14,SUB)
	_txt(22,529,462,s._message,15,GOLD)
	_txt(22,552,462,"Esc   Release     /     Right click   Cancel drag",13,SUB)
	_button(FIT,"fit","Fit from stock" if in_stock else "Make + fit" if offer[1] else "Missing materials",in_stock or offer[1])
	if dragging:
		var p:=mouse+Vector2(12,14)
		_box(p.x,p.y,160,34,GOLD)
		_txt(p.x+10,p.y+23,140,Stock.NAMES[held],15,FACE)

func _draw() -> void:
	_board()
	for entry in paint:
		if entry[0]=="r":
			draw_rect(Rect2(entry[1],entry[2],entry[3],entry[4]),Color(entry[5]))
		else:
			draw_string(fonts,Vector2(entry[1],entry[2]),entry[4],entry[7],entry[3],entry[5],Color(entry[6]))
