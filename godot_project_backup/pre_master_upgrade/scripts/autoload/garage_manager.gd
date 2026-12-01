extends Node
## Manages the player's garage collection, workshop part inventory, local Phase 2
## MOTO CASH workshop balance, compatibility-checked part installs/removals,
## body-panel stage stripping, paint/livery customization, and saved tuning presets.

signal garage_changed
signal active_bike_changed(bike_id: String)

const SAVE_PATH: String = "user://moto_life_garage.json"

enum BodyStage { FULL = 0, PARTIAL = 1, STRIPPED = 2 }
enum LiveryStyle { SOLID = 0, RACING_STRIPE = 1, TWO_TONE = 2, DRAG_NUMBER = 3 }

var local_mc_balance: int = 150000 # Phase 2+ offline workshop budget (replaced by Firebase wallet in Phase 6)
var active_bike_id: String = "kalye_125"
var owned_bikes: Array[String] = ["kalye_125", "aero_155", "bullets_150", "mx_250", "gp_150"]
var owned_parts: Array[String] = [] # Shared workshop inventory (compatible parts exchange across bikes!)
var bike_configs: Dictionary = {}   # bike_id -> {equipped: Dictionary, primary_hex, accent_hex, rim_hex, livery, saved_presets: Dictionary}


func _ready() -> void:
	_init_defaults()
	load_garage()


func _init_defaults() -> void:
	owned_parts.clear()
	for p_id in PartsCatalog.parts.keys():
		var part: BikePart = PartsCatalog.parts[p_id]
		if part.is_stock and not owned_parts.has(p_id):
			owned_parts.append(p_id)
	# Ensure MX bike & GP bike have their signature stock tires owned by default
	for default_extra in ["tires_dirt_knobby", "tires_semi_slick"]:
		if not owned_parts.has(default_extra):
			owned_parts.append(default_extra)

	bike_configs.clear()
	for bike_id in PartsCatalog.base_bikes.keys():
		bike_configs[bike_id] = _create_default_config(bike_id)


func _create_default_config(bike_id: String) -> Dictionary:
	var base: Dictionary = PartsCatalog.base_bikes[bike_id]
	var equipped: Dictionary = {}
	for slot_val in BikePart.Slot.values():
		var stock_id: String = PartsCatalog.get_stock_part_for_bike(bike_id, slot_val)
		if stock_id != "":
			equipped[str(slot_val)] = stock_id
	if bike_id == "mx_250":
		equipped[str(int(BikePart.Slot.TIRES))] = "tires_dirt_knobby"
	elif bike_id == "gp_150":
		equipped[str(int(BikePart.Slot.TIRES))] = "tires_semi_slick"

	var def_prim: Color = base["default_color"]
	var def_acc: Color = base["default_accent"]
	var def_rim: Color = base["default_rim"]

	return {
		"equipped": equipped,
		"primary_hex": def_prim.to_html(false),
		"accent_hex": def_acc.to_html(false),
		"rim_hex": def_rim.to_html(false),
		"livery": int(LiveryStyle.SOLID),
		"saved_presets": {
			"Stock Street": {
				"equipped": equipped.duplicate(true),
				"primary_hex": def_prim.to_html(false),
				"accent_hex": def_acc.to_html(false),
				"rim_hex": def_rim.to_html(false),
				"livery": int(LiveryStyle.SOLID),
			}
		},
	}


func get_active_config() -> Dictionary:
	if not bike_configs.has(active_bike_id):
		bike_configs[active_bike_id] = _create_default_config(active_bike_id)
	return bike_configs[active_bike_id]


func get_base_spec(bike_id: String = "") -> MotorcycleSpec:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var base: Dictionary = PartsCatalog.base_bikes.get(target_id, {})
	if base.is_empty():
		return null
	return base["spec"] as MotorcycleSpec


func set_active_bike(bike_id: String) -> void:
	if not owned_bikes.has(bike_id):
		return
	active_bike_id = bike_id
	save_garage()
	active_bike_changed.emit(bike_id)
	garage_changed.emit()


func get_equipped_part_id(slot: BikePart.Slot, bike_id: String = "") -> String:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var cfg: Dictionary = bike_configs.get(target_id, {})
	var eq: Dictionary = cfg.get("equipped", {})
	return str(eq.get(str(int(slot)), ""))


func is_part_owned(part_id: String) -> bool:
	return owned_parts.has(part_id)


func is_part_equipped_on_other_bike(part_id: String) -> String:
	for b_id in bike_configs.keys():
		if b_id == active_bike_id:
			continue
		var eq: Dictionary = bike_configs[b_id].get("equipped", {})
		for s_key in eq.keys():
			if eq[s_key] == part_id:
				return b_id
	return ""


