@tool
extends SubViewport
## Takes pictures of props from straight above, to draw them on the map.

const Catalog := preload("../catalog.gd")

## A picture is ready (its prop's path).
signal ready_to_draw(path: String)

const PIXELS := 256

## path -> { tex (Texture2D), rect (Rect2: what it covers, in the prop's own x and z) }
var pictures := {}
var _queue: Array[String] = []
var _busy := false
var _camera: Camera3D
var _holder: Node3D


func _init() -> void:
	size = Vector2i(PIXELS, PIXELS)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.8
	add_child(sun)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation_degrees = Vector3(-90, 0, 0)  # up on the picture is -Z
	add_child(_camera)
	_holder = Node3D.new()
	add_child(_holder)


## The picture for a prop, or {} if it isn't ready yet (it's on its way).
func picture(path: String) -> Dictionary:
	if pictures.has(path):
		return pictures[path]
	if path != "" and not path in _queue:
		_queue.append(path)
		_work.call_deferred()
	return {}


## Waits until every picture asked for so far is taken.
func finished() -> void:
	while is_inside_tree() and not _queue.is_empty():
		await get_tree().process_frame


func _work() -> void:
	if _busy or not is_inside_tree():
		return
	_busy = true
	while not _queue.is_empty() and is_inside_tree():
		var path := _queue[0]
		pictures[path] = await _take(path)
		_queue.erase(path)
		ready_to_draw.emit(path)
	_busy = false


func _take(path: String) -> Dictionary:
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var node := scene.instantiate()
	node.process_mode = Node.PROCESS_MODE_DISABLED
	_holder.add_child(node)
	var box := Catalog.compute_aabb(node)
	var across := maxf(maxf(box.size.x, box.size.z), 0.2) * 1.04
	var c := box.get_center()
	_camera.size = across
	_camera.position = Vector3(c.x, box.end.y + 5.0, c.z)
	_camera.far = box.size.y + 10.0
	render_target_update_mode = SubViewport.UPDATE_ONCE
	# Just one frame: the editor only draws when something changes, so a
	# second one can be a long wait.
	await RenderingServer.frame_post_draw
	node.queue_free()
	if not is_inside_tree():
		return {}
	var img := get_texture().get_image()
	if img == null or img.is_empty():
		return {}
	img.generate_mipmaps()
	return {"tex": ImageTexture.create_from_image(img),
		"rect": Rect2(c.x - across * 0.5, c.z - across * 0.5, across, across)}
