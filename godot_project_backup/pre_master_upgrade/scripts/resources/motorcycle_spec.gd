class_name MotorcycleSpec
extends Resource
## Defines physical, engine, transmission, suspension, and tire specifications
## for any motorcycle category in MOTO LIFE.

enum Category {
	AUTOMATIC_SCOOTER,
	MAXI_SCOOTER,
	UNDERBONE,
	COMMUTER,
	SPORT_SMALL,
	MOTOCROSS,
}

enum TransmissionType {
	CVT_AUTOMATIC,
	MANUAL_CLUTCH,
	SEMI_AUTOMATIC,
}

@export_group("Identity")
@export var id: String = "kalye_125"
@export var display_name: String = "Manila Motors Kalye 125"
@export var category: Category = Category.AUTOMATIC_SCOOTER
@export var displacement_cc: float = 124.8
@export var transmission: TransmissionType = TransmissionType.CVT_AUTOMATIC

@export_group("Chassis & Geometry")
@export var dry_mass_kg: float = 112.0
@export var rider_mass_kg: float = 68.0
@export var wheelbase_m: float = 1.28
@export var front_axle_offset_z: float = -0.64
@export var rear_axle_offset_z: float = 0.64
@export var center_of_mass_offset: Vector3 = Vector3(0.0, -0.14, 0.06)
@export var wheel_radius_front_m: float = 0.255
@export var wheel_radius_rear_m: float = 0.255
@export var drag_area_cda: float = 0.48

@export_group("Engine & Transmission")
@export var idle_rpm: float = 1650.0
@export var max_rpm: float = 8800.0
@export var peak_torque_nm: float = 10.8
@export var peak_torque_rpm: float = 5500.0
@export var cvt_engagement_rpm: float = 2800.0
@export var cvt_shift_rpm: float = 6900.0
@export var cvt_min_ratio: float = 0.82
@export var cvt_max_ratio: float = 2.45
@export var final_drive_ratio: float = 9.45
@export var manual_gear_ratios: PackedFloat32Array = PackedFloat32Array([2.83, 1.87, 1.41, 1.14, 0.96, 0.85])
@export var drivetrain_efficiency: float = 0.86

@export_group("Suspension")
@export var front_rest_length_m: float = 0.34
@export var rear_rest_length_m: float = 0.32
@export var front_spring_stiffness: float = 13500.0
@export var rear_spring_stiffness: float = 15800.0
@export var front_damping_compression: float = 1450.0
@export var front_damping_rebound: float = 1850.0
@export var rear_damping_compression: float = 1600.0
@export var rear_damping_rebound: float = 2100.0

@export_group("Tires & Brakes")
@export var tire_longitudinal_grip: float = 1.18
@export var tire_lateral_grip: float = 1.32
@export var front_brake_max_torque_nm: float = 680.0
@export var rear_brake_max_torque_nm: float = 420.0
@export var abs_equipped: bool = false

@export_group("Handling & Lean")
@export var max_steer_angle_deg: float = 29.0
@export var high_speed_steer_deg: float = 7.5
@export var max_lean_angle_deg: float = 44.0
@export var crash_lean_angle_deg: float = 68.0
@export var lean_response_speed: float = 7.5
@export var wheelie_torque_multiplier: float = 1.15


static func get_category_label(cat: int) -> String:
	match cat:
		Category.AUTOMATIC_SCOOTER: return "Automatic Scooter"
		Category.MAXI_SCOOTER: return "Maxi Scooter"
		Category.UNDERBONE: return "Underbone"
		Category.COMMUTER: return "Commuter"
		Category.SPORT_SMALL: return "Sport 150"
		Category.MOTOCROSS: return "Motocross"
	return "Motorcycle"


func evaluate_engine_torque(rpm: float) -> float:
	if rpm < idle_rpm * 0.7 or rpm > max_rpm + 200.0:
		return 0.0
	var normalized: float = clampf((rpm - idle_rpm) / maxf(1.0, max_rpm - idle_rpm), 0.0, 1.0)
	var peak_norm: float = clampf((peak_torque_rpm - idle_rpm) / maxf(1.0, max_rpm - idle_rpm), 0.15, 0.85)
	var delta: float = (normalized - peak_norm) / 0.55
	var curve_factor: float = clampf(1.0 - (delta * delta) * 0.42, 0.48, 1.0)
	if rpm > max_rpm * 0.96:
		curve_factor *= clampf(1.0 - (rpm - max_rpm * 0.96) / (max_rpm * 0.06), 0.0, 1.0)
	return peak_torque_nm * curve_factor