func buy_part(part_id: String) -> Dictionary:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null:
		return {"ok": false, "reason": "Part not found."}
	if is_part_owned(part_id):
		return {"ok": false, "reason": "You already own this component in your workshop."}
	if local_mc_balance < part.price_mc:
		return {"ok": false, "reason": "Insufficient MOTO CASH (need %d MC)." % part.price_mc}

	local_mc_balance -= part.price_mc
	owned_parts.append(part_id)
	save_garage()
	garage_changed.emit()
	return {"ok": true, "reason": ""}


func award_mc(amount: int) -> void:
	if amount <= 0:
		return
	local_mc_balance += amount
	save_garage()
	garage_changed.emit()


func sell_part(part_id: String) -> Dictionary:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null or part.is_stock:
		return {"ok": false, "reason": "Factory stock parts cannot be sold."}
	if not is_part_owned(part_id):
		return {"ok": false, "reason": "Part is not in your workshop inventory."}

	# Unequip from any bike using it first (revert to stock or empty)
	for b_id in bike_configs.keys():
		var eq: Dictionary = bike_configs[b_id]["equipped"]
		var slot_key: String = str(int(part.slot))
		if eq.get(slot_key, "") == part_id:
			var stock_id: String = PartsCatalog.get_stock_part_for_bike(b_id, part.slot)
			if stock_id != "":
				eq[slot_key] = stock_id
			else:
				eq.erase(slot_key)

	owned_parts.erase(part_id)
	var refund: int = int(round(part.price_mc * 0.5))
	local_mc_balance += refund
	save_garage()
	garage_changed.emit()
	return {"ok": true, "refund": refund}


func equip_part(part_id: String) -> Dictionary:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null:
		return {"ok": false, "reason": "Part not found."}
	if not is_part_owned(part_id):
		return {"ok": false, "reason": "Purchase this part first before installing."}

	var base_spec: MotorcycleSpec = get_base_spec(active_bike_id)
	if base_spec == null:
		return {"ok": false, "reason": "Invalid active motorcycle."}

	var compat: Dictionary = part.check_compatibility(active_bike_id, int(base_spec.category))
	if not compat["ok"]:
		return compat

	# If non-stock part is currently bolted onto another bike, transfer it (exchangeable parts!)
	if not part.is_stock:
		var other_bike: String = is_part_equipped_on_other_bike(part_id)
		if other_bike != "":
			var other_eq: Dictionary = bike_configs[other_bike]["equipped"]
			var stock_other: String = PartsCatalog.get_stock_part_for_bike(other_bike, part.slot)
			if stock_other != "":
				other_eq[str(int(part.slot))] = stock_other
			else:
				other_eq.erase(str(int(part.slot)))

	var cfg: Dictionary = get_active_config()
	cfg["equipped"][str(int(part.slot))] = part_id
	save_garage()
	garage_changed.emit()
	return {"ok": true, "reason": ""}


func remove_part(slot: BikePart.Slot) -> Dictionary:
	var eq_id: String = get_equipped_part_id(slot)
	if eq_id == "":
		return {"ok": false, "reason": "This slot is already removed."}
	var part: BikePart = PartsCatalog.get_part(eq_id)
	if part and not part.removable:
		return {"ok": false, "reason": "%s is a structural component and must be replaced rather than removed." % BikePart.get_slot_label(slot)}

	var cfg: Dictionary = get_active_config()
	cfg["equipped"].erase(str(int(slot)))
	save_garage()
	garage_changed.emit()
	return {"ok": true, "reason": ""}


func apply_body_stage(stage: BodyStage) -> void:
	var cfg: Dictionary = get_active_config()
	var eq: Dictionary = cfg["equipped"]
	match stage:
		BodyStage.FULL:
			for s in [BikePart.Slot.FRONT_COVER, BikePart.Slot.SIDE_FAIRINGS, BikePart.Slot.TAIL_COVER, BikePart.Slot.MIRRORS, BikePart.Slot.LIGHTS]:
				if not eq.has(str(int(s))):
					var stock_id: String = PartsCatalog.get_stock_part_for_bike(active_bike_id, s)
					if stock_id != "":
						eq[str(int(s))] = stock_id
		BodyStage.PARTIAL:
			eq.erase(str(int(BikePart.Slot.SIDE_FAIRINGS)))
			eq.erase(str(int(BikePart.Slot.MIRRORS)))
			for s in [BikePart.Slot.FRONT_COVER, BikePart.Slot.TAIL_COVER, BikePart.Slot.LIGHTS]:
				if not eq.has(str(int(s))):
					var stock_id: String = PartsCatalog.get_stock_part_for_bike(active_bike_id, s)
					if stock_id != "":
						eq[str(int(s))] = stock_id
		BodyStage.STRIPPED:
			for s in [BikePart.Slot.FRONT_COVER, BikePart.Slot.SIDE_FAIRINGS, BikePart.Slot.TAIL_COVER, BikePart.Slot.MIRRORS]:
				eq.erase(str(int(s)))
	save_garage()
	garage_changed.emit()


