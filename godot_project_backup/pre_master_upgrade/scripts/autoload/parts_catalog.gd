extends Node
## Central catalog of motorcycles and modular 3D upgrade/cosmetic parts
## with compatibility rules, MOTO CASH pricing, and physics effects.

var base_bikes: Dictionary = {} # bike_id -> {spec: MotorcycleSpec, price_mc: int, default_color: Color}
var parts: Dictionary = {}      # part_id -> BikePart
var parts_by_slot: Dictionary = {} # BikePart.Slot -> Array[BikePart]


func _ready() -> void:
	_register_bikes()
	_register_parts()


func _register_bikes() -> void:
	var kalye := load("res://resources/bike_specs/kalye_125_spec.tres") as MotorcycleSpec
	var aero := load("res://resources/bike_specs/aero_155_spec.tres") as MotorcycleSpec
	var bullets := load("res://resources/bike_specs/bullets_150_spec.tres") as MotorcycleSpec
	var mx := load("res://resources/bike_specs/mx_250_spec.tres") as MotorcycleSpec
	var gp := load("res://resources/bike_specs/gp_150_spec.tres") as MotorcycleSpec

	base_bikes["kalye_125"] = {
		"spec": kalye,
		"price_mc": 25000,
		"default_color": Color(0.86, 0.14, 0.14),
		"default_accent": Color(0.11, 0.12, 0.15),
		"default_rim": Color(0.75, 0.77, 0.80),
	}
	base_bikes["aero_155"] = {
		"spec": aero,
		"price_mc": 62000,
		"default_color": Color(0.11, 0.38, 0.86),
		"default_accent": Color(0.95, 0.72, 0.12),
		"default_rim": Color(0.88, 0.65, 0.12),
	}
	base_bikes["bullets_150"] = {
		"spec": bullets,
		"price_mc": 65000,
		"default_color": Color(0.12, 0.13, 0.16),
		"default_accent": Color(0.92, 0.34, 0.08),
		"default_rim": Color(0.85, 0.86, 0.88),
	}
	base_bikes["mx_250"] = {
		"spec": mx,
		"price_mc": 88000,
		"default_color": Color(0.94, 0.42, 0.08),
		"default_accent": Color(0.96, 0.96, 0.98),
		"default_rim": Color(0.14, 0.15, 0.17),
	}
	base_bikes["gp_150"] = {
		"spec": gp,
		"price_mc": 95000,
		"default_color": Color(0.08, 0.48, 0.88),
		"default_accent": Color(0.95, 0.22, 0.16),
		"default_rim": Color(0.92, 0.72, 0.14),
	}


