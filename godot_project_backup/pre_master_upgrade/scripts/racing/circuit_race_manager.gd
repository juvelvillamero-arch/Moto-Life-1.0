class_name CircuitRaceManager
extends Node3D
## Phase 4 Race Manager for both Motocross (dirt, ramps, berms, hills, mud)
## and Professional Circuit GP (closed asphalt tracks, kerbs, racing lines,
## starting grids, tire wear, brake temperature, pit lane service, and 3 AI opponents).

signal race_state_changed(state_name: String, banner_text: String)
signal race_telemetry(data: Dictionary)
signal race_finished(results: Dictionary)

enum RaceState { IDLE, COUNTDOWN, RACING, FINISHED }

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var player_bike: MotorcycleController = $PlayerBike
@onready var ai_bike_1: MotorcycleController = $AIBike1
@onready var ai_bike_2: MotorcycleController = $AIBike2
@onready var ai_bike_3: MotorcycleController = $AIBike3
@onready var camera_rig: MotorcycleCamera = $CameraRig
@onready var race_hud: RaceHUD = $RaceHUD

var state: RaceState = RaceState.IDLE
var active_mode: int = RaceSession.RaceMode.MOTOCROSS
var active_layout: int = 0
var total_laps: int = 3
var difficulty: int = 0 # 0=Rookie, 1=Clubman, 2=Pro
var use_tire_wear: bool = true
var use_brake_temp: bool = true

var _world_container: Node3D
var _track_points: Array[Vector3] = []
var _track_dirs: Array[Vector3] = []
var _track_widths: Array[float] = []
var _checkpoint_indices: Array[int] = []
var _checkpoint_visuals: Array[MeshInstance3D] = []
var _pit_points: Array[Vector3] = []

var _racers: Array[Dictionary] = []
var _countdown_timer: float = 0.0
var _countdown_step: int = 0
var _race_elapsed_s: float = 0.0
var _results_sent: bool = false

const AI_META: Array[Dictionary] = [
	{"name": "J. Dela Cruz #24", "lane": -1.6, "primary": Color(0.14, 0.45, 0.88), "accent": Color(0.95, 0.96, 0.98)},
	{"name": "M. Reyes #08", "lane": 0.0, "primary": Color(0.10, 0.68, 0.36), "accent": Color(0.92, 0.80, 0.14)},
	{"name": "K. Bautista #77", "lane": 1.6, "primary": Color(0.84, 0.16, 0.16), "accent": Color(0.12, 0.13, 0.16)},
]


func _ready() -> void:
	_ensure_nodes()
	active_mode = int(RaceSession.active_mode)
	active_layout = RaceSession.selected_layout_index
	total_laps = RaceSession.selected_laps
	difficulty = RaceSession.selected_difficulty
	use_tire_wear = RaceSession.enable_tire_wear
	use_brake_temp = RaceSession.enable_brake_temp

	_rebuild_track()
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
	if ai_bike_1 == null:
		ai_bike_1 = get_node_or_null("AIBike1") as MotorcycleController
	if ai_bike_2 == null:
		ai_bike_2 = get_node_or_null("AIBike2") as MotorcycleController
	if ai_bike_3 == null:
		ai_bike_3 = get_node_or_null("AIBike3") as MotorcycleController
	if camera_rig == null:
		camera_rig = get_node_or_null("CameraRig") as MotorcycleCamera
	if race_hud == null:
		race_hud = get_node_or_null("RaceHUD") as RaceHUD


func _apply_graphics() -> void:
	if sun_light:
		sun_light.shadow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
	if world_env and world_env.environment:
		world_env.environment.fog_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_intensity = 0.55


func get_layout_names(mode: int) -> Array[String]:
	if mode == RaceSession.RaceMode.MOTOCROSS:
		return ["Pampanga Lahar MX Park", "Cordillera Ridge Scramble"]
	return ["Clark International GP", "Batangas Speed Circuit"]


func configure_and_preview(mode: int, layout_idx: int, laps: int, diff: int, tire_wear: bool, brake_temp: bool) -> void:
	_ensure_nodes()
	active_mode = mode
	active_layout = layout_idx
	total_laps = clampi(laps, 1, 8)
	difficulty = clampi(diff, 0, 2)
	use_tire_wear = tire_wear
	use_brake_temp = brake_temp

	RaceSession.active_mode = mode as RaceSession.RaceMode
	RaceSession.selected_layout_index = layout_idx
	RaceSession.selected_laps = total_laps
	RaceSession.selected_difficulty = difficulty
	RaceSession.enable_tire_wear = tire_wear
	RaceSession.enable_brake_temp = brake_temp

	_rebuild_track()
	_setup_racers()


func start_race(mode: int, layout_idx: int, laps: int, diff: int, tire_wear: bool, brake_temp: bool) -> void:
	configure_and_preview(mode, layout_idx, laps, diff, tire_wear, brake_temp)
	state = RaceState.COUNTDOWN
	_countdown_timer = 1.0
	_countdown_step = 0
	_race_elapsed_s = 0.0
	_results_sent = false
	_update_checkpoint_highlights()
	race_state_changed.emit("COUNTDOWN", "GRID READY — LIGHTS OUT IN 3")


