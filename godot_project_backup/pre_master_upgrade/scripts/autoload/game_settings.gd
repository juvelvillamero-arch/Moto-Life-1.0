extends Node
## Global settings manager handling low/mid/high graphics presets,
## mobile control configuration, riding assists, and camera options.

signal settings_changed

enum GraphicsPreset { LOW = 0, MEDIUM = 1, HIGH = 2 }
enum ControlMode { TOUCH_BUTTONS = 0, TILT_STEERING = 1 }
enum AssistLevel { BEGINNER = 0, ADVANCED = 1 }

const CONFIG_PATH: String = "user://moto_life_settings.cfg"

var graphics_preset: GraphicsPreset = GraphicsPreset.MEDIUM
var target_fps: int = 60
var render_scale: float = 0.85
var control_mode: ControlMode = ControlMode.TOUCH_BUTTONS
var assist_level: AssistLevel = AssistLevel.BEGINNER
var manual_shift_enabled: bool = false
var camera_distance: float = 3.6
var camera_sensitivity: float = 1.0
var tilt_sensitivity: float = 1.6
var tilt_deadzone: float = 0.06
var control_scale: float = 1.0


func _ready() -> void:
	load_settings()
	apply_graphics_and_performance()


func apply_graphics_and_performance() -> void:
	var viewport: Viewport = get_viewport()
	match graphics_preset:
		GraphicsPreset.LOW:
			render_scale = 0.68
			target_fps = 30
			if viewport:
				viewport.scaling_3d_scale = render_scale
				viewport.msaa_3d = Viewport.MSAA_DISABLED
				RenderingServer.directional_shadow_atlas_set_size(1024, false)
		GraphicsPreset.MEDIUM:
			render_scale = 0.85
			target_fps = 60
			if viewport:
				viewport.scaling_3d_scale = render_scale
				viewport.msaa_3d = Viewport.MSAA_2X
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
		GraphicsPreset.HIGH:
			render_scale = 1.0
			target_fps = 60
			if viewport:
				viewport.scaling_3d_scale = render_scale
				viewport.msaa_3d = Viewport.MSAA_4X
				RenderingServer.directional_shadow_atlas_set_size(4096, true)

	Engine.max_fps = target_fps
	settings_changed.emit()


func set_graphics_preset(preset: GraphicsPreset) -> void:
	graphics_preset = preset
	apply_graphics_and_performance()
	save_settings()


func set_control_mode(mode: ControlMode) -> void:
	control_mode = mode
	settings_changed.emit()
	save_settings()


func set_assist_level(level: AssistLevel) -> void:
	assist_level = level
	settings_changed.emit()
	save_settings()


func set_camera_distance(dist: float) -> void:
	camera_distance = clampf(dist, 2.4, 5.2)
	settings_changed.emit()
	save_settings()


func set_camera_sensitivity(sens: float) -> void:
	camera_sensitivity = clampf(sens, 0.4, 2.0)
	settings_changed.emit()
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "preset", int(graphics_preset))
	cfg.set_value("graphics", "target_fps", target_fps)
	cfg.set_value("controls", "mode", int(control_mode))
	cfg.set_value("controls", "assist_level", int(assist_level))
	cfg.set_value("controls", "manual_shift", manual_shift_enabled)
	cfg.set_value("controls", "tilt_sensitivity", tilt_sensitivity)
	cfg.set_value("controls", "control_scale", control_scale)
	cfg.set_value("camera", "distance", camera_distance)
	cfg.set_value("camera", "sensitivity", camera_sensitivity)
	cfg.save(CONFIG_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		# Default to MEDIUM on desktop, LOW on mobile until user raises it
		if OS.has_feature("android") or OS.has_feature("mobile"):
			graphics_preset = GraphicsPreset.LOW
		else:
			graphics_preset = GraphicsPreset.MEDIUM
		return

	graphics_preset = int(cfg.get_value("graphics", "preset", int(GraphicsPreset.MEDIUM))) as GraphicsPreset
	target_fps = int(cfg.get_value("graphics", "target_fps", 60))
	control_mode = int(cfg.get_value("controls", "mode", int(ControlMode.TOUCH_BUTTONS))) as ControlMode
	assist_level = int(cfg.get_value("controls", "assist_level", int(AssistLevel.BEGINNER))) as AssistLevel
	manual_shift_enabled = bool(cfg.get_value("controls", "manual_shift", false))
	tilt_sensitivity = float(cfg.get_value("controls", "tilt_sensitivity", 1.6))
	control_scale = float(cfg.get_value("controls", "control_scale", 1.0))
	camera_distance = float(cfg.get_value("camera", "distance", 3.6))
	camera_sensitivity = float(cfg.get_value("camera", "sensitivity", 1.0))
