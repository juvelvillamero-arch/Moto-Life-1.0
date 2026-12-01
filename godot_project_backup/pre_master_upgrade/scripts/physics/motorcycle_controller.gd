class_name MotorcycleController
extends RigidBody3D
## Motorcycle-specific RigidBody3D physics controller for MOTO LIFE.
## Supports both player-controlled rides (from GarageManager) and AI opponents
## (with custom MotorcycleSpec, ModularBikeBuilder config, and lane guidance).

signal crashed(impact_speed_kmh: float)
signal telemetry_updated(data: Dictionary)

@export var spec: MotorcycleSpec
@export var is_ai_controlled: bool = false

@onready var front_ray: RayCast3D = $FrontWheelRay
@onready var rear_ray: RayCast3D = $RearWheelRay
@onready var visual_root: Node3D = $VisualRoot
@onready var bike_builder: ModularBikeBuilder = $VisualRoot/ModularBikeBuilder
@onready var audio_synth: EngineAudioSynth = $EngineAudioSynth
@onready var fp_cam_anchor: Node3D = $VisualRoot/FirstPersonAnchor

# Live telemetry state
var speed_mps: float = 0.0
var speed_kmh: float = 0.0
var engine_rpm: float = 1650.0
var current_gear: int = 1
var cvt_ratio: float = 2.45
var lean_angle_deg: float = 0.0
var pitch_angle_deg: float = 0.0
var front_compression: float = 0.0
var rear_compression: float = 0.0
var is_front_grounded: bool = false
var is_rear_grounded: bool = false
var is_wheelie: bool = false
var is_crashed: bool = false
var crash_timer: float = 0.0

# Phase 4 Surface, Tire Wear & Brake Thermal State
var enable_tire_wear: bool = false
var enable_brake_temp: bool = false
var has_knobby_tires: bool = false
var tire_health: float = 1.0
var brake_temp_c: float = 38.0
var current_surface: String = "asphalt"
var in_pit_lane: bool = false

# AI / External control channels (used when is_ai_controlled == true)
var ai_throttle: float = 0.0
var ai_front_brake: float = 0.0
var ai_rear_brake: float = 0.0
var ai_steer: float = 0.0
var ai_weight_shift: float = 0.0

var _prev_front_comp: float = 0.0
var _prev_rear_comp: float = 0.0
var _front_normal_load: float = 0.0
var _rear_normal_load: float = 0.0
var _front_wheel_omega: float = 0.0
var _rear_wheel_omega: float = 0.0
var _steer_angle_rad: float = 0.0
var _spawn_transform: Transform3D
var _last_upright_transform: Transform3D
var _custom_initialized: bool = false


func _ready() -> void:
	if not _custom_initialized:
		if is_ai_controlled:
			var fallback_spec: MotorcycleSpec = spec if spec != null else GarageManager.get_base_spec("kalye_125")
			setup_vehicle("kalye_125", GarageManager.get_active_config(), fallback_spec, 0)
		else:
			var garage_spec: MotorcycleSpec = GarageManager.build_modified_spec()
			var active_spec: MotorcycleSpec = garage_spec if garage_spec != null else load("res://resources/bike_specs/kalye_125_spec.tres") as MotorcycleSpec
			setup_vehicle(GarageManager.active_bike_id, GarageManager.get_active_config(), active_spec, GarageManager.get_active_exhaust_profile())

	_spawn_transform = global_transform
	_last_upright_transform = global_transform

	if not is_ai_controlled:
		InputManager.reset_bike_requested.connect(reset_to_upright)
		InputManager.gear_shift_requested.connect(_on_gear_shift_requested)


func setup_vehicle(bike_id: String, config: Dictionary, custom_spec: MotorcycleSpec, exhaust_prof: int = 0, show_rider: bool = true) -> void:
	_custom_initialized = true
	spec = custom_spec
	mass = spec.get_total_mass_kg()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.center_of_mass_offset
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4

	if front_ray:
		front_ray.position = Vector3(0.0, spec.front_rest_length_m, spec.front_axle_offset_z)
		front_ray.target_position = Vector3(0.0, -(spec.front_rest_length_m + spec.wheel_radius_front_m), 0.0)
	if rear_ray:
		rear_ray.position = Vector3(0.0, spec.rear_rest_length_m, spec.rear_axle_offset_z)
		rear_ray.target_position = Vector3(0.0, -(spec.rear_rest_length_m + spec.wheel_radius_rear_m), 0.0)

	var eq: Dictionary = config.get("equipped", {})
	var tire_id: String = str(eq.get(str(int(BikePart.Slot.TIRES)), ""))
	has_knobby_tires = (tire_id == "tires_dirt_knobby") or (spec.category == MotorcycleSpec.Category.MOTOCROSS and tire_id == "")
	tire_health = 1.0
	brake_temp_c = 38.0
	current_surface = "asphalt"
	in_pit_lane = false

	if bike_builder:
		bike_builder.build_from_garage(bike_id, config, spec, show_rider)
	if audio_synth:
		audio_synth.set_exhaust_profile(exhaust_prof)
		if is_ai_controlled:
			# Quiet AI exhaust slightly so player's exhaust stays prominent
			var p: AudioStreamPlayer3D = get_node_or_null("ExhaustAudio3D") as AudioStreamPlayer3D
			if p:
				p.volume_db = -16.0


