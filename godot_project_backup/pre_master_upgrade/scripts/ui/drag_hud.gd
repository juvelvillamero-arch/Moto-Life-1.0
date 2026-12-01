class_name DragHUD
extends CanvasLayer
## Drag Racing Setup Lobby, Live Strip Telemetry + Multi-Touch Controls,
## and Post-Race Elapsed Time / Trap Speed / 0-60 / 0-100 Results Screen.

@export var strip_manager_path: NodePath
@export var camera_rig_path: NodePath

@onready var lobby_panel: PanelContainer = %LobbyPanel
@onready var distance_option: OptionButton = %DistanceOption
@onready var ai_option: OptionButton = %AIOption
@onready var records_text: RichTextLabel = %RecordsText
@onready var start_race_btn: Button = %StartRaceBtn
@onready var back_garage_btn: Button = %BackGarageBtn

@onready var race_hud_root: Control = %RaceHUDRoot
@onready var speed_label: Label = %SpeedValue
@onready var rpm_bar: ProgressBar = %RPMBar
@onready var rpm_label: Label = %RPMValue
@onready var gear_label: Label = %GearValue
@onready var timer_label: Label = %TimerValue
@onready var distance_bar: ProgressBar = %DistanceBar
@onready var distance_label: Label = %DistanceLabel
@onready var tree_banner: Label = %TreeBanner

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
@onready var abort_btn: Button = %AbortBtn

@onready var results_panel: PanelContainer = %ResultsPanel
@onready var results_title: Label = %ResultsTitle
@onready var results_body: RichTextLabel = %ResultsBody
@onready var race_again_btn: Button = %RaceAgainBtn
@onready var change_setup_btn: Button = %ChangeSetupBtn
@onready var results_garage_btn: Button = %ResultsGarageBtn

var _strip: DragStripManager
var _camera_rig: MotorcycleCamera
var _hold_bindings: Array[Dictionary] = []
var _touch_fingers: Dictionary = {}
var _mouse_held: Dictionary = {}


func _ready() -> void:
	_strip = get_node_or_null(strip_manager_path) as DragStripManager
	_camera_rig = get_node_or_null(camera_rig_path) as MotorcycleCamera

	distance_option.clear()
	distance_option.add_item("201m (1/8 Mile)", 201)
	distance_option.add_item("402m (1/4 Mile)", 402)
	distance_option.add_item("805m (1/2 Mile)", 805)
	distance_option.add_item("1,000m (1 KM)", 1000)
	distance_option.add_item("2,000m (2 KM)", 2000)
	distance_option.selected = 1 # 402m default

	ai_option.clear()
	ai_option.add_item("Street Rookie (Kalye 125)", 0)
	ai_option.add_item("Sunmori Tuned (Aero 180)", 1)
	ai_option.add_item("201M Pro Spec (Bullets 205)", 2)
	ai_option.selected = 0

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
	for action_btn in [cam_btn, gear_down_btn, gear_up_btn, abort_btn]:
		action_btn.focus_mode = Control.FOCUS_NONE

	if _strip:
		_strip.race_state_changed.connect(_on_race_state_changed)
		_strip.race_telemetry.connect(_on_race_telemetry)
		_strip.race_finished.connect(_on_race_finished)

	DragRecords.records_updated.connect(_refresh_records)
	call_deferred("_show_lobby")


func _show_lobby() -> void:
	if _strip:
		_strip.abort_to_lobby()
	lobby_panel.visible = true
	race_hud_root.visible = false
	results_panel.visible = false
	_touch_fingers.clear()
	_mouse_held.clear()
	_recompute_touch_states()
	_refresh_records()


func _on_start_pressed() -> void:
	var dist_m: int = distance_option.get_selected_id()
	var ai_diff: int = ai_option.get_selected_id()
	lobby_panel.visible = false
	results_panel.visible = false
	race_hud_root.visible = true

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	gear_shift_box.visible = active_spec != null and (active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC or GameSettings.manual_shift_enabled)

	if _strip:
		_strip.start_race(dist_m, ai_diff)


