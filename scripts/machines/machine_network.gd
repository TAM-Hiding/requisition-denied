class_name MachineNetwork
extends RefCounted
## Stateless projection of the Facility's mechanical graph. No separate
## electrical edges, ownership records or saved capability lists.
var _world: Node
var _graph: FasteningSystem
var capability_providers: Array[Callable] = []
var owner_for: Callable

func _init(world: Node) -> void:
	_world = world
	_graph = world.fastening

## Traverse both mechanical edge types. Fasteners alone define solver roots.
func members_of(body: PhysicsBody3D) -> Array[PhysicsBody3D]:
	return _graph.articulated_members(body)

func assemblies() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for component in _world.get_tree().get_nodes_in_group(&"machine_components"):
		if not _graph.usable_body(component) or not _world.is_ancestor_of(component):
			continue
		var root := _graph.physics_root(component)
		if not seen.has(root):
			var machine := assembly(root)
			for island in machine.roots:
				seen[island] = true
			result.append(machine)
	return result

## Prefer frame stock to service parts. Splits retain the datum on its side
## and choose a new one on the other. Solver root changes have no effect.
func _datum(members: Array[PhysicsBody3D]) -> String:
	var best := ""
	var priority := 99
	for part in members:
		if part.has_meta(&"oem_cartridge"): continue
		var id := WorldEntities.id_for(part)
		if id.is_empty():
			continue
		var rank := 0 if WorldEntitySchema.stock_serial(id) > 0 else 1
		if part is MachineComponent:
			rank = 0 if part.module_kind in [&"frame",&"deck"] else 2
		if rank < priority or (rank == priority and id.naturalnocasecmp_to(best) < 0):
			priority = rank
			best = id
	return best

func assembly(body: PhysicsBody3D) -> Dictionary:
	var members := members_of(body)
	var roles := {}
	for member in members:
		if member is MachineComponent and _graph.usable_body(member):
			if not roles.has(member.module_kind):
				roles[member.module_kind] = []
			roles[member.module_kind].append(member)
	var clusters: Array = roles.get(&"cluster", [])
	var installed := members.size() > 1 and not clusters.is_empty()
	var cluster: MachineComponent = null
	if installed and clusters.size() == 1 and clusters[0].functional():
		cluster = clusters[0]
	var roots: Array[PhysicsBody3D] = []
	var mass_kg := 0.0
	for member in members:
		var island := _graph.physics_root(member)
		if island in roots: continue
		roots.append(island)
		if island is RigidBody3D: mass_kg += island.mass
	var carrier := _graph.physics_root(cluster if cluster else body)
	var forward := Vector3.FORWARD
	if cluster:
		forward = (-cluster.global_basis.z).rotated(cluster.global_basis.y.normalized(),-PI*.5*cluster.forward_quarters)
	var optics = _world.get("optics")
	return {"root":carrier,"roots":roots,"mass_kg":mass_kg,"forward":forward,
		"bus":_graph, "bus_revision":_graph.topology_revision,
		"pilot":optics.get("pilot") if optics else null, "members":members, "roles":roles,
		"machine_id":_datum(members), "cluster_id":WorldEntities.id_for(cluster) if cluster else "",
		"clusters":clusters, "cluster":cluster, "installed":installed,
		"batteries":roles.get(&"battery", []), "wheels":roles.get(&"wheel", []),
		"casters":roles.get(&"caster", []), "seats":roles.get(&"seat", [])}

## Read-only snapshot, including ordinary structural assemblies that have no
## modules at all. Re-read charge and condition even between physics ticks.
func describe(body: PhysicsBody3D) -> Dictionary:
	var data := assembly(body)
	MachinePower.sample(data, 1.0 / Engine.physics_ticks_per_second)
	data.powered = data.available_w > 0.0
	data.capabilities = []
	data.owner = "None"
	data.power_w = 0.0
	data.demand_w = 0.0
	if data.clusters.size() > 1:
		data.status = "CONFLICTING CONTROL CLUSTERS"
	elif data.cluster == null:
		data.status = "CONTROL CLUSTER OFFLINE" if not data.clusters.is_empty() else (
			"POWER AVAILABLE · NO CONTROLLER" if data.powered else "PASSIVE · NO CONTROLLER")
	elif not data.controlled:
		data.status = "NO POWER SOURCE" if data.batteries.is_empty() else "INSUFFICIENT POWER"
	else:
		data.capabilities.append("Control")
		data.status = "CONTROL READY · NO ACTUATORS"
	if data.cluster != null:
		for provider in capability_providers:
			provider.call(data)
	if data.controlled:
		data.owner = owner_for.call(data.cluster, data) if owner_for.is_valid() else "Idle"
	return data