func _get_throttle() -> float:
	return ai_throttle if is_ai_controlled else InputManager.throttle


func _get_front_brake() -> float:
	return ai_front_brake if is_ai_controlled else InputManager.front_brake


func _get_rear_brake() -> float:
	return ai_rear_brake if is_ai_controlled else InputManager.rear_brake


func _get_steer() -> float:
	return ai_steer if is_ai_controlled else InputManager.steer


func _get_weight_shift() -> float:
	return ai_weight_shift if is_ai_controlled else InputManager.weight_shift


func _physics_process(delta: float) -> void:
	if spec == null:
		return

	if is_crashed:
		crash_timer -= delta
		if audio_synth:
			audio_synth.set_engine_state(spec.idle_rpm, 0.0)
		if crash_timer <= 0.0:
			reset_to_upright()
		_emit_telemetry()
		return

	var fwd_dir: Vector3 = -global_transform.basis.z
	var right_dir: Vector3 = global_transform.basis.x
	var up_dir: Vector3 = global_transform.basis.y

	var forward_speed: float = linear_velocity.dot(fwd_dir)
	var lateral_speed: float = linear_velocity.dot(right_dir)
	speed_mps = linear_velocity.length()
	speed_kmh = absf(forward_speed) * 3.6

	var flat_fwd: Vector3 = Vector3(fwd_dir.x, 0.0, fwd_dir.z).normalized()
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	var flat_right: Vector3 = flat_fwd.cross(Vector3.UP).normalized()
	var roll_rad: float = atan2(up_dir.dot(flat_right), up_dir.dot(Vector3.UP))
	lean_angle_deg = rad_to_deg(roll_rad)
	pitch_angle_deg = rad_to_deg(asin(clampf(fwd_dir.y, -1.0, 1.0)))

	if absf(lean_angle_deg) > spec.crash_lean_angle_deg and (is_front_grounded or is_rear_grounded):
		_trigger_crash()
		return

	if absf(lean_angle_deg) < 28.0 and is_rear_grounded and is_front_grounded:
		_last_upright_transform = Transform3D(Basis.looking_at(flat_fwd, Vector3.UP), global_position + Vector3(0.0, 0.15, 0.0))

	_process_suspension(delta)
	var wheel_drive_torque: float = _process_drivetrain(delta, forward_speed)
	_process_steering_and_lean(delta, forward_speed, lateral_speed, up_dir, flat_right)
	_process_tires(delta, forward_speed, lateral_speed, wheel_drive_torque, fwd_dir, right_dir)

	var aero_drag: Vector3 = -linear_velocity * linear_velocity.length() * 0.5 * 1.225 * spec.drag_area_cda
	apply_central_force(aero_drag)

	_process_wheelie_and_air(delta, wheel_drive_torque)
	_update_visual_and_audio(delta, forward_speed)
	_emit_telemetry()


