#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Keep this ordered list append-only. runner.py reads literal argv below the
# marker, validates the entire inventory and never evaluates shell expressions.
exec python3 -B tests/rd030x/runner.py "$@"
# RD validation commands
run_check --headless --editor --path . --quit
python3 tests/fixtures/rd030x/assets.py
run_check --headless --path . --script tests/validate_facility.gd
run_check --headless --path . --script tests/validate_mobility.gd
run_check --headless --path . --script tests/validate_manipulation_followup.gd
run_check --headless --path . --script tests/validate_equipment_poses.gd
run_check --headless --path . --script tests/validate_project_configuration.gd
run_check --headless --path . --script tests/validate_environment.gd
run_check --headless --path . --script tests/validate_precision_placement.gd
run_check --headless --path . --script tests/validate_terminal.gd
run_check --headless --path . --script tests/validate_physics_followup.gd
run_check --headless --path . --script tests/validate_android_chassis.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_strength_upgrade.gd
run_check --headless --path . --script tests/validate_mechanical_assembly.gd
run_check --headless --path . --script tests/validate_universal_fastening.gd
run_check --headless --path . --script tests/validate_scrap_stock.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_material_delivery.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_modules.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_machine_network.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd028/persistence.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd028/persistence.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_container_cargo.gd
run_check --headless --path . --script tests/validate_wayfarer.gd
run_check --headless --path . --script tests/validate_inventory.gd
run_check --headless --path . --script tests/validate_workshop_equipment.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_belt_acquisition.gd
run_check --headless --path . --script tests/validate_equipment_interaction.gd
run_check --headless --path . --script tests/validate_equipment_refinement.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_industrial_maintenance.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_aurora.gd
run_check --headless --path . --script tests/validate_aurora_settings.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_aurora_dialogue.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_grab_cancel.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_aurora_cadence.gd
run_check --headless --path . --script tests/validate_aurora_audition.gd
python3 tests/validate_aurora_legacy_saves.py
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd023a/save_during_inference.gd
python3 tests/validate_aurora_memory_restart.py
python3 tools/aurora_ai/voice_checks.py
python3 tools/aurora_ai/llm_checks.py
run_check --headless --path . --script tests/validate_main_menu.gd
bash tests/validate_linux_launcher.sh
run_check --headless --path . --script tests/validate_satchel.gd
run_check --headless --path . --script tests/validate_world_drops.gd
run_check --headless --path . --script tests/validate_satchel_corrections.gd
run_check --headless --path . --script tests/validate_round_stock_bag.gd
run_check --headless --path . --script tests/validate_bag_opening.gd
run_check --headless --path . --script tests/validate_locomotion.gd
run_check --headless --path . --script tests/validate_playtest_corrections.gd
run_check --headless --path . --script tests/validate_prone_equipment.gd
run_check --headless --path . --script tests/validate_engineering_hall.gd
run_check --headless --path . --script tests/validate_layout_storage.gd
run_check --headless --path . --script tests/validate_layout_editor.gd
run_check --headless --path . --script tests/validate_layout_editor.gd -- --workshop-layout
run_check --headless --path . --script tests/validate_storage_cells.gd
run_check --headless --path . --script tests/validate_approved_hall_layout.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_bridge_crane.gd
run_check --headless --path . --script tests/validate_crane_service.gd
run_check --headless --path . --script tests/validate_crane_remote.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_crane_rigging.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_bridle.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_bridle.gd
run_check --headless --path . --script tests/validate_lift_mass_properties.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_strap_mode.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_industrial_stock.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_industrial_lifts.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_moving_platforms.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_beam_response.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_world_entities.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_persistence.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_persistence_integrity.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_world_environment.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd026/benchmark.gd -- --check
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd026a/asset_review.gd -- --check
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd026a/architecture_review.gd -- --check
run_check --headless --fixed-fps 60 --path . --script tests/validate_world_connections.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_fastener_checkpoint.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd027b/complex.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd027b/complex.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/validate_world_machinery.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_world_file.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_world_candidates.gd
bash tests/validate_world_publication_linux.sh
python3 tests/validate_world_publication.py
run_check --headless --fixed-fps 60 --path . --script tests/validate_facility_art.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_facility_audio.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_festoon_presentation.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_equipment_audio.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_fabrication_contacts.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_development_recovery.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_occupied_hoist.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd021/rider_save.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_hollow_stock.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_endstop_feedback.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_pendant_storage.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_extractor_contact.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_workshop.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_requisition_panel.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_delivery_skid.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_speed.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_drive.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_operation.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_obstacles.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_compound_surfaces.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_wedged_workpiece.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_placement_alignment.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_fastener_seating.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_crane_recovery.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_assembly_inspector.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_vehicle_parking.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_angle_alignment.gd
run_check --headless --fixed-fps 60 --path . --script tests/validate_mating_contact.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/operator_grip.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/vehicle_steering.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/grip_lab.gd -- --verify
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/momentum_audit.gd -- --expect-inertia
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/grip_boundaries.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd024/grip_boundaries.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025/flight_audit.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025/handling_audit.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025a/optics.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025/grip_cleanup.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025/cold_probe.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025/cold_probe.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025a/input_lifecycle.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd025a/input_lifecycle.gd -- --restore
python3 tests/validate_control_restart.py
python3 tests/validate_custom_restart.py
python3 tests/validate_rd019_world_compatibility.py
python3 tests/validate_adversarial_world.py
python3 tests/validate_vehicle_restart.py
python3 tests/validate_delivery_restart.py
run_check --headless --path . --quit-after 120
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd028/inspection.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/cart.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/seam.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/network.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/network.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/handpiece.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/guided.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd029/travel.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/catalog.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/platform.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/optics.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/limbs.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/persistence.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/persistence.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a/interfaces.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/catalog.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/oem.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/geometry.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/deposition.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/deposition.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/domain.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/links.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/rigs.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/pilot.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/gait.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/skis.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/checkpoint.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b/checkpoint.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/pickup.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/balance.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/head.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/stride.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/exit_phase.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/cold.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/cold.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b2/ledge.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/release.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/lift.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/mount.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/mount.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/grip.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/rail.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/vault.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/swing.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b5/capacity.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b5/rotation.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b5/withdraw.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b5/supported.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b5/hall.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b5/articulated.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b6/settle.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b6/mobility.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/shop_build/supervisor.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/shop_build/collection.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/camera.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/otis.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/edge.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/grips.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/climb.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/tool.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/trace.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b7/hall.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/player.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/gimbals.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/modules.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/arms.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/tools.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/wrench.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/motion.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/shoes.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b71/carrier.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/custom.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/equip.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/inventory.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/legacy.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/otis.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/service.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/spatial.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/aim.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/reach.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b72/hands.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/legs.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/radial.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/stride.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/continue.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/hands.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/chase.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/bay.gd
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/bay.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/audit.gd -- stock stairs
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b74/ownership.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b74/draw.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b74/pose.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b74/steering.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b74/hall.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b74/floor.gd -- bay-level bay-kick70 bay-kick120
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/bay.gd -- 23
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b73/bay.gd -- 23 delayed-contact
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/presentation.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/tool.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/browse.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/locked.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/drive.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/pedestal.gd -- 0 stock
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/pedestal.gd -- 0
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/pedestal.gd -- 0
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/pedestal.gd -- 0 mate
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/pedestal.gd -- 0 mate
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint_legs.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint_power.gd
PARITY_STRICT=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint_pedestal.gd -- 0
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint_pedestal.gd -- 0
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint_pedestal.gd -- 0 mate
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b75/sprint_pedestal.gd -- 0 mate
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030x/audio_exit.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030x/room_contract.gd
python3 tests/rd030x/test_runner.py
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030x/lifecycle.gd -- 1
# RD-030B.7.6 · keep the two bank processes together in a single test profile.
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/models.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/contacts.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/power.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/power_loss.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/exchange.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/bank_save.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/bank_save.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/drive.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0 mate
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0 mate
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/drive.gd -- dual
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0 dual
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0 dual
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0 mate dual
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/refit.gd -- 0 mate dual
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/exchange.gd -- coast

# RD-030B.7.7 · Hall Q–T hardware, service, recovery and transport
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/models.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/specialist.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/service.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/technician.gd
OPPOSITE=1 run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/technician.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/legs.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/legs_service.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/grapple.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/grapple_limits.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/grapple_mixed.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/fork.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/fork_limits.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/fork_limits.gd -- overload
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b77/fork_walker.gd

# RD-030X integration · a fresh process reads both storage generations.
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030x/cell_save.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030x/cell_save.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030x/probe_authority.gd

# RD-031A · real input, cold editor and test checkpoints, connected Jolt routes
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/design.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/geometry.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/editor.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/editor.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/lifecycle.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/checkpoint.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/checkpoint.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/generation.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031a/carry.gd

# RD-031B.1 · appended after all 296 parent registrations
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/design.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/contacts.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/service.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/route.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/lifetime.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/replay.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/replay.gd -- --restore
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/fall.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/fall.gd -- --restore

# RD-031B.1a · Recovery bay, motion, service library and observation links
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/berths.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/swimming.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/links.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/satchel_band.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/fabrication.gd
run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd031b1/fabrication.gd -- --restore
