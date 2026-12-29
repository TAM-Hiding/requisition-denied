extends Control
## Read-only radio display. An on-demand roster leaves the normal view clear.
var roster := false
var entries := []
var message := ""
var refresh_at := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left=-336
	offset_right=336
	offset_top=84
	offset_bottom=306

func refresh(remote: ProbeRemote, allowed: bool, delta: float) -> void:
	remote.link_notice=maxf(0.,remote.link_notice-delta)
	var note := remote.link_message if remote.link_notice>0. else ""
	visible=allowed and (remote.show_links or not note.is_empty())
	if not visible: return
	var now:=Engine.get_physics_frames()
	if message==note and roster==remote.show_links and now<refresh_at: return
	refresh_at=now+9
	message=note
	roster=remote.show_links
	if roster:
		entries.clear()
		for serial in remote.snapshot_links():
			entries.append([serial,remote.availability(serial)])
	queue_redraw()

func _text(at: Vector2, content:String, color:Color, width:int, px:=13) -> void:
	draw_string(get_theme_default_font(),at,content,HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func _draw() -> void:
	var ice:=Color("c9e5de")
	var paper:=Color("eff5eb")
	var live:=Color("80e2bb")
	var brass:=Color("ffcb77")
	var muted:=Color("91aaa9")
	var bg:=Color("0e1d22f7")
	var y:=0
	if roster:
		draw_rect(Rect2(0,0,672,201),bg)
		_text(Vector2(17,23),"OP/01   /   OBSERVATION LINKS",paper,300,15)
		_text(Vector2(477,23),"SHIFT + 1–0     /     F2   HIDE",ice,188)
		for i in entries.size():
			var cell: Array = entries[i]
			var pos:=Vector2(12+130*(i%5),35+60*(i/5))
			var state:String=cell[1]
			var color:=live
			if state=="EMPTY": color=muted
			elif state in ["OFFLINE","BUSY","STORED","SATCHEL","IN HAND"]: color=brass
			draw_rect(Rect2(pos,Vector2(126,55)),Color("28554e") if state=="PILOT" else Color("1a3036"))
			_text(pos+Vector2(8,20),"[%d]"%((i+1)%10),paper,30)
			_text(pos+Vector2(36,20),state,color,90,12)
			_text(pos+Vector2(9,43),cell[0] if cell[0]!="" else "—",ice if cell[0]!="" else muted,112,12)
		_text(Vector2(17,181),"Aim or pilot    Ctrl+Shift+digit to bind, swap or clear    /    Press the active link again to return.",ice,646)
		y=201
	if message!="":
		draw_rect(Rect2(0,y,672,36),bg)
		draw_rect(Rect2(0,y,4,36),brass)
		_text(Vector2(17,y+23),"OP/01     "+message,paper,646,14)