func _process_suspension(delta: float) -> void:
	front_ray.force_raycast_update()
	rear_ray.force_raycast_update()

	_front_normal_load = 0.0
	_rear_normal_load = 0.0
	var detected_surface: String = ""
	var detected_pit: bool = false

	if front_ray.is_colliding():
		is_front_grounded = true
		var f_col: Object = front_ray.get_collider()
		if f_col is Node:
			var fn: Node = f_col as Node
			if fn.is_in_group("pit_lane"):
				detected_pit = true
			if fn.is_in_group("mud"):
				detected_surface = "mud"
			elif fn.is_in_group("dirt") and detected_surface != "mud":
				detected_surface = "dirt"
		var hit_point: Vector3 = front_ray.get_collision_point()
		var hit_normal: Vector3 = front_ray.get_collision_normal()
		var dist_to_axle: float = front_ray.global_position.distance_to(hit_point) - spec.wheel_radius_front_m
		front_compression = clampf(spec.front_rest_length_m - dist_to_axle, 0.0, spec.front_rest_length_m)
		var comp_vel: float = (front_compression - _prev_front_comp) / maxf(delta, 0.001)
		var damping: float = spec.front_damping_compression if comp_vel >= 0.0 else spec.front_damping_rebound
		var force_mag: float = maxf(0.0, front_compression * spec.front_spring_stiffness + comp_vel * damping)
		_front_normal_load = force_mag
		apply_force(hit_normal * force_mag, front_ray.global_position - global_position)
	else:
		is_front_grounded = false
		front_compression = move_toward(front_compression, 0.0, delta * 2.5)
	_prev_front_comp = front_compression

	if rear_ray.is_colliding():
		is_rear_grounded = true
		var r_col: Object = rear_ray.get_collider()
		if r_col is Node:
			var rn: Node = r_col as Node
			if rn.is_in_group("pit_lane"):
				detected_pit = true
			if rn.is_in_group("mud"):
				detected_surface = "mud"
			elif rn.is_in_group("dirt") and detected_surface != "mud":
				detected_surface = "dirt"
		var hit_point: Vector3 = rear_ray.get_collision_point()
		var hit_normal: Vector3 = rear_ray.get_collision_normal()
		var dist_to_axle: float = rear_ray.global_position.distance_to(hit_point) - spec.wheel_radius_rear_m
		rear_compression = clampf(spec.rear_rest_length_m - dist_to_axle, 0.0, spec.rear_rest_length_m)
		var comp_vel: float = (rear_compression - _prev_rear_comp) / maxf(delta, 0.001)
		var damping: float = spec.rear_damping_compression if comp_vel >= 0.0 else spec.rear_damping_rebound
		var force_mag: float = maxf(0.0, rear_compression * spec.rear_spring_stiffness + comp_vel * damping)
		_rear_normal_load = force_mag
		apply_force(hit_normal * force_mag, rear_ray.global_position - global_position)
	else:
		is_rear_grounded = false
		rear_compression = move_toward(rear_compression, 0.0, delta * 2.5)
	_prev_rear_comp = rear_compression

	in_pit_lane = detected_pit
	if detected_surface != "":
		current_surface = detected_surface
	elif is_front_grounded or is_rear_grounded:
		current_surface = "pit" if in_pit_lane else "asphalt"


func _process_drivetrain(delta: float, forward_speed: float) -> float:
	var throttle_in: float = _get_throttle()
	var rear_wheel_rpm: float = maxf(0.0, forward_speed / maxf(0.05, TAU * spec.wheel_radius_rear_m)) * 60.0

	var effective_ratio: float = 1.0
	var clutch_engagement: float = 1.0

	if spec.transmission == MotorcycleSpec.TransmissionType.CVT_AUTOMATIC and (is_ai_controlled or not GameSettings.manual_shift_enabled):
		var target_cvt_ratio: float = spec.cvt_max_ratio
		if engine_rpm > spec.cvt_engagement_rpm:
			var speed_factor: float = clampf((speed_kmh - 14.0) / 72.0, 0.0, 1.0)
			target_cvt_ratio = lerpf(spec.cvt_max_ratio, spec.cvt_min_ratio, speed_factor)
		cvt_ratio = lerpf(cvt_ratio, target_cvt_ratio, clampf(delta * 5.0, 0.0, 1.0))
		effective_ratio = cvt_ratio * spec.final_drive_ratio

		var wheel_driven_rpm: float = rear_wheel_rpm * effective_ratio
		var target_rpm: float = spec.idle_rpm
		if throttle_in > 0.04:
			var stall_rpm: float = lerpf(spec.idle_rpm, spec.cvt_shift_rpm, throttle_in)
			target_rpm = maxf(stall_rpm, wheel_driven_rpm)
			clutch_engagement = clampf((engine_rpm - spec.cvt_engagement_rpm * 0.72) / 700.0, 0.30, 1.0)
		else:
			target_rpm = maxf(spec.idle_rpm, wheel_driven_rpm * 0.92)
			clutch_engagement = 1.0 if speed_kmh > 10.0 else 0.0

		engine_rpm = lerpf(engine_rpm, clampf(target_rpm, spec.idle_rpm, spec.max_rpm), clampf(delta * 10.0, 0.0, 1.0))
	else:
		# Auto-shift for AI and Beginner Assist riders on manual transmission bikes
		var auto_shift: bool = is_ai_controlled or (GameSettings.assist_level == GameSettings.AssistLevel.BEGINNER and not GameSettings.manual_shift_enabled)
		if auto_shift:
			if throttle_in > 0.2 and engine_rpm > spec.max_rpm * 0.90 and current_gear < spec.manual_gear_ratios.size():
				current_gear += 1
			elif engine_rpm < spec.max_rpm * 0.40 and current_gear > 1:
				current_gear -= 1

		var idx: int = clampi(current_gear - 1, 0, spec.manual_gear_ratios.size() - 1)
		effective_ratio = spec.manual_gear_ratios[idx] * spec.final_drive_ratio
		var wheel_driven_rpm: float = rear_wheel_rpm * effective_ratio
		var free_rev: float = spec.idle_rpm + throttle_in * (spec.max_rpm - spec.idle_rpm)
		var target_rpm: float = maxf(spec.idle_rpm, wheel_driven_rpm)
		if speed_kmh < 18.0 and throttle_in > 0.05:
			target_rpm = maxf(target_rpm, lerpf(spec.idle_rpm, spec.peak_torque_rpm * 0.85, throttle_in))
		elif not is_rear_grounded:
			target_rpm = free_rev
		engine_rpm = lerpf(engine_rpm, clampf(target_rpm, spec.idle_rpm, spec.max_rpm), clampf(delta * 12.0, 0.0, 1.0))

	var engine_torque: float = spec.evaluate_engine_torque(engine_rpm) * throttle_in
	if throttle_in < 0.05 and forward_speed > 2.0:
		engine_torque = -1.8 * clampf(engine_rpm / spec.max_rpm, 0.1, 1.0)

	return engine_torque * effective_ratio * spec.drivetrain_efficiency * clutch_engagement


