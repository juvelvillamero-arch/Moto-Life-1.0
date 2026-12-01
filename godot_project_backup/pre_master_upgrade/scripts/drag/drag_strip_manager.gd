class_name DragStripManager
extends Node3D
## Manages the Phase 3 Drag Racing Strip (201m, 402m, 805m, 1000m, 2000m),
## 3D Christmas Tree starting lights, false-start detection, reaction time,
## 0-60/0-100 km/h splits, trap speed, and side-by-side AI opponent racing.

signal race_state_changed(state_name: String, banner_text: String)
signal race_telemetry(data: Dictionary)
signal race_finished(results: Dictionary)

enum RaceState { IDLE, COUNTDOWN, RACING, FALSE_START, FINISHED }

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var player_bike: MotorcycleController = $PlayerBike
@onready var ai_bike: MotorcycleController = $AIBike
@onready var camera_rig: MotorcycleCamera = $CameraRig
@onready var drag_hud: DragHUD = $DragHUD

var selected_distance_m: int = 402
var selected_ai_difficulty: int = 0
var state: RaceState = RaceState.IDLE

var _strip_container: Node3D
var _finish_arch: Node3D
var _bulb_mats: Dictionary = {} # "amber1", "amber2", "amber3", "green", "red" -> StandardMaterial3D

var _countdown_timer: float = 0.0
var _countdown_step: int = 0
var _race_elapsed_s: float = 0.0

var _player_reacted: bool = false
var _player_reaction_s: float = -1.0
var _player_t60_s: float = -1.0
var _player_t100_s: float = -1.0
var _player_et_s: float = -1.0
var _player_trap_kmh: float = 0.0

var _ai_data: Dictionary = {}
var _ai_et_s: float = -1.0
var _ai_trap_kmh: float = 0.0
var _ai_launched: bool = false
var _results_sent: bool = false


func _ready() -> void:
	_ensure_nodes()
	_build_drag_strip()
	_setup_racers()
	GameSettings.settings_changed.connect(_apply_graphics)
	_apply_graphics()


func _ensure_nodes() -> void:
	if world_env == null:
		world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if sun_light == null:
		sun_light = get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if player_bike == null:
		player_bike = get_node_or_null("PlayerBike") as MotorcycleController
	if ai_bike == null:
		ai_bike = get_node_or_null("AIBike") as MotorcycleController
	if camera_rig == null:
		camera_rig = get_node_or_null("CameraRig") as MotorcycleCamera
	if drag_hud == null:
		drag_hud = get_node_or_null("DragHUD") as DragHUD


func _apply_graphics() -> void:
	if sun_light:
		sun_light.shadow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
	if world_env and world_env.environment:
		world_env.environment.fog_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_intensity = 0.55


func start_race(distance_m: int, ai_difficulty: int) -> void:
	_ensure_nodes()
	selected_distance_m = distance_m
	selected_ai_difficulty = ai_difficulty
	_setup_racers()

	if _finish_arch:
		_finish_arch.position = Vector3(0.0, 0.0, -float(selected_distance_m))

	_reset_timers_and_lights()
	state = RaceState.COUNTDOWN
	_countdown_timer = 0.75
	_countdown_step = 0
	race_state_changed.emit("COUNTDOWN", "STAGE AT THE LINE — WAIT FOR GREEN")


func abort_to_lobby() -> void:
	_ensure_nodes()
	state = RaceState.IDLE
	_reset_timers_and_lights()
	_setup_racers()
	race_state_changed.emit("IDLE", "")


func _setup_racers() -> void:
	_ensure_nodes()
	if player_bike == null or ai_bike == null:
		return

	var p_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	if p_spec == null:
		p_spec = GarageManager.get_base_spec("kalye_125")
	player_bike.is_ai_controlled = false
	player_bike.setup_vehicle(GarageManager.active_bike_id, GarageManager.get_active_config(), p_spec, GarageManager.get_active_exhaust_profile())
	player_bike.reset_to_grid(Vector3(-2.2, 0.36, 0.0), 0.0)

	_ai_data = DragRecords.build_ai_opponent(selected_ai_difficulty, selected_distance_m)
	ai_bike.is_ai_controlled = true
	ai_bike.ai_throttle = 0.0
	ai_bike.ai_front_brake = 1.0
	ai_bike.ai_rear_brake = 1.0
	ai_bike.ai_steer = 0.0
	ai_bike.setup_vehicle(_ai_data["bike_id"], _ai_data["config"], _ai_data["spec"], selected_ai_difficulty)
	ai_bike.reset_to_grid(Vector3(2.2, 0.36, 0.0), 0.0)