func abort_to_lobby() -> void:
	_ensure_nodes()
	state = RaceState.IDLE
	_race_elapsed_s = 0.0
	_results_sent = false
	_setup_racers()
	race_state_changed.emit("IDLE", "")


func _physics_process(delta: float) -> void:
	if state == RaceState.IDLE:
		_hold_all_at_grid()
		return

	if state == RaceState.COUNTDOWN:
		_hold_all_at_grid()
		_countdown_timer -= delta
		if _countdown_timer <= 0.0:
			_countdown_step += 1
			if _countdown_step == 1:
				_countdown_timer = 1.0
				race_state_changed.emit("COUNTDOWN", "READY — 2")
			elif _countdown_step == 2:
				_countdown_timer = 1.0
				race_state_changed.emit("COUNTDOWN", "SET — 1")
			else:
				state = RaceState.RACING
				race_state_changed.emit("RACING", "GO! GO! GO!")
		_emit_hud_telemetry()
		return

	if state == RaceState.RACING:
		_race_elapsed_s += delta
		if _race_elapsed_s > 2.2 and _race_elapsed_s < 2.6:
			race_state_changed.emit("RACING", "")

		_update_ai_drivers(delta)
		_update_checkpoints_and_laps()
		_emit_hud_telemetry()

		if _racers.size() > 0 and _racers[0]["finished"] and not _results_sent:
			_finish_race_for_player()


func _hold_all_at_grid() -> void:
	for r in _racers:
		var bike: MotorcycleController = r["bike"]
		if bike == null:
			continue
		if bike.is_ai_controlled:
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 1.0
			bike.ai_rear_brake = 1.0
			bike.ai_steer = 0.0
		var gp: Vector3 = r["grid_pos"]
		var gy: float = r["grid_yaw"]
		if bike.global_position.distance_to(gp) > 0.35:
			bike.reset_to_grid(gp, gy)


func _setup_racers() -> void:
	_ensure_nodes()
	_racers.clear()
	if _track_points.is_empty():
		return

	var bikes: Array[MotorcycleController] = [player_bike, ai_bike_1, ai_bike_2, ai_bike_3]
	var n: int = _track_points.size()
	var start_idx: int = (n - 3) % n

	for i in range(bikes.size()):
		var bike: MotorcycleController = bikes[i]
		if bike == null:
			continue

		var is_ai: bool = (i > 0)
		bike.is_ai_controlled = is_ai

		# Grid stagger: P1-P3 AI ahead, Player starts P4 (or P1 front-left? Let's place Player P4 right-rear for exciting overtakes!)
		var row: int = i / 2
		var col: int = i % 2
		var wp_back: int = (start_idx - row * 2 + n) % n
		var wp_next: int = (wp_back + 1) % n
		var base_pt: Vector3 = _track_points[wp_back]
		var fwd: Vector3 = (_track_points[wp_next] - base_pt).normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var lat_offset: float = (-1.6 if col == 0 else 1.6)
		var grid_pos: Vector3 = base_pt + right * lat_offset + Vector3(0.0, 0.42, 0.0)
		var grid_yaw: float = atan2(-fwd.x, -fwd.z)

		if not is_ai:
			var p_spec: MotorcycleSpec = GarageManager.build_modified_spec()
			if p_spec == null:
				p_spec = GarageManager.get_base_spec("kalye_125")
			bike.enable_tire_wear = use_tire_wear and (active_mode == RaceSession.RaceMode.CIRCUIT_GP)
			bike.enable_brake_temp = use_brake_temp and (active_mode == RaceSession.RaceMode.CIRCUIT_GP)
			bike.setup_vehicle(
				GarageManager.active_bike_id,
				GarageManager.get_active_config(),
				p_spec,
				GarageManager.get_active_exhaust_profile()
			)
		else:
			var ai_cfg: Dictionary = _build_ai_vehicle(i - 1)
			bike.enable_tire_wear = false
			bike.enable_brake_temp = false
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 1.0
			bike.ai_rear_brake = 1.0
			bike.ai_steer = 0.0
			bike.setup_vehicle(ai_cfg["bike_id"], ai_cfg["config"], ai_cfg["spec"], difficulty)

		bike.reset_to_grid(grid_pos, grid_yaw)

		var first_cp: int = _checkpoint_indices[1] if _checkpoint_indices.size() > 1 else 0
		_racers.append({
			"bike": bike,
			"name": ("You (%s)" % GarageManager.get_base_spec().display_name) if not is_ai else AI_META[i - 1]["name"],
			"is_ai": is_ai,
			"lane_offset": 0.0 if not is_ai else float(AI_META[i - 1]["lane"]),
			"grid_pos": grid_pos,
			"grid_yaw": grid_yaw,
			"lap": 1,
			"next_cp_slot": 1,
			"lap_start_s": 0.0,
			"best_lap_s": -1.0,
			"last_lap_s": -1.0,
			"finished": false,
			"finish_time_s": -1.0,
			"wp_idx": wp_back,
			"stuck_timer": 0.0,
			"next_cp_wp": first_cp,
		})