func _process_steering_and_lean(delta: float, forward_speed: float, _lateral_speed: float, _up_dir: Vector3, _flat_right: Vector3) -> void:
	var steer_in: float = _get_steer()
	var speed_t: float = clampf(speed_kmh / 95.0, 0.0, 1.0)
	var max_steer_deg: float = lerpf(spec.max_steer_angle_deg, spec.high_speed_steer_deg, speed_t)
	var desired_steer_rad: float = -steer_in * deg_to_rad(max_steer_deg)
	_steer_angle_rad = lerpf(_steer_angle_rad, desired_steer_rad, clampf(delta * 12.0, 0.0, 1.0))

	var lean_authority: float = clampf(speed_kmh / 18.0, 0.12, 1.0)
	var target_lean_deg: float = steer_in * spec.max_lean_angle_deg * lean_authority

	var lean_stiffness: float = 28.0 if (is_ai_controlled or GameSettings.assist_level == GameSettings.AssistLevel.BEGINNER) else 21.0
	var lean_damping: float = 7.2 if (is_ai_controlled or GameSettings.assist_level == GameSettings.AssistLevel.BEGINNER) else 5.2

	var lean_error_rad: float = deg_to_rad(target_lean_deg - lean_angle_deg)
	var roll_vel: float = angular_velocity.dot(-global_transform.basis.z)
	var stabilize_torque: float = (lean_error_rad * lean_stiffness - roll_vel * lean_damping) * mass
	apply_torque(global_transform.basis.z * -stabilize_torque)

	if is_front_grounded or is_rear_grounded:
		var camber_yaw_rate: float = -deg_to_rad(lean_angle_deg) * clampf(speed_mps / 10.0, 0.0, 1.8) * 1.45
		var low_speed_yaw_rate: float = -steer_in * clampf(1.0 - speed_kmh / 32.0, 0.0, 1.0) * clampf(absf(forward_speed) / 4.0, 0.0, 1.0) * 2.1
		var target_yaw_rate: float = camber_yaw_rate + low_speed_yaw_rate
		var yaw_torque: float = (target_yaw_rate - angular_velocity.y) * mass * 4.8
		apply_torque(Vector3.UP * yaw_torque)


