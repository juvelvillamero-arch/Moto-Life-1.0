class_name GarageUI
extends CanvasLayer
## Mobile-friendly interactive 3D motorcycle workshop UI.
## Supports bike switching, 17-slot part-by-part installation/removal/buying/selling,
## compatibility warnings, Full/Partial/Stripped body stages, Paint & Liveries,
## Stock vs Modified specs comparison, Saved Builds & Presets, and launching Test Ride.

@export var workshop_path: NodePath

@onready var bike_option: OptionButton = %BikeOption
@onready var mc_label: Label = %MCBalanceLabel
@onready var drag_race_btn: Button = %DragRaceBtn
@onready var motocross_btn: Button = %MotocrossBtn
@onready var circuit_gp_btn: Button = %CircuitGPBtn
@onready var test_ride_btn: Button = %TestRideBtn
@onready var rev_btn: Button = %RevEngineBtn
@onready var zoom_in_btn: Button = %ZoomInBtn
@onready var zoom_out_btn: Button = %ZoomOutBtn
@onready var reset_cam_btn: Button = %ResetCamBtn

@onready var stage_full_btn: Button = %StageFullBtn
@onready var stage_partial_btn: Button = %StagePartialBtn
@onready var stage_stripped_btn: Button = %StageStrippedBtn

@onready var tab_parts_btn: Button = %TabPartsBtn
@onready var tab_paint_btn: Button = %TabPaintBtn
@onready var tab_presets_btn: Button = %TabPresetsBtn

@onready var slot_scroll_box: HBoxContainer = %SlotButtonsBox
@onready var parts_list_box: VBoxContainer = %PartsListBox
@onready var paint_panel: VBoxContainer = %PaintPanel
@onready var presets_panel: VBoxContainer = %PresetsPanel

@onready var specs_label: RichTextLabel = %SpecsCompareText
@onready var warning_banner: PanelContainer = %WarningBanner
@onready var warning_label: Label = %WarningLabel
@onready var close_warning_btn: Button = %CloseWarningBtn

@onready var confirm_dialog: ConfirmationDialog = %PurchaseConfirmDialog
@onready var preset_name_input: LineEdit = %PresetNameInput
@onready var save_preset_btn: Button = %SavePresetBtn
@onready var preset_drag_btn: Button = %PresetDragBtn
@onready var preset_mx_btn: Button = %PresetMXBtn
@onready var preset_circuit_btn: Button = %PresetCircuitBtn
@onready var saved_presets_box: VBoxContainer = %SavedPresetsBox

@onready var primary_swatch_box: HBoxContainer = %PrimarySwatchBox
@onready var accent_swatch_box: HBoxContainer = %AccentSwatchBox
@onready var rim_swatch_box: HBoxContainer = %RimSwatchBox
@onready var livery_option: OptionButton = %LiveryOption

var _workshop: GarageWorkshop
var _selected_slot: BikePart.Slot = BikePart.Slot.EXHAUST
var _active_tab: int = 0 # 0=Parts, 1=Paint, 2=Presets
var _pending_buy_part_id: String = ""
var _bike_ids: Array[String] = ["kalye_125", "aero_155", "bullets_150", "mx_250", "gp_150"]

const PAINT_COLORS: Array[Color] = [
	Color(0.86, 0.14, 0.14), # Racing Red
	Color(0.11, 0.38, 0.86), # Deep Blue
	Color(0.95, 0.45, 0.08), # Sunset Orange
	Color(0.92, 0.78, 0.12), # Sunburst Yellow
	Color(0.10, 0.65, 0.38), # Emerald
	Color(0.12, 0.13, 0.16), # Matte Graphite
	Color(0.94, 0.95, 0.97), # Pearl White
	Color(0.76, 0.78, 0.82), # Brushed Silver
	Color(0.88, 0.66, 0.16), # Anodized Gold
]


