extends VBoxContainer
## Compact, keyboard-accessible tools and measured property editor.
const Plan = preload("res://scripts/builder/plan.gd")
const Library = preload("res://scripts/builder/library.gd")
const Kit = preload("res://scripts/builder/kit.gd")

const BASE := Color("111b20")
const PANE := Color("1a292e")
const FACE := Color("263b41")
const RULE := Color("365057")
const PAPER := Color("ecebdc")
const MUTED := Color("adc4c5")
const CYAN := Color("77e6df")
const AMBER := Color("ffcb73")
const FILES := [
	["Open   ·   Ctrl+O","Open"],["Recent department","Recent"],["Recover working copy","Recover"],[],
	["Save   ·   Ctrl+S","Save"],["Save As   ·   Ctrl+Shift+S","Save As"],["Export department","Export"],[],
	["Save selection as template","Template"],["Insert room or assembly","Insert"],[],
	["Open test design","Test design"],["Open previous test design","Previous design"],
	["Recover previous test   ·   F9","Previous"],[],["Return to menu","Menu"]]
const PORTS := {"door":"Freight door","personnel":"Personnel","opening":"Passage","window":"Glazing","vent":"Vent"}
const SIDES := {"E":"E  +X","S":"S  +Z","W":"W  −X","N":"N  −Z"}
const AXES := {"":"All axes","X":"X axis","Y":"Y axis","Z":"Z axis"}
const HEADINGS := {"vx":"X m/s","vy":"Y m/s","vz":"Z m/s","x":"X","y":"Base Y","z":"Z","w":"Width X","d":"Depth Z","h":"Height Y","yaw":"Yaw °",
	"pitch":"Pitch °","roll":"Roll °","t":"Wall","slab":"Slab","offset":"Offset","sill":"Sill","travel":"Leaf travel","charge":"Charge Wh","energy":"Intensity"}
const DETAIL := {
	"stair":"Ascends local +Z. Height is total rise. Depth is total run.",
	"rail":"Follows local X. Set Base Y to the walking height.",
	"landing":"Top surface at Base Y plus height.",
	"bend":"Joins local −Z to +X. The plan must be square.",
	"duct":"Local ±Z. Width and height are clear bore dimensions.",
	"partition":"Spans local X. Depth gives the thickness.",
	"conduit":"Grip the full height. Keep width and depth equal. Leave a clear drop beside it.",
	"cradle":"Faces +Z. Keep at least 1.5 m clear in front for docking.",
	"mount":"Choose a compatible spare and place the mount beside the cradle.",
	"spawn":"F6 starts from the selected spawn. Yaw 0 faces −Z.",
	"lockers":"Doors open on local −Z. Allow swing clearance.",
	"storage_cabinet":"Doors open on local −Z. Allow swing clearance.",
	"light":"Set intensity and height above the room floor.",
	"terminal":"Working administrative console.",
	"receiver":"Select the matching pack to set its mount.",
	"pack":"Choose a matching receiver to start latched. Loose pose applies only when free."}

var host
var title: Button
var report_label: Label
var coords: Label
var tool_tip: Label
var inspector: VBoxContainer
var scroll: ScrollContainer
var palette: ItemList
var tree: ItemList
var level: OptionButton
var axis: OptionButton
var step: LineEdit
var angle: LineEdit
var height: LineEdit
var undo_button: Button
var redo_button: Button
var check_button: Button
var roof: Button
var isolate: Button
var accept_button: Button
var preview_bar: HBoxContainer
var preview_text: Label
var toolset := {}
var views := {}
var fields := {}
var buttons := {}
var _file: MenuButton
var _help := AcceptDialog.new()
var _scroll_key := ""
var _seed: LineEdit
var _attach_side := "E"
var _port := "door"
var _attach := "door"
var _pointer := ""
var _editing := ""