func _process_tires(delta: float, forward_speed: float, lateral_speed: float, wheel_drive_torque: float, fwd_dir: Vector3, right_dir: Vector3) -> void:
	var fb_in: float = _get_front_brake()
	var rb_in: float = _get_rear_brake()
	var th_in: float = _get_throttle()

	# Surface traction & mud rolling resistance
	var surface_grip: float = 1.0
	if current_surface == "dirt":
		surface_grip = 1.06 if has_knobby_tires else 0.74
	elif current_surface == "mud":
		surface_grip = 0.84 if has_knobby_tires else 0.52
		if is_front_grounded or is_rear_grounded:
			var mud_drag: float = (220.0 if has_knobby_tires else 380.0) * clampf(absf(forward_speed) / 8.0, 0.0, 1.0)
			apply_central_force(-fwd_dir * signf(forward_speed) * mud_drag)

	# Tire wear & brake thermal simulation (Circuit GP / optional endurance)
	if enable_tire_wear and not is_ai_controlled and (is_front_grounded or is_rear_grounded):
		var slip_load: float = (absf(lateral_speed) * 0.0012 + (fb_in + rb_in + th_in * 0.45) * 0.0022) * clampf(speed_kmh / 60.0, 0.1, 1.6)
		tire_health = clampf(tire_health - slip_load * delta, 0.35, 1.0)
	if enable_brake_temp and not is_ai_controlled:
		var brake_heat_gen: float = (fb_in * 1.15 + rb_in * 0.65) * clampf(speed_kmh / 55.0, 0.0, 2.2) * 32.0
		var airflow_cool: float = (brake_temp_c - 38.0) * (0.045 + clampf(speed_kmh / 110.0, 0.0, 1.2) * 0.16)
		brake_temp_c = clampf(brake_temp_c + (brake_heat_gen - airflow_cool) * delta, 35.0, 520.0)

	# Pit lane service: rapidly restore tire grip and cool overheated brakes when slowed in pit box
	if in_pit_lane and speed_kmh < 48.0:
		tire_health = move_toward(tire_health, 1.0, delta * 0.32)
		brake_temp_c = move_toward(brake_temp_c, 42.0, delta * 110.0)

	var wear_grip_mult: float = lerpf(0.62, 1.0, (tire_health - 0.35) / 0.65) if enable_tire_wear else 1.0
	var total_grip_mult: float = surface_grip * wear_grip_mult
	var brake_fade_mult: float = 1.0
	if enable_brake_temp and brake_temp_c > 340.0:
		brake_fade_mult = clampf(1.0 - (brake_temp_c - 340.0) / 300.0, 0.48, 1.0)

	var rear_drive_force: float = wheel_drive_torque / maxf(0.1, spec.wheel_radius_rear_m)
	var rear_brake_force: float = rb_in * spec.rear_brake_max_torque_nm * brake_fade_mult / maxf(0.1, spec.wheel_radius_rear_m)
	var front_brake_force: float = fb_in * spec.front_brake_max_torque_nm * brake_fade_mult / maxf(0.1, spec.wheel_radius_front_m)

	if is_rear_grounded:
		var max_rear_traction: float = _rear_normal_load * spec.tire_longitudinal_grip * total_grip_mult
		var brake_sign: float = -signf(forward_speed) if absf(forward_speed) > 0.25 else 0.0
		var net_rear_long: float = rear_drive_force + brake_sign * rear_brake_force
		if absf(forward_speed) <= 0.25 and th_in < 0.05 and (rb_in > 0.1 or fb_in > 0.1):
			net_rear_long = -forward_speed * mass * 6.0
		net_rear_long = clampf(net_rear_long, -max_rear_traction, max_rear_traction)
		apply_force(fwd_dir * net_rear_long, rear_ray.global_position - global_position)

		var lateral_grip_factor: float = spec.tire_lateral_grip * total_grip_mult * (0.68 if rb_in > 0.85 else 1.0)
		var max_rear_lat: float = _rear_normal_load * lateral_grip_factor
		var rear_lat_force: float = clampf(-lateral_speed * mass * 5.2, -max_rear_lat, max_rear_lat)
		apply_force(right_dir * rear_lat_force, Vector3(0.0, -0.1, spec.rear_axle_offset_z) * global_transform.basis.inverse())

	if is_front_grounded:
		var max_front_traction: float = _front_normal_load * spec.tire_longitudinal_grip * total_grip_mult
		var front_brake_sign: float = -signf(forward_speed) if absf(forward_speed) > 0.25 else 0.0
		var net_front_long: float = clampf(front_brake_sign * front_brake_force, -max_front_traction, max_front_traction)
		apply_force(fwd_dir * net_front_long, front_ray.global_position - global_position)

		var max_front_lat: float = _front_normal_load * spec.tire_lateral_grip * total_grip_mult * 1.15
		var front_lat_force: float = clampf(-lateral_speed * mass * 6.0, -max_front_lat, max_front_lat)
		apply_force(right_dir * front_lat_force, Vector3(0.0, -0.1, spec.front_axle_offset_z) * global_transform.basis.inverse())


