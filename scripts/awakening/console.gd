extends CanvasLayer
## One local control panel serves startup and pause. It owns only audition
## audio. In play the entire world, including the active line, is paused.
signal selected(command:String)
const Voices = preload("res://scripts/awakening/voices.gd")
var voices := Voices.new()
var _status := Label.new()
var _live := false
var _row: HBoxContainer

func _label(parent:Node, value:String, size_px:int, tint:String) -> Label:
	var label := Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",Color(tint))
	parent.add_child(label)
	return label

func _button(parent:Node, title:String, action:Callable, wide:=132) -> Button:
	var button := Button.new()
	button.text=title
	button.custom_minimum_size=Vector2(wide,40)
	for mode in ["normal","hover","pressed","focus","disabled"]:
		var panel:=StyleBoxFlat.new()
		panel.bg_color=Color("#1c3534") if mode=="normal" else Color("#2e5350")
		if mode=="disabled": panel.bg_color=Color("#162325")
		if mode=="focus":
			panel.draw_center=false
			panel.set_border_width_all(2)
			panel.border_color=Color("#f9be59")
		button.add_theme_stylebox_override(mode,panel)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _emit(command:String) -> void:
	voices.speaker.stop()
	selected.emit(command)

func _preview(who:String) -> void:
	var id := "where" if who=="Otis" else "charge"
	if voices.say(id): _status.text=who+"     /     "+Voices.LINES[id][1]
	else: _status.text="Voice off or unavailable. Subtitles stay on."

func _voice(column:VBoxContainer,who:String) -> void:
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",12)
	column.add_child(strip)
	_label(strip,who,17,"#e2eee6").custom_minimum_size.x=98
	var choose := OptionButton.new()
	choose.custom_minimum_size=Vector2(244,38)
	for take in Voices.TYPES[who]: choose.add_item(take)
	choose.add_item("Mute")
	choose.select(voices.options[who])
	choose.item_selected.connect(func(n:int): voices.set_option(who,n))
	strip.add_child(choose)
	_button(strip,"Listen",_preview.bind(who),120)

func setup(live:bool, saved:bool) -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	layer=95
	_live=live
	voices.install(self)
	var back:=ColorRect.new()
	back.color=Color("#081517ed") if live else Color("#091718")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	center.add_child(column)
	var line:=ColorRect.new()
	line.color=Color("#efb758")
	line.custom_minimum_size.y=3
	column.add_child(line)
	_label(column,"REQUISITION DENIED      /      01      ·      WAYFARER     ICF–01",14,"#95cec4")
	_label(column,"Simulation paused" if live else "First Awakening",38,"#f1f0de")
	_row=HBoxContainer.new()
	_row.add_theme_constant_override("separation",10)
	column.add_child(_row)
	var first := _button(_row,"Resume" if live else "Start",_emit.bind("resume" if live else "start"),164)
	_button(_row,"Retry" if live else "Continue",_emit.bind("retry" if live else "continue"),160).disabled=not live and not saved
	_button(_row,"Builder",_emit.bind("builder"),144)
	_label(column,"OPENING VOICES      /      OFFLINE",13,"#95cec4")
	_voice(column,"Otis")
	_voice(column,"Aurora")
	var reduced:=CheckBox.new()
	reduced.text="Reduce camera motion and static"
	reduced.button_pressed=voices.options.reduced
	reduced.toggled.connect(func(on:bool): voices.set_option("reduced",on))
	column.add_child(reduced)
	_status.add_theme_font_size_override("font_size",14)
	_status.text="F5   Retry       F6   Edit       F7   Save       F10   Pause and voices"
	column.add_child(_status)
	_button(column,"Quit",get_tree().quit)
	first.grab_focus()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
		if _live and key in [KEY_F10,KEY_ESCAPE,KEY_F6,KEY_F5]:
			get_viewport().set_input_as_handled()
			_emit("builder" if key==KEY_F6 else "retry" if key==KEY_F5 else "resume")