func _go_to_garage() -> void:
	get_tree().change_scene_to_file("res://scenes/garage/garage_workshop.tscn")


func _refresh_records() -> void:
	var txt: String = "[b]Personal Best Drag Records[/b]\n"
	for d in DragRecords.DISTANCES:
		var rec: Dictionary = DragRecords.get_best(d)
		if rec.is_empty():
			txt += "%4dm: — No clean run yet\n" % d
		else:
			txt += "%4dm: [b]%.3fs[/b] @ %.1f km/h (RT %.3fs) · %s\n" % [
				d, float(rec["et_s"]), float(rec["trap_kmh"]), float(rec["reaction_s"]), str(rec["bike_name"])
			]
	records_text.text = txt


func _on_race_state_changed(_state_name: String, banner_text: String) -> void:
	tree_banner.text = banner_text
	tree_banner.visible = banner_text != ""


func _on_race_telemetry(data: Dictionary) -> void:
	speed_label.text = "%03d" % int(round(data["speed_kmh"]))
	rpm_bar.max_value = data["max_rpm"]
	rpm_bar.value = data["rpm"]
	rpm_label.text = "%d RPM" % int(round(data["rpm"]))
	timer_label.text = "%.3f s" % float(data["elapsed_s"])

	var target_m: float = float(data["target_dist_m"])
	var p_dist: float = clampf(float(data["player_dist_m"]), 0.0, target_m)
	distance_bar.max_value = target_m
	distance_bar.value = p_dist
	distance_label.text = "%d / %d m" % [int(round(p_dist)), int(round(target_m))]

	var active_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var is_manual: bool = GameSettings.manual_shift_enabled or (active_spec != null and active_spec.transmission != MotorcycleSpec.TransmissionType.CVT_AUTOMATIC)
	gear_label.text = ("G%d" % int(data["gear"])) if is_manual else ("CVT %.2f" % float(data["cvt_ratio"]))


func _on_race_finished(res: Dictionary) -> void:
	results_panel.visible = true
	_touch_fingers.clear()
	_mouse_held.clear()
	_recompute_touch_states()

	if res["false_start"]:
		results_title.text = "FALSE START — DISQUALIFIED"
		results_body.text = "You crossed the start beam before the green light.\nHold Front/Rear Brake while revving on the starting line, then release on GREEN!"
		return

	var won: bool = res["won"]
	var reward: int = int(res["reward_mc"])
	var pb_tag: String = "  [color=#4ade80][b]NEW PERSONAL BEST![/b][/color]" if res["new_record"] else ""
	results_title.text = ("VICTORY! +%d MC" % reward) if won else ("DEFEAT (+%d MC)" % reward)

	var s60: String = "%.2fs" % float(res["t0_60"]) if float(res["t0_60"]) > 0 else "—"
	var s100: String = "%.2fs" % float(res["t0_100"]) if float(res["t0_100"]) > 0 else "—"

	var body: String = "[b]%dm Drag Result[/b]%s\n\n" % [int(res["distance_m"]), pb_tag]
	body += "Your Elapsed Time: [b]%.3f s[/b]\n" % float(res["player_et_s"])
	body += "Your Trap Speed:   [b]%.1f km/h[/b]\n" % float(res["player_trap_kmh"])
	body += "Reaction Time:     %.3f s\n" % float(res["reaction_s"])
	body += "0–60 km/h:         %s\n" % s60
	body += "0–100 km/h:        %s\n\n" % s100
	body += "Opponent (%s):\n" % str(res["ai_label"])
	body += "Opponent ET:       %.3f s  @ %.1f km/h\n" % [float(res["ai_et_s"]), float(res["ai_trap_kmh"])]
	results_body.text = body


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