func _ready() -> void:
	_workshop = get_node_or_null(workshop_path) as GarageWorkshop

	bike_option.clear()
	for i in range(_bike_ids.size()):
		var b_id: String = _bike_ids[i]
		var spec: MotorcycleSpec = GarageManager.get_base_spec(b_id)
		bike_option.add_item("%s (%s)" % [spec.display_name, MotorcycleSpec.get_category_label(int(spec.category))], i)
	bike_option.selected = max(0, _bike_ids.find(GarageManager.active_bike_id))
	bike_option.item_selected.connect(func(idx: int) -> void:
		GarageManager.set_active_bike(_bike_ids[idx])
	)

	drag_race_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/drag/drag_strip.tscn")
	)
	motocross_btn.pressed.connect(func() -> void:
		RaceSession.active_mode = RaceSession.RaceMode.MOTOCROSS
		get_tree().change_scene_to_file("res://scenes/racing/race_track.tscn")
	)
	circuit_gp_btn.pressed.connect(func() -> void:
		RaceSession.active_mode = RaceSession.RaceMode.CIRCUIT_GP
		get_tree().change_scene_to_file("res://scenes/racing/race_track.tscn")
	)
	test_ride_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/main.tscn")
	)

	rev_btn.button_down.connect(func() -> void:
		if _workshop: _workshop.set_revving(true)
	)
	rev_btn.button_up.connect(func() -> void:
		if _workshop: _workshop.set_revving(false)
	)
	zoom_in_btn.pressed.connect(func() -> void:
		if _workshop: _workshop.adjust_zoom(-0.25)
	)
	zoom_out_btn.pressed.connect(func() -> void:
		if _workshop: _workshop.adjust_zoom(0.25)
	)
	reset_cam_btn.pressed.connect(func() -> void:
		if _workshop: _workshop.reset_camera_angle()
	)

	stage_full_btn.pressed.connect(func() -> void: GarageManager.apply_body_stage(GarageManager.BodyStage.FULL))
	stage_partial_btn.pressed.connect(func() -> void: GarageManager.apply_body_stage(GarageManager.BodyStage.PARTIAL))
	stage_stripped_btn.pressed.connect(func() -> void: GarageManager.apply_body_stage(GarageManager.BodyStage.STRIPPED))

	tab_parts_btn.pressed.connect(func() -> void: _switch_tab(0))
	tab_paint_btn.pressed.connect(func() -> void: _switch_tab(1))
	tab_presets_btn.pressed.connect(func() -> void: _switch_tab(2))

	close_warning_btn.pressed.connect(func() -> void: warning_banner.visible = false)
	warning_banner.visible = false

	confirm_dialog.confirmed.connect(_on_purchase_confirmed)

	save_preset_btn.pressed.connect(func() -> void:
		GarageManager.save_build_preset(preset_name_input.text)
		preset_name_input.text = ""
	)
	preset_drag_btn.pressed.connect(func() -> void: GarageManager.apply_tuning_mode_preset("Drag"))
	preset_mx_btn.pressed.connect(func() -> void: GarageManager.apply_tuning_mode_preset("Motocross"))
	preset_circuit_btn.pressed.connect(func() -> void: GarageManager.apply_tuning_mode_preset("Circuit"))

	_build_slot_buttons()
	_build_paint_controls()

	GarageManager.garage_changed.connect(_refresh_all)
	_switch_tab(0)
	_refresh_all()


func _build_slot_buttons() -> void:
	for c in slot_scroll_box.get_children():
		c.queue_free()

	for slot_val in BikePart.Slot.values():
		var btn := Button.new()
		btn.text = BikePart.get_slot_label(slot_val)
		btn.custom_minimum_size = Vector2(118, 42)
		btn.pressed.connect(func() -> void:
			_selected_slot = slot_val
			if _workshop:
				_workshop.focus_for_slot(slot_val)
			_refresh_parts_list()
		)
		slot_scroll_box.add_child(btn)


func _build_paint_controls() -> void:
	for box in [primary_swatch_box, accent_swatch_box, rim_swatch_box]:
		for c in box.get_children():
			c.queue_free()

	for col in PAINT_COLORS:
		primary_swatch_box.add_child(_make_color_btn(col, func(c: Color) -> void:
			var cfg: Dictionary = GarageManager.get_active_config()
			GarageManager.set_appearance(c, Color.html(cfg["accent_hex"]), Color.html(cfg["rim_hex"]), int(cfg["livery"]) as GarageManager.LiveryStyle)
		))
		accent_swatch_box.add_child(_make_color_btn(col, func(c: Color) -> void:
			var cfg: Dictionary = GarageManager.get_active_config()
			GarageManager.set_appearance(Color.html(cfg["primary_hex"]), c, Color.html(cfg["rim_hex"]), int(cfg["livery"]) as GarageManager.LiveryStyle)
		))
		rim_swatch_box.add_child(_make_color_btn(col, func(c: Color) -> void:
			var cfg: Dictionary = GarageManager.get_active_config()
			GarageManager.set_appearance(Color.html(cfg["primary_hex"]), Color.html(cfg["accent_hex"]), c, int(cfg["livery"]) as GarageManager.LiveryStyle)
		))

	livery_option.clear()
	livery_option.add_item("Solid Factory Paint", 0)
	livery_option.add_item("Center Racing Stripe", 1)
	livery_option.add_item("Two-Tone Split Fairing", 2)
	livery_option.add_item("Drag Number Plate", 3)
	livery_option.item_selected.connect(func(idx: int) -> void:
		var cfg: Dictionary = GarageManager.get_active_config()
		GarageManager.set_appearance(Color.html(cfg["primary_hex"]), Color.html(cfg["accent_hex"]), Color.html(cfg["rim_hex"]), idx as GarageManager.LiveryStyle)
	)


