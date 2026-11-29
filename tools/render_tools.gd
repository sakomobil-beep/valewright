extends SceneTree
# Vorschaubilder der Arbeitsgeräte (Tools3D) auf Wiesenboden: /home/claude/tools_prev/<geraet>.png
# Aufruf: xvfb-run -a -s "-screen 0 800x800x24" Godot --rendering-driver opengl3 -s tools/render_tools.gd  (TOOLS=a,b optional)
const OUT := "/home/claude/tools_prev/"
var keys: Array = []
var i := 0
var f := 0
var holder: Node3D
var cam: Camera3D
func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	var env := OS.get_environment("TOOLS")
	keys = Array(env.split(",")) if env != "" else Tools3D.KINDS
	DisplayServer.window_set_size(Vector2i(640, 640))
	root.size = Vector2i(640, 640)
	var w := Node3D.new()
	root.add_child(w)
	cam = Camera3D.new()
	cam.fov = 32
	w.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	w.add_child(sun)
	sun.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO, Vector3.UP)
	var we := WorldEnvironment.new()
	var E := Environment.new()
	E.background_mode = Environment.BG_COLOR
	E.background_color = Color(0.72, 0.82, 0.9)
	E.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	E.ambient_light_color = Color("e8eef5")
	E.ambient_light_energy = 0.25
	E.tonemap_mode = Environment.TONE_MAPPER_ACES
	E.glow_enabled = true
	we.environment = E
	w.add_child(we)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.56, 0.28)
	gm.roughness = 1.0
	g.material_override = gm
	w.add_child(g)
	holder = Node3D.new()
	w.add_child(holder)
	_show()
func _show():
	for c in holder.get_children():
		c.queue_free()
	var mi := Tools3D.make(keys[i])
	holder.add_child(mi)
	var a: AABB = mi.mesh.get_aabb()
	var c := a.get_center()
	var r := a.size.length() * 0.5
	cam.look_at_from_position(c + Vector3(0.75, 0.55, 1.0).normalized() * r / tan(deg_to_rad(16.0)) * 1.05, c, Vector3.UP)
func _process(_d):
	f += 1
	if f % 8 == 0:
		root.get_texture().get_image().save_png(OUT + keys[i] + ".png")
		i += 1
		if i >= keys.size():
			quit()
			return false
		_show()
	return false
