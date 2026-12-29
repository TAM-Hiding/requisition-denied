extends CanvasLayer
const Voices = preload("res://scripts/awakening/voices.gd")
var voices := Voices.new()
var cycle
var actor: OtisController
var subtitle: Label
var prompt: Label
var diagnostic: Label
var snow := ColorRect.new()
var line := ""
var beats := {}
var end := 0
var check_weight := 1.
var touched := false
var _last_pitch := 0.
var _last_yaw := 0.
var _last_roll := 0.
var _landing := -1
var _tip_end := -1

func _label(y:float,px:int,tint:String) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.anchor_top=y
	label.anchor_bottom=y
	label.offset_left=-325
	label.offset_right=325
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",Color(tint))
	label.add_theme_color_override("font_outline_color",Color("#051216"))
	label.add_theme_constant_override("outline_size",6)
	add_child(label)
	return label

func setup(power:Node) -> void:
	cycle=power
	actor=cycle.actor
	layer=51
	voices.install(self)
	cycle.motion.reduced_motion=voices.options.reduced
	subtitle=_label(.705,21,"#f2f5ea")
	prompt=_label(.18,17,"#a9ece4")
	diagnostic=_label(.117,15,"#ffc56b")
	snow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	snow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(snow)
	snow.visible=cycle.air_start and not voices.options.reduced
	if not cycle.air_start: return
	var effect := ShaderMaterial.new()
	effect.shader=Shader.new()
	effect.shader.code="""
shader_type canvas_item;
void fragment() {
	vec2 p = floor(FRAGCOORD.xy * vec2(0.48, 0.62));
	float grain = fract(sin(dot(p, vec2(12.9898,78.233))+floor(TIME*45.))*43758.5453);
	float scan = 0.64+0.36*step(0.5,fract(p.y*0.5));
	COLOR = vec4(vec3(0.64,0.86,0.79)*grain*scan,COLOR.a);
}"""
	snow.material=effect
	beats={54:"where",189:"charge",432:"gravity"}

func _input(event:InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared()>0.: touched=true

func _boot(t:int) -> void:
	if t==1: FacilitySound.play(actor,&"optic")
	if t in [9,25]: FacilitySound.play(actor,&"servo")
	if t in [14,31,39]:
		FacilitySound.play(actor,&"brake" if t==31 else &"wrench_tick",.9,actor.to_global(Vector3(-.18,.12,0)))
	if t>49: return
	snow.modulate.a = pow(maxf(0.,1.-t/29.),1.7)
	snow.visible = t<29 and not voices.options.reduced
	if touched or voices.options.reduced: check_weight = maxf(0.,check_weight-.20)
	var u := clampf(t/48.,0.,1.)
	var amount := sin(PI*u)*check_weight if t<48 else 0.
	var pitch := amount*(-.12+.1*sin(2.*PI*u))
	var yaw := amount*.14*cos(PI*u)
	var roll := amount*.035*sin(2.*PI*u)
	var cam := actor.camera
	cam.rotation.x=clampf(cam.rotation.x+pitch-_last_pitch,-1.5,1.5)
	cam.rotation.y+=yaw-_last_yaw
	cam.rotation.z+=roll-_last_roll
	_last_pitch=pitch
	_last_yaw=yaw
	_last_roll=roll

func landing(injured:bool) -> void:
	_landing=cycle.ticks
	if injured:
		beats[_landing+20]="move"
		beats[_landing+176]="some"
		beats[_landing+329]="cradle"
	else:
		beats[_landing+20]="stock"
		beats[_landing+221]="ankle"

func _key(action:StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode)
	return InputMap.action_get_events(action)[0].as_text() if InputMap.action_get_events(action) else "Unbound"

func tick() -> void:
	var t:int=cycle.ticks
	if cycle.air_start:
		_boot(t)
		if t==cycle.transition-42: FacilitySound.play(actor,&"motor_start")
	if t>=end:
		subtitle.text=""
		line=""
	if beats.has(t):
		var id: String=beats[t]
		var skip: bool = id=="cradle" and (cycle.service.docked or not is_instance_valid(cycle.service.cradle))
		if not skip and (id!="ankle" or cycle.motion.noisy):
			line=id
			var row: Array=Voices.LINES[id]
			end=t+roundi(row[2]*60.)
			subtitle.text=row[0].to_upper()+"     "+row[1]
			voices.say(id)
	if _landing>=0 and t>_landing+620:
		cycle.world.aurora.cognition.scripted_exchange=false
	prompt.text=""
	diagnostic.text=""
	# Keep the complete caption beside the parts board at 1280×720.
	var beside:bool=cycle.service.docked and not cycle.service.busy
	subtitle.offset_left=154 if beside else -325
	subtitle.offset_right=610 if beside else 325
	if cycle.service.docked:
		if line=="cradle":
			voices.speaker.stop()
			line=""
			subtitle.text=""
		return
	if cycle.motion.failed.size()>0:
		var parts := PackedStringArray()
		for s:String in cycle.motion.failed: parts.append(s.capitalize().to_upper())
		diagnostic.text="DRIVE OFFLINE     /     "+"    ·    ".join(parts)
	elif cycle.motion.noisy and _landing>0 and t<_landing+600:
		diagnostic.text="L  ANKLE     /     IRREGULAR RESPONSE"
	if not cycle.consumed and t>426:
		if cycle.motion.gripping() and not actor.physical_grip.on_conduit():
			if actor.physical_grip._member is RigidBody3D:
				prompt.text="Loose hardware   ·   Tap %s to let go"%_key("drop_item")
			return
		if cycle.motion.gripping():
			if cycle.restored_gravity and _tip_end<0: _tip_end=t+540
			if t<_tip_end or _tip_end<0:
				prompt.text="%s + %s    Slide down   ·   Let go of movement to brake   ·   Tap %s to release"%[_key("locomotion_sprint"),_key("move_back"),_key("drop_item")]
		elif not cycle.restored_gravity:
			prompt.text="Aim at the conduit   ·   Hold %s to catch    /    %.1f s"%[_key("drop_item"),maxf(0.,(cycle.transition-maxi(t,cycle.WARNING_END))/60.)]