func setup(editor) -> void:
	host = editor
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_theme_constant_override("separation",2)
	theme = _theme()
	var background := ColorRect.new()
	background.color = BASE
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	host.add_child(background)
	host.move_child(background,0)
	var header := _row(_panel(self,PANE,8),5)
	_text(header,"  RD  /  BUILDER    ",CYAN,16)
	_file = MenuButton.new()
	_file.text = "File"
	_file.name = "File"
	_file.focus_mode = Control.FOCUS_NONE
	header.add_child(_file)
	for i in FILES.size():
		if FILES[i].is_empty(): _file.get_popup().add_separator()
		else: _file.get_popup().add_item(FILES[i][0],i)
	_file.get_popup().id_pressed.connect(_menu)
	_button(header,"Blank",_blank)
	_button(header,"Open",host.open_file.bind("Open"),"Ctrl+O   ·   Open an editable department")
	_button(header,"Example",_example,"Open Returns & Repair")
	_button(header,"Save",host.open_file.bind("Save"),"Ctrl+S   ·   Save department")
	_button(header,"Export",host.open_file.bind("Export"),"Share a portable editable copy")
	title = _button(header,"",host.settings.bind("department"),"Rename department")
	title.clip_text = true
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.flat = true
	title.add_theme_color_override("font_color",PAPER)
	undo_button = _button(header,"Undo",host.step.bind(false),"Ctrl+Z")
	redo_button = _button(header,"Redo",host.step.bind(true),"Ctrl+Shift+Z")
	_button(header,"Help",help,"F1   ·   Controls and dimensions")
	_button(header,"Continue  F8",host.play.bind(true,""),"Continue Test on its matching design")
	_accent(_button(header,"Play  F6",host.play.bind(false,""),"Play from selected or default start"))
	var body := _row(self,2)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _column(_panel(body,PANE,9,212),6)
	_left(left)
	var centre := _column(body,3)
	centre.size_flags_horizontal = SIZE_EXPAND_FILL
	_centre(centre)
	var right := _column(_panel(body,PANE,9,277),6)
	var row := _row(right)
	_text(row,"INSPECTOR",CYAN,13,true)
	_button(row,"Project",host.settings.bind("department"),"Edit department name")
	_button(row,"Floor",host.settings.bind("floor"),"Edit active floor")
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(scroll)
	inspector = _column(scroll,5)
	inspector.size_flags_horizontal = SIZE_EXPAND_FILL
	var generator := _row(right)
	_text(generator,"Seed",MUTED,13)
	_seed = _field(generator,"314",64)
	_seed.tooltip_text = "Try 314 or 815. Changing the seed does not change a saved design."
	_button(generator,"Generate",_generate,"Preview a five-space annex")
	var footer := _row(_panel(self,PANE,7),9)
	check_button = _button(footer,"Review",host.review_issue,"Cycle and frame clearance notices")
	report_label = _text(footer,"",PAPER,14,true)
	report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report_label.custom_minimum_size.y = 38
	report_label.max_lines_visible = 2
	report_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	report_label.mouse_filter = MOUSE_FILTER_PASS
	_help.title = "Facility Builder   /   Controls"
	_help.dialog_text = """Draw a rectangle or click + Room. Enter clear sizes in m or mm.
Use Preview, then Enter to accept. Esc cancels the entire preview.
Attach and opening tools are below the room dimensions in Inspector.
Choose an item at left and click its base point. Add an Otis start.

  1 / 2 / 3 / 4      Plan, orbit, front, side
  Wheel / MMB      Zoom / pan     ·     Drag RMB to orbit
  RMB + WASD     Fly in Orbit     ·     Q / E down / up
  F / Shift+F          Frame selection / all visible
  Q / D / M            Select, draw rectangle, measure
  Shift / Tab           Bypass snapping / cycle targets
  X / Y / Z               Lock axis. Repeat to unlock. Drag vertically for Y.
  Ctrl+click           Toggle selection     ·     Alt+click single part
  Ctrl+G / Ctrl+D   Group / duplicate     ·     Delete removes selection
  R / Shift+R          Rotate by angle     ·     Arrows or PgUp / PgDn nudge
  Ctrl+Z / +Shift    Undo / redo     ·     Ctrl+S / +Shift save / Save As
  F6   Play or return     F7   Save Test     F8   Continue     F9   Previous

Use File to reopen a test design, recover edits or insert a template.
Only the design goes into an export. Test checkpoints stay private."""
	add_child(_help)

func _left(parent: Control) -> void:
	_text(parent,"CATALOGUE",CYAN,13)
	var search := _field(parent,"")
	search.name = "Search"
	search.placeholder_text = "Find a part…"
	search.clear_button_enabled = true
	search.text_changed.connect(_filter)
	palette = _list(parent,"Catalogue")
	palette.item_selected.connect(_pick_item)
	palette.allow_reselect = true
	_filter("")
	_text(parent,"LEVELS  /  CONTENTS",CYAN,13)
	var bar := _row(parent)
	level = _options(bar,{})
	level.name = "Level"
	level.item_selected.connect(func(i): host.floor_change(level.get_item_metadata(i)))
	_button(bar,"+",host.new_floor,"New surveyed elevation").name = "AddFloor"
	tree = _list(parent,"Contents")
	tree.select_mode = ItemList.SELECT_SINGLE
	tree.allow_reselect = true
	tree.item_clicked.connect(_pick)
	tree.item_activated.connect(func(_i): host.surface.frame())
	_button(parent,"Insert template…",host.open_file.bind("Insert"),"Insert a reusable room or assembly")