func _reset_timers_and_lights() -> void:
	_race_elapsed_s = 0.0
	_player_reacted = false
	_player_reaction_s = -1.0
	_player_t60_s = -1.0
	_player_t100_s = -1.0
	_player_et_s = -1.0
	_player_trap_kmh = 0.0
	_ai_et_s = -1.0
	_ai_trap_kmh = 0.0
	_ai_launched = false
	_results_sent = false
	_set_all_bulbs(false, false, false, false, false)


func _physics_process(delta: float) -> void:
	if state == RaceState.IDLE:
		# Hold both bikes calmly at starting line while lobby is open
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 1.0
		ai_bike.ai_rear_brake = 1.0
		return

	var player_dist_m: float = maxf(0.0, -player_bike.global_position.z)
	var ai_dist_m: float = maxf(0.0, -ai_bike.global_position.z)

	if state == RaceState.COUNTDOWN:
		# Keep AI firmly staged until green light
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 1.0
		ai_bike.ai_rear_brake = 1.0

		# False-start detection: crossing start beam (> 0.35m) before Green
		if -player_bike.global_position.z > 0.35:
			state = RaceState.FALSE_START
			_set_all_bulbs(false, false, false, false, true)
			race_state_changed.emit("FALSE_START", "FALSE START — JUMPED THE LIGHT!")
			_finish_with_false_start()
			return

		_countdown_timer -= delta
		if _countdown_timer <= 0.0:
			_countdown_step += 1
			match _countdown_step:
				1:
					_set_all_bulbs(true, false, false, false, false)
					_countdown_timer = 0.55
					race_state_changed.emit("COUNTDOWN", "READY...")
				2:
					_set_all_bulbs(true, true, false, false, false)
					_countdown_timer = 0.55
					race_state_changed.emit("COUNTDOWN", "SET...")
				3:
					_set_all_bulbs(true, true, true, false, false)
					_countdown_timer = 0.55
					race_state_changed.emit("COUNTDOWN", "WAIT FOR GREEN...")
				4:
					_set_all_bulbs(false, false, false, true, false)
					state = RaceState.RACING
					_race_elapsed_s = 0.0
					race_state_changed.emit("RACING", "GO!")

	elif state == RaceState.RACING:
		_race_elapsed_s += delta

		# Player reaction time, 0-60, 0-100 splits
		if not _player_reacted and (player_dist_m > 0.15 or player_bike.speed_kmh > 2.0):
			_player_reacted = true
			_player_reaction_s = _race_elapsed_s

		if _player_t60_s < 0.0 and player_bike.speed_kmh >= 60.0:
			_player_t60_s = _race_elapsed_s
		if _player_t100_s < 0.0 and player_bike.speed_kmh >= 100.0:
			_player_t100_s = _race_elapsed_s

		# AI Launch & Straight-Line Lane Control
		var ai_delay: float = float(_ai_data.get("reaction_delay", 0.25))
		if not _ai_launched and _race_elapsed_s >= ai_delay:
			_ai_launched = true

		if _ai_launched and _ai_et_s < 0.0:
			ai_bike.ai_front_brake = 0.0
			ai_bike.ai_rear_brake = 0.0
			ai_bike.ai_throttle = float(_ai_data.get("throttle_cap", 0.95))
			# Keep AI centered in right lane X = +2.2
			var lane_err: float = 2.2 - ai_bike.global_position.x
			var heading_err: float = ai_bike.global_rotation.y
			ai_bike.ai_steer = clampf(lane_err * 0.28 + heading_err * 1.4, -0.4, 0.4)
		elif _ai_et_s >= 0.0:
			# AI crossed finish: coast & brake smoothly
			ai_bike.ai_throttle = 0.0
			ai_bike.ai_front_brake = 0.75
			ai_bike.ai_rear_brake = 0.65
			ai_bike.ai_steer = clampf((2.2 - ai_bike.global_position.x) * 0.2, -0.3, 0.3)

		# Keep player inside strip safety boundary (soft clamp if crossing center barrier extremes)
		if player_dist_m >= float(selected_distance_m) and _player_et_s < 0.0:
			_player_et_s = _race_elapsed_s
			_player_trap_kmh = player_bike.speed_kmh

		if ai_dist_m >= float(selected_distance_m) and _ai_et_s < 0.0:
			_ai_et_s = _race_elapsed_s
			_ai_trap_kmh = ai_bike.speed_kmh

		if _player_et_s >= 0.0 and not _results_sent:
			# If AI hasn't finished yet, estimate or let AI finish up to +4s; actually finish immediately with live gap!
			_finalize_race()

	elif state == RaceState.FINISHED:
		# Slow AI down cleanly in shutdown area
		ai_bike.ai_throttle = 0.0
		ai_bike.ai_front_brake = 0.65
		ai_bike.ai_rear_brake = 0.65

	race_telemetry.emit({
		"state": state,
		"elapsed_s": _race_elapsed_s,
		"player_dist_m": player_dist_m,
		"ai_dist_m": ai_dist_m,
		"target_dist_m": selected_distance_m,
		"speed_kmh": player_bike.speed_kmh,
		"rpm": player_bike.engine_rpm,
		"max_rpm": player_bike.spec.max_rpm if player_bike.spec else 8800.0,
		"gear": player_bike.current_gear,
		"cvt_ratio": player_bike.cvt_ratio,
		"lean_deg": player_bike.lean_angle_deg,
	})


