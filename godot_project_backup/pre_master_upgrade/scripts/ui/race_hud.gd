class_name RaceHUD
extends CanvasLayer
## Phase 4 Race Lobby, Multi-Touch Riding HUD, Tire/Brake Telemetry,
## and Final Standings Screen for Motocross & Circuit GP modes.

@export var race_manager_path: NodePath
@export var camera_rig_path: NodePath

@onready var lobby_panel: PanelContainer = %LobbyPanel
@onready var lobby_title: Label = %LobbyTitle
@onready var mode_option: OptionButton = %ModeOption
@onready var layout_option: OptionButton = %LayoutOption
@onready var laps_option: OptionButton = %LapsOption
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var wear_check: CheckBox = %WearCheck
@onready var temp_check: CheckBox = %TempCheck
@onready var mode_desc_label: Label = %ModeDescLabel
@onready var back_garage_btn: Button = %BackGarageBtn
@onready var start_race_btn: Button = %StartRaceBtn

@onready var race_hud_root: Control = %RaceHUDRoot
@onready var pos_label: Label = %PosValue
@onready var lap_label: Label = %LapValue
@onready var cp_label: Label = %CheckpointValue
@onready var lap_time_label: Label = %LapTimeValue
@onready var banner_label: Label = %RaceBanner
@onready var surface_label: Label = %SurfaceBadge
@onready var wear_bar: ProgressBar = %TireHealthBar
@onready var wear_label: Label = %TireHealthLabel
@onready var brake_temp_label: Label = %BrakeTempLabel
@onready var pit_notice: Label = %PitNoticeLabel

@onready var speed_label: Label = %SpeedValue
@onready var rpm_bar: ProgressBar = %RPMBar
@onready var rpm_label: Label = %RPMValue
@onready var gear_label: Label = %GearValue

@onready var throttle_btn: Button = %ThrottleBtn
@onready var front_brake_btn: Button = %FrontBrakeBtn
@onready var rear_brake_btn: Button = %RearBrakeBtn
@onready var steer_left_btn: Button = %SteerLeftBtn
@onready var steer_right_btn: Button = %SteerRightBtn
@onready var wheelie_btn: Button = %WheelieBtn
@onready var gear_shift_box: HBoxContainer = %GearShiftBox
@onready var gear_down_btn: Button = %GearDownBtn
@onready var gear_up_btn: Button = %GearUpBtn
@onready var cam_btn: Button = %CamBtn
@onready var reset_btn: Button = %ResetBtn
@onready var abort_btn: Button = %AbortBtn

@onready var results_panel: PanelContainer = %ResultsPanel
@onready var results_title: Label = %ResultsTitle
@onready var results_body: RichTextLabel = %ResultsBody
@onready var results_garage_btn: Button = %ResultsGarageBtn
@onready var change_setup_btn: Button = %ChangeSetupBtn
@onready var race_again_btn: Button = %RaceAgainBtn

var _manager: CircuitRaceManager
var _camera_rig: MotorcycleCamera
var _hold_bindings: Array[Dictionary] = []
var _touch_fingers: Dictionary = {}
var _mouse_held: Dictionary = {}