func _process_wheelie_and_air(_delta: float, wheel_drive_torque: float) -> void:
	if is_rear_grounded:
		var wheelie_input: float = _get_weight_shift()
		if wheelie_input > 0.05 and _get_throttle() > 0.45 and speed_kmh < 75.0:
			var wheelie_pitch_torque: float = (wheel_drive_torque * spec.wheelie_torque_multiplier * 0.45) + (wheelie_input * 240.0)
			if pitch_angle_deg < 42.0:
				apply_torque(global_transform.basis.x * wheelie_pitch_torque)
			else:
				apply_torque(global_transform.basis.x * -180.0)

	is_wheelie = is_rear_grounded and not is_front_grounded and pitch_angle_deg > 10.0

	if not is_front_grounded and not is_rear_grounded:
		var air_pitch_torque: float = _get_weight_shift() * 140.0
		apply_torque(global_transform.basis.x * air_pitch_torque)
		var roll_vel: float = angular_velocity.dot(-global_transform.basis.z)
		apply_torque(global_transform.basis.z * roll_vel * mass * 1.8)
	else:
		var pitch_vel: float = angular_velocity.dot(global_transform.basis.x)
		apply_torque(global_transform.basis.x * (-pitch_vel * mass * 1.4))


func _update_visual_and_audio(delta: float, forward_speed: float) -> void:
	_front_wheel_omega = forward_speed / maxf(0.05, spec.wheel_radius_front_m)
	_rear_wheel_omega = forward_speed / maxf(0.05, spec.wheel_radius_rear_m)

	if not is_rear_grounded and _get_throttle() > 0.05:
		_rear_wheel_omega = maxf(_rear_wheel_omega, (engine_rpm / 60.0) * TAU / maxf(1.0, cvt_ratio * spec.final_drive_ratio))

	if bike_builder:
		var front_hub_y: float = spec.wheel_radius_front_m + front_compression * 0.65
		var rear_hub_y: float = spec.wheel_radius_rear_m + rear_compression * 0.65
		bike_builder.update_visuals(
			_steer_angle_rad,
			_front_wheel_omega * delta,
			_rear_wheel_omega * delta,
			front_hub_y,
			rear_hub_y
		)
		bike_builder.update_rider(speed_kmh, lean_angle_deg, _steer_angle_rad, _get_weight_shift(), delta)
		bike_builder.set_brake_light(_get_front_brake() > 0.1 or _get_rear_brake() > 0.1)

	if audio_synth:
		audio_synth.set_engine_state(engine_rpm, _get_throttle())


func _trigger_crash() -> void:
	if is_crashed:
		return
	is_crashed = true
	crash_timer = 1.8
	crashed.emit(speed_kmh)


func reset_to_upright() -> void:
	is_crashed = false
	crash_timer = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _last_upright_transform
	if global_position.y < 0.2:
		global_position.y = 0.5


func reset_to_grid(pos: Vector3, heading_yaw: float = 0.0) -> void:
	is_crashed = false
	crash_timer = 0.0
	tire_health = 1.0
	brake_temp_c = 38.0
	current_surface = "asphalt"
	in_pit_lane = false
	current_gear = 1
	cvt_ratio = spec.cvt_max_ratio if spec else 2.45
	engine_rpm = spec.idle_rpm if spec else 1650.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, heading_yaw), pos)
	_last_upright_transform = global_transform


func _on_gear_shift_requested(delta_gear: int) -> void:
	if spec.transmission == MotorcycleSpec.TransmissionType.CVT_AUTOMATIC and not GameSettings.manual_shift_enabled:
		return
	current_gear = clampi(current_gear + delta_gear, 1, spec.manual_gear_ratios.size())


func _emit_telemetry() -> void:
	telemetry_updated.emit({
		"speed_kmh": speed_kmh,
		"rpm": engine_rpm,
		"max_rpm": spec.max_rpm,
		"lean_deg": lean_angle_deg,
		"pitch_deg": pitch_angle_deg,
		"gear": current_gear,
		"cvt_ratio": cvt_ratio,
		"is_wheelie": is_wheelie,
		"is_crashed": is_crashed,
		"front_comp": front_compression,
		"rear_comp": rear_compression,
		"tire_health": tire_health,
		"brake_temp_c": brake_temp_c,
		"surface": current_surface,
		"in_pit": in_pit_lane,
	})