func _build_ai_vehicle(ai_idx: int) -> Dictionary:
	var bike_id: String = "mx_250" if active_mode == RaceSession.RaceMode.MOTOCROSS else "gp_150"
	if active_mode == RaceSession.RaceMode.CIRCUIT_GP and ai_idx == 1:
		bike_id = "bullets_150"

	var base_spec: MotorcycleSpec = GarageManager.get_base_spec(bike_id)
	var ai_spec: MotorcycleSpec = base_spec.duplicate(true) as MotorcycleSpec
	var mult: float = 0.86 + float(difficulty) * 0.10 + float(ai_idx) * 0.02
	ai_spec.peak_torque_nm *= mult
	ai_spec.max_lean_angle_deg = clampf(ai_spec.max_lean_angle_deg + float(difficulty) * 2.5, 36.0, 56.0)
	ai_spec.tire_longitudinal_grip *= (0.94 + float(difficulty) * 0.06)
	ai_spec.tire_lateral_grip *= (0.96 + float(difficulty) * 0.06)

	var cfg: Dictionary = GarageManager._create_default_config(bike_id)
	var meta: Dictionary = AI_META[ai_idx % AI_META.size()]
	cfg["primary_hex"] = (meta["primary"] as Color).to_html(false)
	cfg["accent_hex"] = (meta["accent"] as Color).to_html(false)
	cfg["livery"] = (ai_idx % 3) + 1
	return {"bike_id": bike_id, "spec": ai_spec, "config": cfg}


func _update_ai_drivers(delta: float) -> void:
	var n: int = _track_points.size()
	if n < 8:
		return

	var pace_cap: float = 0.78 if difficulty == 0 else (0.90 if difficulty == 1 else 1.00)

	for r in _racers:
		if not r["is_ai"]:
			continue
		var bike: MotorcycleController = r["bike"]
		if bike == null or bike.is_crashed:
			continue

		if r["finished"]:
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 0.6
			bike.ai_rear_brake = 0.5
			bike.ai_steer = 0.0
			continue

		# Advance local monotonic waypoint tracker
		var cur_wp: int = int(r["wp_idx"])
		var best_wp: int = cur_wp
		var best_dist: float = bike.global_position.distance_squared_to(_track_points[cur_wp])
		for step in range(-2, 7):
			var cand: int = (cur_wp + step + n) % n
			var d2: float = bike.global_position.distance_squared_to(_track_points[cand])
			if d2 < best_dist:
				best_dist = d2
				best_wp = cand
		r["wp_idx"] = best_wp

		# Look-ahead steering target with personal racing lane
		var look_wp: int = (best_wp + 4) % n
		var fwd_wp: Vector3 = _track_dirs[look_wp]
		var right_wp: Vector3 = fwd_wp.cross(Vector3.UP).normalized()
		var target_pt: Vector3 = _track_points[look_wp] + right_wp * float(r["lane_offset"])

		var to_target: Vector3 = target_pt - bike.global_position
		var flat_to: Vector3 = Vector3(to_target.x, 0.0, to_target.z).normalized()
		var bike_fwd: Vector3 = -bike.global_transform.basis.z
		var flat_bike: Vector3 = Vector3(bike_fwd.x, 0.0, bike_fwd.z).normalized()

		if flat_to.length_squared() > 0.001 and flat_bike.length_squared() > 0.001:
			var signed_yaw: float = flat_bike.signed_angle_to(flat_to, Vector3.UP)
			# Remember: negative steer turns LEFT? Let's verify MotorcycleController:
			# desired_steer_rad = -steer_in * max_steer -> positive steer_in turns RIGHT, negative steer_in turns LEFT.
			# signed_angle_to(..., Vector3.UP): positive = target is to the LEFT, negative = target is to the RIGHT.
			bike.ai_steer = clampf(-signed_yaw * 2.1, -1.0, 1.0)
		else:
			bike.ai_steer = 0.0

		# Upcoming corner curvature check -> modulate corner speed
		var ahead_dir: Vector3 = _track_dirs[(best_wp + 7) % n]
		var cur_dir: Vector3 = _track_dirs[best_wp]
		var turn_rad: float = Vector2(cur_dir.x, cur_dir.z).angle_to(Vector2(ahead_dir.x, ahead_dir.z))
		var corner_severity: float = clampf(absf(turn_rad) / 0.85, 0.0, 1.0)
		var max_straight_kmh: float = (102.0 if active_mode == RaceSession.RaceMode.MOTOCROSS else 138.0) * pace_cap
		var target_speed_kmh: float = lerpf(max_straight_kmh, 46.0 * pace_cap, corner_severity)

		if bike.speed_kmh > target_speed_kmh + 10.0:
			bike.ai_throttle = 0.0
			bike.ai_front_brake = 0.72
			bike.ai_rear_brake = 0.45
		elif bike.speed_kmh > target_speed_kmh:
			bike.ai_throttle = 0.15
			bike.ai_front_brake = 0.15
			bike.ai_rear_brake = 0.10
		else:
			bike.ai_throttle = pace_cap
			bike.ai_front_brake = 0.0
			bike.ai_rear_brake = 0.0

		# Recovery guard if AI ever gets pinned on a berm/wall
		if bike.speed_kmh < 3.5:
			r["stuck_timer"] = float(r["stuck_timer"]) + delta
			if float(r["stuck_timer"]) > 2.6:
				r["stuck_timer"] = 0.0
				var rec_wp: int = (best_wp + 1) % n
				var rec_dir: Vector3 = _track_dirs[rec_wp]
				bike.reset_to_grid(_track_points[rec_wp] + Vector3(0.0, 0.55, 0.0), atan2(-rec_dir.x, -rec_dir.z))
		else:
			r["stuck_timer"] = 0.0


