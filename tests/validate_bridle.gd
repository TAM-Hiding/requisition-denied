extends "res://tests/validate_crane_rigging.gd"
## Reuse the reference hoist actuator to isolate two sling rows and their load.

func run() -> void:
	await lift(85.0, 0.0, 0.0)
	await lift(5000.0, 0.0, 0.0)
	await lift(50000.0, 0.0, 0.0)
	await lift(85.0, 0.18, 0.0)
	await lift(85.0, 0.0, 0.16)
	await test_limits()
	print("RD-022 two-leg bridle: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func lift(mass: float, extra: float, offset: float) -> void:
	var h := make_hoist(mass)
	await frames(15)
	var first := Vector3(-0.53 + offset, 0.10, 0)
	var second := h.load_body.to_global(Vector3(0.53 + offset, 0.10, 0))
	check(h.attach(first).is_empty(), "First leg connects")
	var rig := h.strap
	check(not rig.add_leg(rig.load_point(), 1.5).is_empty(), "Sub-100 mm spacing is rejected")
	check(not rig.add_leg(second, 5.1).is_empty(), "A leg beyond its physical length is rejected")
	var paid := h.throat().distance_to(second) + rig.initial_slack_m + extra
	check(rig.add_leg(second, paid).is_empty(), "Second independent leg connects")
	check(not rig.add_leg(second, paid).is_empty(), "A third leg cannot duplicate a physical constraint")
	await frames(5)
	check(rig.first_tension_n == 0 and rig.second_tension_n == 0, "Neither slack leg pushes")
	h.speed = 0.45
	await frames(230)
	h.speed = 0.0
	await frames(180)
	var a := rig.first_tension_n
	var b := rig.second_tension_n
	var angle := rad_to_deg(asin(clampf(h.load_body.global_basis.x.y,-1,1)))
	var weight := mass * 9.8
	print("Mass %.0f kg | second extra %.3f m | offset %.3f m | A/B %.1f/%.1f N | resultant %.1f N | tilt %.2f deg | rise %.3f m" % [
		mass, extra, offset, a, b, rig.tension_newtons, angle, h.load_body.position.y-0.10])
	check(h.load_body.position.y > 1.38 and a > 0 and b > 0, "Both legs carry the suspended beam")
	check(absf(rig.hook_impulse.y * 60.0 + weight) < weight * 0.10, "Single hook reaction balances one load weight")
	check(h.load_body.angular_velocity.length() < 0.12, "Bridle rotation settles")
	if is_zero_approx(extra) and is_zero_approx(offset):
		check(absf(a-b) < weight * 0.03 and absf(angle) < 2, "Balanced legs share the load and hang level")
	elif extra > 0:
		check(angle < -5, "The longer right leg hangs lower")
	else:
		check(absf(a-b) > weight * 0.10, "Offset points redistribute leg tension")
	var speed := h.load_body.linear_velocity
	var pose := h.load_body.global_transform
	rig.detach()
	check(rig.second_length_m == 0 and not rig.is_attached() and h.load_body.linear_velocity == speed and h.load_body.global_transform == pose,
		"Release clears both legs without changing the load pose or velocity")
	h.queue_free()
	await frames(2)

func test_limits() -> void:
	var h := make_hoist(5000)
	await frames(10)
	check(h.attach(Vector3(-0.53,0.1,0)).is_empty(), "Instrumented overload attaches")
	var right := h.load_body.to_global(Vector3(0.53,0.1,0))
	var rig := h.strap
	rig.first_limit_n = 8000
	check(rig.add_leg(right,h.throat().distance_to(right)+0.03,6000).is_empty(), "Each reference leg has its own force ceiling")
	h.speed = 0.50
	await frames(100)
	check(is_equal_approx(rig.first_tension_n,8000) and is_equal_approx(rig.second_tension_n,6000),
		"Overload clamps each physical leg at its separate force limit")
	check(h.load_body.position.y < 0.13 and rig.hook_impulse.length() <= 14000.0/60 + 0.01,
		"Limited legs cannot hoist the overload or multiply the available impulse")
	h.queue_free()
	await frames(2)