func set_appearance(primary: Color, accent: Color, rim: Color, livery: LiveryStyle) -> void:
	var cfg: Dictionary = get_active_config()
	cfg["primary_hex"] = primary.to_html(false)
	cfg["accent_hex"] = accent.to_html(false)
	cfg["rim_hex"] = rim.to_html(false)
	cfg["livery"] = int(livery)
	save_garage()
	garage_changed.emit()


func save_build_preset(preset_name: String) -> void:
	var clean_name: String = preset_name.strip_edges()
	if clean_name == "":
		return
	var cfg: Dictionary = get_active_config()
	if not cfg.has("saved_presets"):
		cfg["saved_presets"] = {}
	cfg["saved_presets"][clean_name] = {
		"equipped": cfg["equipped"].duplicate(true),
		"primary_hex": cfg["primary_hex"],
		"accent_hex": cfg["accent_hex"],
		"rim_hex": cfg["rim_hex"],
		"livery": cfg["livery"],
	}
	save_garage()
	garage_changed.emit()


func load_build_preset(preset_name: String) -> void:
	var cfg: Dictionary = get_active_config()
	var presets: Dictionary = cfg.get("saved_presets", {})
	if not presets.has(preset_name):
		return
	var p: Dictionary = presets[preset_name]
	cfg["equipped"] = p["equipped"].duplicate(true)
	cfg["primary_hex"] = p["primary_hex"]
	cfg["accent_hex"] = p["accent_hex"]
	cfg["rim_hex"] = p["rim_hex"]
	cfg["livery"] = p["livery"]
	save_garage()
	garage_changed.emit()


func apply_tuning_mode_preset(mode_name: String) -> void:
	# Applies a discipline-specific build setup (Drag, Motocross, Circuit) using owned parts
	# or installs compatible free/owned upgrades and adjusts body configuration.
	var cfg: Dictionary = get_active_config()
	var base: MotorcycleSpec = get_base_spec()
	if base == null:
		return

	var preferred: Array[String] = []
	match mode_name:
		"Drag":
			apply_body_stage(BodyStage.STRIPPED)
			preferred = ["exhaust_megaphone", "exhaust_titanium_gp", "wheels_drag_spoked", "tires_drag_slick", "susp_drag_lowered", "eng_stroker_200", "eng_bore_160", "ecu_race_remapped", "intake_velocity_stack", "trans_cvt_racing", "trans_drag_sprocket", "bars_drag_clipon", "seat_flat_drag", "acc_drag_bar"]
		"Motocross":
			apply_body_stage(BodyStage.PARTIAL)
			preferred = ["tires_dirt_knobby", "susp_pro_reservoir", "exhaust_open_pipe", "eng_bore_160", "intake_cone_pod", "ecu_race_remapped", "acc_sliders"]
		"Circuit":
			apply_body_stage(BodyStage.FULL)
			preferred = ["front_cover_aero", "side_fairing_street", "tail_cover_drag", "exhaust_titanium_gp", "exhaust_open_pipe", "wheels_forged_mags", "tires_semi_slick", "susp_pro_reservoir", "brakes_radial_4pot", "eng_stroker_200", "eng_bore_160", "ecu_race_remapped", "intake_velocity_stack", "trans_cvt_racing", "trans_drag_sprocket", "bars_drag_clipon", "acc_sliders"]

	var applied_slots: Array[int] = []
	for p_id in preferred:
		if not is_part_owned(p_id):
			continue
		var part: BikePart = PartsCatalog.get_part(p_id)
		if part == null or applied_slots.has(int(part.slot)):
			continue
		var compat: Dictionary = part.check_compatibility(active_bike_id, int(base.category))
		if compat["ok"]:
			cfg["equipped"][str(int(part.slot))] = p_id
			applied_slots.append(int(part.slot))

	save_build_preset("%s Setup" % mode_name)
	save_garage()
	garage_changed.emit()


