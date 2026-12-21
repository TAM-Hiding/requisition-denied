extends "res://tests/fixtures/rd030b/gait.gd"
## Run this same script by absolute path on either checkout. The wall
## intervals include waiting for the next process or physics callback.
class LastNode extends Node:
	var physics := 0
	var frames := 0
	var physics_start := 0
	var frame_start := 0
	func _physics_process(_delta: float) -> void:
		if physics_start: physics += Time.get_ticks_usec()-physics_start
		physics_start = 0
	func _process(_delta: float) -> void:
		if frame_start: frames += Time.get_ticks_usec()-frame_start
		frame_start = 0
	func mark_physics() -> void: physics_start = Time.get_ticks_usec()
	func mark_frame() -> void: frame_start = Time.get_ticks_usec()

var count := 0
var times := PackedFloat64Array()
var prev := 0

func sample() -> void:
	var now := Time.get_ticks_usec()
	if prev: times.append(float(now-prev)/1000.)
	prev = now
	count += 1

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var machines := []
	for kit in [10,4,15]:
		var built := OemPlatform.assemble(world.scrap_supply,kit)
		check(built.ok,"Order kit %d %s" % [kit,built.error])
		if built.ok: machines.append(world.machines.describe(built.parts[0]).cluster)
		for i in 12: await physics_frame
	if not machines.is_empty():
		check(world.optics.pilot.start(machines[0]).is_empty(),"Pilot first walker")
		for i in 60: await physics_frame
		var last := LastNode.new()
		last.process_priority = 100000
		last.process_physics_priority = 100000
		world.add_child(last)
		physics_frame.connect(last.mark_physics)
		process_frame.connect(last.mark_frame)
		var period := Engine.physics_ticks_per_second
		var start := Engine.get_process_frames()
		var now := Time.get_ticks_usec()
		physics_frame.connect(sample)
		for i in 240:
			if i%60==0: key(KEY_W,i%120==0)
			await physics_frame
		physics_frame.disconnect(sample)
		var elapsed := (Time.get_ticks_usec()-now)*.001
		var frames := Engine.get_process_frames()-start
		times.sort()
		print("PROFILE machines=",machines.size()," hz=",period," ticks=",count," frames=",frames,
			" wall_ms/frame=",elapsed/maxi(frames,1)," wall_ms/tick=",elapsed/count,
			" tick_p95=",times[int(times.size()*.95)],
			" callbacks_physics_ms=",last.physics*.001/maxi(count-1,1),
			" callbacks_frame_ms=",last.frames*.001/maxi(frames,1))
		check(period==60 and count==240,"Fixed physics window")
		world.optics.finish()
	world.queue_free()
	await process_frame
	print("Profile · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