func _update_checkpoints_and_laps() -> void:
	if _checkpoint_indices.is_empty():
		return

	var num_cps: int = _checkpoint_indices.size()
	for idx in range(_racers.size()):
		var r: Dictionary = _racers[idx]
		if r["finished"]:
			continue
		var bike: MotorcycleController = r["bike"]
		if bike == null:
			continue

		var slot: int = int(r["next_cp_slot"])
		var cp_wp: int = _checkpoint_indices[slot]
		var cp_pos: Vector3 = _track_points[cp_wp]
		var cp_dir: Vector3 = _track_dirs[cp_wp]
		var cp_right: Vector3 = cp_dir.cross(Vector3.UP).normalized()
		var cp_w: float = _track_widths[cp_wp]

		var rel: Vector3 = bike.global_position - cp_pos
		var fwd_dist: float = rel.dot(cp_dir)
		var lat_dist: float = absf(rel.dot(cp_right))
		var flat_dist: float = Vector2(rel.x, rel.z).length()

		var crossed: bool = (absf(fwd_dist) < 8.5 and lat_dist < cp_w * 1.15) or (flat_dist < cp_w * 0.85)
		if crossed:
			if slot == 0:
				var lap_time: float = _race_elapsed_s - float(r["lap_start_s"])
				r["last_lap_s"] = lap_time
				if float(r["best_lap_s"]) < 0.0 or lap_time < float(r["best_lap_s"]):
					r["best_lap_s"] = lap_time
				r["lap_start_s"] = _race_elapsed_s

				if int(r["lap"]) >= total_laps:
					r["finished"] = true
					r["finish_time_s"] = _race_elapsed_s
				else:
					r["lap"] = int(r["lap"]) + 1
					r["next_cp_slot"] = 1
			else:
				r["next_cp_slot"] = (slot + 1) % num_cps

			if idx == 0:
				_update_checkpoint_highlights()


func _update_checkpoint_highlights() -> void:
	if _racers.is_empty():
		return
	var next_slot: int = int(_racers[0]["next_cp_slot"])
	for i in range(_checkpoint_visuals.size()):
		var mesh: MeshInstance3D = _checkpoint_visuals[i]
		if mesh == null:
			continue
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			continue
		if i == 0:
			mat.albedo_color = Color(0.96, 0.96, 0.98, 0.55)
			mat.emission = Color(0.95, 0.65, 0.2)
			mat.emission_energy_multiplier = 2.0 if i == next_slot else 0.7
		elif i == next_slot:
			mat.albedo_color = Color(0.18, 0.92, 0.45, 0.55)
			mat.emission = Color(0.18, 0.92, 0.45)
			mat.emission_energy_multiplier = 2.2
		else:
			mat.albedo_color = Color(0.25, 0.52, 0.85, 0.16)
			mat.emission = Color(0.25, 0.52, 0.85)
			mat.emission_energy_multiplier = 0.25


func _compute_standings() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for i in range(_racers.size()):
		var r: Dictionary = _racers[i]
		var bike: MotorcycleController = r["bike"]
		var slot: int = int(r["next_cp_slot"])
		var cp_wp: int = _checkpoint_indices[slot] if _checkpoint_indices.size() > 0 else 0
		var dist_cp: float = bike.global_position.distance_to(_track_points[cp_wp]) if bike else 9999.0
		var effective_cp: int = (_checkpoint_indices.size() - 1) if slot == 0 else (slot - 1)
		var score: float = float(int(r["lap"]) * 10000 + effective_cp * 500) - dist_cp
		list.append({
			"racer_idx": i,
			"name": r["name"],
			"is_player": (i == 0),
			"lap": int(r["lap"]),
			"finished": bool(r["finished"]),
			"finish_time_s": float(r["finish_time_s"]),
			"best_lap_s": float(r["best_lap_s"]),
			"score": score,
		})

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["finished"] and b["finished"]:
			return float(a["finish_time_s"]) < float(b["finish_time_s"])
		if a["finished"] != b["finished"]:
			return bool(a["finished"])
		return float(a["score"]) > float(b["score"])
	)
	return list