func build_modified_spec(bike_id: String = "") -> MotorcycleSpec:
	var target_id: String = bike_id if bike_id != "" else active_bike_id
	var base: MotorcycleSpec = get_base_spec(target_id)
	if base == null:
		return null
	var modified: MotorcycleSpec = base.duplicate() as MotorcycleSpec
	var cfg: Dictionary = bike_configs.get(target_id, {})
	var eq: Dictionary = cfg.get("equipped", {})

	# Weight & drag reduction for removed removable body panels
	var panel_mass_penalties: Dictionary = {
		int(BikePart.Slot.FRONT_COVER): -1.8,
		int(BikePart.Slot.SIDE_FAIRINGS): -2.4,
		int(BikePart.Slot.TAIL_COVER): -1.5,
		int(BikePart.Slot.MIRRORS): -0.6,
		int(BikePart.Slot.LIGHTS): -0.9,
		int(BikePart.Slot.INTAKE): -0.7,
		int(BikePart.Slot.EXHAUST): -3.2,
	}

	for s_val in BikePart.Slot.values():
		var s_key: String = str(int(s_val))
		if not eq.has(s_key):
			if panel_mass_penalties.has(int(s_val)):
				modified.dry_mass_kg += float(panel_mass_penalties[int(s_val)])
				modified.drag_area_cda += 0.008 # Naked frame slight aero turbulence
			continue

		var part: BikePart = PartsCatalog.get_part(str(eq[s_key]))
		if part == null:
			continue
		modified.dry_mass_kg += part.mass_delta_kg
		modified.displacement_cc += part.displacement_delta_cc
		modified.peak_torque_nm += part.torque_delta_nm
		modified.max_rpm += part.max_rpm_delta
		modified.peak_torque_rpm += part.max_rpm_delta * 0.45
		modified.cvt_min_ratio = clampf(modified.cvt_min_ratio + part.cvt_min_ratio_delta, 0.62, 1.2)
		modified.final_drive_ratio = maxf(2.2, modified.final_drive_ratio + part.final_drive_delta)
		modified.tire_longitudinal_grip += part.grip_delta
		modified.tire_lateral_grip += part.grip_delta * 0.9
		modified.front_brake_max_torque_nm += part.brake_torque_delta_nm
		modified.rear_brake_max_torque_nm += part.brake_torque_delta_nm * 0.45
		modified.front_spring_stiffness += part.suspension_stiffness_delta
		modified.rear_spring_stiffness += part.suspension_stiffness_delta * 1.15
		modified.drag_area_cda = maxf(0.28, modified.drag_area_cda + part.drag_cda_delta)
		modified.max_lean_angle_deg = clampf(modified.max_lean_angle_deg + part.max_lean_delta_deg, 32.0, 58.0)

	modified.dry_mass_kg = maxf(68.0, modified.dry_mass_kg)
	return modified


func get_active_exhaust_profile() -> int:
	var cfg: Dictionary = get_active_config()
	var eq: Dictionary = cfg.get("equipped", {})
	var exh_id: String = str(eq.get(str(int(BikePart.Slot.EXHAUST)), ""))
	if exh_id == "":
		return 2 # Open header sound when muffler removed
	var part: BikePart = PartsCatalog.get_part(exh_id)
	if part and part.exhaust_profile >= 0:
		return part.exhaust_profile
	return 0


func save_garage() -> void:
	var payload := {
		"local_mc_balance": local_mc_balance,
		"active_bike_id": active_bike_id,
		"owned_bikes": owned_bikes,
		"owned_parts": owned_parts,
		"bike_configs": bike_configs,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_garage() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	local_mc_balance = int(data.get("local_mc_balance", local_mc_balance))
	active_bike_id = str(data.get("active_bike_id", active_bike_id))
	if data.has("owned_parts") and typeof(data["owned_parts"]) == TYPE_ARRAY:
		var loaded_parts: Array[String] = []
		for item in data["owned_parts"]:
			loaded_parts.append(str(item))
		for p_id in PartsCatalog.parts.keys():
			if PartsCatalog.parts[p_id].is_stock and not loaded_parts.has(p_id):
				loaded_parts.append(p_id)
		for extra_p in ["tires_dirt_knobby", "tires_semi_slick"]:
			if not loaded_parts.has(extra_p):
				loaded_parts.append(extra_p)
		owned_parts = loaded_parts
	if data.has("bike_configs") and typeof(data["bike_configs"]) == TYPE_DICTIONARY:
		for b_id in data["bike_configs"].keys():
			bike_configs[b_id] = data["bike_configs"][b_id]