func _make_color_btn(col: Color, on_pick: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(40, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.85, 0.88, 0.92, 0.4)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(func() -> void: on_pick.call(col))
	return b


func _switch_tab(idx: int) -> void:
	_active_tab = idx
	parts_list_box.get_parent().visible = (idx == 0)
	slot_scroll_box.get_parent().visible = (idx == 0)
	paint_panel.visible = (idx == 1)
	presets_panel.visible = (idx == 2)


func _refresh_all() -> void:
	mc_label.text = "%d MC" % GarageManager.local_mc_balance
	var cfg: Dictionary = GarageManager.get_active_config()
	livery_option.selected = int(cfg.get("livery", 0))
	_refresh_specs_comparison()
	_refresh_parts_list()
	_refresh_saved_presets()


func _refresh_specs_comparison() -> void:
	var stock_spec: MotorcycleSpec = GarageManager.get_base_spec()
	var mod_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	if stock_spec == null or mod_spec == null:
		return
	var s: Dictionary = stock_spec.compute_estimated_stats()
	var m: Dictionary = mod_spec.compute_estimated_stats()

	var text: String = "[b]%s[/b] (%s)\n" % [stock_spec.display_name, MotorcycleSpec.get_category_label(int(stock_spec.category))]
	text += _fmt_stat("Displacement", s["displacement_cc"], m["displacement_cc"], "cc", 1, true)
	text += _fmt_stat("Power", s["horsepower"], m["horsepower"], "HP", 1, true)
	text += _fmt_stat("Torque", s["torque_nm"], m["torque_nm"], "Nm", 1, true)
	text += _fmt_stat("Dry Weight", s["weight_kg"], m["weight_kg"], "kg", 1, false)
	text += _fmt_stat("Power/Weight", s["power_to_weight"], m["power_to_weight"], "HP/t", 1, true)
	text += _fmt_stat("Top Speed", s["top_speed_kmh"], m["top_speed_kmh"], "km/h", 1, true)
	var s60: String = "%.2fs" % s["zero_to_60_s"] if s["zero_to_60_s"] > 0 else "—"
	var m60: String = "%.2fs" % m["zero_to_60_s"] if m["zero_to_60_s"] > 0 else "—"
	text += "0–60 km/h: %s -> [b]%s[/b]\n" % [s60, m60]
	text += _fmt_stat("Handling", s["handling"], m["handling"], "pts", 0, true)
	text += _fmt_stat("Braking", s["braking"], m["braking"], "pts", 0, true)
	specs_label.text = text


func _fmt_stat(label: String, stock_val: float, mod_val: float, unit: String, dec: int, higher_is_better: bool) -> String:
	var fmt: String = "%%.%df" % dec
	var s_str: String = fmt % stock_val
	var m_str: String = fmt % mod_val
	var diff: float = mod_val - stock_val
	if absf(diff) < 0.05:
		return "%s: %s %s\n" % [label, m_str, unit]
	var good: bool = (diff > 0.0) if higher_is_better else (diff < 0.0)
	var col: String = "#4ade80" if good else "#f87171"
	var sign_str: String = "+" if diff > 0.0 else ""
	var d_str: String = (fmt % diff)
	return "%s: %s -> [b]%s %s[/b] [color=%s](%s%s)[/color]\n" % [label, s_str, m_str, unit, col, sign_str, d_str]


func _refresh_parts_list() -> void:
	for c in parts_list_box.get_children():
		c.queue_free()

	var equipped_id: String = GarageManager.get_equipped_part_id(_selected_slot)
	var base_spec: MotorcycleSpec = GarageManager.get_base_spec()
	var slot_parts: Array = PartsCatalog.get_parts_for_slot(_selected_slot)

	# Remove button at top if slot is currently equipped and removable
	if equipped_id != "":
		var eq_part: BikePart = PartsCatalog.get_part(equipped_id)
		if eq_part and eq_part.removable:
			var remove_row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "Currently Installed: %s" % eq_part.display_name
			remove_row.add_child(lbl)
			var rem_btn := Button.new()
			rem_btn.text = "Remove Part"
			rem_btn.custom_minimum_size = Vector2(124, 38)
			rem_btn.pressed.connect(func() -> void:
				var res: Dictionary = GarageManager.remove_part(_selected_slot)
				if not res["ok"]:
					_show_warning(res["reason"])
			)
			remove_row.add_child(rem_btn)
			parts_list_box.add_child(remove_row)
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = "Slot Status: Removed (Weight reduced)"
		empty_lbl.modulate = Color(0.98, 0.72, 0.32)
		parts_list_box.add_child(empty_lbl)

	for p_var in slot_parts:
		var part: BikePart = p_var as BikePart
		var panel := PanelContainer.new()
		var vbox := VBoxContainer.new()
		panel.add_child(vbox)

		var top := HBoxContainer.new()
		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text = part.display_name
		top.add_child(title)

		var compat: Dictionary = part.check_compatibility(GarageManager.active_bike_id, int(base_spec.category))
		var is_owned: bool = GarageManager.is_part_owned(part.part_id)
		var is_equipped: bool = (equipped_id == part.part_id)
		var other_bike: String = GarageManager.is_part_equipped_on_other_bike(part.part_id)

		var status_lbl := Label.new()
		if is_equipped:
			status_lbl.text = "INSTALLED"
			status_lbl.modulate = Color(0.3, 0.9, 0.5)
		elif not compat["ok"]:
			status_lbl.text = "INCOMPATIBLE"
			status_lbl.modulate = Color(0.95, 0.35, 0.35)
		elif is_owned:
			status_lbl.text = "OWNED" if other_bike == "" else ("ON %s" % other_bike.to_upper())
			status_lbl.modulate = Color(0.65, 0.80, 1.0)
		else:
			status_lbl.text = "%d MC" % part.price_mc
			status_lbl.modulate = Color(0.98, 0.68, 0.25)
		top.add_child(status_lbl)
		vbox.add_child(top)

		var desc := Label.new()
		desc.text = part.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.modulate = Color(0.72, 0.76, 0.82)
		vbox.add_child(desc)

		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_END

		if is_equipped:
			if part.removable:
				var btn_rem := Button.new()
				btn_rem.text = "Remove"
				btn_rem.custom_minimum_size = Vector2(96, 36)
				btn_rem.pressed.connect(func() -> void:
					GarageManager.remove_part(_selected_slot)
				)
				actions.add_child(btn_rem)
		elif is_owned:
			var btn_inst := Button.new()
			btn_inst.text = "Transfer & Install" if other_bike != "" else "Install"
			btn_inst.custom_minimum_size = Vector2(124, 36)
			btn_inst.pressed.connect(func() -> void:
				var res: Dictionary = GarageManager.equip_part(part.part_id)
				if not res["ok"]:
					_show_warning(res["reason"])
			)
			actions.add_child(btn_inst)

			if not part.is_stock:
				var btn_sell := Button.new()
				btn_sell.text = "Sell (+%d MC)" % int(round(part.price_mc * 0.5))
				btn_sell.custom_minimum_size = Vector2(120, 36)
				btn_sell.pressed.connect(func() -> void:
					GarageManager.sell_part(part.part_id)
				)
				actions.add_child(btn_sell)
		else:
			var btn_buy := Button.new()
			btn_buy.text = "Buy (%d MC)" % part.price_mc
			btn_buy.custom_minimum_size = Vector2(130, 36)
			btn_buy.pressed.connect(func() -> void:
				if not compat["ok"]:
					_show_warning(compat["reason"])
					return
				_pending_buy_part_id = part.part_id
				confirm_dialog.dialog_text = "Purchase %s for %d MOTO CASH?" % [part.display_name, part.price_mc]
				confirm_dialog.popup_centered()
			)
			actions.add_child(btn_buy)

		vbox.add_child(actions)
		parts_list_box.add_child(panel)


func _on_purchase_confirmed() -> void:
	if _pending_buy_part_id == "":
		return
	var res: Dictionary = GarageManager.buy_part(_pending_buy_part_id)
	if res["ok"]:
		var eq_res: Dictionary = GarageManager.equip_part(_pending_buy_part_id)
		if not eq_res["ok"]:
			_show_warning(eq_res["reason"])
	else:
		_show_warning(res["reason"])
	_pending_buy_part_id = ""


func _refresh_saved_presets() -> void:
	for c in saved_presets_box.get_children():
		c.queue_free()

	var cfg: Dictionary = GarageManager.get_active_config()
	var presets: Dictionary = cfg.get("saved_presets", {})
	for p_name in presets.keys():
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = str(p_name)
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "Load Build"
		btn.custom_minimum_size = Vector2(110, 38)
		btn.pressed.connect(func() -> void:
			GarageManager.load_build_preset(str(p_name))
		)
		row.add_child(btn)
		saved_presets_box.add_child(row)


func _show_warning(msg: String) -> void:
	warning_label.text = msg
	warning_banner.visible = true