func _emit_hud_telemetry() -> void:
	if _racers.is_empty() or player_bike == null:
		return
	var p: Dictionary = _racers[0]
	var standings: Array[Dictionary] = _compute_standings()
	var player_pos: int = 1
	for i in range(standings.size()):
		if standings[i]["is_player"]:
			player_pos = i + 1
			break

	var num_cps: int = max(1, _checkpoint_indices.size())
	var next_slot: int = int(p["next_cp_slot"])
	var cp_cleared: int = (num_cps - 1) if next_slot == 0 else max(0, next_slot - 1)

	race_telemetry.emit({
		"speed_kmh": player_bike.speed_kmh,
		"rpm": player_bike.engine_rpm,
		"max_rpm": player_bike.spec.max_rpm if player_bike.spec else 10000.0,
		"gear": player_bike.current_gear,
		"cvt_ratio": player_bike.cvt_ratio,
		"lean_deg": player_bike.lean_angle_deg,
		"elapsed_s": _race_elapsed_s,
		"current_lap_s": _race_elapsed_s - float(p["lap_start_s"]),
		"best_lap_s": float(p["best_lap_s"]),
		"lap": int(p["lap"]),
		"total_laps": total_laps,
		"position": player_pos,
		"total_racers": _racers.size(),
		"cp_cleared": cp_cleared,
		"cp_total": num_cps,
		"tire_health": player_bike.tire_health,
		"brake_temp_c": player_bike.brake_temp_c,
		"surface": player_bike.current_surface,
		"in_pit": player_bike.in_pit_lane,
		"is_crashed": player_bike.is_crashed,
		"mode": active_mode,
		"tire_wear_enabled": use_tire_wear and (active_mode == RaceSession.RaceMode.CIRCUIT_GP),
		"brake_temp_enabled": use_brake_temp and (active_mode == RaceSession.RaceMode.CIRCUIT_GP),
	})


func _finish_race_for_player() -> void:
	_results_sent = true
	state = RaceState.FINISHED

	var standings: Array[Dictionary] = _compute_standings()
	var player_pos: int = 1
	for i in range(standings.size()):
		if standings[i]["is_player"]:
			player_pos = i + 1
			break

	var pos_base: Array[int] = [1400, 900, 550, 320]
	var reward_mc: int = int(round(float(pos_base[clampi(player_pos - 1, 0, 3)]) * (0.85 + float(total_laps) * 0.25) * (1.0 + float(difficulty) * 0.35)))
	GarageManager.award_mc(reward_mc)

	race_state_changed.emit("FINISHED", "CHECKERED FLAG — P%d!" % player_pos)
	race_finished.emit({
		"mode": active_mode,
		"layout_name": get_layout_names(active_mode)[clampi(active_layout, 0, 1)],
		"position": player_pos,
		"reward_mc": reward_mc,
		"total_time_s": _race_elapsed_s,
		"best_lap_s": float(_racers[0]["best_lap_s"]),
		"standings": standings,
	})


