extends Node
## Graphics quality for the whole game (an autoload called "Graphics").
##
## The looks in looks/ are made at High quality, which is what you see in the
## editor. When the game runs, this node turns the expensive parts down on
## smaller machines:
##
## | Quality | For                  | Light bouncing (GI)          | Shadows | Edges     |
## | ------- | -------------------- | ---------------------------- | ------- | --------- |
## | High    | Gaming PCs           | SDFGI + screen-space (SSIL)  | 4096    | MSAA 4x   |
## | Medium  | Steam Deck (default) | Screen-space only (SSIL)     | 2048    | MSAA 2x   |
## | Low     | Old laptops, battery | None (soft shadows only)     | 2048    | FXAA      |
##
## Every quality keeps the soft contact shadows (SSAO), the haze and the color
## grade, so the game always has the same feel.
##
## The game picks Medium on a Steam Deck and High everywhere else. Press F7 in
## the game to switch; the choice is saved for next time.

enum Quality { LOW, MEDIUM, HIGH }

const SETTINGS_PATH := "user://settings.cfg"
const NAMES := ["Low", "Medium", "High"]

var quality: Quality = Quality.HIGH

var _label: Label
var _label_timer: SceneTreeTimer


func _ready() -> void:
	quality = _load_quality()
	get_tree().node_added.connect(_on_node_added)
	_apply_globals()
	_apply_all.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		set_quality((quality + 1) % 3)
		_show_toast("Graphics: " + NAMES[quality])


## Switch quality now and remember it for next time.
func set_quality(value: int) -> void:
	quality = clampi(value, Quality.LOW, Quality.HIGH) as Quality
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "quality", quality)
	cfg.save(SETTINGS_PATH)
	_apply_globals()
	_apply_all()


## Turn an Environment's effects on or off for the current quality. The Season
## node calls this after it swaps the sky, so a new look gets the same quality.
func apply_to_environment(env: Environment) -> void:
	if env == null:
		return
	env.sdfgi_enabled = quality == Quality.HIGH
	env.ssil_enabled = quality >= Quality.MEDIUM
	env.ssao_enabled = true
	env.glow_enabled = quality >= Quality.MEDIUM


static func is_steam_deck() -> bool:
	if OS.get_environment("SteamDeck") == "1":
		return true
	# LCD Deck reports "AMD Custom GPU 0405", OLED Deck "AMD Custom GPU 0932".
	var gpu := RenderingServer.get_video_adapter_name()
	return gpu.contains("Custom GPU 0405") or gpu.contains("Custom GPU 0932") or gpu.contains("VanGogh")


func _load_quality() -> Quality:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and cfg.has_section_key("graphics", "quality"):
		return clampi(int(cfg.get_value("graphics", "quality")), 0, 2) as Quality
	return Quality.MEDIUM if is_steam_deck() else Quality.HIGH


func _apply_globals() -> void:
	var rs := RenderingServer
	var vp := get_viewport()
	match quality:
		Quality.HIGH:
			rs.environment_set_ssao_quality(rs.ENV_SSAO_QUALITY_HIGH, false, 0.5, 2, 50.0, 300.0)
			rs.environment_set_ssil_quality(rs.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
			rs.directional_shadow_atlas_set_size(4096, true)
			rs.directional_soft_shadow_filter_set_quality(rs.SHADOW_QUALITY_SOFT_HIGH)
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		Quality.MEDIUM:
			rs.environment_set_ssao_quality(rs.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
			rs.environment_set_ssil_quality(rs.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
			rs.directional_shadow_atlas_set_size(2048, true)
			rs.directional_soft_shadow_filter_set_quality(rs.SHADOW_QUALITY_SOFT_LOW)
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		Quality.LOW:
			rs.environment_set_ssao_quality(rs.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
			rs.directional_shadow_atlas_set_size(2048, true)
			rs.directional_soft_shadow_filter_set_quality(rs.SHADOW_QUALITY_SOFT_VERY_LOW)
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA


func _apply_all() -> void:
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		apply_to_environment(node.environment)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		(func(): apply_to_environment(node.environment)).call_deferred()


func _show_toast(text: String) -> void:
	if _label == null:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_label = Label.new()
		_label.position = Vector2(24, 24)
		_label.add_theme_font_size_override("font_size", 28)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 6)
		layer.add_child(_label)
	_label.text = text
	_label.visible = true
	_label_timer = get_tree().create_timer(2.0)
	var mine := _label_timer
	await mine.timeout
	if mine == _label_timer:
		_label.visible = false
