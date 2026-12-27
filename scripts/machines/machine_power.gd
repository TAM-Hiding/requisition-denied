class_name MachinePower
extends RefCounted
## One parallel bank per articulated domain. Ratings are W, storage is Wh.
## The meter is derived, and only the cells own energy across rebuilds.
const STANDBY_W := 4.0
const COOLING_RATE := 0.1 # Peak seconds restored per second at zero draw.

static func limit(cell: MachineComponent, delta: float) -> float:
	if not is_instance_valid(cell) or not cell.definition or not cell.functional() or delta <= 0.0 or not is_finite(delta):
		return 0.0
	if cell.module_kind != &"battery" or cell.power_w <= 0.0 or not is_finite(cell.power_w) \
			or not is_finite(cell.capacity_wh) or not is_finite(cell.charge_wh) or cell.charge_wh <= 0.0 or cell.charge_wh > cell.capacity_wh \
			or not is_finite(cell.peak_w) or not is_finite(cell.peak_used_s) or not is_finite(cell.peak_s) \
			or cell.peak_used_s < 0.0 or cell.peak_used_s > cell.peak_s or not RoboticsService.valid_supply(cell):
		return 0.0
	var watts := cell.power_w
	if cell.peak_w > watts and cell.peak_s > 0.0:
		var remaining := maxf(0.0, cell.peak_s - cell.peak_used_s)
		watts += (cell.peak_w - watts) * minf(1.0, remaining / delta)
	return minf(watts, cell.charge_wh * 3600.0 / delta)

## A withdrawn receiver can still be seated on the bench, or have been
## attached to a different rig. Old bank snapshots cannot feed the old rig.
static func _connected(data: Dictionary) -> bool:
	return is_instance_valid(data.get("bus")) and data.bus.topology_revision == data.bus_revision

static func _supply(data: Dictionary, delta: float) -> Dictionary:
	var outputs := {}
	var first_limit := INF
	data.charge_wh = 0.0
	data.capacity_wh = 0.0
	data.usable_wh = 0.0
	data.continuous_w = 0.0
	data.peak_w = 0.0
	data.peak_s = 0.0
	data.available_w = 0.0
	if not _connected(data): return outputs
	for cell in data.batteries:
		if not is_instance_valid(cell) or outputs.has(cell) or cell not in data.members: continue
		var watts := limit(cell, delta)
		outputs[cell] = watts
		if is_finite(cell.charge_wh) and cell.charge_wh >= 0.0 and cell.charge_wh <= cell.capacity_wh:
			data.charge_wh += cell.charge_wh
		if is_finite(cell.capacity_wh): data.capacity_wh += maxf(cell.capacity_wh, 0.0)
		if watts <= 0.0: continue
		data.usable_wh += cell.charge_wh
		data.available_w += watts
		data.continuous_w += minf(cell.power_w, watts)
		data.peak_w += maxf(cell.peak_w, cell.power_w)
		# First pack to exit boost at simultaneous full nameplate demand.
		first_limit = minf(first_limit, cell.charge_wh * 3600.0 / maxf(cell.peak_w, cell.power_w))
		if cell.peak_w > cell.power_w:
			first_limit = minf(first_limit, cell.peak_s - cell.peak_used_s)
	if first_limit < INF: data.peak_s = first_limit
	return outputs

static func sample(data: Dictionary, delta: float, requested_arm: VehicleModule = null) -> void:
	_supply(data, delta)
	var healthy: bool = is_instance_valid(data.cluster) and data.cluster.functional()
	data.controlled = healthy and data.available_w > STANDBY_W
	data.oem_w = 0.0
	data.oem_demand = 0.0
	data.oem_scale = 0.0
	data.oem_powered = false
	var pilot = data.get("pilot")
	var remote: bool = healthy and pilot != null and pilot.control == data.cluster
	var optics := 0.0
	var motors := 0.0
	var rated := 0.0
	for kind in [&"camera",&"head",&"arm",&"leg",&"fork"]:
		for part: VehicleModule in data.get("roles",{}).get(kind,[]):
			if not part.functional(): continue
			if kind in OemCatalog.OPTICAL:
				optics += part.power_w
				continue
			rated += part.power_w
			if part == requested_arm or part.pose_goal != part.oem_pose or part.settling_s > 0.0 or (remote and (kind == &"leg" or pilot.working(part))):
				motors += part.power_w
			elif kind == &"leg" and healthy and not remote:
				motors += part.power_w * data.cluster.balance_duty
	data.idle_w = (STANDBY_W if healthy else 0.0) + optics
	data.rated_w = data.idle_w + rated
	for wheel in data.get("wheels", []):
		if wheel.functional(): data.rated_w += wheel.power_w
	data.oem_demand = optics + motors
	var budget: float = data.available_w - STANDBY_W
	if not data.controlled or budget < optics: return
	data.oem_powered = true
	data.oem_scale = minf(1.0,(budget-optics)/motors) if motors > 0 else 1.0
	data.oem_w = optics + motors * data.oem_scale

## Recheck the physical contacts and Wh for this debit, even for a caller
## retaining an earlier reading. Share by continuous rating first, reserving
## the finite boost for demand above the whole bank's continuous output.
static func draw(data: Dictionary, watts: float, delta: float) -> void:
	var outputs := _supply(data, delta)
	data.power_w = 0.0
	if data.available_w <= 0.0 or not is_finite(watts) or watts < 0.0: return
	data.power_w = minf(watts, data.available_w)
	var steady := minf(1.0, data.power_w / data.continuous_w)
	var extra := 0.0
	if data.power_w > data.continuous_w:
		extra = (data.power_w - data.continuous_w) / (data.available_w - data.continuous_w)
	for cell: MachineComponent in outputs:
		var available: float = outputs[cell]
		if available <= 0.0: continue
		var base := minf(cell.power_w, available)
		var actual := base * steady + (available - base) * extra
		if cell.peak_s > 0.0 and cell.peak_w > cell.power_w:
			var heat := (actual - cell.power_w) / (cell.peak_w - cell.power_w) if actual > cell.power_w \
				else -COOLING_RATE * (1.0 - actual / cell.power_w)
			cell.peak_used_s = clampf(cell.peak_used_s + heat * delta, 0.0, cell.peak_s)
		cell.charge_wh = maxf(0.0, cell.charge_wh - actual * delta / 3600.0)