# ---------------------------------------------------------------------------
# Procedural 3D Track & Terrain Builder (Motocross & Circuit GP)
# ---------------------------------------------------------------------------
func _rebuild_track() -> void:
	if _world_container:
		_world_container.queue_free()
	_world_container = Node3D.new()
	_world_container.name = "TrackWorld"
	add_child(_world_container)

	_track_points.clear()
	_track_dirs.clear()
	_track_widths.clear()
	_checkpoint_indices.clear()
	_checkpoint_visuals.clear()
	_pit_points.clear()

	# Base terrain ground (covers off-track exploration safely)
	_build_base_terrain()

	var control_pts: Array[Vector3] = _get_control_points(active_mode, active_layout)
	var smoothed: Array[Vector3] = _subdivide_closed_loop(control_pts, 2)
	_track_points = smoothed

	var n: int = _track_points.size()
	var width_m: float = 11.5 if active_mode == RaceSession.RaceMode.MOTOCROSS else 13.5
	for i in range(n):
		var p0: Vector3 = _track_points[i]
		var p1: Vector3 = _track_points[(i + 1) % n]
		var d: Vector3 = (p1 - p0).normalized()
		_track_dirs.append(d)
		_track_widths.append(width_m)

	var mat_dirt := ProceduralPBR.make_dirt_material(Color(0.46, 0.30, 0.19), false)
	var mat_mud := ProceduralPBR.make_dirt_material(Color(0.20, 0.14, 0.09), true)
	var mat_asphalt := ProceduralPBR.make_asphalt_material(Color(0.14, 0.15, 0.17), 0.82)
	var mat_kerb_red := _make_mat(Color(0.84, 0.16, 0.16), 0.72)
	var mat_kerb_white := _make_mat(Color(0.92, 0.93, 0.95), 0.72)
	var mat_rline := _make_mat(Color(0.32, 0.78, 0.98, 0.65), 0.5, true)
	var mat_ramp := ProceduralPBR.make_dirt_material(Color(0.56, 0.36, 0.21), false)
	var mat_pit := ProceduralPBR.make_asphalt_material(Color(0.17, 0.24, 0.32), 0.76)

	# Build each segment with overlap so raycast never misses seams
	for i in range(n):
		var p0: Vector3 = _track_points[i]
		var p1: Vector3 = _track_points[(i + 1) % n]
		var dir: Vector3 = _track_dirs[i]
		var seg_len: float = maxf(1.0, p0.distance_to(p1))
		var mid: Vector3 = (p0 + p1) * 0.5
		var right: Vector3 = dir.cross(Vector3.UP).normalized()

		# Turn curvature calculation
		var prev_dir: Vector3 = _track_dirs[(i - 1 + n) % n]
		var signed_turn: float = Vector2(prev_dir.x, prev_dir.z).angle_to(Vector2(dir.x, dir.z))
		var is_corner: bool = absf(signed_turn) > 0.09

		# Motocross mud zones & jump segments
		var is_mud: bool = false
		var is_jump_launch: bool = false
		var is_jump_land: bool = false
		if active_mode == RaceSession.RaceMode.MOTOCROSS:
			is_mud = (i >= 18 and i <= 22) or (i >= 54 and i <= 57)
			is_jump_launch = (i == 10 or i == 38 or i == 66)
			is_jump_land = (i == 12 or i == 40 or i == 68)

		var seg_mat: StandardMaterial3D = mat_asphalt
		var seg_group: String = "asphalt"
		if active_mode == RaceSession.RaceMode.MOTOCROSS:
			if is_mud:
				seg_mat = mat_mud
				seg_group = "mud"
			else:
				seg_mat = mat_dirt
				seg_group = "dirt"

		# Bank angle on Motocross berms
		var bank_rad: float = 0.0
		if active_mode == RaceSession.RaceMode.MOTOCROSS and is_corner and not is_jump_launch and not is_jump_land:
			bank_rad = clampf(-signed_turn * 1.4, -0.24, 0.24)

		var seg_basis: Basis = Basis.looking_at(dir, Vector3.UP)
		seg_basis = seg_basis * Basis(Vector3.FORWARD, bank_rad)

		if is_jump_launch or is_jump_land:
			var ramp_pitch: float = deg_to_rad(13.5) if is_jump_launch else deg_to_rad(-12.5)
			var ramp_basis: Basis = Basis.looking_at(Vector3(dir.x, 0.0, dir.z).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, ramp_pitch)
			var ramp_pos: Vector3 = mid + Vector3(0.0, 0.55, 0.0)
			_add_track_box(Transform3D(ramp_basis, ramp_pos), Vector3(width_m, 0.75, seg_len + 0.9), mat_ramp, "dirt")
			_add_jump_markers(mid, right, width_m)
		else:
			_add_track_box(Transform3D(seg_basis, mid - Vector3(0.0, 0.35, 0.0)), Vector3(width_m, 0.7, seg_len + 0.85), seg_mat, seg_group)

		# GP Kerbs & Racing Line OR Motocross Berm Walls
		if active_mode == RaceSession.RaceMode.CIRCUIT_GP:
			if i % 2 == 0:
				var apex_shift: float = clampf(signed_turn * 14.0, -3.4, 3.4)
				var line_box := MeshInstance3D.new()
				var lm := BoxMesh.new()
				lm.size = Vector3(0.45, 0.03, seg_len * 0.72)
				line_box.mesh = lm
				line_box.material_override = mat_rline
				line_box.transform = Transform3D(seg_basis, mid + right * apex_shift + Vector3(0.0, 0.025, 0.0))
				_world_container.add_child(line_box)
			if is_corner:
				var kerb_side: float = signf(signed_turn) * (width_m * 0.5 + 0.55)
				var kerb_mat: StandardMaterial3D = mat_kerb_red if (i % 2 == 0) else mat_kerb_white
				_add_track_box(Transform3D(seg_basis, mid + right * kerb_side + Vector3(0.0, -0.26, 0.0)), Vector3(1.1, 0.65, seg_len + 0.5), kerb_mat, "asphalt")
		else:
			# Motocross dirt berms on outer edges of turns
			if is_corner:
				var outer_side: float = -signf(signed_turn) * (width_m * 0.5 + 0.65)
				_add_track_box(Transform3D(seg_basis, mid + right * outer_side + Vector3(0.0, 0.35, 0.0)), Vector3(1.4, 1.35, seg_len + 0.7), mat_dirt, "dirt")

	# Start / Finish Arch + GP Pit Lane + Trackside Scenery
	_build_start_finish_gantry()
	if active_mode == RaceSession.RaceMode.CIRCUIT_GP:
		_build_gp_pit_lane(mat_pit)
	_build_trackside_scenery()

	# 8 Sequential Checkpoints around the loop
	var cp_count: int = 8
	for c in range(cp_count):
		var cp_wp: int = int(floor(float(c) * float(n) / float(cp_count))) % n
		_checkpoint_indices.append(cp_wp)
		_build_checkpoint_gate(cp_wp, c == 0)


