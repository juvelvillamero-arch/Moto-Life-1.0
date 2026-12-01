class_name ModularBikeBuilder
extends Node3D
## Builds a high-detail, mobile-optimized 3D motorcycle from individual parts
## and live garage configuration: smooth lofted bodywork, Y-split/laced spokes,
## floating drilled brake discs, radial calipers, braided brake hose, TFT dash,
## hand levers, bolted engine covers, hollowed exhaust bore, and optional RiderRig.

var front_fork_pivot: Node3D
var front_wheel_hub: Node3D
var rear_wheel_hub: Node3D
var front_wheel_mesh: Node3D
var rear_wheel_mesh: Node3D
var taillight_mat: StandardMaterial3D
var rider_rig: RiderRig


func build_from_garage(bike_id: String, config: Dictionary, spec: MotorcycleSpec, show_rider: bool = false) -> void:
	rider_rig = null
	for child in get_children():
		child.queue_free()

	var eq: Dictionary = config.get("equipped", {})
	var primary_col := Color.html(str(config.get("primary_hex", "dc2424")))
	var accent_col := Color.html(str(config.get("accent_hex", "1c1f26")))
	var rim_col := Color.html(str(config.get("rim_hex", "c0c4cc")))
	var livery_style: int = int(config.get("livery", 0))

	var is_underbone: bool = (spec.category == MotorcycleSpec.Category.UNDERBONE)
	var is_motocross: bool = (spec.category == MotorcycleSpec.Category.MOTOCROSS)
	var is_sport_gp: bool = (spec.category == MotorcycleSpec.Category.SPORT_SMALL)
	var is_chain_drive: bool = is_underbone or is_motocross or is_sport_gp
	var is_sport_scoot: bool = (bike_id == "aero_155")
	var wheel_r_f: float = spec.wheel_radius_front_m
	var wheel_r_r: float = spec.wheel_radius_rear_m
	var front_z: float = spec.front_axle_offset_z
	var rear_z: float = spec.rear_axle_offset_z

	# Automotive Clearcoat, Anodized Alloy & Satin Rubber PBR Materials
	var mat_primary := ProceduralPBR.make_automotive_paint(primary_col, 0.58, 0.14)
	var mat_accent := ProceduralPBR.make_automotive_paint(accent_col, 0.45, 0.18)
	var mat_frame := _std_mat(Color(0.13, 0.14, 0.17), 0.72, 0.34)
	var mat_metal := _std_mat(Color(0.80, 0.82, 0.86), 0.94, 0.16)
	var mat_chrome := _std_mat(Color(0.92, 0.94, 0.97), 0.98, 0.08)
	var mat_gold := _std_mat(Color(0.92, 0.72, 0.18), 0.94, 0.16)
	var mat_titanium := _std_mat(Color(0.58, 0.65, 0.80), 0.95, 0.15)
	var mat_rim := ProceduralPBR.make_automotive_paint(rim_col, 0.84, 0.18)
	var mat_matte := _std_mat(Color(0.08, 0.08, 0.10), 0.10, 0.76)
	var mat_bore := _std_mat(Color(0.02, 0.02, 0.025), 0.0, 0.95)
	var mat_seat := _std_mat(Color(0.10, 0.09, 0.10), 0.04, 0.84)
	var mat_red_anodized := _std_mat(Color(0.88, 0.13, 0.13), 0.88, 0.18)
	var mat_carbon := ProceduralPBR.make_carbon_material()

	var mat_visor := StandardMaterial3D.new()
	mat_visor.albedo_color = Color(0.05, 0.07, 0.11, 0.74)
	mat_visor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_visor.metallic = 0.30
	mat_visor.roughness = 0.06
	mat_visor.clearcoat_enabled = true
	mat_visor.clearcoat = 1.0

	var mat_headlight := StandardMaterial3D.new()
	mat_headlight.albedo_color = Color(0.96, 0.98, 1.0)
	mat_headlight.emission_enabled = true
	mat_headlight.emission = Color(0.94, 0.97, 1.0)
	mat_headlight.emission_energy_multiplier = 2.6

	var mat_tft := StandardMaterial3D.new()
	mat_tft.albedo_color = Color(0.08, 0.25, 0.34)
	mat_tft.emission_enabled = true
	mat_tft.emission = Color(0.18, 0.76, 0.98)
	mat_tft.emission_energy_multiplier = 1.25

	var mat_amber := StandardMaterial3D.new()
	mat_amber.albedo_color = Color(0.95, 0.56, 0.08)
	mat_amber.emission_enabled = true
	mat_amber.emission = Color(0.98, 0.55, 0.08)
	mat_amber.emission_energy_multiplier = 0.7

	taillight_mat = StandardMaterial3D.new()
	taillight_mat.albedo_color = Color(0.78, 0.06, 0.06)
	taillight_mat.emission_enabled = true
	taillight_mat.emission = Color(0.98, 0.08, 0.06)
	taillight_mat.emission_energy_multiplier = 0.85

	var chassis := Node3D.new()
	chassis.name = "ExposedChassis"
	add_child(chassis)

	# =========================================================================
	# 1. TUBULAR FRAME, SWINGARM, AXLE BLOCKS & SCULPTED FUEL TANK
	# =========================================================================
	if is_motocross:
		_add_tube(chassis, "MXCradleL", [Vector3(-0.08, 0.72, -0.42), Vector3(-0.10, 0.42, -0.24), Vector3(-0.09, 0.34, 0.12), Vector3(-0.07, 0.62, 0.18)], 0.020, 0.018, mat_metal)
		_add_tube(chassis, "MXCradleR", [Vector3(0.08, 0.72, -0.42), Vector3(0.10, 0.42, -0.24), Vector3(0.09, 0.34, 0.12), Vector3(0.07, 0.62, 0.18)], 0.020, 0.018, mat_metal)
		chassis.add_child(_cyl("MXHeadTube", 0.042, 0.34, Vector3(0.0, 0.78, -0.46), Vector3(deg_to_rad(-27.0), 0.0, 0.0), mat_frame))
		_add_tube(chassis, "MXSubframeL", [Vector3(-0.08, 0.66, 0.14), Vector3(-0.10, 0.76, 0.62)], 0.016, 0.014, mat_metal)
		_add_tube(chassis, "MXSubframeR", [Vector3(0.08, 0.66, 0.14), Vector3(0.10, 0.76, 0.62)], 0.016, 0.014, mat_metal)
		_add_tube(chassis, "MXSwingarmL", [Vector3(-0.10, 0.36, 0.14), Vector3(-0.12, wheel_r_r, rear_z)], 0.027, 0.021, mat_metal)
		_add_tube(chassis, "MXSwingarmR", [Vector3(0.10, 0.36, 0.14), Vector3(0.12, wheel_r_r, rear_z)], 0.027, 0.021, mat_metal)
		_add_loft(chassis, "MXFuelTank", [
			{"z": -0.34, "y": 0.78, "rx": 0.10, "ry": 0.07, "squash_bot": 0.8},
			{"z": -0.18, "y": 0.81, "rx": 0.13, "ry": 0.09, "squash_bot": 0.8},
			{"z": 0.02, "y": 0.76, "rx": 0.10, "ry": 0.06, "squash_bot": 0.85},
		], mat_primary)
		chassis.add_child(_cyl("MXFuelCap", 0.028, 0.018, Vector3(0.0, 0.90, -0.22), Vector3.ZERO, mat_matte))
	elif is_sport_gp:
		_add_tube(chassis, "GPSparL", [Vector3(-0.08, 0.66, -0.42), Vector3(-0.14, 0.56, -0.10), Vector3(-0.11, 0.42, 0.14)], 0.027, 0.022, mat_metal)
		_add_tube(chassis, "GPSparR", [Vector3(0.08, 0.66, -0.42), Vector3(0.14, 0.56, -0.10), Vector3(0.11, 0.42, 0.14)], 0.027, 0.022, mat_metal)
		chassis.add_child(_cyl("GPHeadTube", 0.044, 0.30, Vector3(0.0, 0.68, -0.44), Vector3(deg_to_rad(-24.0), 0.0, 0.0), mat_metal))
		_add_tube(chassis, "GPSwingarmL", [Vector3(-0.11, 0.36, 0.14), Vector3(-0.13, wheel_r_r, rear_z)], 0.032, 0.024, mat_metal)
		_add_tube(chassis, "GPSwingarmR", [Vector3(0.11, 0.36, 0.14), Vector3(0.13, wheel_r_r, rear_z)], 0.032, 0.024, mat_metal)
		_add_loft(chassis, "GPFuelTank", [
			{"z": -0.36, "y": 0.72, "rx": 0.12, "ry": 0.08, "squash_bot": 0.6},
			{"z": -0.20, "y": 0.78, "rx": 0.175, "ry": 0.125, "squash_bot": 0.6},
			{"z": -0.02, "y": 0.75, "rx": 0.15, "ry": 0.10, "squash_bot": 0.6},
			{"z": 0.10, "y": 0.67, "rx": 0.10, "ry": 0.06, "squash_bot": 0.7},
		], mat_primary)
		chassis.add_child(_cyl("GPFuelCapRing", 0.036, 0.012, Vector3(0.0, 0.90, -0.18), Vector3.ZERO, mat_metal))
		chassis.add_child(_cyl("GPFuelCapCenter", 0.024, 0.015, Vector3(0.0, 0.903, -0.18), Vector3.ZERO, mat_matte))
	elif is_underbone:
		_add_tube(chassis, "SpineTubeL", [Vector3(-0.04, 0.64, -0.42), Vector3(-0.07, 0.42, -0.08), Vector3(-0.09, 0.48, 0.24), Vector3(-0.10, 0.62, 0.62)], 0.022, 0.016, mat_frame)
		_add_tube(chassis, "SpineTubeR", [Vector3(0.04, 0.64, -0.42), Vector3(0.07, 0.42, -0.08), Vector3(0.09, 0.48, 0.24), Vector3(0.10, 0.62, 0.62)], 0.022, 0.016, mat_frame)
		chassis.add_child(_cyl("HeadTube", 0.040, 0.30, Vector3(0.0, 0.66, -0.44), Vector3(deg_to_rad(-24.0), 0.0, 0.0), mat_frame))
		_add_tube(chassis, "SwingarmL", [Vector3(-0.10, 0.32, 0.16), Vector3(-0.12, wheel_r_r, rear_z)], 0.024, 0.019, mat_metal)
		_add_tube(chassis, "SwingarmR", [Vector3(0.10, 0.32, 0.16), Vector3(0.12, wheel_r_r, rear_z)], 0.024, 0.019, mat_metal)
	else:
		_add_tube(chassis, "ScootFrameL", [Vector3(-0.06, 0.56, -0.38), Vector3(-0.13, 0.23, -0.18), Vector3(-0.13, 0.23, 0.14), Vector3(-0.11, 0.56, 0.62)], 0.020, 0.016, mat_frame)
		_add_tube(chassis, "ScootFrameR", [Vector3(0.06, 0.56, -0.38), Vector3(0.13, 0.23, -0.18), Vector3(0.13, 0.23, 0.14), Vector3(0.11, 0.56, 0.62)], 0.020, 0.016, mat_frame)
		chassis.add_child(_cyl("SteeringNeck", 0.038, 0.36, Vector3(0.0, 0.48, -0.38), Vector3(deg_to_rad(-23.0), 0.0, 0.0), mat_frame))
		chassis.add_child(_box("FloorboardDeck", Vector3(0.32, 0.036, 0.46), Vector3(0.0, 0.23, -0.02), mat_matte))
		# Aluminum floorboard grip strips
		for fx in [-0.11, 0.11]:
			chassis.add_child(_box("FloorGrip_%.2f" % fx, Vector3(0.035, 0.008, 0.36), Vector3(fx, 0.25, -0.02), mat_metal))

	if is_chain_drive:
		# Chain adjusters & rear axle nut blocks
		chassis.add_child(_box("AxleBlockL", Vector3(0.022, 0.044, 0.055), Vector3(-0.125, wheel_r_r, rear_z), mat_red_anodized))
		chassis.add_child(_box("AxleBlockR", Vector3(0.022, 0.044, 0.055), Vector3(0.125, wheel_r_r, rear_z), mat_red_anodized))
		# Rear tire hugger / chain guard
		_add_loft(chassis, "RearHugger", [
			{"z": rear_z - wheel_r_r * 0.72, "y": wheel_r_r + 0.12, "rx": 0.072, "ry": 0.012, "squash_bot": 0.5},
			{"z": rear_z - wheel_r_r * 0.32, "y": wheel_r_r * 2.0 + 0.025, "rx": 0.078, "ry": 0.014, "squash_bot": 0.5},
			{"z": rear_z + 0.02, "y": wheel_r_r * 2.0 + 0.015, "rx": 0.070, "ry": 0.012, "squash_bot": 0.5},
		], mat_carbon)

	# Footpegs & knurled rubber/alloy peg tips
	var peg_y: float = 0.30 if is_chain_drive else 0.24
	chassis.add_child(_cyl("FootpegBar", 0.012, 0.44, Vector3(0.0, peg_y, 0.12), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal))
	chassis.add_child(_cyl("FootpegTipL", 0.016, 0.065, Vector3(-0.23, peg_y, 0.12), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_matte))
	chassis.add_child(_cyl("FootpegTipR", 0.016, 0.065, Vector3(0.23, peg_y, 0.12), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_matte))
	if is_chain_drive:
		# Rear brake pedal & gear shifter lever
		chassis.add_child(_box("RearBrakeLever", Vector3(0.012, 0.016, 0.13), Vector3(0.18, peg_y - 0.01, 0.05), mat_metal))
		chassis.add_child(_box("GearShifterLever", Vector3(0.012, 0.014, 0.12), Vector3(-0.18, peg_y - 0.01, 0.05), mat_metal))

	# =========================================================================
	# 2. ENGINE BLOCK, BOLTED COVERS, COOLING FINS & RADIATOR
	# =========================================================================
	var eng_style: String = _slot_style(eq, BikePart.Slot.ENGINE_BLOCK, "stock")
	var eng_pos: Vector3 = Vector3(0.0, 0.38 if is_motocross else 0.34, 0.04) if is_chain_drive else Vector3(0.0, 0.28, 0.34)
	var eng_mat: Material = mat_metal if eng_style == "stock" else (mat_gold if eng_style == "stroker_pro" else mat_red_anodized)

	chassis.add_child(_cyl("CrankcaseL", 0.095, 0.09, eng_pos + Vector3(-0.068, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_matte))
	chassis.add_child(_cyl("CrankcaseR", 0.095, 0.09, eng_pos + Vector3(0.068, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_frame))
	# Clutch & Stator machined covers with perimeter hardware bolts
	chassis.add_child(_cyl("ClutchCoverR", 0.072, 0.028, eng_pos + Vector3(0.115, 0.0, 0.02), Vector3(0.0, 0.0, deg_to_rad(90.0)), eng_mat))
	chassis.add_child(_cyl("ClutchWindow", 0.044, 0.032, eng_pos + Vector3(0.118, 0.0, 0.02), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_carbon))
	chassis.add_child(_cyl("StatorCoverL", 0.066, 0.026, eng_pos + Vector3(-0.112, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), eng_mat))
	for b in range(6):
		var ba: float = float(b) * TAU / 6.0
		chassis.add_child(_cyl("CoverBoltR_%d" % b, 0.005, 0.012, eng_pos + Vector3(0.128, sin(ba) * 0.058, 0.02 + cos(ba) * 0.058), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_chrome))

	var cyl_pos: Vector3 = eng_pos + Vector3(0.0, 0.08, -0.13)
	chassis.add_child(_cyl("CylinderBlock", 0.070, 0.165, cyl_pos, Vector3(deg_to_rad(-36.0), 0.0, 0.0), eng_mat))
	# Stacked cooling fins / valve cover
	for fin in range(4):
		var f_off: Vector3 = Vector3(0.0, 0.04 + float(fin) * 0.026, -0.025 - float(fin) * 0.020)
		chassis.add_child(_box("CoolingFin_%d" % fin, Vector3(0.158, 0.008, 0.145), cyl_pos + f_off, mat_metal))
	chassis.add_child(_box("ValveCover", Vector3(0.14, 0.036, 0.13), cyl_pos + Vector3(0.0, 0.14, -0.10), mat_red_anodized if eng_style != "stock" else mat_frame))

	if eng_style != "stock" or is_sport_gp or is_motocross:
		var rad_pos: Vector3 = eng_pos + Vector3(0.0, 0.18, -0.27)
		chassis.add_child(_box("RadiatorFrame", Vector3(0.24, 0.15, 0.036), rad_pos, mat_matte))
		chassis.add_child(_box("RadiatorCore", Vector3(0.21, 0.125, 0.040), rad_pos, mat_metal))
		_add_tube(chassis, "CoolantHoseR", [rad_pos + Vector3(0.10, -0.04, 0.02), eng_pos + Vector3(0.10, 0.06, -0.05)], 0.011, 0.011, mat_matte)

	# =========================================================================
	# 3. ECU, INTAKE & TRANSMISSION
	# =========================================================================
	var ecu_style: String = _slot_style(eq, BikePart.Slot.ECU, "stock")
	chassis.add_child(_box("ECUModule", Vector3(0.09, 0.035, 0.11), Vector3(0.06, 0.54, 0.18), mat_matte if ecu_style == "stock" else mat_red_anodized))

	var intake_style: String = _slot_style(eq, BikePart.Slot.INTAKE, "")
	if intake_style == "stock":
		chassis.add_child(_cyl("StockAirbox", 0.072, 0.24, Vector3(-0.14, 0.36, 0.44), Vector3(deg_to_rad(85.0), 0.0, 0.0), mat_matte))
	elif intake_style == "cone_pod":
		chassis.add_child(_cyl("ConePodFilter", 0.048, 0.14, Vector3(-0.13, 0.38, 0.32), Vector3(deg_to_rad(80.0), 0.0, 0.0), mat_red_anodized))
	elif intake_style == "velocity_stack":
		chassis.add_child(_cyl("VelocityStack", 0.045, 0.12, Vector3(-0.12, 0.40, 0.28), Vector3(deg_to_rad(72.0), 0.0, 0.0), mat_gold))

	var trans_style: String = _slot_style(eq, BikePart.Slot.TRANSMISSION, "stock")
	if is_chain_drive:
		var sp_mat: Material = mat_gold if trans_style == "gold_sprocket" else mat_metal
		chassis.add_child(_cyl("RearSprocket", 0.118, 0.012, Vector3(-0.088, wheel_r_r, rear_z), Vector3(0.0, 0.0, deg_to_rad(90.0)), sp_mat))
		chassis.add_child(_cyl("RearSprocketHub", 0.068, 0.016, Vector3(-0.089, wheel_r_r, rear_z), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_frame))
		chassis.add_child(_box("DriveChainTop", Vector3(0.016, 0.020, 0.56), Vector3(-0.088, wheel_r_r + 0.062, 0.34), sp_mat))
		chassis.add_child(_box("DriveChainBot", Vector3(0.016, 0.020, 0.56), Vector3(-0.088, wheel_r_r - 0.052, 0.34), sp_mat))
	else:
		if trans_style == "cut_cvt":
			chassis.add_child(_box("CutCVTCover", Vector3(0.09, 0.13, 0.34), Vector3(-0.14, 0.27, 0.48), mat_carbon))
			chassis.add_child(_cyl("ExposedVariator", 0.075, 0.04, Vector3(-0.18, 0.28, 0.36), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_gold))
		else:
			_add_loft(chassis, "StockCVTCase", [
				{"z": 0.26, "y": 0.28, "rx": 0.055, "ry": 0.08, "squash_bot": 0.9},
				{"z": 0.48, "y": 0.28, "rx": 0.058, "ry": 0.085, "squash_bot": 0.9},
				{"z": 0.68, "y": 0.30, "rx": 0.048, "ry": 0.065, "squash_bot": 0.9},
			], mat_matte)

	# =========================================================================
	# 4. REAR MONOSHOCK / TWIN SHOCKS
	# =========================================================================
	var susp_style: String = _slot_style(eq, BikePart.Slot.SUSPENSION, "stock")
	var fork_mat: Material = mat_gold if (susp_style == "pro_gold" or is_motocross or is_sport_gp) else (mat_titanium if susp_style == "drag_low" else mat_metal)
	var shock_mat: Material = mat_gold if susp_style == "pro_gold" else mat_red_anodized
	var shock_x: float = 0.0 if is_chain_drive else -0.13
	var shock_z: float = 0.36 if is_chain_drive else 0.52
	chassis.add_child(_cyl("RearShockDamper", 0.018, 0.30, Vector3(shock_x, 0.44, shock_z), Vector3(deg_to_rad(24.0), 0.0, 0.0), mat_chrome))
	chassis.add_child(_cyl("RearShockSpring", 0.032, 0.20, Vector3(shock_x, 0.44, shock_z), Vector3(deg_to_rad(24.0), 0.0, 0.0), shock_mat))
	if susp_style == "pro_gold":
		chassis.add_child(_cyl("PiggybackReservoir", 0.021, 0.13, Vector3(shock_x - 0.046, 0.49, shock_z - 0.02), Vector3(deg_to_rad(24.0), 0.0, 0.0), mat_gold))

	# =========================================================================
	# 5. SCULPTED LOFTED BODYWORK, FAIRINGS & LIVERY
	# =========================================================================
	var fc_style: String = _slot_style(eq, BikePart.Slot.FRONT_COVER, "")
	if fc_style != "":
		var fc_mat: Material = mat_carbon if fc_style == "aero_vented" else mat_primary
		if is_sport_gp:
			_add_loft(chassis, "GPFrontNose", [
				{"z": -0.66, "y": 0.64, "rx": 0.055, "ry": 0.045, "squash_bot": 0.75},
				{"z": -0.52, "y": 0.68, "rx": 0.16, "ry": 0.14, "squash_bot": 0.75},
				{"z": -0.34, "y": 0.71, "rx": 0.19, "ry": 0.16, "squash_bot": 0.8},
				{"z": -0.22, "y": 0.67, "rx": 0.17, "ry": 0.13, "squash_bot": 0.8},
			], fc_mat)
			_add_loft(chassis, "GPWindscreen", [
				{"z": -0.52, "y": 0.80, "rx": 0.10, "ry": 0.025, "squash_bot": 0.4},
				{"z": -0.38, "y": 0.90, "rx": 0.13, "ry": 0.035, "squash_bot": 0.4},
				{"z": -0.26, "y": 0.93, "rx": 0.14, "ry": 0.02, "squash_bot": 0.4},
			], mat_visor)
			# MotoGP Aero Front Winglets
			for side in [-1.0, 1.0]:
				var wing := _box("GPAeroWing_%.0f" % side, Vector3(0.11, 0.014, 0.095), Vector3(side * 0.19, 0.65, -0.49), mat_carbon)
				wing.rotation = Vector3(deg_to_rad(-8.0), side * deg_to_rad(-16.0), side * deg_to_rad(-10.0))
				chassis.add_child(wing)
		elif is_motocross:
			_add_loft(chassis, "MXNumberShield", [
				{"z": -0.56, "y": 0.86, "rx": 0.09, "ry": 0.10, "squash_bot": 0.9},
				{"z": -0.48, "y": 0.91, "rx": 0.12, "ry": 0.11, "squash_bot": 0.9},
			], fc_mat)
			_add_loft(chassis, "MXShrouds", [
				{"z": -0.40, "y": 0.74, "rx": 0.18, "ry": 0.11, "squash_bot": 0.8},
				{"z": -0.22, "y": 0.77, "rx": 0.19, "ry": 0.10, "squash_bot": 0.8},
				{"z": -0.08, "y": 0.75, "rx": 0.14, "ry": 0.06, "squash_bot": 0.8},
			], mat_accent if livery_style == GarageManager.LiveryStyle.TWO_TONE else fc_mat)
		else:
			var w_apron: float = 0.13 if is_underbone else (0.21 if is_sport_scoot else 0.18)
			_add_loft(chassis, "FrontSculptedApron", [
				{"z": -0.56, "y": 0.48, "rx": w_apron * 0.52, "ry": 0.12, "squash_bot": 0.85},
				{"z": -0.42, "y": 0.58, "rx": w_apron * 0.95, "ry": 0.21, "squash_bot": 0.90},
				{"z": -0.26, "y": 0.62, "rx": w_apron * 0.88, "ry": 0.18, "squash_bot": 0.90},
			], fc_mat)
		if livery_style == GarageManager.LiveryStyle.RACING_STRIPE or livery_style == GarageManager.LiveryStyle.TWO_TONE:
			_add_loft(chassis, "FrontLiveryAccent", [
				{"z": -0.57, "y": 0.56 if not is_sport_gp else 0.65, "rx": 0.042, "ry": 0.05, "squash_bot": 0.8},
				{"z": -0.34, "y": 0.64 if not is_sport_gp else 0.72, "rx": 0.052, "ry": 0.06, "squash_bot": 0.8},
			], mat_accent)

	var sf_style: String = _slot_style(eq, BikePart.Slot.SIDE_FAIRINGS, "")
	if sf_style != "":
		var sf_mat: Material = mat_accent if livery_style == GarageManager.LiveryStyle.TWO_TONE else mat_primary
		if is_sport_gp:
			_add_loft(chassis, "GPLowerBelly", [
				{"z": -0.44, "y": 0.42, "rx": 0.13, "ry": 0.15, "squash_bot": 0.75},
				{"z": -0.14, "y": 0.40, "rx": 0.17, "ry": 0.17, "squash_bot": 0.75},
				{"z": 0.16, "y": 0.38, "rx": 0.12, "ry": 0.10, "squash_bot": 0.8},
			], mat_accent)
		if not is_motocross:
			var side_rx: float = 0.13 if is_underbone else (0.19 if is_sport_scoot else 0.17)
			var side_ry: float = 0.09 if sf_style == "trimmed" else (0.13 if is_underbone else 0.15)
			var sy: float = 0.56 if is_underbone else (0.64 if is_sport_gp else 0.50)
			_add_loft(chassis, "SculptedSideBody", [
				{"z": 0.02, "y": sy - 0.02, "rx": side_rx * 0.78, "ry": side_ry * 0.78, "squash_bot": 0.85},
				{"z": 0.28, "y": sy, "rx": side_rx, "ry": side_ry, "squash_bot": 0.85},
				{"z": 0.56, "y": sy + 0.03, "rx": side_rx * 0.82, "ry": side_ry * 0.72, "squash_bot": 0.85},
				{"z": 0.72, "y": sy + 0.07, "rx": side_rx * 0.45, "ry": side_ry * 0.42, "squash_bot": 0.9},
			], sf_mat)
		else:
			_add_loft(chassis, "MXSidePanels", [
				{"z": 0.12, "y": 0.70, "rx": 0.12, "ry": 0.07, "squash_bot": 0.8},
				{"z": 0.42, "y": 0.73, "rx": 0.13, "ry": 0.08, "squash_bot": 0.8},
				{"z": 0.68, "y": 0.76, "rx": 0.09, "ry": 0.04, "squash_bot": 0.8},
			], sf_mat)

		if livery_style == GarageManager.LiveryStyle.DRAG_NUMBER:
			var plate_mat := ProceduralPBR.make_automotive_paint(Color(0.95, 0.96, 0.98), 0.15, 0.30)
			chassis.add_child(_cyl("NumberPlateL", 0.085, 0.015, Vector3(-0.15, 0.60, 0.38), Vector3(0.0, 0.0, deg_to_rad(90.0)), plate_mat))
			chassis.add_child(_cyl("NumberPlateR", 0.085, 0.015, Vector3(0.15, 0.60, 0.38), Vector3(0.0, 0.0, deg_to_rad(90.0)), plate_mat))

	var tc_style: String = _slot_style(eq, BikePart.Slot.TAIL_COVER, "")
	if tc_style != "":
		var tail_end_z: float = 0.68 if tc_style == "drag_cut" else 0.84
		_add_loft(chassis, "SculptedTailCowl", [
			{"z": 0.42, "y": 0.74 if is_motocross else 0.66, "rx": 0.12, "ry": 0.06, "squash_bot": 0.8},
			{"z": tail_end_z, "y": 0.82 if is_motocross else 0.73, "rx": 0.075, "ry": 0.032, "squash_bot": 0.8},
		], mat_primary)
		if tc_style != "drag_cut" and not is_motocross:
			# Tail-tidy license plate bracket & LED blinkers
			var bracket := _box("TailTidyBracket", Vector3(0.06, 0.09, 0.015), Vector3(0.0, 0.62, 0.83), mat_frame)
			bracket.rotation.x = deg_to_rad(-34.0)
			chassis.add_child(bracket)
			var plate := _box("LicensePlate", Vector3(0.15, 0.085, 0.008), Vector3(0.0, 0.58, 0.86), mat_metal)
			plate.rotation.x = deg_to_rad(-34.0)
			chassis.add_child(plate)
			chassis.add_child(_box("BlinkerRearL", Vector3(0.035, 0.014, 0.018), Vector3(-0.095, 0.66, 0.80), mat_amber))
			chassis.add_child(_box("BlinkerRearR", Vector3(0.035, 0.014, 0.018), Vector3(0.095, 0.66, 0.80), mat_amber))

	# =========================================================================
	# 6. SCULPTED SEAT
	# =========================================================================
	var seat_style: String = _slot_style(eq, BikePart.Slot.SEAT, "stock")
	var rider_seat_pos: Vector3
	if is_motocross:
		_add_loft(chassis, "MXGripperSeat", [
			{"z": -0.02, "y": 0.82, "rx": 0.095, "ry": 0.04, "squash_bot": 0.6},
			{"z": 0.28, "y": 0.80, "rx": 0.115, "ry": 0.045, "squash_bot": 0.6},
			{"z": 0.56, "y": 0.82, "rx": 0.09, "ry": 0.035, "squash_bot": 0.6},
		], mat_seat)
		rider_seat_pos = Vector3(0.0, 0.84, 0.24)
	elif seat_style == "flat_drag":
		_add_loft(chassis, "FlatDragSeat", [
			{"z": 0.04, "y": 0.67, "rx": 0.105, "ry": 0.032, "squash_bot": 0.6},
			{"z": 0.60, "y": 0.69, "rx": 0.10, "ry": 0.032, "squash_bot": 0.6},
		], mat_seat)
		rider_seat_pos = Vector3(0.0, 0.70, 0.26)
	else:
		_add_loft(chassis, "SculptedSeat", [
			{"z": 0.02, "y": 0.69, "rx": 0.12, "ry": 0.045, "squash_bot": 0.6},
			{"z": 0.26, "y": 0.68, "rx": 0.14, "ry": 0.050, "squash_bot": 0.6},
			{"z": 0.42, "y": 0.74, "rx": 0.13, "ry": 0.055, "squash_bot": 0.6},
			{"z": 0.64, "y": 0.76, "rx": 0.105, "ry": 0.045, "squash_bot": 0.6},
		], mat_seat)
		rider_seat_pos = Vector3(0.0, 0.73, 0.26) if (is_sport_gp or is_underbone) else Vector3(0.0, 0.73, 0.28)

	# =========================================================================
	# 7. LIGHTS (Recessed Bezels, Dual LED Projectors, DRLs & Tail Blade)
	# =========================================================================
	var light_style: String = _slot_style(eq, BikePart.Slot.LIGHTS, "")
	if light_style != "":
		var hz: float = -0.62 if is_sport_gp else -0.52
		var hy: float = 0.65 if is_sport_gp else 0.58
		if light_style == "projector" or is_sport_gp:
			# Matte recessed projector bezels + bright LED optics + sharp DRL brows
			chassis.add_child(_cyl("HeadlightBezelL", 0.046, 0.048, Vector3(-0.072, hy, hz + 0.008), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_bore))
			chassis.add_child(_cyl("HeadlightBezelR", 0.046, 0.048, Vector3(0.072, hy, hz + 0.008), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_bore))
			chassis.add_child(_cyl("ProjectorL", 0.032, 0.052, Vector3(-0.072, hy, hz - 0.002), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_headlight))
			chassis.add_child(_cyl("ProjectorR", 0.032, 0.052, Vector3(0.072, hy, hz - 0.002), Vector3(deg_to_rad(78.0), 0.0, 0.0), mat_headlight))
			var brow_l := _box("DRLBrowL", Vector3(0.09, 0.012, 0.025), Vector3(-0.08, hy + 0.045, hz + 0.02), mat_headlight)
			brow_l.rotation.z = deg_to_rad(-16.0)
			chassis.add_child(brow_l)
			var brow_r := _box("DRLBrowR", Vector3(0.09, 0.012, 0.025), Vector3(0.08, hy + 0.045, hz + 0.02), mat_headlight)
			brow_r.rotation.z = deg_to_rad(16.0)
			chassis.add_child(brow_r)
		else:
			chassis.add_child(_box("HeadlightHousing", Vector3(0.19, 0.058, 0.05), Vector3(0.0, hy, hz + 0.01), mat_bore))
			chassis.add_child(_cyl("DRLBar", 0.024, 0.16, Vector3(0.0, hy, hz - 0.005), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_headlight))
		chassis.add_child(_box("TaillightBezel", Vector3(0.16, 0.042, 0.045), Vector3(0.0, 0.74 if is_sport_gp else 0.67, 0.75), mat_bore))
		chassis.add_child(_cyl("TaillightBlade", 0.018, 0.14, Vector3(0.0, 0.74 if is_sport_gp else 0.67, 0.765), Vector3(0.0, 0.0, deg_to_rad(90.0)), taillight_mat))

	# =========================================================================
	# 8. CURVED SWEPT EXHAUST HEADER & HOLLOWED MUFFLER CAN
	# =========================================================================
	var exh_style: String = _slot_style(eq, BikePart.Slot.EXHAUST, "")
	if exh_style != "":
		var hdr_mat: Material = mat_titanium if (exh_style == "titanium_gp" or exh_style == "megaphone") else mat_metal
		var hdr_pts: Array[Vector3] = [
			Vector3(0.04, eng_pos.y + 0.04, eng_pos.z - 0.16),
			Vector3(0.11, eng_pos.y - 0.10, eng_pos.z - 0.18),
			Vector3(0.14, 0.18, eng_pos.z + 0.08),
			Vector3(0.15, 0.21, 0.36),
			Vector3(0.17, 0.28, 0.48),
		]
		_add_tube(chassis, "SweptExhaustHeader", hdr_pts, 0.020, 0.024, hdr_mat)

		match exh_style:
			"stock":
				chassis.add_child(_cyl("StockMuffler", 0.052, 0.38, Vector3(0.175, 0.33, 0.62), Vector3(deg_to_rad(74.0), 0.0, 0.0), mat_matte))
				chassis.add_child(_cyl("StockHeatShield", 0.055, 0.22, Vector3(0.182, 0.33, 0.60), Vector3(deg_to_rad(74.0), 0.0, 0.0), mat_metal))
				chassis.add_child(_cyl("StockEndCap", 0.046, 0.04, Vector3(0.175, 0.39, 0.80), Vector3(deg_to_rad(74.0), 0.0, 0.0), mat_metal))
				chassis.add_child(_cyl("StockBore", 0.024, 0.02, Vector3(0.175, 0.40, 0.818), Vector3(deg_to_rad(74.0), 0.0, 0.0), mat_bore))
			"open_pipe":
				chassis.add_child(_cyl("OpenPipeCan", 0.046, 0.40, Vector3(0.175, 0.35, 0.64), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_chrome))
				chassis.add_child(_cyl("OpenPipeClamp", 0.050, 0.032, Vector3(0.175, 0.35, 0.64), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_carbon))
				chassis.add_child(_cyl("OpenPipeTip", 0.032, 0.09, Vector3(0.175, 0.42, 0.83), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_titanium))
				chassis.add_child(_cyl("OpenPipeBore", 0.026, 0.02, Vector3(0.175, 0.435, 0.87), Vector3(deg_to_rad(70.0), 0.0, 0.0), mat_bore))
			"megaphone":
				var mega := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.068
				cone.bottom_radius = 0.026
				cone.height = 0.46
				cone.radial_segments = 20
				mega.mesh = cone
				mega.position = Vector3(0.18, 0.36, 0.64)
				mega.rotation = Vector3(deg_to_rad(68.0), 0.0, 0.0)
				mega.material_override = mat_titanium
				chassis.add_child(mega)
				chassis.add_child(_cyl("MegaBore", 0.052, 0.02, Vector3(0.18, 0.445, 0.85), Vector3(deg_to_rad(68.0), 0.0, 0.0), mat_bore))
			"titanium_gp":
				chassis.add_child(_cyl("ShortyGPCan", 0.046, 0.28, Vector3(0.175, 0.35, 0.60), Vector3(deg_to_rad(66.0), 0.0, 0.0), mat_titanium))
				chassis.add_child(_cyl("ShortyGPBand", 0.049, 0.030, Vector3(0.175, 0.34, 0.58), Vector3(deg_to_rad(66.0), 0.0, 0.0), mat_carbon))
				chassis.add_child(_cyl("ShortyGPEnd", 0.048, 0.06, Vector3(0.175, 0.41, 0.73), Vector3(deg_to_rad(66.0), 0.0, 0.0), mat_carbon))
				chassis.add_child(_cyl("ShortyGPBore", 0.032, 0.02, Vector3(0.175, 0.422, 0.758), Vector3(deg_to_rad(66.0), 0.0, 0.0), mat_bore))

	# =========================================================================
	# 9. ACCESSORIES
	# =========================================================================
	var acc_style: String = _slot_style(eq, BikePart.Slot.ACCESSORIES, "")
	if acc_style == "sliders":
		chassis.add_child(_cyl("SliderL", 0.026, 0.10, Vector3(-0.22, 0.34, 0.06), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_red_anodized))
		chassis.add_child(_cyl("SliderR", 0.026, 0.10, Vector3(0.22, 0.34, 0.06), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_red_anodized))
	elif acc_style == "drag_bar":
		_add_tube(chassis, "WheelieGrabBar", [Vector3(-0.08, 0.68, 0.62), Vector3(-0.07, 0.72, 0.84), Vector3(0.07, 0.72, 0.84), Vector3(0.08, 0.68, 0.62)], 0.014, 0.014, mat_titanium)

	# =========================================================================
	# 10. FRONT STEERING FORK, TRIPLE CLAMPS, TFT DASH, LEVERS & BRAKE HOSE
	# =========================================================================
	front_fork_pivot = Node3D.new()
	front_fork_pivot.name = "FrontForkPivot"
	front_fork_pivot.position = Vector3(0.0, 0.76 if is_motocross else 0.58, -0.46 if is_motocross else -0.42)
	add_child(front_fork_pivot)

	var fork_raked := Node3D.new()
	var fork_len: float = 0.70 if is_motocross else (0.44 if susp_style == "drag_low" else 0.54)
	fork_raked.rotation.x = deg_to_rad(-27.0 if is_motocross else -23.0)
	front_fork_pivot.add_child(fork_raked)

	# Upper & lower triple clamps + machined pinch bolts + fork axle lugs
	fork_raked.add_child(_box("UpperTriple", Vector3(0.22, 0.026, 0.078), Vector3(0.0, 0.08, 0.0), mat_frame))
	fork_raked.add_child(_box("LowerTriple", Vector3(0.22, 0.030, 0.082), Vector3(0.0, -0.06, 0.0), mat_frame))
	fork_raked.add_child(_cyl("StemNut", 0.016, 0.022, Vector3(0.0, 0.10, 0.0), Vector3.ZERO, mat_gold if susp_style == "pro_gold" else mat_chrome))
	fork_raked.add_child(_cyl("ForkUpperL", 0.026 if (susp_style == "pro_gold" or is_motocross or is_sport_gp) else 0.021, fork_len * 0.62, Vector3(-0.085, -0.10, 0.0), Vector3.ZERO, fork_mat))
	fork_raked.add_child(_cyl("ForkUpperR", 0.026 if (susp_style == "pro_gold" or is_motocross or is_sport_gp) else 0.021, fork_len * 0.62, Vector3(0.085, -0.10, 0.0), Vector3.ZERO, fork_mat))
	fork_raked.add_child(_cyl("ForkSliderL", 0.018, fork_len * 0.56, Vector3(-0.085, -0.34, 0.0), Vector3.ZERO, mat_chrome))
	fork_raked.add_child(_cyl("ForkSliderR", 0.018, fork_len * 0.56, Vector3(0.085, -0.34, 0.0), Vector3.ZERO, mat_chrome))
	fork_raked.add_child(_box("ForkAxleLugL", Vector3(0.036, 0.055, 0.048), Vector3(-0.085, -fork_len * 0.62 - 0.14, 0.0), mat_frame))
	fork_raked.add_child(_box("ForkAxleLugR", Vector3(0.036, 0.055, 0.048), Vector3(0.085, -fork_len * 0.62 - 0.14, 0.0), mat_frame))

	if fc_style != "":
		if is_motocross:
			_add_loft(fork_raked, "MXHighFender", [
				{"z": -0.34, "y": -0.04, "rx": 0.055, "ry": 0.015, "squash_bot": 0.4},
				{"z": -0.16, "y": -0.02, "rx": 0.075, "ry": 0.020, "squash_bot": 0.4},
				{"z": 0.02, "y": -0.04, "rx": 0.075, "ry": 0.018, "squash_bot": 0.4},
			], mat_primary)
		else:
			_add_loft(fork_raked, "SculptedFrontFender", [
				{"z": -0.22, "y": -0.27, "rx": 0.055, "ry": 0.018, "squash_bot": 0.4},
				{"z": -0.04, "y": -0.22, "rx": 0.078, "ry": 0.022, "squash_bot": 0.4},
				{"z": 0.12, "y": -0.26, "rx": 0.072, "ry": 0.018, "squash_bot": 0.4},
			], mat_primary)

	# Curved Swept Handlebars, Grips, Hand Levers, Master Cylinder & TFT Dash
	var bar_style: String = _slot_style(eq, BikePart.Slot.HANDLEBARS, "stock")
	var bar_y: float = 0.25 if (bar_style == "clipon" or is_sport_gp) else (0.28 if is_motocross else 0.35)
	var bar_half: float = 0.25 if (bar_style == "clipon" or is_sport_gp) else (0.38 if is_motocross else 0.31)
	var bar_mat: Material = mat_metal if bar_style == "stock" else mat_gold
	_add_tube(front_fork_pivot, "SweptHandlebar", [
		Vector3(-bar_half, bar_y - 0.03, 0.09),
		Vector3(-bar_half * 0.45, bar_y, 0.03),
		Vector3(0.0, bar_y, 0.02),
		Vector3(bar_half * 0.45, bar_y, 0.03),
		Vector3(bar_half, bar_y - 0.03, 0.09),
	], 0.014, 0.014, bar_mat)

	front_fork_pivot.add_child(_cyl("GripL", 0.019, 0.11, Vector3(-bar_half * 0.85, bar_y - 0.022, 0.075), Vector3(0.0, deg_to_rad(-16.0), deg_to_rad(90.0)), mat_matte))
	front_fork_pivot.add_child(_cyl("GripR", 0.019, 0.11, Vector3(bar_half * 0.85, bar_y - 0.022, 0.075), Vector3(0.0, deg_to_rad(16.0), deg_to_rad(90.0)), mat_matte))
	front_fork_pivot.add_child(_cyl("BarEndL", 0.017, 0.024, Vector3(-bar_half - 0.008, bar_y - 0.031, 0.092), Vector3(0.0, deg_to_rad(-16.0), deg_to_rad(90.0)), mat_red_anodized))
	front_fork_pivot.add_child(_cyl("BarEndR", 0.017, 0.024, Vector3(bar_half + 0.008, bar_y - 0.031, 0.092), Vector3(0.0, deg_to_rad(16.0), deg_to_rad(90.0)), mat_red_anodized))

	# Front Brake & Clutch Levers + Master Cylinder Reservoir + Braided Brake Hose
	var lever_l := _box("ClutchLever", Vector3(0.115, 0.010, 0.018), Vector3(-bar_half * 0.76, bar_y - 0.018, 0.022), mat_chrome)
	lever_l.rotation.y = deg_to_rad(-12.0)
	front_fork_pivot.add_child(lever_l)
	var lever_r := _box("FrontBrakeLever", Vector3(0.115, 0.010, 0.018), Vector3(bar_half * 0.76, bar_y - 0.018, 0.022), mat_chrome)
	lever_r.rotation.y = deg_to_rad(12.0)
	front_fork_pivot.add_child(lever_r)
	front_fork_pivot.add_child(_cyl("BrakeFluidCup", 0.016, 0.030, Vector3(bar_half * 0.56, bar_y + 0.024, 0.025), Vector3.ZERO, mat_metal))
	_add_tube(front_fork_pivot, "BraidedBrakeHose", [
		Vector3(bar_half * 0.54, bar_y - 0.01, 0.01),
		Vector3(0.095, 0.05, -0.07),
		Vector3(0.088, -0.18, -0.15),
		Vector3(0.072, -0.34, -0.22),
	], 0.0055, 0.0055, mat_titanium)

	# Backlit TFT Digital Instrument Cluster (visible in cockpit & 1st person view!)
	var dash_bezel := _box("TFTDashBezel", Vector3(0.125, 0.068, 0.022), Vector3(0.0, bar_y + 0.045, -0.045), mat_matte)
	dash_bezel.rotation.x = deg_to_rad(-34.0)
	front_fork_pivot.add_child(dash_bezel)
	var dash_screen := _box("TFTDashScreen", Vector3(0.106, 0.050, 0.008), Vector3(0.0, bar_y + 0.045, -0.035), mat_tft)
	dash_screen.rotation.x = deg_to_rad(-34.0)
	front_fork_pivot.add_child(dash_screen)

	if not is_chain_drive and fc_style != "" and bar_style == "stock":
		_add_loft(front_fork_pivot, "HandlebarCowl", [
			{"z": -0.05, "y": bar_y - 0.01, "rx": 0.12, "ry": 0.055, "squash_bot": 0.8},
			{"z": 0.06, "y": bar_y, "rx": 0.14, "ry": 0.048, "squash_bot": 0.8},
		], mat_matte)

	var mir_style: String = _slot_style(eq, BikePart.Slot.MIRRORS, "")
	if mir_style == "stock":
		_add_tube(front_fork_pivot, "MirrorStemL", [Vector3(-0.16, bar_y, 0.04), Vector3(-0.26, bar_y + 0.10, 0.02)], 0.006, 0.006, mat_frame)
		_add_tube(front_fork_pivot, "MirrorStemR", [Vector3(0.16, bar_y, 0.04), Vector3(0.26, bar_y + 0.10, 0.02)], 0.006, 0.006, mat_frame)
		front_fork_pivot.add_child(_box("MirrorHeadL", Vector3(0.11, 0.065, 0.02), Vector3(-0.27, bar_y + 0.11, 0.02), mat_carbon))
		front_fork_pivot.add_child(_box("MirrorHeadR", Vector3(0.11, 0.065, 0.02), Vector3(0.27, bar_y + 0.11, 0.02), mat_carbon))
	elif mir_style == "bar_end":
		front_fork_pivot.add_child(_cyl("BarEndMirrorL", 0.036, 0.02, Vector3(-bar_half - 0.01, bar_y + 0.02, 0.09), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_carbon))
		front_fork_pivot.add_child(_cyl("BarEndMirrorR", 0.036, 0.02, Vector3(bar_half + 0.01, bar_y + 0.02, 0.09), Vector3(deg_to_rad(90.0), 0.0, 0.0), mat_carbon))

	# =========================================================================
	# 11. REAL PROFILED TORUS WHEELS, Y-SPOKES, FLOATING BRAKE ROTORS & CALIPERS
	# =========================================================================
	var wheel_style: String = _slot_style(eq, BikePart.Slot.WHEELS, "stock")
	var tire_style: String = _slot_style(eq, BikePart.Slot.TIRES, "stock")
	var brake_style: String = _slot_style(eq, BikePart.Slot.BRAKES, "stock")

	var f_width: float = 0.072 if (wheel_style == "drag_spoked" or tire_style == "drag_slick") else 0.10
	var r_width: float = 0.078 if (wheel_style == "drag_spoked" or tire_style == "drag_slick") else (0.135 if tire_style == "semi_slick" else 0.12)

	front_wheel_hub = Node3D.new()
	front_wheel_hub.name = "FrontWheelHub"
	front_wheel_hub.position = Vector3(0.0, wheel_r_f, front_z)
	add_child(front_wheel_hub)
	front_wheel_mesh = _create_wheel("FrontWheel", wheel_r_f, f_width, wheel_style, tire_style, brake_style, mat_rim, mat_chrome, mat_gold, mat_primary, mat_bore)
	front_wheel_hub.add_child(front_wheel_mesh)
	# Non-spinning front brake caliper mounted on hub carrier
	var f_disc_r: float = wheel_r_f * (0.58 if brake_style == "radial_4pot" else 0.46)
	front_wheel_hub.add_child(_box("FrontCaliper", Vector3(0.044, 0.068, 0.052), Vector3(f_width * 0.52, f_disc_r * 0.72, -f_disc_r * 0.35), mat_gold if brake_style == "radial_4pot" else mat_red_anodized))

	rear_wheel_hub = Node3D.new()
	rear_wheel_hub.name = "RearWheelHub"
	rear_wheel_hub.position = Vector3(0.0, wheel_r_r, rear_z)
	add_child(rear_wheel_hub)
	rear_wheel_mesh = _create_wheel("RearWheel", wheel_r_r, r_width, wheel_style, tire_style, brake_style, mat_rim, mat_chrome, mat_gold, mat_primary, mat_bore)
	rear_wheel_hub.add_child(rear_wheel_mesh)
	rear_wheel_hub.add_child(_box("RearCaliper", Vector3(0.036, 0.054, 0.044), Vector3(r_width * 0.50, wheel_r_r * 0.36, -wheel_r_r * 0.15), mat_red_anodized))

	# =========================================================================
	# 12. ARTICULATED 3D RIDER RIG (WHEN RIDING/RACING)
	# =========================================================================
	if show_rider:
		rider_rig = RiderRig.new()
		rider_rig.name = "RiderRig"
		add_child(rider_rig)
		var r_style: String = "motocross" if is_motocross else ("sport_gp" if is_sport_gp else ("underbone" if is_underbone else "scooter"))
		var rider_grip: Vector3 = front_fork_pivot.position + Vector3(bar_half * 0.85, bar_y - 0.022, 0.075)
		var rider_peg: Vector3 = Vector3(0.22, 0.30, 0.12) if is_chain_drive else Vector3(0.18, 0.26, -0.04)
		rider_rig.build_rider(r_style, primary_col, accent_col, rider_seat_pos, rider_peg, rider_grip, front_fork_pivot.position)


func set_brake_light(braking: bool) -> void:
	if taillight_mat:
		taillight_mat.emission_energy_multiplier = 3.8 if braking else 0.85


func set_rider_head_visible(vis: bool) -> void:
	if rider_rig:
		rider_rig.set_head_visible(vis)


func update_rider(speed_kmh: float, lean_deg: float, steer_rad: float, weight_shift: float, delta: float) -> void:
	if rider_rig:
		rider_rig.update_pose(speed_kmh, lean_deg, steer_rad, weight_shift, delta)


func update_visuals(steer_rad: float, front_spin_delta: float, rear_spin_delta: float, front_y_offset: float, rear_y_offset: float) -> void:
	if front_fork_pivot:
		front_fork_pivot.rotation.y = steer_rad
	if front_wheel_hub:
		front_wheel_hub.rotation.y = steer_rad
		front_wheel_hub.position.y = front_y_offset
	if rear_wheel_hub:
		rear_wheel_hub.position.y = rear_y_offset
	if front_wheel_mesh:
		front_wheel_mesh.rotate_x(-front_spin_delta)
	if rear_wheel_mesh:
		rear_wheel_mesh.rotate_x(-rear_spin_delta)


func _create_wheel(
	node_name: String,
	radius: float,
	width: float,
	wheel_style: String,
	tire_style: String,
	brake_style: String,
	mat_rim: Material,
	mat_metal: Material,
	mat_gold: Material,
	mat_pinstripe: Material,
	mat_dark: Material
) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = node_name

	var mat_tire := ProceduralPBR.make_tire_material(tire_style == "knobby")

	# Smooth Torus Tire Carcass with vulcanized rubber normal grain
	var rim_r: float = radius * 0.64
	var torus_tire := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = radius
	tm.inner_radius = rim_r * 0.94
	tm.rings = 32
	tm.ring_segments = 18
	torus_tire.mesh = tm
	torus_tire.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
	torus_tire.scale = Vector3(1.0, width / maxf(0.03, (radius - rim_r * 0.94)), 1.0)
	torus_tire.material_override = mat_tire
	wheel.add_child(torus_tire)

	if tire_style == "knobby":
		for k in range(16):
			var ang: float = float(k) * (TAU / 16.0)
			var lug := _box("Lug_%d" % k, Vector3(width * 0.88, 0.022, 0.026), Vector3(0.0, sin(ang) * (radius - 0.003), cos(ang) * (radius - 0.003)), mat_tire)
			lug.rotation.x = -ang
			wheel.add_child(lug)

	# Metallic Rim Lip + Matching Body-Color Pinstripe Accent + Machined Hub + Axle Nut
	var rim_lip := MeshInstance3D.new()
	var rlm := TorusMesh.new()
	rlm.outer_radius = rim_r * 1.02
	rlm.inner_radius = rim_r * 0.86
	rlm.rings = 28
	rlm.ring_segments = 12
	rim_lip.mesh = rlm
	rim_lip.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
	rim_lip.material_override = mat_rim
	wheel.add_child(rim_lip)

	var pinstripe := MeshInstance3D.new()
	var ptm := TorusMesh.new()
	ptm.outer_radius = rim_r * 0.99
	ptm.inner_radius = rim_r * 0.93
	ptm.rings = 28
	ptm.ring_segments = 8
	pinstripe.mesh = ptm
	pinstripe.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
	pinstripe.scale = Vector3(1.0, 1.4, 1.0)
	pinstripe.material_override = mat_pinstripe
	wheel.add_child(pinstripe)

	wheel.add_child(_cyl("WheelHub", rim_r * 0.28, width * 1.06, Vector3.ZERO, Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal))
	wheel.add_child(_cyl("AxleCapL", rim_r * 0.14, width * 1.16, Vector3.ZERO, Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_gold))

	# Laced Wire Spokes OR Cast/Forged Y-Split Spokes
	if wheel_style == "drag_spoked":
		var wire_count: int = 16
		for s in range(wire_count):
			var ang: float = float(s) * (TAU / float(wire_count))
			var flange_x: float = 0.018 if (s % 2 == 0) else -0.018
			var sp := _cyl("WireSpoke_%d" % s, 0.0038, rim_r * 0.92, Vector3(flange_x * 0.5, sin(ang) * rim_r * 0.48, cos(ang) * rim_r * 0.48), Vector3(-ang + PI * 0.5, 0.0, flange_x * 2.2), mat_metal)
			wheel.add_child(sp)
	else:
		var spoke_pairs: int = 6 if wheel_style == "forged_mags" else 5
		for s in range(spoke_pairs):
			var base_ang: float = float(s) * (TAU / float(spoke_pairs))
			for arm in [-0.14, 0.14]:
				var ang: float = base_ang + arm
				var sp := _cyl("YSpoke_%d_%.2f" % [s, arm], 0.0095, rim_r * 0.90, Vector3(0.0, sin(ang) * rim_r * 0.48, cos(ang) * rim_r * 0.48), Vector3(-ang + PI * 0.5, 0.0, 0.0), mat_rim)
				wheel.add_child(sp)

	# Two-Piece Floating Drilled Brake Rotor (Inner Carrier + Outer Steel Ring + Vent Holes)
	var disc_r: float = radius * (0.58 if brake_style == "radial_4pot" else 0.46)
	var disc_x: float = width * 0.52
	wheel.add_child(_cyl("BrakeDiscOuter", disc_r, 0.008, Vector3(disc_x, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_metal))
	wheel.add_child(_cyl("BrakeCarrier", disc_r * 0.62, 0.010, Vector3(disc_x, 0.0, 0.0), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_gold if brake_style == "radial_4pot" else mat_dark))
	for h in range(10):
		var ha: float = float(h) * (TAU / 10.0)
		wheel.add_child(_cyl("DiscVent_%d" % h, 0.007, 0.010, Vector3(disc_x, sin(ha) * disc_r * 0.80, cos(ha) * disc_r * 0.80), Vector3(0.0, 0.0, deg_to_rad(90.0)), mat_dark))

	return wheel


func _add_loft(parent: Node3D, node_name: String, stations: Array[Dictionary], mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = ProceduralPBR.create_loft_mesh(stations, 22)
	mi.material_override = mat
	parent.add_child(mi)


func _add_tube(parent: Node3D, node_name: String, pts: Array[Vector3], r_start: float, r_end: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = ProceduralPBR.create_tube_mesh(pts, r_start, r_end, 14)
	mi.material_override = mat
	parent.add_child(mi)


func _slot_style(eq: Dictionary, slot: BikePart.Slot, fallback: String) -> String:
	var key: String = str(int(slot))
	if not eq.has(key):
		return fallback
	var p: BikePart = PartsCatalog.get_part(str(eq[key]))
	if p:
		return p.mesh_style
	return fallback


func _std_mat(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = roughness
	return m


func _box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	return mi


func _cyl(node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	return mi
