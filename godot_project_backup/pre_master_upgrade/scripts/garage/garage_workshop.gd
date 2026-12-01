class_name GarageWorkshop
extends Node3D
## Interactive 3D Garage Workshop stage with turntable stand, orbit/zoom touch camera,
## real-time ModularBikeBuilder updates, category camera focus presets, and live exhaust rev test.

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var bike_mount: Node3D = $BikeMount
@onready var bike_builder: ModularBikeBuilder = $BikeMount/ModularBikeBuilder
@onready var orbit_pivot: Node3D = $OrbitPivot
@onready var camera: Camera3D = $OrbitPivot/Camera3D
@onready var audio_synth: EngineAudioSynth = $EngineAudioSynth
@onready var workshop_light: SpotLight3D = $WorkshopSpotLight
@onready var floor_mesh: MeshInstance3D = $Floor
@onready var back_wall_mesh: MeshInstance3D = $BackWall

var yaw_deg: float = -38.0
var pitch_deg: float = -12.0
var zoom_dist: float = 2.65
var target_yaw_deg: float = -38.0
var target_pitch_deg: float = -12.0
var target_zoom_dist: float = 2.65
var target_focus_offset: Vector3 = Vector3(0.0, 0.56, 0.0)
var _current_focus: Vector3 = Vector3(0.0, 0.56, 0.0)

var _dragging: bool = false
var _revving: bool = false
var _rev_rpm: float = 1650.0


func _ready() -> void:
	_build_workshop_studio()
	GarageManager.garage_changed.connect(_rebuild_preview_bike)
	_rebuild_preview_bike()
	_apply_graphics_quality()
	GameSettings.settings_changed.connect(_apply_graphics_quality)


func _apply_graphics_quality() -> void:
	if workshop_light:
		workshop_light.shadow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
	if world_env and world_env.environment:
		world_env.environment.glow_enabled = GameSettings.graphics_preset != GameSettings.GraphicsPreset.LOW
		world_env.environment.glow_intensity = 0.55


func _build_workshop_studio() -> void:
	if floor_mesh:
		var floor_mat := ProceduralPBR.make_concrete_material(Color(0.11, 0.12, 0.14))
		floor_mat.roughness = 0.34
		floor_mat.metallic = 0.18
		floor_mesh.material_override = floor_mat
	if back_wall_mesh:
		back_wall_mesh.material_override = ProceduralPBR.make_concrete_material(Color(0.12, 0.14, 0.18))

	var props := Node3D.new()
	props.name = "WorkshopBayProps"
	add_child(props)

	# Illuminated turntable rim ring + dyno rollers
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = 1.54
	tm.inner_radius = 1.47
	tm.rings = 32
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.055, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.95, 0.45, 0.10)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.95, 0.45, 0.10)
	ring_mat.emission_energy_multiplier = 1.6
	ring.material_override = ring_mat
	props.add_child(ring)

	# Overhead LED light strips
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.94, 0.97, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.92, 0.96, 1.0)
	led_mat.emission_energy_multiplier = 2.4
	for lx in [-1.6, 0.0, 1.6]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.10, 0.06, 3.2)
		bar.mesh = bm
		bar.position = Vector3(lx, 3.35, 0.0)
		bar.material_override = led_mat
		props.add_child(bar)

	# Red mechanic tool cabinet & spare racing tires along back wall
	var red_paint := ProceduralPBR.make_automotive_paint(Color(0.82, 0.12, 0.12), 0.35, 0.25)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.68, 0.70, 0.75)
	steel.metallic = 0.85
	steel.roughness = 0.25

	var toolbox := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(1.5, 1.05, 0.58)
	toolbox.mesh = tbm
	toolbox.position = Vector3(-2.4, 0.525, -3.95)
	toolbox.material_override = red_paint
	props.add_child(toolbox)

	var workbench := MeshInstance3D.new()
	var wbm := BoxMesh.new()
	wbm.size = Vector3(2.2, 0.92, 0.65)
	workbench.mesh = wbm
	workbench.position = Vector3(2.2, 0.46, -3.95)
	workbench.material_override = steel
	props.add_child(workbench)

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.07, 0.07, 0.08)
	tire_mat.roughness = 0.82
	for t in range(3):
		var spare := MeshInstance3D.new()
		var stm := TorusMesh.new()
		stm.outer_radius = 0.31
		stm.inner_radius = 0.19
		spare.mesh = stm
		spare.position = Vector3(-0.6 + float(t) * 0.28, 0.31, -4.05)
		spare.rotation = Vector3(deg_to_rad(80.0), 0.0, deg_to_rad(90.0))
		spare.material_override = tire_mat
		props.add_child(spare)


