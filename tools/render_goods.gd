extends SceneTree
# Warensymbole (icons/items/<ware>.png, 96×96) aus den 3D-Warenmodellen rendern.
# Hintergrund magenta, wird danach per tools/key_icons.py freigestellt.
# Aufruf: xvfb-run -a -s "-screen 0 800x800x24" Godot --rendering-driver opengl3 -s tools/render_goods.gd  (GOODS=k1,k2 optional)
const OUT := "/home/claude/goods/"
var keys: Array = []
var i := 0
var f := 0
var holder: Node3D
var cam: Camera3D
func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	var env := OS.get_environment("GOODS")
	keys = Array(env.split(",")) if env != "" else Goods3D.KINDS
	DisplayServer.window_set_size(Vector2i(384, 384))
	root.size = Vector2i(384, 384)
	var w := Node3D.new()
	root.add_child(w)
	cam = Camera3D.new()
	cam.fov = 26
	w.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.96, 0.88)
	w.add_child(sun)
	sun.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.25
	w.add_child(fill)
	fill.look_at_from_position(Vector3(-4, 2, -1), Vector3.ZERO, Vector3.UP)
	var we := WorldEnvironment.new()
	var E := Environment.new()
	E.background_mode = Environment.BG_COLOR
	E.background_color = Color(1, 0, 1)
	E.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	E.ambient_light_color = Color("ffeed8")
	E.ambient_light_energy = 0.22
	E.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = E
	w.add_child(we)
	holder = Node3D.new()
	w.add_child(holder)
	_show()
func _show():
	for c in holder.get_children():
		c.queue_free()
	var mi := Items3D.make(keys[i])
	holder.add_child(mi)
	var a: AABB = mi.mesh.get_aabb()
	var c := a.get_center()
	var r := a.size.length() * 0.5
	cam.look_at_from_position(c + Vector3(0.55, 0.62, 0.95).normalized() * r / tan(deg_to_rad(13.0)) * 1.02, c, Vector3.UP)
func _process(_d):
	f += 1
	if f % 6 == 0:
		root.get_texture().get_image().save_png(OUT + keys[i] + ".png")
		i += 1
		if i >= keys.size():
			quit()
			return false
		_show()
	return false