func _finish_with_false_start() -> void:
	_results_sent = true
	race_finished.emit({
		"false_start": true,
		"won": false,
		"distance_m": selected_distance_m,
		"player_et_s": -1.0,
		"player_trap_kmh": 0.0,
		"reaction_s": -1.0,
		"t0_60": -1.0,
		"t0_100": -1.0,
		"ai_et_s": -1.0,
		"ai_trap_kmh": 0.0,
		"ai_label": str(_ai_data.get("label", "AI Opponent")),
		"reward_mc": 0,
		"new_record": false,
	})


func _finalize_race() -> void:
	_results_sent = true
	state = RaceState.FINISHED

	var won: bool = (_ai_et_s < 0.0) or (_player_et_s <= _ai_et_s)
	var est_ai_et: float = _ai_et_s
	var est_ai_trap: float = _ai_trap_kmh
	if est_ai_et < 0.0:
		var ai_dist_left: float = maxf(0.1, float(selected_distance_m) - maxf(0.0, -ai_bike.global_position.z))
		var ai_spd: float = maxf(10.0, ai_bike.speed_mps)
		est_ai_et = _race_elapsed_s + (ai_dist_left / ai_spd)
		est_ai_trap = ai_bike.speed_kmh

	var reward: int = int(_ai_data.get("reward_mc", 1500)) if won else int(round(float(_ai_data.get("reward_mc", 1500)) * 0.25))
	GarageManager.award_mc(reward)

	var bike_name: String = player_bike.spec.display_name if player_bike.spec else "Motorcycle"
	var is_pb: bool = DragRecords.submit_run(
		selected_distance_m,
		_player_et_s,
		_player_trap_kmh,
		maxf(0.0, _player_reaction_s),
		_player_t60_s,
		_player_t100_s,
		bike_name
	)

	race_state_changed.emit("FINISHED", "VICTORY!" if won else "FINISHED")
	race_finished.emit({
		"false_start": false,
		"won": won,
		"distance_m": selected_distance_m,
		"player_et_s": _player_et_s,
		"player_trap_kmh": _player_trap_kmh,
		"reaction_s": maxf(0.0, _player_reaction_s),
		"t0_60": _player_t60_s,
		"t0_100": _player_t100_s,
		"ai_et_s": est_ai_et,
		"ai_trap_kmh": est_ai_trap,
		"ai_label": str(_ai_data.get("label", "AI Opponent")),
		"reward_mc": reward,
		"new_record": is_pb,
	})