func _ready() -> void:
	_manager = get_node_or_null(race_manager_path) as CircuitRaceManager
	_camera_rig = get_node_or_null(camera_rig_path) as MotorcycleCamera

	mode_option.clear()
	mode_option.add_item("Motocross Dirt Scramble", int(RaceSession.RaceMode.MOTOCROSS))
	mode_option.add_item("Professional Circuit GP", int(RaceSession.RaceMode.CIRCUIT_GP))
	mode_option.selected = int(RaceSession.active_mode)
	mode_option.item_selected.connect(func(_idx: int) -> void:
		_sync_mode_ui()
		_preview_track()
	)

	laps_option.clear()
	for l in [2, 3, 5]:
		laps_option.add_item("%d Laps" % l, l)
	var lap_idx: int = [2, 3, 5].find(RaceSession.selected_laps)
	laps_option.selected = max(0, lap_idx)

	difficulty_option.clear()
	difficulty_option.add_item("Rookie AI", 0)
	difficulty_option.add_item("Clubman AI", 1)
	difficulty_option.add_item("Pro Championship AI", 2)
	difficulty_option.selected = clampi(RaceSession.selected_difficulty, 0, 2)

	wear_check.button_pressed = RaceSession.enable_tire_wear
	temp_check.button_pressed = RaceSession.enable_brake_temp

	layout_option.item_selected.connect(func(_idx: int) -> void:
		_preview_track()
	)

	start_race_btn.pressed.connect(_on_start_pressed)
	back_garage_btn.pressed.connect(_go_to_garage)
	results_garage_btn.pressed.connect(_go_to_garage)
	race_again_btn.pressed.connect(_on_start_pressed)
	change_setup_btn.pressed.connect(_show_lobby)
	abort_btn.pressed.connect(_show_lobby)

	cam_btn.pressed.connect(func() -> void:
		InputManager.trigger_camera_switch()
		if _camera_rig:
			cam_btn.text = "CAM: %s" % _camera_rig.get_mode_name()
	)
	reset_btn.pressed.connect(func() -> void:
		InputManager.trigger_reset_bike()
	)
	gear_down_btn.pressed.connect(func() -> void: InputManager.trigger_gear_shift(-1))
	gear_up_btn.pressed.connect(func() -> void: InputManager.trigger_gear_shift(1))

	_hold_bindings = [
		{"btn": throttle_btn, "cb": InputManager.set_touch_throttle},
		{"btn": front_brake_btn, "cb": InputManager.set_touch_front_brake},
		{"btn": rear_brake_btn, "cb": InputManager.set_touch_rear_brake},
		{"btn": steer_left_btn, "cb": InputManager.set_touch_steer_left},
		{"btn": steer_right_btn, "cb": InputManager.set_touch_steer_right},
		{"btn": wheelie_btn, "cb": InputManager.set_touch_wheelie},
	]
	for i in range(_hold_bindings.size()):
		var btn: Button = _hold_bindings[i]["btn"]
		btn.focus_mode = Control.FOCUS_NONE
		_bind_mouse_hold(i, btn)
	for action_btn in [cam_btn, reset_btn, abort_btn, gear_down_btn, gear_up_btn]:
		action_btn.focus_mode = Control.FOCUS_NONE

	if _manager:
		_manager.race_state_changed.connect(_on_race_state_changed)
		_manager.race_telemetry.connect(_on_race_telemetry)
		_manager.race_finished.connect(_on_race_finished)

	_sync_mode_ui()
	call_deferred("_show_lobby")


func _sync_mode_ui() -> void:
	var mode: int = mode_option.get_selected_id()
	var is_gp: bool = (mode == int(RaceSession.RaceMode.CIRCUIT_GP))
	lobby_title.text = "MOTO LIFE · Professional Circuit GP" if is_gp else "MOTO LIFE · Motocross Racing"
	wear_check.visible = is_gp
	temp_check.visible = is_gp

	if is_gp:
		mode_desc_label.text = "Closed asphalt circuits with starting grids, painted racing lines, kerbs, tire wear, brake heat fade, and parallel pit lane recovery."
	else:
		mode_desc_label.text = "Off-road dirt circuits with jump ramps, banked berms, uphill/downhill climbs, mud traction zones, and air pitch control (LEAN BACK)."

	layout_option.clear()
	var names: Array[String] = _manager.get_layout_names(mode) if _manager else ["Track 1", "Track 2"]
	for i in range(names.size()):
		layout_option.add_item(names[i], i)
	layout_option.selected = clampi(RaceSession.selected_layout_index, 0, max(0, names.size() - 1))