func _rebuild_preview_bike() -> void:
	var mod_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	if mod_spec == null:
		return
	bike_builder.build_from_garage(GarageManager.active_bike_id, GarageManager.get_active_config(), mod_spec, false)
	audio_synth.set_exhaust_profile(GarageManager.get_active_exhaust_profile())


func focus_for_slot(slot: BikePart.Slot) -> void:
	match slot:
		BikePart.Slot.FRONT_COVER, BikePart.Slot.LIGHTS, BikePart.Slot.HANDLEBARS, BikePart.Slot.MIRRORS:
			target_yaw_deg = -26.0
			target_pitch_deg = -10.0
			target_zoom_dist = 2.25
			target_focus_offset = Vector3(0.0, 0.65, -0.35)
		BikePart.Slot.EXHAUST:
			target_yaw_deg = 128.0
			target_pitch_deg = -10.0
			target_zoom_dist = 2.15
			target_focus_offset = Vector3(0.0, 0.38, 0.45)
		BikePart.Slot.ENGINE_BLOCK, BikePart.Slot.INTAKE, BikePart.Slot.TRANSMISSION, BikePart.Slot.ECU:
			target_yaw_deg = -98.0
			target_pitch_deg = -8.0
			target_zoom_dist = 2.05
			target_focus_offset = Vector3(0.0, 0.40, 0.28)
		BikePart.Slot.WHEELS, BikePart.Slot.TIRES, BikePart.Slot.BRAKES, BikePart.Slot.SUSPENSION:
			target_yaw_deg = 52.0
			target_pitch_deg = -6.0
			target_zoom_dist = 2.20
			target_focus_offset = Vector3(0.0, 0.34, -0.45)
		_:
			reset_camera_angle()


func reset_camera_angle() -> void:
	target_yaw_deg = -38.0
	target_pitch_deg = -12.0
	target_zoom_dist = 2.65
	target_focus_offset = Vector3(0.0, 0.56, 0.0)


func adjust_zoom(delta_zoom: float) -> void:
	target_zoom_dist = clampf(target_zoom_dist + delta_zoom, 1.65, 3.9)


func set_revving(active: bool) -> void:
	_revving = active


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			adjust_zoom(-0.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			adjust_zoom(0.2)

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		target_yaw_deg -= mm.relative.x * 0.42
		target_pitch_deg = clampf(target_pitch_deg - mm.relative.y * 0.32, -45.0, 6.0)

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		target_yaw_deg -= sd.relative.x * 0.45
		target_pitch_deg = clampf(target_pitch_deg - sd.relative.y * 0.35, -45.0, 6.0)


func _process(delta: float) -> void:
	yaw_deg = lerpf(yaw_deg, target_yaw_deg, clampf(delta * 10.0, 0.0, 1.0))
	pitch_deg = lerpf(pitch_deg, target_pitch_deg, clampf(delta * 10.0, 0.0, 1.0))
	zoom_dist = lerpf(zoom_dist, target_zoom_dist, clampf(delta * 10.0, 0.0, 1.0))
	_current_focus = _current_focus.lerp(target_focus_offset, clampf(delta * 8.0, 0.0, 1.0))

	orbit_pivot.position = _current_focus
	orbit_pivot.rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0)
	camera.position = Vector3(0.0, 0.0, zoom_dist)
	camera.look_at(_current_focus, Vector3.UP)

	var mod_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var idle_r: float = mod_spec.idle_rpm if mod_spec else 1650.0
	var max_r: float = mod_spec.max_rpm if mod_spec else 8800.0
	if _revving:
		_rev_rpm = lerpf(_rev_rpm, max_r * 0.94, clampf(delta * 7.5, 0.0, 1.0))
		audio_synth.set_engine_state(_rev_rpm, 1.0)
	else:
		_rev_rpm = lerpf(_rev_rpm, idle_r, clampf(delta * 4.5, 0.0, 1.0))
		audio_synth.set_engine_state(_rev_rpm, 0.05)