func _register_parts() -> void:
	var scoot_cats: Array[int] = [MotorcycleSpec.Category.AUTOMATIC_SCOOTER, MotorcycleSpec.Category.MAXI_SCOOTER]
	var underbone_cats: Array[int] = [MotorcycleSpec.Category.UNDERBONE, MotorcycleSpec.Category.SPORT_SMALL, MotorcycleSpec.Category.MOTOCROSS]
	var all_cats: Array[int] = []

	# --- BODY PANELS (Removable in stages: Full / Partial / Stripped) ---
	_add_part("front_cover_stock", "Factory Front Apron", BikePart.Slot.FRONT_COVER, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Original molded front fairing cover.")
	_add_part("front_cover_aero", "Carbon Vented Front Shield", BikePart.Slot.FRONT_COVER, 4200, false, true, "aero_vented",
		all_cats, [], -0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.025, 0.0, -1,
		"Lightweight vented front shield reducing aerodynamic drag and front weight.")

	_add_part("side_fairing_stock", "Factory Side Body Panels", BikePart.Slot.SIDE_FAIRINGS, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Full factory side panels enclosing the tubular frame.")
	_add_part("side_fairing_street", "Trimmed Sunmori Side Cowls", BikePart.Slot.SIDE_FAIRINGS, 3800, false, true, "trimmed",
		all_cats, [], -1.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.01, 0.0, -1,
		"Cut-away street fairings exposing lower engine case and shedding 1.4 kg.")

	_add_part("tail_cover_stock", "Factory Tail Fairing", BikePart.Slot.TAIL_COVER, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard rear tail cowl and grab rail.")
	_add_part("tail_cover_drag", "Shorty Drag Tail Cowl", BikePart.Slot.TAIL_COVER, 3200, false, true, "drag_cut",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.012, 0.0, -1,
		"Bobbed lightweight drag tail exposing rear subframe.")

	# --- EXHAUST SYSTEMS (Alters 3D mesh, weight, power, AND sound profile) ---
	_add_part("exhaust_stock", "Factory Quiet Muffler", BikePart.Slot.EXHAUST, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0,
		"Stock catalytic silencer with quiet street exhaust note.")
	_add_part("exhaust_open_pipe", "Kalye Stainless Open Pipe", BikePart.Slot.EXHAUST, 6800, false, true, "open_pipe",
		all_cats, [], -2.2, 0.0, 0.9, 300.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1,
		"Free-flow stainless header & canister with punchy street exhaust bark.")
	_add_part("exhaust_megaphone", "201M Drag Megaphone Pipe", BikePart.Slot.EXHAUST, 11500, false, true, "megaphone",
		all_cats, [], -2.9, 0.0, 1.6, 650.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2,
		"Stepped straight-through drag megaphone built for high-RPM pull and loud crackle.")
	_add_part("exhaust_titanium_gp", "Titanium Shorty GP Can", BikePart.Slot.EXHAUST, 16500, false, true, "titanium_gp",
		all_cats, [], -3.4, 0.0, 1.9, 750.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.0, 3,
		"Featherweight titanium GP slip-on delivering sharp throttle snap and top-end power.")

	# --- WHEELS / RIMS ---
	_add_part("wheels_stock", "Factory Cast Alloy Wheels", BikePart.Slot.WHEELS, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Durable OEM cast 5-spoke alloy rims.")
	_add_part("wheels_forged_mags", "Forged 6-Spoke Racing Mags", BikePart.Slot.WHEELS, 9500, false, false, "forged_mags",
		all_cats, [], -2.8, 0.0, 0.35, 0.0, 0.0, 0.0, 0.04, 0.0, 0.0, 0.0, 1.5, -1,
		"Lightweight forged aluminum mags reducing unsprung rotational inertia.")
	_add_part("wheels_drag_spoked", "201M Thin Spoked Drag Rims", BikePart.Slot.WHEELS, 12000, false, false, "drag_spoked",
		all_cats, [], -4.2, 0.0, 0.55, 0.0, 0.0, 0.0, -0.04, 0.0, 0.0, -0.015, -2.0, -1,
		"Ultra-narrow wire-spoked drag rims minimizing weight & rolling resistance.")

	# --- TIRES ---
	_add_part("tires_stock", "All-Weather Commuter Tires", BikePart.Slot.TIRES, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Long-wear Philippine street rubber.")
	_add_part("tires_semi_slick", "Diablo Track Semi-Slicks", BikePart.Slot.TIRES, 7200, false, false, "semi_slick",
		all_cats, [], -0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.24, 45.0, 0.0, 0.0, 4.0, -1,
		"Soft-compound cornering rubber for aggressive lean angles and circuit grip.")
	_add_part("tires_drag_slick", "201M Soft Launch Drag Slicks", BikePart.Slot.TIRES, 8400, false, false, "drag_slick",
		all_cats, [], -1.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.30, 0.0, 0.0, -0.01, -3.0, -1,
		"Sticky straight-line launch compound maximizing rear traction off the line.")
	_add_part("tires_dirt_knobby", "Motocross Dual-Sport Knobbies", BikePart.Slot.TIRES, 6400, false, false, "knobby",
		all_cats, [], 0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.14, 0.0, 0.0, 0.02, 1.0, -1,
		"Deep-tread dirt & mud tires ready for rough trails.")

	# --- SUSPENSION ---
	_add_part("susp_stock", "Factory Telescopic + Coil Shock", BikePart.Slot.SUSPENSION, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard commuter suspension damping.")
	_add_part("susp_pro_reservoir", "Gold USD Fork + Piggyback Shock", BikePart.Slot.SUSPENSION, 13500, false, false, "pro_gold",
		all_cats, [], -0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.08, 0.0, 3200.0, 0.0, 2.5, -1,
		"Stiffened inverted forks and gas-charged rear shock preventing mid-corner squat.")
	_add_part("susp_drag_lowered", "Slammed Drag Fork + Rigid Link", BikePart.Slot.SUSPENSION, 9800, false, false, "drag_low",
		all_cats, [], -1.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.05, 0.0, 4600.0, -0.022, -2.0, -1,
		"Lowered drag-spec front end minimizing wheelie lift and aerodynamic drag.")

	# --- ENGINE BLOCK / DISPLACEMENT / PISTONS ---
	_add_part("eng_stock", "Stock Cylinder & Piston", BikePart.Slot.ENGINE_BLOCK, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory reliable daily engine internals.")
	_add_part("eng_bore_160", "Stage 1 Forged Bore-Up Kit (+25cc)", BikePart.Slot.ENGINE_BLOCK, 12500, false, false, "billet_fin",
		all_cats, [], -0.3, 25.0, 2.8, 500.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Ceramic-coated cylinder, high-comp forged piston, and Stage 1 cam.")
	_add_part("eng_stroker_200", "201M Billet Big-Bore + Stroker (+55cc)", BikePart.Slot.ENGINE_BLOCK, 26000, false, false, "stroker_pro",
		all_cats, [], 0.4, 55.0, 6.2, 1100.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Full CNC billet cylinder head, oversized valves, and forged stroker crank.")

	# --- ECU & FUEL INJECTION ---
	_add_part("ecu_stock", "Factory Locked ECU", BikePart.Slot.ECU, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory emissions-tuned ignition & rev limit.")
	_add_part("ecu_race_remapped", "Programmable Racing ECU + Injector", BikePart.Slot.ECU, 9200, false, false, "race_red",
		all_cats, [], -0.1, 0.0, 1.3, 950.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Unlocks higher rev limiter, sharper ignition timing, and high-flow fuel injector.")

	# --- INTAKE / AIR FILTER ---
	_add_part("intake_stock", "Factory Enclosed Airbox", BikePart.Slot.INTAKE, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Quiet paper-element airbox.")
	_add_part("intake_cone_pod", "High-Flow Red Cone Pod Filter", BikePart.Slot.INTAKE, 2800, false, true, "cone_pod",
		all_cats, [], -0.6, 0.0, 0.55, 200.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Exposed mesh cone intake increasing midrange airflow.")
	_add_part("intake_velocity_stack", "CNC Velocity Stack + Big Throttle Body", BikePart.Slot.INTAKE, 5900, false, true, "velocity_stack",
		all_cats, [], -0.8, 0.0, 1.05, 350.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"34mm big throttle body with open aluminum horn for drag builds.")

	# --- TRANSMISSION (Demonstrates real CVT vs Manual compatibility!) ---
	_add_part("trans_cvt_stock", "Stock CVT Pulley & Belt", BikePart.Slot.TRANSMISSION, 0, true, false, "stock",
		scoot_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard scooter CVT variator and clutch.")
	_add_part("trans_cvt_racing", "Racing CVT Pulley + 11g Flyballs", BikePart.Slot.TRANSMISSION, 6500, false, false, "cut_cvt",
		scoot_cats, [], -0.9, 0.0, 0.7, 0.0, -0.09, -0.45, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"CNC-machined variator face & lightweight rollers for harder launch and higher top gear.")
	_add_part("trans_manual_stock", "Stock 6-Speed + 14/43 Sprocket", BikePart.Slot.TRANSMISSION, 0, true, false, "stock",
		underbone_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Factory 6-speed gearbox and standard street sprocket ratio.")
	_add_part("trans_drag_sprocket", "Gold Racing Chain + 15/39 Drag Sprocket", BikePart.Slot.TRANSMISSION, 5400, false, false, "gold_sprocket",
		underbone_cats, [], -1.1, 0.0, 0.4, 0.0, 0.0, -0.24, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Alloy rear sprocket and 428H racing chain extending top speed for 402m–2000m runs.")

	# --- BRAKES ---
	_add_part("brakes_stock", "Factory Disc / Drum Brake Setup", BikePart.Slot.BRAKES, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard hydraulic front caliper.")
	_add_part("brakes_radial_4pot", "260mm Wave Rotor + 4-Pot Radial Caliper", BikePart.Slot.BRAKES, 8200, false, false, "radial_4pot",
		all_cats, [], -0.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 280.0, 0.0, 0.0, 1.5, -1,
		"Oversized floating wave disc with anodized 4-piston caliper for late braking.")

	# --- HANDLEBARS ---
	_add_part("bars_stock", "Factory Street Handlebars", BikePart.Slot.HANDLEBARS, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Comfortable upright street riding bars.")
	_add_part("bars_drag_clipon", "Low Drag Clip-On Handlebars", BikePart.Slot.HANDLEBARS, 3600, false, false, "clipon",
		all_cats, [], -0.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.025, 1.0, -1,
		"Aggressive tucked bar position lowering rider frontal wind area.")

	# --- MIRRORS (Removable!) ---
	_add_part("mirrors_stock", "Factory Dual Rearview Mirrors", BikePart.Slot.MIRRORS, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Standard street-legal dual mirrors.")
	_add_part("mirrors_barend", "CNC Bar-End Mirrors", BikePart.Slot.MIRRORS, 2100, false, true, "bar_end",
		all_cats, [], -0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.0, -1,
		"Low-profile anodized bar-end mirrors.")

	# --- LIGHTS ---
	_add_part("lights_stock", "Factory LED Headlamp + Tail", BikePart.Slot.LIGHTS, 0, true, true, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"OEM lighting assembly.")
	_add_part("lights_projector", "Smoked Dual Projector + Sequential Tail", BikePart.Slot.LIGHTS, 4500, false, true, "projector",
		all_cats, [], -0.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"High-output dual projector beam with smoked track lens.")

	# --- SEAT ---
	_add_part("seat_stock", "Factory Stepped Dual Seat", BikePart.Slot.SEAT, 0, true, false, "stock",
		all_cats, [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1,
		"Cushioned commuter saddle.")
	_add_part("seat_flat_drag", "Slim Flat Drag Saddle", BikePart.Slot.SEAT, 2900, false, false, "flat_drag",
		all_cats, [], -1.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -0.008, 0.0, -1,
		"Ultra-thin grippy drag seat cutting 1.2 kg.")

	# --- ACCESSORIES ---
	_add_part("acc_sliders", "CNC Frame Crash Sliders", BikePart.Slot.ACCESSORIES, 2400, false, true, "sliders",
		all_cats, [], 0.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.5, -1,
		"Billet axle and frame sliders.")
	_add_part("acc_drag_bar", "Rear Wheelie Grab Bar + Number Plate", BikePart.Slot.ACCESSORIES, 3500, false, true, "drag_bar",
		all_cats, [], 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.04, 0.0, 0.0, -0.005, 0.0, -1,
		"Rear titanium-look drag grab rail & front race number plate.")


func _add_part(
	part_id: String,
	display_name: String,
	slot: BikePart.Slot,
	price_mc: int,
	is_stock: bool,
	removable: bool,
	mesh_style: String,
	compat_cats: Array[int],
	compat_bikes: Array[String],
	mass_d: float,
	cc_d: float,
	torque_d: float,
	rpm_d: float,
	cvt_d: float,
	final_d: float,
	grip_d: float,
	brake_d: float,
	susp_d: float,
	cda_d: float,
	lean_d: float,
	exh_profile: int,
	desc: String
) -> void:
	var p := BikePart.new()
	p.part_id = part_id
	p.display_name = display_name
	p.slot = slot
	p.price_mc = price_mc
	p.is_stock = is_stock
	p.removable = removable
	p.mesh_style = mesh_style
	p.compatible_categories = compat_cats.duplicate()
	p.compatible_bike_ids = compat_bikes.duplicate()
	p.mass_delta_kg = mass_d
	p.displacement_delta_cc = cc_d
	p.torque_delta_nm = torque_d
	p.max_rpm_delta = rpm_d
	p.cvt_min_ratio_delta = cvt_d
	p.final_drive_delta = final_d
	p.grip_delta = grip_d
	p.brake_torque_delta_nm = brake_d
	p.suspension_stiffness_delta = susp_d
	p.drag_cda_delta = cda_d
	p.max_lean_delta_deg = lean_d
	p.exhaust_profile = exh_profile
	p.description = desc

	parts[part_id] = p
	if not parts_by_slot.has(slot):
		parts_by_slot[slot] = []
	parts_by_slot[slot].append(p)


func get_part(part_id: String) -> BikePart:
	return parts.get(part_id, null) as BikePart


func get_parts_for_slot(slot: BikePart.Slot) -> Array:
	return parts_by_slot.get(slot, [])


func get_stock_part_for_bike(bike_id: String, slot: BikePart.Slot) -> String:
	var bike_data: Dictionary = base_bikes.get(bike_id, {})
	if bike_data.is_empty():
		return ""
	var spec: MotorcycleSpec = bike_data["spec"]
	for p_var in get_parts_for_slot(slot):
		var p: BikePart = p_var as BikePart
		if p.is_stock:
			var check: Dictionary = p.check_compatibility(bike_id, int(spec.category))
			if check["ok"]:
				return p.part_id
	return ""