func _preview_track() -> void:
	if _manager == null:
		return
	_manager.configure_and_preview(
		mode_option.get_selected_id(),
		layout_option.get_selected_id(),
		laps_option.get_selected_id(),
		difficulty_option.get_selected_id(),
		wear_check.button_pressed,
		temp_check.button_pressed
	)


func _show_lobby() -> void:
	if _manager:
		_manager.abort_to_lobby()
	lobby_panel.visible = true
	race_hud_root.visible = false
	results_panel.visible = false
	_touch_fingers.clear()
	_mouse_held.clear()
	_recompute_touch_states()


func _on_start_pressed() -> void:
	var mode: int = mode_option.get_selected_id()
	var layout_idx: int = layout_option.get_selected_id()
	var laps: int = laps_option.get_selected_id()
	var diff: int = difficulty_option.get_selected_id()
	var wear: bool = wear_check.button_pressed
	var temp: bool = temp_check.button_pressed

	lobby_panel.visible = false
	results_panel.visible = false
	race_hud_root.visible = true

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	gear_shift_box.visible = active_spec != null and (active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC or GameSettings.manual_shift_enabled)

	if _manager:
		_manager.start_race(mode, layout_idx, laps, diff, wear, temp)


func _go_to_garage() -> void:
	get_tree().change_scene_to_file("res://scenes/garage/garage_workshop.tscn")


func _on_race_state_changed(_state_name: String, text: String) -> void:
	banner_label.text = text
	banner_label.visible = text != ""


func _on_race_telemetry(data: Dictionary) -> void:
	pos_label.text = "P%d / %d" % [int(data["position"]), int(data["total_racers"])]
	lap_label.text = "LAP %d / %d" % [int(data["lap"]), int(data["total_laps"])]
	cp_label.text = "CP %d/%d" % [int(data["cp_cleared"]), int(data["cp_total"])]
	lap_time_label.text = _fmt_time(float(data["current_lap_s"]))

	speed_label.text = "%03d" % int(round(data["speed_kmh"]))
	rpm_bar.max_value = float(data["max_rpm"])
	rpm_bar.value = float(data["rpm"])
	rpm_label.text = "%d RPM" % int(round(data["rpm"]))

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var is_manual: bool = GameSettings.manual_shift_enabled or (active_spec != null and active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC)
	gear_label.text = ("G%d" % int(data["gear"])) if is_manual else ("CVT %.2f" % float(data["cvt_ratio"]))

	var surf: String = str(data["surface"]).to_upper()
	surface_label.text = "SURFACE: %s" % surf
	if surf == "MUD":
		surface_label.modulate = Color(0.95, 0.55, 0.25)
	elif surf == "DIRT":
		surface_label.modulate = Color(0.92, 0.78, 0.42)
	elif surf == "PIT":
		surface_label.modulate = Color(0.35, 0.85, 1.0)
	else:
		surface_label.modulate = Color(0.85, 0.90, 0.96)

	var show_wear: bool = bool(data["tire_wear_enabled"])
	var show_temp: bool = bool(data["brake_temp_enabled"])
	wear_bar.visible = show_wear
	wear_label.visible = show_wear
	if show_wear:
		var pct: float = float(data["tire_health"]) * 100.0
		wear_bar.value = pct
		wear_label.text = "TIRES: %d%%" % int(round(pct))

	brake_temp_label.visible = show_temp
	if show_temp:
		var tc: float = float(data["brake_temp_c"])
		brake_temp_label.text = "BRAKES: %d°C" % int(round(tc))
		brake_temp_label.modulate = Color(0.98, 0.30, 0.25) if tc > 340.0 else Color(0.86, 0.90, 0.96)

	pit_notice.visible = bool(data["in_pit"])
	if bool(data["is_crashed"]):
		banner_label.text = "CRASHED — RECOVERING..."
		banner_label.visible = true