func get_total_mass_kg() -> float:
	return dry_mass_kg + rider_mass_kg


func compute_estimated_stats() -> Dictionary:
	var peak_hp: float = 0.0
	var rpm_step: float = 250.0
	var rpm_iter: float = idle_rpm
	while rpm_iter <= max_rpm:
		var t: float = evaluate_engine_torque(rpm_iter)
		var hp: float = (t * rpm_iter) / 7127.0
		if hp > peak_hp:
			peak_hp = hp
		rpm_iter += rpm_step

	# Quick 0.04s forward integration over 30s to estimate 0-60 km/h and top speed
	var total_m: float = get_total_mass_kg()
	var v: float = 0.0
	var dt: float = 0.04
	var t_60: float = -1.0
	var cvt_r: float = cvt_max_ratio
	var top_gear_ratio: float = cvt_min_ratio * final_drive_ratio
	if transmission != TransmissionType.CVT_AUTOMATIC and manual_gear_ratios.size() > 0:
		top_gear_ratio = manual_gear_ratios[manual_gear_ratios.size() - 1] * final_drive_ratio

	for i in range(750):
		var kmh: float = v * 3.6
		if kmh >= 60.0 and t_60 < 0.0:
			t_60 = float(i) * dt
		var wheel_rpm: float = (v / maxf(0.1, TAU * wheel_radius_rear_m)) * 60.0
		var ratio_now: float = top_gear_ratio
		if transmission == TransmissionType.CVT_AUTOMATIC:
			var sf: float = clampf((kmh - 14.0) / 72.0, 0.0, 1.0)
			cvt_r = lerpf(cvt_r, lerpf(cvt_max_ratio, cvt_min_ratio, sf), clampf(dt * 5.0, 0.0, 1.0))
			ratio_now = cvt_r * final_drive_ratio
		else:
			# Pick lowest gear that keeps RPM under max_rpm
			ratio_now = manual_gear_ratios[manual_gear_ratios.size() - 1] * final_drive_ratio
			for g in manual_gear_ratios:
				var cand_rpm: float = wheel_rpm * g * final_drive_ratio
				if cand_rpm < max_rpm * 0.92:
					ratio_now = g * final_drive_ratio
					break

		var eng_rpm: float = clampf(wheel_rpm * ratio_now, peak_torque_rpm * 0.85, max_rpm * 0.96)
		var drive_force: float = (evaluate_engine_torque(eng_rpm) * ratio_now * drivetrain_efficiency) / maxf(0.1, wheel_radius_rear_m)
		var max_grip: float = total_m * 9.81 * 0.58 * tire_longitudinal_grip
		drive_force = minf(drive_force, max_grip)
		var drag: float = 0.5 * 1.225 * drag_area_cda * v * v
		var roll: float = total_m * 9.81 * 0.015
		v = maxf(0.0, v + ((drive_force - drag - roll) / total_m) * dt)

	var top_speed_kmh: float = v * 3.6
	var pwr_to_weight: float = (peak_hp / maxf(1.0, dry_mass_kg)) * 1000.0
	var handling_score: float = clampf((tire_lateral_grip * 38.0) + (max_lean_angle_deg * 0.85) - (dry_mass_kg * 0.14), 10.0, 100.0)
	var braking_score: float = clampf(((front_brake_max_torque_nm + rear_brake_max_torque_nm) / maxf(1.0, total_m)) * 11.5, 10.0, 100.0)

	return {
		"displacement_cc": displacement_cc,
		"horsepower": peak_hp,
		"torque_nm": peak_torque_nm,
		"weight_kg": dry_mass_kg,
		"power_to_weight": pwr_to_weight,
		"top_speed_kmh": top_speed_kmh,
		"zero_to_60_s": t_60,
		"handling": handling_score,
		"braking": braking_score,
	}