func _centre(parent: Control) -> void:
	var strip := _row(_panel(parent,PANE,5),4)
	for tool in ["Select","Draw","Measure"]:
		toolset[tool] = _button(strip,tool,host.choose.bind(tool,""),{"Select":"Q","Draw":"D   ·   Drag between interior corners","Measure":"M   ·   Choose two points"}[tool])
	_button(strip,"+ Room",host.suggest_room,"New room with measured dimensions")
	_button(strip,"Play here",host.choose.bind("Test",""),"Choose a start on the current work plane")
	_spacer(strip)
	for view in ["Plan","Orbit","Front","Side"]:
		views[view] = _button(strip,view,host.surface.set_view.bind(view))
	_button(strip,"Frame",host.surface.frame.bind(false),"F   ·   Frame selected, Shift+F frames all")
	var planes := _row(_panel(parent,PANE,5),4)
	roof = _button(planes,"Roof",_roof,"Hide or show ceiling panels")
	isolate = _button(planes,"Isolate floor",_isolate,"Only show rooms on the current level")
	_text(planes,"  Base Y",MUTED,13)
	height = _field(planes,"0",60)
	height.tooltip_text = "Placement and measurement height above selected level, e.g. 3000 mm"
	height.size_flags_horizontal = SIZE_FILL
	height.text_submitted.connect(_settings)
	height.focus_exited.connect(_settings)
	tool_tip = _text(planes,"",AMBER,13,true)
	tool_tip.clip_text = true
	tool_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	parent.add_child(host.surface)
	host.surface.size_flags_vertical = SIZE_EXPAND_FILL
	host.surface.custom_minimum_size = Vector2(240,180)
	preview_bar = _row(_panel(parent,Color("3b3629"),5))
	preview_text = _text(preview_bar,"",AMBER,14,true)
	preview_text.clip_text = true
	accept_button = _button(preview_bar,"Accept   ↵",host.accept,"Enter   ·   Commit as one edit")
	_accent(accept_button)
	_button(preview_bar,"Cancel   Esc",host.cancel)
	var foot := _row(_panel(parent,PANE,5),5)
	var snap := _button(foot,"Snap",_toggle_snap,"Toggle grid and geometry snaps. Hold Shift to bypass.")
	snap.toggle_mode = true
	snap.button_pressed = true
	_text(foot,"Grid",MUTED,13)
	step = _field(foot,"0.1",58)
	step.size_flags_horizontal = SIZE_FILL
	step.tooltip_text = "Grid and arrow-key step in m or mm"
	_text(foot,"Angle °",MUTED,13)
	angle = _field(foot,"15",47)
	angle.size_flags_horizontal = SIZE_FILL
	for input in [step,angle]:
		input.text_submitted.connect(_settings)
		input.focus_exited.connect(_settings)
	axis = _options(foot,AXES)
	axis.custom_minimum_size.x = 86
	axis.size_flags_horizontal = SIZE_FILL
	axis.item_selected.connect(func(i): host.axis = axis.get_item_metadata(i))
	coords = _text(foot,"",CYAN,13,true)
	coords.clip_text = true
	coords.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _style(bg: Color, pad: int, radius := 3, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.set_corner_radius_all(radius)
	shape.set_content_margin_all(pad)
	if border.a > 0:
		shape.set_border_width_all(1)
		shape.border_color = border
	return shape

func _theme() -> Theme:
	var style := Theme.new()
	style.default_font_size = 14
	for kind in ["Label","Button","MenuButton","OptionButton","CheckBox","LineEdit","ItemList"]:
		style.set_color("font_color",kind,PAPER)
		style.set_color("font_hover_color",kind,Color.WHITE)
		style.set_color("font_pressed_color",kind,CYAN)
	for kind in ["Button","MenuButton","OptionButton"]:
		style.set_stylebox("normal",kind,_style(FACE,6))
		style.set_stylebox("hover",kind,_style(Color("36565d"),6))
		style.set_stylebox("pressed",kind,_style(Color("294e4d"),6,3,Color("508784")))
		style.set_stylebox("disabled",kind,_style(Color("223136"),6))
	for kind in ["LineEdit","ItemList"]:
		style.set_stylebox("normal" if kind=="LineEdit" else "panel",kind,_style(BASE,5,3,RULE))
	style.set_stylebox("selected", "ItemList",_style(Color("31595b"),3))
	style.set_stylebox("selected_focus","ItemList",_style(Color("31595b"),3))
	return style

func _accent(button: Button) -> void:
	button.add_theme_stylebox_override("normal",_style(Color("176a62"),6))
	button.add_theme_stylebox_override("hover",_style(Color("288575"),6))

func _panel(p: Node, bg: Color, pad: int, minimum := 0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",_style(bg,pad,0))
	panel.custom_minimum_size.x = minimum
	p.add_child(panel)
	return panel

func _row(p: Node, gap := 5) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",gap)
	p.add_child(bar)
	return bar

func _column(p: Node, gap := 5) -> VBoxContainer:
	var strip := VBoxContainer.new()
	strip.add_theme_constant_override("separation",gap)
	p.add_child(strip)
	return strip

func _text(p: Node, value: String, color := PAPER, font_size := 14, expand := false) -> Label:
	var tag := Label.new()
	tag.text = value
	tag.add_theme_color_override("font_color",color)
	tag.add_theme_font_size_override("font_size",font_size)
	if expand:
		tag.size_flags_horizontal = SIZE_EXPAND_FILL
		tag.clip_text = true
	p.add_child(tag)
	return tag

func _spacer(p: Node) -> void:
	var pad := Control.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_child(pad)

func _button(p: Node, text: String, callback: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.pressed.connect(callback)
	p.add_child(b)
	buttons[text] = b
	return b

func _field(p: Node, value: String, minimum := 0) -> LineEdit:
	var f := LineEdit.new()
	f.text = value
	f.custom_minimum_size.x = minimum
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	f.select_all_on_focus = true
	f.caret_blink = true
	f.add_theme_constant_override("minimum_character_width",1)
	p.add_child(f)
	return f

func _options(p: Node, values: Dictionary, selected := "") -> OptionButton:
	var opts := OptionButton.new()
	opts.size_flags_horizontal = SIZE_EXPAND_FILL
	opts.fit_to_longest_item = false
	opts.clip_text = true
	opts.focus_mode = Control.FOCUS_NONE
	p.add_child(opts)
	for key in values:
		opts.add_item(values[key])
		opts.set_item_metadata(opts.item_count-1,key)
		if key == selected: opts.select(opts.item_count-1)
	return opts

func _value(o: OptionButton) -> String:
	return str(o.get_selected_metadata())

func _list(p: Node, id: String) -> ItemList:
	var view := ItemList.new()
	view.name = id
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.custom_minimum_size.y = 100
	view.allow_rmb_select = false
	view.allow_search = false
	view.add_theme_constant_override("v_separation",5)
	p.add_child(view)
	return view

func _explain(message: String) -> Label:
	var hint := _text(inspector,message,MUTED,13,true)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return hint

func _section(message: String) -> void:
	inspector.add_child(HSeparator.new())
	_text(inspector,message,CYAN,13,true)

func _blank() -> void:
	host.guard(func(): host.load_plan(Plan.blank()))

func _example() -> void:
	host.guard(func(): host.load_plan(Library.example()))

func _menu(i: int) -> void:
	var action: String = FILES[i][1]
	match action:
		"Menu": host.guard(func(): host.leave_requested.emit())
		"Previous": host.play(true,"@recover")
		_: host.open_file(action)

func _generate() -> void:
	if not _seed.text.strip_edges().is_valid_int():
		host.notice("Use a whole seed number, for example 314.")
		return
	host.generate(_seed.text.to_int())

func help() -> void:
	_help.popup_centered()

func in_dialog() -> bool:
	if _help.visible or _file.get_popup().visible: return true
	for opt in [axis,level]:
		if opt.get_popup().visible: return true
	for opt in fields.values():
		if opt is OptionButton and opt.get_popup().visible: return true
	return false

func _roof() -> void:
	host.surface.hide_roof = not host.surface.hide_roof
	host.surface.update_visibility()
	tool_changed()

func _isolate() -> void:
	host.surface.isolate = not host.surface.isolate
	host.surface.update_visibility()
	tool_changed()

func _toggle_snap() -> void:
	host.snapping = not host.snapping

func _settings(_value := "") -> void:
	if not is_inside_tree() or not is_instance_valid(host): return
	var v := number(step.text)
	var a := number(angle.text,false)
	var y := number(height.text)
	if is_finite(v) and v >= .001 and v <= 100: host.grid = v
	else: host.notice("Grid must be 1 mm to 100 m.")
	if is_finite(a) and a > .001 and a <= 360: host.increment = a
	else: host.notice("Angle increment must be between 0.001° and 360°.")
	if is_finite(y) and absf(y) <= 10000: host.datum = y
	else: host.notice("Use a valid height relative to this floor.")
	step.text = number_text(host.grid)
	angle.text = number_text(host.increment)
	height.text = number_text(host.datum)
	host.surface.queue_redraw()
	if _value != "": host.surface.grab_focus()

static func number(value: String, units := true) -> float:
	var text := value.strip_edges().to_lower()
	var factor := 1.0
	if units and text.ends_with("mm"):
		factor = .001
		text = text.trim_suffix("mm").strip_edges()
	elif units and text.ends_with("m"):
		text = text.trim_suffix("m").strip_edges()
	elif text.ends_with("°"): text = text.trim_suffix("°").strip_edges()
	if not text.is_valid_float(): return NAN
	return text.to_float()*factor

static func number_text(value: float) -> String:
	return String.num(value,6)

func report(message: String, warning: bool) -> void:
	report_label.text = message
	report_label.tooltip_text = message
	report_label.add_theme_color_override("font_color",AMBER if warning else PAPER)

func _filter(text: String) -> void:
	palette.clear()
	var query := text.strip_edges().to_lower()
	for key in host.catalog:
		var spec: Dictionary = host.catalog[key]
		var capability: String = spec.get("capability","Architecture")
		if not query.is_empty() and not (spec.name + " " + key + " " + capability).to_lower().contains(query): continue
		var i := palette.add_item(spec.name)
		palette.set_item_metadata(i,key)
		palette.set_item_tooltip(i,"%s  /  %s\n%s × %s × %s m   ·   W × H × D" % [spec.name,capability,
			number_text(spec.size.x),number_text(spec.size.y),number_text(spec.size.z)])
		if capability == "Planning only": palette.set_item_custom_fg_color(i,AMBER)
		if capability in ["Remote pilot","Keyed socket","Battery","Loaded tool","Hinged doors"]: palette.set_item_custom_fg_color(i,CYAN)

func _pick_item(i: int) -> void:
	host.choose("Place",palette.get_item_metadata(i))

func _pick(i: int, _where: Vector2, mouse: int) -> void:
	if mouse != MOUSE_BUTTON_LEFT: return
	host.choose("Select") if host.draft.is_empty() else host.active_tool("Select")
	host.select_record(tree.get_item_metadata(i),Input.is_key_pressed(KEY_CTRL),Input.is_key_pressed(KEY_ALT))

func tool_changed() -> void:
	if not is_instance_valid(roof): return
	for key in toolset:
		toolset[key].add_theme_color_override("font_color",CYAN if key==host.tool else PAPER)
	for key in views:
		views[key].add_theme_color_override("font_color",CYAN if key==host.surface.view else PAPER)
	roof.text = "Show roof" if host.surface.hide_roof else "Hide roof"
	isolate.add_theme_color_override("font_color",CYAN if host.surface.isolate else PAPER)
	var label: String = host.tool if host.placement == "" else host.catalog[host.placement].name
	if host.tool == "Place": label += "   ·   %.1f°" % rad_to_deg(host._insert_yaw)
	tool_tip.text = "%s    /    datum %+.3f m   ·   m or mm" % [label,host.floor_y()]
	axis.select(AXES.keys().find(host.axis))
	height.text = number_text(host.datum)
	if host.tool != "Place": palette.deselect_all()

func sync(lists := true) -> void:
	var data: Dictionary = host.current()
	var pending: bool = not host.draft.is_empty()
	title.text = ("•   " if host.dirty() else "") + data.name
	title.tooltip_text = data.name + "\n" + (host.path if host.path != "" else "Unsaved department") + "\nClick to rename"
	preview_bar.get_parent().visible = pending
	preview_text.text = "PREVIEW   /   " + host.draft_label
	accept_button.disabled = not host.draft_error.is_empty()
	undo_button.disabled = host.history.is_empty() and not pending
	redo_button.disabled = host.future.is_empty() or pending
	check_button.text = "Review   %d" % host.issues.size()
	check_button.disabled = host.issues.is_empty()
	check_button.add_theme_color_override("font_color",AMBER if host.issues.size() else CYAN)
	if lists:
		level.clear()
		for f in data.floors:
			level.add_item("%s   %+.3f m" % [f.name,f.y])
			level.set_item_metadata(level.item_count-1,f.id)
			if f.id==host.active_floor: level.select(level.item_count-1)
		tree.clear()
		for r in data.rooms:
			if r.floor != host.active_floor: continue
			_tree_row(r,"",CYAN)
			for link in data.links:
				if link.a == r.id: _tree_row(link,"    ↳  ",AMBER if link.b=="" else PAPER)
			for item in data.items:
				if item.room == r.id: _tree_row(item,"    ·  ",MUTED)
	tree.deselect_all()
	for i in tree.item_count:
		if tree.get_item_metadata(i) in host.selection: tree.select(i,false)
	tool_changed()
	_inspect()

func _tree_row(rec: Dictionary, prefix: String, fg: Color) -> void:
	var i := tree.add_item(prefix + rec.name)
	tree.set_item_metadata(i,rec.id)
	tree.set_item_tooltip(i,rec.name + "\n" + rec.id)
	tree.set_item_custom_fg_color(i,fg)

func _entry(label: String, key: String, value: String) -> LineEdit:
	var row := _row(inspector)
	_text(row,label,MUTED,14).custom_minimum_size.x = 92
	var field := _field(row,value,90)
	field.name = "Field_" + key
	fields[key] = field
	field.text_submitted.connect(_apply)
	return field

func _choice(label: String, key: String, options: Dictionary, value: String) -> OptionButton:
	var row := _row(inspector)
	_text(row,label,MUTED,14).custom_minimum_size.x = 86
	var picker := _options(row,options,value)
	picker.name = "Field_" + key
	fields[key] = picker
	return picker

func _toggle(key: String, label: String, enabled: bool) -> void:
	var toggle := CheckBox.new()
	toggle.name = "Field_" + key
	toggle.text = label
	toggle.button_pressed = enabled
	fields[key] = toggle
	inspector.add_child(toggle)

func _values(rec: Dictionary, keys: Array) -> void:
	for key in keys:
		var value := float(rec.get(key,0.0))
		if key in host.ANGLES: value = rad_to_deg(value)
		var label: String = HEADINGS[key]
		if rec.has("floor"): label = {"x":"Centre X","z":"Centre Z","w":"Clear W","h":"Clear H","d":"Clear D"}.get(key,label)
		if rec.has("a"): label = {"w":"Clear W","h":"Clear H"}.get(key,label)
		if _editing == "floor" and key == "y": label = "Elevation"
		_entry(label,key,number_text(value))

func _apply(_text_value := "") -> void:
	var changes := {}
	for key in fields:
		var field: Control = fields[key]
		if field is CheckBox:
			changes[key] = field.button_pressed
		elif field is OptionButton:
			changes[key] = _value(field)
		elif key in ["name","notes"]:
			changes[key] = field.text.strip_edges()
		else:
			var value := number(field.text,key not in ["charge","energy","vx","vy","vz","window"] and key not in host.ANGLES)
			if not is_finite(value) or absf(value)>10000:
				host.notice("Invalid value for %s. Use a decimal number, metres or mm." % HEADINGS.get(key,key))
				field.grab_focus()
				return
			if key in host.ANGLES: value = deg_to_rad(value)
			# Preserve unedited floating point fields exactly, including recipe
			# dimensions and orthogonal rotations after repeated name changes.
			var existing: Dictionary = Plan.get_record(host.current(),_pointer)
			if existing.has(key):
				var initial: float = existing[key]
				var decimal := number_text(rad_to_deg(initial) if key in host.ANGLES else initial)
				if decimal == field.text: value = initial
			changes[key] = value
	host.apply_record(_pointer,changes,_editing)

func _inspect() -> void:
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	fields.clear()
	var rec: Dictionary = host.selected()
	var data: Dictionary = host.current()
	_editing = host.selection_mode
	if _editing=="floor":
		rec = Plan.get_record(data,host.active_floor)
	elif _editing=="department":
		rec = data
	_pointer = rec.get("id","")
	if _scroll_key != _pointer:
		scroll.scroll_vertical = 0
		_scroll_key = _pointer
	if rec.is_empty():
		_text(inspector,"MEASURED DEPARTMENT",PAPER,15,true)
		_explain("%d rooms   ·   %d openings\n%d fittings   ·   %d levels" % [data.rooms.size(),data.links.size(),data.items.size(),data.floors.size()])
		_section("FIRST BAY")
		_explain("Draw between inside corners, or use + Room. Enter sizes as metres or mm. Select the room to attach the next bay.")
		_button(inspector,"+ Measured room",host.suggest_room)
		_button(inspector,"Draw rectangle   D",host.choose.bind("Draw",""))
		_button(inspector,"Recover working copy",host.open_file.bind("Recover"))
		_section("QUICK KEYS")
		_explain("Click a part, then click its base point. Add an Otis start to choose where to play.\n\nScroll to zoom   ·   MMB to pan\nRMB to orbit   ·   F to frame\nCtrl+click to select several\nShift bypasses snaps\nTab cycles targets")
		return
	var active: bool = host.draft.is_empty()
	var type_name := ""
	if _editing == "floor": type_name = "SURVEY DATUM"
	elif _editing == "department": type_name = "DEPARTMENT"
	elif rec.has("floor"): type_name = "ROOM   /   CLEAR DIMENSIONS"
	elif rec.has("a"): type_name = "OPENING   /   " + String(rec.kind).to_upper()
	else: type_name = String(host.catalog[rec.kind].get("capability",rec.kind)).to_upper()
	_text(inspector,type_name,PAPER,14,true)
	var id_label := _text(inspector,rec.id,MUTED,12,true)
	id_label.tooltip_text = rec.id
	id_label.mouse_filter = MOUSE_FILTER_PASS
	if _editing == "record":
		if host.selection.size()>1:
			_explain("%d selected. Fields edit the last pick. Move or duplicate the entire set." % host.selection.size())
		var actions := _row(inspector,4)
		_button(actions,"Copy",host.duplicate_records.bind(1,Vector3.ZERO),"Ctrl+D").disabled = not active
		if rec.has("yaw"): _button(actions,"Rotate",host.rotate_selection.bind(1),"R   ·   Shift+R reverses direction")
		if rec.has("room"):
			var grouped: bool = rec.get("group","") != ""
			_button(actions,"Split" if grouped else "Group",host.group_records,"Ctrl+G").disabled = not active or (not grouped and host.selection.size()<2)
		_button(actions,"Delete",host.delete_records,"Delete").disabled = not active
		if rec.has("floor") and active:
			_button(inspector,"Attach room or add opening  ↓",func(): scroll.scroll_vertical = 10000)
	_entry("Name","name",rec.name)
	if _editing=="floor":
		_values(rec,["y"])
		_explain("Every room on this floor follows its surveyed height.")
	elif _editing=="department":
		_explain("The name is a label. Existing equipment and connections retain their IDs.")
	elif rec.has("floor"):
		var levels := {}
		for f in data.floors: levels[f.id] = f.name
		_choice("Level","floor",levels,rec.floor)
		_choice("Shape","shape",{"box":"Rectangular","cylinder":"Cylinder"},rec.get("shape","box"))
		_values(rec,["x","z","yaw","w","d","h","t","slab"])
		if rec.get("shape")=="cylinder":
			_explain("Set W and D to the clear diameter. One centred tangent opening.")
			_toggle("berths","Wall cradles",rec.get("berths",false))
			_explain("Dormant ICF units, air returns and supply trays. Minimum 10 m diameter and height.")
		_toggle("wake","Zero gravity at wake",rec.get("wake",false))
		_entry("Drift time s","window",number_text(rec.get("window",8.)))
		_explain("Seconds after the warning until gravity returns. Mark the start and loose articles as floating.")
		_explain("Outside envelope\n%.3f × %.3f × %.3f m  /  W × D × H" % [rec.w+2*rec.t,rec.d+2*rec.t,rec.h+2*rec.slab])
	elif rec.has("a"):
		var target: String = Plan.get_record(data,rec.b).get("name","Unpaired")
		_explain("%s   →   %s" % [Plan.get_record(data,rec.a).name,target])
		_choice("Face","side",SIDES,rec.side)
		_choice("Type","kind",{"door":"Sliding door","opening":"Passage","window":"Glazing","vent":"Vent"},rec.kind)
		_values(rec,["offset","w","h","sill","travel"])
		var open := CheckBox.new()
		open.text = "Door starts open"
		open.button_pressed = rec.open
		fields["open"] = open
		inspector.add_child(open)
		_explain("Offsets run along +Z on E/W, +X on N/S. Travel applies per leaf.")
	else:
		var rooms := {}
		for room in data.rooms: rooms[room.id] = room.name
		_choice("In room","room",rooms,rec.room)
		_values(rec,["x","z","y","yaw"])
		if rec.kind in ["spawn","stock"]:
			var room:Dictionary = Plan.get_record(data,rec.room)
			_explain("%+.3f m above %s  ·  %+.3f m absolute\nPage Up / Down to lift or lower" % [rec.y,Plan.get_record(data,room.floor).name,Plan.frame(data,rec.room).origin.y+rec.y])
			_toggle("floating","Floating placement",rec.get("floating",false))
			if room.get("wake",false) or rec.get("floating",false):
				_values(rec,["vx","vy","vz"])
				_explain("Initial drift along room axes. Y points up. Use Alt + click to move a group member alone.")
			else: _explain("Enable zero gravity on the room to place floating articles.")
		if rec.kind=="mount": _choice("Spare","slot",Plan.SPARES,rec.slot)
		if rec.kind=="stock" and (data.version==2 or rec.has("spare")):
			var spares := {"":"Raw stock"}
			spares.merge(Plan.SPARES)
			_choice("Spare","spare",spares,rec.get("spare",""))
			_choice("Finish","finish",{"":"Plain","stud":"Stud · rod","ram":"Ram · tube"},rec.get("finish",""))
		var options := Kit.recipes(rec.kind)
		if not options.is_empty():
			var labels := {}
			for id in options: labels[id] = options[id].name
			if labels.size()>1: _choice("Recipe","recipe",labels,Kit.recipe(rec))
			_explain("%.4f × %.4f × %.4f m   /   W × D × H" % [rec.w,rec.d,rec.h])
		if rec.kind == "pack":
			var sockets := {"":"Loose"}
			for item in data.items:
				if item.kind == "receiver": sockets[item.id] = item.name + "  ·  " + item.id.left(7)
			_choice("Mount","mounted",sockets,rec.get("mounted",""))
			_entry("Charge Wh","charge",number_text(rec.get("charge",options[Kit.recipe(rec)].capacity)))
		if rec.kind == "light": _entry("Intensity","energy",number_text(rec.get("energy",2.0)))
		if not options.is_empty(): _values(rec,["pitch","roll"])
		if options.is_empty() and rec.kind not in ["spawn","terminal","mount","cradle"]: _values(rec,["w","d","h"])
		if rec.kind in DETAIL: _explain(DETAIL[rec.kind])
		if rec.get("kind","") == "spawn": _button(inspector,"Play from this start   F6",host.play.bind(false,rec.id)).disabled = not active
	_accent(_button(inspector,"Preview parameters",_apply,"Enter in a field to preview all changes"))
	if rec.has("a"):
		_button(inspector,"Pair to adjacent room" if rec.b=="" else "Unlink far end",host.pair.bind(rec.id,rec.b!=""))
	if not active or _editing != "record": return
	if rec.has("room"):
		_section("ARRAY   /   EXTRA COPIES")
		var row := _row(inspector)
		var count := _field(row,"2",40)
		count.tooltip_text = "Extra copies   ·   1–48"
		var along := _options(row,{"X":"X","Y":"Y","Z":"Z"})
		var spacing := _field(row,"2.5",65)
		spacing.tooltip_text = "World spacing in metres or mm"
		_button(inspector,"Preview linear array",func():
			var n := count.text.to_int()
			var distance := number(spacing.text)
			if not count.text.is_valid_int() or n<1 or n>48 or not is_finite(distance) or absf(distance)<.001:
				host.notice("Choose 1–48 extra copies and at least 1 mm spacing.")
				return
			var direction: Vector3 = {"X":Vector3.RIGHT,"Y":Vector3.UP,"Z":Vector3.BACK}[_value(along)]
			host.duplicate_records(n,direction*distance))
	if rec.has("floor"): _room_actions(rec)
	if not rec.has("a"): _button(inspector,"Save as template…",host.open_file.bind("Template"))

func _room_actions(rec: Dictionary) -> void:
	_section("WALL   /   LOCAL FACE")
	var row := _row(inspector)
	var sides := _options(row,SIDES,_attach_side)
	sides.name = "Face"
	sides.item_selected.connect(func(_i): _attach_side = _value(sides))
	_text(row,"Offset",MUTED,13)
	var offset := _field(row,"0",65)
	offset.name = "PortOffset"
	offset.tooltip_text = "From wall centre along +Z on E/W or +X on N/S"
	var attach := _row(inspector)
	_text(attach,"W")
	var w := _field(attach,"6",60)
	_text(attach,"D")
	var d := _field(attach,"6",60)
	w.name = "AttachWidth"
	d.name = "AttachDepth"
	var door := _options(inspector,{"door":"Attach with freight door","opening":"Attach with passage","":"Attach plain wall"},_attach)
	door.item_selected.connect(func(_i): _attach = _value(door))
	_button(inspector,"Attach room",func():
		if not is_finite(number(w.text)) or not is_finite(number(d.text)) or not is_finite(number(offset.text)):
			host.notice("Check W, D and Offset. Use metres or mm.")
			return
		host.attach(rec.id,_value(sides),number(w.text),number(d.text),number(offset.text),_value(door)))
	var port_row := _row(inspector)
	var type := _options(port_row,PORTS,_port)
	type.name = "OpeningType"
	type.item_selected.connect(func(_i): _port = _value(type))
	_button(port_row,"Add opening",func():
		var v := number(offset.text)
		if is_finite(v): host.add_port(rec.id,_value(sides),v,_value(type))
		else: host.notice("Enter a valid offset."))
	_explain("Move the selected inside face outward (+) or inward (−). Neighbours follow the shared wall.")
	var move := _row(inspector)
	var amount := _field(move,"100 mm",70)
	amount.name = "MoveAmount"
	_button(move,"Move wall",func():
		var v := number(amount.text)
		if is_finite(v): host.move_wall(rec.id,_value(sides),v)
		else: host.notice("Enter a signed wall movement."))