func _on_race_finished(res: Dictionary) -> void:
	results_panel.visible = true
	_touch_fingers.clear()
	_mouse_held.clear()
	_recompute_touch_states()

	var pos: int = int(res["position"])
	var reward: int = int(res["reward_mc"])
	results_title.text = "FINISHED P%d · +%d MC" % [pos, reward]

	var body: String = "[b]%s[/b]\n" % str(res["layout_name"])
	body += "Total Time: [b]%s[/b]   |   Best Lap: [b]%s[/b]\n\n" % [
		_fmt_time(float(res["total_time_s"])),
		_fmt_time(float(res["best_lap_s"])) if float(res["best_lap_s"]) > 0 else "—"
	]
	body += "[b]Race Standings[/b]\n"
	var standings: Array = res["standings"]
	for i in range(standings.size()):
		var st: Dictionary = standings[i]
		var time_str: String = _fmt_time(float(st["finish_time_s"])) if st["finished"] else ("Lap %d" % int(st["lap"]))
		var line: String = "%d. %s — %s" % [i + 1, str(st["name"]), time_str]
		if st["is_player"]:
			body += "[color=#4ade80][b]%s[/b][/color]\n" % line
		else:
			body += "%s\n" % line
	results_body.text = body


func _fmt_time(sec: float) -> String:
	if sec < 0.0:
		return "0:00.00"
	var mins: int = int(floor(sec / 60.0))
	var rem: float = sec - float(mins * 60)
	return "%d:%05.2f" % [mins, rem]


func _input(event: InputEvent) -> void:
	if not race_hud_root.visible or results_panel.visible:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if not _mouse_held.is_empty():
				_mouse_held.clear()
				_recompute_touch_states()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var hit_idx: int = _find_hold_button_at(touch, 8.0)
			if hit_idx != -1:
				_touch_fingers[touch.index] = hit_idx
				_recompute_touch_states()
		elif _touch_fingers.has(touch.index):
			_touch_fingers.erase(touch.index)
			_recompute_touch_states()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var hit_idx: int = _find_hold_button_at(drag, 16.0)
		if hit_idx != -1:
			_touch_fingers[drag.index] = hit_idx
		elif _touch_fingers.has(drag.index):
			_touch_fingers.erase(drag.index)
		_recompute_touch_states()


func _find_hold_button_at(event: InputEvent, pad_px: float) -> int:
	for i in range(_hold_bindings.size()):
		var btn: Button = _hold_bindings[i]["btn"]
		if not btn.visible:
			continue
		var local_ev: InputEvent = btn.make_input_local(event)
		var pos: Vector2
		if local_ev is InputEventScreenTouch:
			pos = (local_ev as InputEventScreenTouch).position
		elif local_ev is InputEventScreenDrag:
			pos = (local_ev as InputEventScreenDrag).position
		else:
			continue
		if Rect2(Vector2.ZERO, btn.size).grow(pad_px).has_point(pos):
			return i
	return -1


func _recompute_touch_states() -> void:
	for i in range(_hold_bindings.size()):
		var pressed: bool = bool(_mouse_held.get(i, false))
		if not pressed:
			for finger_idx in _touch_fingers.keys():
				if int(_touch_fingers[finger_idx]) == i:
					pressed = true
					break
		var btn: Button = _hold_bindings[i]["btn"]
		var cb: Callable = _hold_bindings[i]["cb"]
		cb.call(pressed)
		btn.modulate = Color(1.0, 0.72, 0.42) if pressed else Color(1.0, 1.0, 1.0)


func _bind_mouse_hold(idx: int, btn: Button) -> void:
	btn.button_down.connect(func() -> void:
		_mouse_held[idx] = true
		_recompute_touch_states()
	)
	btn.button_up.connect(func() -> void:
		_mouse_held.erase(idx)
		_recompute_touch_states()
	)
	btn.mouse_exited.connect(func() -> void:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_mouse_held.erase(idx)
			_recompute_touch_states()
	)