func _build_trackside_scenery() -> void:
	var n: int = _track_points.size()
	if n < 8:
		return
	var mat_trunk := _make_mat(Color(0.34, 0.23, 0.13), 0.95)
	var mat_leaf := _make_mat(Color(0.15, 0.38, 0.15), 0.90)
	var mat_tire := _make_mat(Color(0.08, 0.08, 0.09), 0.85)
	var mat_tire_red := _make_mat(Color(0.84, 0.14, 0.14), 0.65)

	for i in range(0, n, 3):
		var p: Vector3 = _track_points[i]
		var d: Vector3 = _track_dirs[i]
		var r: Vector3 = d.cross(Vector3.UP).normalized()
		var side: float = 1.0 if (i % 6 == 0) else -1.0
		var tree_pos: Vector3 = p + r * (side * (_track_widths[i] * 0.5 + 8.5))
		var trunk := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.15
		tc.bottom_radius = 0.26
		tc.height = 4.6
		tc.radial_segments = 7
		trunk.mesh = tc
		trunk.position = tree_pos + Vector3(0.0, 2.3, 0.0)
		trunk.material_override = mat_trunk
		_world_container.add_child(trunk)

		var crown := MeshInstance3D.new()
		var sc := SphereMesh.new()
		sc.radius = 2.4
		sc.height = 2.0
		sc.radial_segments = 8
		sc.rings = 4
		crown.mesh = sc
		crown.position = tree_pos + Vector3(0.0, 4.9, 0.0)
		crown.material_override = mat_leaf
		_world_container.add_child(crown)

		# GP Corner Tire Barriers on outer edges
		if active_mode == RaceSession.RaceMode.CIRCUIT_GP:
			var prev_d: Vector3 = _track_dirs[(i - 1 + n) % n]
			var turn: float = Vector2(prev_d.x, prev_d.z).angle_to(Vector2(d.x, d.z))
			if absf(turn) > 0.09:
				var outer: float = -signf(turn) * (_track_widths[i] * 0.5 + 2.4)
				for s in range(2):
					var tb := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.outer_radius = 0.48
					tm.inner_radius = 0.22
					tm.rings = 12
					tb.mesh = tm
					tb.position = p + r * outer + Vector3(0.0, 0.24 + float(s) * 0.38, 0.0)
					tb.material_override = mat_tire_red if (i % 2 == 0) else mat_tire
					_world_container.add_child(tb)


func _build_base_terrain() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "OfftrackGround"
	ground_body.add_to_group("dirt")
	var col := CollisionShape3D.new()
	var box_col := BoxShape3D.new()
	box_col.size = Vector3(1100.0, 1.0, 1100.0)
	col.shape = box_col
	ground_body.position = Vector3(0.0, -1.6, 0.0)
	ground_body.add_child(col)

	var mesh := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1100.0, 1.0, 1100.0)
	mesh.mesh = m
	if active_mode == RaceSession.RaceMode.CIRCUIT_GP:
		mesh.material_override = ProceduralPBR.make_grass_material(Color(0.20, 0.33, 0.16))
	else:
		mesh.material_override = ProceduralPBR.make_dirt_material(Color(0.32, 0.26, 0.16), false)
	ground_body.add_child(mesh)
	_world_container.add_child(ground_body)


func _add_track_box(xf: Transform3D, box_size: Vector3, mat: StandardMaterial3D, group_name: String) -> void:
	var sb := StaticBody3D.new()
	sb.transform = xf
	sb.add_to_group(group_name)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	_world_container.add_child(sb)


func _add_jump_markers(mid: Vector3, right: Vector3, width_m: float) -> void:
	var marker_mat := _make_mat(Color(0.96, 0.52, 0.10), 0.35)
	marker_mat.emission_enabled = true
	marker_mat.emission = Color(0.96, 0.45, 0.08)
	marker_mat.emission_energy_multiplier = 1.2
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.35, 2.2, 0.35)
		post.mesh = pm
		post.material_override = marker_mat
		post.position = mid + right * (side * (width_m * 0.5 + 0.4)) + Vector3(0.0, 1.2, 0.0)
		_world_container.add_child(post)


func _build_start_finish_gantry() -> void:
	if _track_points.is_empty():
		return
	var p: Vector3 = _track_points[0]
	var d: Vector3 = _track_dirs[0]
	var basis: Basis = Basis.looking_at(d, Vector3.UP)
	var arch := Node3D.new()
	arch.transform = Transform3D(basis, p)

	var pillar_mat := _make_mat(Color(0.18, 0.20, 0.24), 0.5)
	var banner_mat := _make_mat(Color(0.92, 0.35, 0.08), 0.4)
	for sx in [-6.8, 6.8]:
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.55, 6.0, 0.55)
		pil.mesh = pm
		pil.material_override = pillar_mat
		pil.position = Vector3(sx, 3.0, 0.0)
		arch.add_child(pil)

	var top_bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(14.2, 1.3, 0.65)
	top_bar.mesh = bm
	top_bar.material_override = banner_mat
	top_bar.position = Vector3(0.0, 5.4, 0.0)
	arch.add_child(top_bar)
	_world_container.add_child(arch)