func _set_all_bulbs(a1: bool, a2: bool, a3: bool, grn: bool, red: bool) -> void:
	_set_bulb("amber1", a1, Color(1.0, 0.72, 0.08))
	_set_bulb("amber2", a2, Color(1.0, 0.72, 0.08))
	_set_bulb("amber3", a3, Color(1.0, 0.72, 0.08))
	_set_bulb("green", grn, Color(0.15, 0.95, 0.35))
	_set_bulb("red", red, Color(0.98, 0.14, 0.14))


func _set_bulb(key: String, lit: bool, col: Color) -> void:
	if not _bulb_mats.has(key):
		return
	var mat: StandardMaterial3D = _bulb_mats[key]
	mat.emission_energy_multiplier = 4.2 if lit else 0.08
	mat.albedo_color = col if lit else col * 0.25


func _build_drag_strip() -> void:
	_strip_container = Node3D.new()
	_strip_container.name = "StripGeometry"
	add_child(_strip_container)

	var mat_grass := ProceduralPBR.make_grass_material(Color(0.18, 0.30, 0.16))
	var mat_asphalt := ProceduralPBR.make_asphalt_material(Color(0.14, 0.15, 0.17), 0.80)
	var mat_pad := ProceduralPBR.make_asphalt_material(Color(0.08, 0.09, 0.10), 0.58)
	var mat_wall := ProceduralPBR.make_concrete_material(Color(0.54, 0.56, 0.59))
	var mat_white := _mat(Color(0.92, 0.94, 0.96), 0.60)
	var mat_orange := _mat(Color(0.92, 0.42, 0.10), 0.45)

	# Ground extending 2,500m (-2420 to +80)
	_static_box("StripGround", Vector3(320.0, 1.0, 2600.0), Vector3(0.0, -0.5, -1200.0), mat_grass)
	# Drag Strip Asphalt (12m wide, 2,500m long: start at Z=0, shutdown to Z=-2400)
	_static_box("DragAsphalt", Vector3(12.0, 0.12, 2500.0), Vector3(0.0, 0.06, -1200.0), mat_asphalt)
	# Launch rubber pad
	_static_box("LaunchPad", Vector3(10.0, 0.125, 22.0), Vector3(0.0, 0.064, -5.0), mat_pad)
	# Side concrete jersey barriers
	_static_box("BarrierLeft", Vector3(0.6, 0.9, 2500.0), Vector3(-6.4, 0.45, -1200.0), mat_wall)
	_static_box("BarrierRight", Vector3(0.6, 0.9, 2500.0), Vector3(6.4, 0.45, -1200.0), mat_wall)

	# Center lane divider dashes
	for i in range(120):
		var z_pos: float = -float(i) * 20.0
		_mesh_box("Dash_%d" % i, Vector3(0.18, 0.02, 7.5), Vector3(0.0, 0.13, z_pos), mat_white)

	# Start Line white stripe
	_mesh_box("StartLine", Vector3(11.6, 0.024, 0.4), Vector3(0.0, 0.135, 0.0), mat_white)

	# Distance Marker Boards along barriers (201m, 402m, 805m, 1000m, 2000m)
	for dist in DragRecords.DISTANCES:
		_mesh_box("MarkerL_%d" % dist, Vector3(0.25, 1.2, 2.2), Vector3(-6.1, 1.3, -float(dist)), mat_orange)
		_mesh_box("MarkerR_%d" % dist, Vector3(0.25, 1.2, 2.2), Vector3(6.1, 1.3, -float(dist)), mat_orange)

	# Spectator Grandstands & Stadium Floodlights near Start / 201m / 402m
	var mat_steel := _mat(Color(0.24, 0.26, 0.30), 0.45)
	mat_steel.metallic = 0.75
	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.88)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.96, 0.88)
	mat_lamp.emission_energy_multiplier = 2.2

	for g in range(3):
		var gz: float = -24.0 - float(g) * 32.0
		for tier in range(3):
			_mesh_box("StandL_%d_%d" % [g, tier], Vector3(2.0, 0.75, 24.0), Vector3(-11.5 - float(tier) * 1.9, 0.5 + float(tier) * 0.75, gz), mat_wall)
			_mesh_box("StandR_%d_%d" % [g, tier], Vector3(2.0, 0.75, 24.0), Vector3(11.5 + float(tier) * 1.9, 0.5 + float(tier) * 0.75, gz), mat_wall)
	for f in range(8):
		var fz: float = -float(f) * 65.0
		_mesh_box("TowerL_%d" % f, Vector3(0.35, 12.0, 0.35), Vector3(-10.0, 6.0, fz), mat_steel)
		_mesh_box("LampHeadL_%d" % f, Vector3(1.4, 0.55, 2.2), Vector3(-9.4, 12.0, fz), mat_lamp)
		_mesh_box("TowerR_%d" % f, Vector3(0.35, 12.0, 0.35), Vector3(10.0, 6.0, fz), mat_steel)
		_mesh_box("LampHeadR_%d" % f, Vector3(1.4, 0.55, 2.2), Vector3(9.4, 12.0, fz), mat_lamp)

	# Christmas Tree Starting Tower (centered at X=0, Z=-4.5)
	var tree_root := Node3D.new()
	tree_root.name = "ChristmasTree"
	tree_root.position = Vector3(0.0, 0.0, -4.5)
	_strip_container.add_child(tree_root)

	var mat_pole := _mat(Color(0.12, 0.12, 0.14), 0.5)
	tree_root.add_child(_mesh_box("TreePole", Vector3(0.16, 2.8, 0.16), Vector3(0.0, 1.4, 0.0), mat_pole))
	tree_root.add_child(_mesh_box("TreeHousing", Vector3(0.36, 1.75, 0.24), Vector3(0.0, 2.1, 0.0), mat_pole))

	var bulb_defs := [
		{"key": "amber1", "y": 2.65, "col": Color(1.0, 0.72, 0.08)},
		{"key": "amber2", "y": 2.35, "col": Color(1.0, 0.72, 0.08)},
		{"key": "amber3", "y": 2.05, "col": Color(1.0, 0.72, 0.08)},
		{"key": "green", "y": 1.75, "col": Color(0.15, 0.95, 0.35)},
		{"key": "red", "y": 1.45, "col": Color(0.98, 0.14, 0.14)},
	]
	for b in bulb_defs:
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = b["col"] * 0.25
		bmat.emission_enabled = true
		bmat.emission = b["col"]
		bmat.emission_energy_multiplier = 0.08
		_bulb_mats[b["key"]] = bmat

		var sphere := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.22
		sphere.mesh = sm
		sphere.position = Vector3(0.0, b["y"], 0.13)
		sphere.material_override = bmat
		tree_root.add_child(sphere)

	# Finish Line Gantry Arch (moved dynamically to -selected_distance_m)
	_finish_arch = Node3D.new()
	_finish_arch.name = "FinishArch"
	_finish_arch.position = Vector3(0.0, 0.0, -402.0)
	_strip_container.add_child(_finish_arch)
	_finish_arch.add_child(_mesh_box("PillarL", Vector3(0.35, 4.5, 0.35), Vector3(-6.2, 2.25, 0.0), mat_orange))
	_finish_arch.add_child(_mesh_box("PillarR", Vector3(0.35, 4.5, 0.35), Vector3(6.2, 2.25, 0.0), mat_orange))
	_finish_arch.add_child(_mesh_box("BannerTop", Vector3(12.8, 0.85, 0.35), Vector3(0.0, 4.2, 0.0), mat_orange))
	_finish_arch.add_child(_mesh_box("FinishStripe", Vector3(11.8, 0.03, 0.6), Vector3(0.0, 0.14, 0.0), mat_white))


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _mesh_box(n: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	_strip_container.add_child(mi)
	return mi


func _static_box(n: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = n
	sb.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = mat
	sb.add_child(mi)
	_strip_container.add_child(sb)
