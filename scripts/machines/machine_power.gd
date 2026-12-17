class_name MachinePower
extends RefCounted
## One parallel bank per articulated domain. Ratings are W, storage is Wh.
## The meter is derived, and only the cells own energy across rebuilds.
const STANDBY_W := 4.0

static func limit(cell: MachineComponent, delta: float) -> float:
	if not cell.functional() or delta <= 0.0:
		return 0.0
	return minf(cell.power_w, maxf(0.0, cell.charge_wh) * 3600.0 / delta)

static func sample(data: Dictionary, delta: float, requested_arm: VehicleModule = null) -> void:
	data.charge_wh = 0.0
	data.capacity_wh = 0.0
	data.available_w = 0.0
	for cell: MachineComponent in data.batteries:
		data.charge_wh += cell.charge_wh
		data.capacity_wh += cell.capacity_wh
		data.available_w += limit(cell, delta)
	data.controlled = is_instance_valid(data.cluster) and data.cluster.functional() and data.available_w > STANDBY_W

	data.oem_w = 0.0
	data.oem_demand = 0.0
	data.oem_scale = 0.0
	data.oem_powered = false
	if not data.controlled: return
	var pilot = data.get("pilot")
	var remote: bool = pilot != null and pilot.control == data.cluster
	var optics := 0.0
	var motors := 0.0
	for kind in [&"camera",&"head",&"arm",&"leg"]:
		for part: VehicleModule in data.get("roles",{}).get(kind,[]):
			if not part.functional(): continue
			if kind in OemCatalog.OPTICAL:
				optics += part.power_w
			elif part == requested_arm or part.pose_goal != part.oem_pose or part.settling_s > 0.0 or (remote and (kind == &"leg" or pilot.working(part))):
				motors += part.power_w
			elif kind == &"leg" and not remote:
				motors += part.power_w * data.cluster.balance_duty
	data.oem_demand = optics + motors
	var budget: float = data.available_w - STANDBY_W
	if budget < optics: return
	data.oem_powered = true
	data.oem_scale = minf(1.0,(budget-optics)/motors) if motors > 0 else 1.0
	data.oem_w = optics + motors * data.oem_scale

## The actuator solver reports requested and actual demand separately.
## Debit once after allocation, sharing by each pack's sustainable output.
static func draw(data: Dictionary, watts: float, delta: float) -> void:
	data.power_w = clampf(watts, 0.0, data.available_w)
	if data.power_w <= 0.0:
		return
	for cell: MachineComponent in data.batteries:
		var share := limit(cell, delta) / float(data.available_w)
		cell.charge_wh = maxf(0.0, cell.charge_wh - float(data.power_w) * share * delta / 3600.0)