func _build_gp_pit_lane(mat_pit: StandardMaterial3D) -> void:
	# Parallel Pit Lane strip alongside main straight (indices 0..10)
	var n: int = _track_points.size()
	if n < 16:
		return
	var pit_sign_mat := _make_mat(Color(0.16, 0.72, 0.96), 0.4)
	pit_sign_mat.emission_enabled = true
	pit_sign_mat.emission = Color(0.16, 0.72, 0.96)
	pit_sign_mat.emission_energy_multiplier = 1.1

	for i in range(n - 5, n + 9):
		var idx: int = (i + n) % n
		var p0: Vector3 = _track_points[idx]
		var p1: Vector3 = _track_points[(idx + 1) % n]
		var d: Vector3 = _track_dirs[idx]
		var r: Vector3 = d.cross(Vector3.UP).normalized()
		var seg_len: float = maxf(1.5, p0.distance_to(p1))
		var pit_mid: Vector3 = (p0 + p1) * 0.5 + r * 11.2 - Vector3(0.0, 0.34, 0.0)
		var xf := Transform3D(Basis.looking_at(d, Vector3.UP), pit_mid)

		var sb := StaticBody3D.new()
		sb.transform = xf
		sb.add_to_group("asphalt")
		sb.add_to_group("pit_lane")
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(7.5, 0.7, seg_len + 1.0)
		col.shape = shape
		sb.add_child(col)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.5, 0.7, seg_len + 1.0)
		mi.mesh = bm
		mi.material_override = mat_pit
		sb.add_child(mi)
		_world_container.add_child(sb)

		if idx == 2:
			var arch := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(7.6, 0.65, 0.4)
			arch.mesh = am
			arch.material_override = pit_sign_mat
			arch.transform = Transform3D(Basis.looking_at(d, Vector3.UP), pit_mid + Vector3(0.0, 3.8, 0.0))
			_world_container.add_child(arch)


func _build_checkpoint_gate(wp_idx: int, is_start_finish: bool) -> void:
	var p: Vector3 = _track_points[wp_idx]
	var d: Vector3 = _track_dirs[wp_idx]
	var w: float = _track_widths[wp_idx]
	var xf := Transform3D(Basis.looking_at(d, Vector3.UP), p)

	var gate := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(w, 3.6, 0.25)
	gate.mesh = gm
	gate.transform = Transform3D(xf.basis, p + Vector3(0.0, 1.8, 0.0))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.albedo_color = Color(0.25, 0.52, 0.85, 0.2) if not is_start_finish else Color(0.95, 0.95, 0.95, 0.45)
	gate.material_override = mat
	_world_container.add_child(gate)
	_checkpoint_visuals.append(gate)


func _make_mat(col: Color, rough: float, transparent: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _get_control_points(mode: int, layout_idx: int) -> Array[Vector3]:
	if mode == RaceSession.RaceMode.MOTOCROSS:
		if layout_idx == 1:
			# Cordillera Ridge Scramble (elevated mountain switchbacks)
			return [
				Vector3(0, 0.0, 20),
				Vector3(0, 0.0, -45),
				Vector3(24, 3.0, -95),
				Vector3(78, 5.5, -90),
				Vector3(105, 3.5, -35),
				Vector3(68, 1.2, 5),
				Vector3(98, 2.2, 55),
				Vector3(58, 1.5, 108),
				Vector3(-12, 0.5, 95),
				Vector3(-18, 0.0, 58),
			]
		# Pampanga Lahar MX Park
		return [
			Vector3(0, 0.0, 22),
			Vector3(0, 0.0, -55),
			Vector3(38, 1.8, -110),
			Vector3(95, 2.5, -82),
			Vector3(82, 1.2, -18),
			Vector3(115, 0.4, 36),
			Vector3(65, 0.8, 96),
			Vector3(6, 0.2, 88),
		]

	if layout_idx == 1:
		# Batangas Speed Circuit
		return [
			Vector3(0, 0.0, 45),
			Vector3(0, 0.0, -85),
			Vector3(34, 0.0, -145),
			Vector3(108, 1.2, -140),
			Vector3(138, 1.8, -75),
			Vector3(94, 0.6, -24),
			Vector3(128, 0.0, 42),
			Vector3(82, 0.0, 106),
			Vector3(14, 0.0, 102),
		]

	# Clark International GP (fast main straight + technical infield)
	return [
		Vector3(0, 0.0, 55),
		Vector3(0, 0.0, -115),
		Vector3(46, 0.0, -172),
		Vector3(128, 0.0, -162),
		Vector3(156, 0.0, -92),
		Vector3(106, 0.0, -32),
		Vector3(145, 0.0, 38),
		Vector3(92, 0.0, 114),
		Vector3(18, 0.0, 112),
	]


func _subdivide_closed_loop(pts: Array[Vector3], iterations: int) -> Array[Vector3]:
	var current: Array[Vector3] = pts.duplicate()
	for _it in range(iterations):
		var next_pts: Array[Vector3] = []
		var n: int = current.size()
		for i in range(n):
			var p0: Vector3 = current[i]
			var p1: Vector3 = current[(i + 1) % n]
			next_pts.append(p0.lerp(p1, 0.25))
			next_pts.append(p0.lerp(p1, 0.75))
		current = next_pts
	return current
