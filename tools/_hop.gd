extends SceneTree
var t := 0.0
var m
var b
var shots := {}
var cam_set := false
var after := -1.0
func _initialize():
	var S = root.get_node("Session")
	S.cfg = {"mode": "test", "ais": 0, "diff": "leicht", "seed": 4711, "mission": 0, "unlock": "alle", "start": "viel", "tempo": "schnell", "victory": "endless", "modus": "frieden"}
	S.started = true
	change_scene_to_file("res://main.tscn")
func _process(dt) -> bool:
	t += dt
	if m == null and t > 1.0 and current_scene:
		m = current_scene
	if m == null or t < 3.0: return false
	if b == null:
		m.hud.toggle_instant()
		var bd = m.builder
		bd.start(OS.get_environment("BT"))
		var c0 := Vector3(-40, 0, -30) if OS.get_environment("BT") == "winzer" else Vector3(0, 0, 14)
		var found := false
		for rot_i in 8:
			if found: break
			bd.ghost.rotation.y = rot_i * PI / 4
			bd.ghost_rot = bd.ghost.rotation.y
			for i in 3000:
				var a := i * 2.4; var r := 12.0 + sqrt(i) * 1.2
				var p := c0 + Vector3(cos(a) * r, 0, sin(a) * r); p.y = m.terrain.height(p.x, p.z)
				bd.ghost.position = p
				if bd.can_place(p):
					bd.chosen = true; bd.confirm(); bd.cancel(); found = true; break
		b = m.economy.buildings[-1]
		for cl in m.find_children("*", "CanvasLayer", true, false): cl.visible = false
		Engine.time_scale = 2.0
		return false
	if not cam_set:
		cam_set = true
		m.get_node("Kamera").set_process(false)
		m.get_node("Kamera").target = b.pos
		var cam: Camera3D = m.get_node("Kamera/Camera3D")
		cam.fov = 42
		var off := (Vector3(12.0, 4.0, 3.0) if OS.get_environment("CAM") == "side" else Vector3(5.0, 10.0, 11.0)).rotated(Vector3.UP, b.node.rotation.y)
		cam.global_position = b.pos + off; cam.look_at(b.pos + Vector3(0.8, 0.5, 0.8).rotated(Vector3.UP, b.node.rotation.y))
	var st := str(b.get("ws_i", -1))
	if b.get("ws") != null and not shots.has(st) and int(st) >= 0 and float(b.get("ws_el", 0.0)) > 0.6 * float(b.get("ws_d", 1.0)):
		shots[st] = true
		root.get_texture().get_image().save_png("/home/claude/sim/%s_%s.png" % [OS.get_environment("BT"), st])
		if int(st) == int(OS.get_environment("NS")) - 1:
			after = t + 3.0
	if after > 0 and t > after:
		root.get_texture().get_image().save_png("/home/claude/sim/%s_tuer.png" % OS.get_environment("BT"))
		print("out=", b.get("out"), " shots ", shots.size())
		quit()
	if t > 300.0: quit()
	return false
