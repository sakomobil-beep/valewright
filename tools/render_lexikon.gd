extends SceneTree
# Bilder für das Gebäude-Lexikon der Zentrale – direkt in der echten Spielwelt gerendert
# (gleiches Licht, Gelände und Gras wie im Spiel): alle Gebäude mit Hof-Zubehör und Tieren,
# alle Hausstufen und alle Berufsfiguren.
# Aufruf: xvfb-run -a -s "-screen 0 1280x1024x24" Godot --rendering-driver opengl3 -s tools/render_lexikon.gd
#         → /home/claude/lexikon/b_<typ>.png, w_<beruf>.png   (Umgebung LEX_ONLY=typ1,typ2 für einzelne)
const OUT := "/home/claude/lexikon/"
var m
var t := 0.0
var f := 0
var i := 0
var holder: Node3D
var spot := Vector3.ZERO
var cam: Camera3D
var JOBS: Array = []   # [art, schlüssel, stufe]
func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	var S = root.get_node("Session")
	S.cfg = {"mode": "free", "ais": 0, "diff": "mittel", "seed": 4711, "mission": 0, "unlock": "alle", "start": "viel"}
	S.started = true
	change_scene_to_file("res://main.tscn")
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/game.json"))
	for c in d.cats:
		for ty in c.types:
			if ty == "bruecke":
				continue
			if ty == "wohnhaus":
				for l in 5:
					JOBS.append(["b", "wohnhaus_%d" % l, l])
			else:
				JOBS.append(["b", ty, 0])
	for fn in DirAccess.get_files_at("res://models"):
		if fn.begins_with("w_") and fn.ends_with(".glb"):
			JOBS.append(["w", fn.trim_prefix("w_").trim_suffix(".glb"), 0])
	var only := OS.get_environment("LEX_ONLY")
	if only != "":
		var keep: PackedStringArray = only.split(",")
		JOBS = JOBS.filter(func(j): return j[1] in keep)
	print("Jobs: ", JOBS.size())
func _aabb(n: Node) -> AABB:
	var bx := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		bx = a if first else bx.merge(a)
		first = false
	return bx
func _setup_world():
	for cl in m.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	m.get_node("Kamera").set_process(false)
	m.get_node("Kamera").set_process_unhandled_input(false)
	cam = m.get_node("Kamera/Camera3D")
	m.fog.all_visible = true
	# freie Wiese suchen: möglichst eben, weit genug vom Haupthaus, Bäume im Umkreis fällen
	var hq: Vector3 = m.settlers.lager_door()
	var best := 1e9
	for k in 400:
		var a := k * 2.399
		var r := 22.0 + sqrt(k) * 2.0
		var p := hq + Vector3(cos(a) * r, 0, sin(a) * r)
		if m.terrain.mountain(p.x, p.z) > 0.2:
			continue
		var h0: float = m.terrain.height(p.x, p.z)
		var s := 0.0
		for q in [Vector3(6, 0, 0), Vector3(-6, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -6)]:
			s += abs(m.terrain.height(p.x + q.x, p.z + q.z) - h0)
		if h0 < 0.3:
			s += 100.0   # kein Wasser
		if s < best:
			best = s
			spot = Vector3(p.x, h0, p.z)
	for k in 200:
		var tr = m.terrain.nearest_tree(spot, 16.0)
		if tr == null:
			break
		m.terrain.fell_tree(tr, null, true)
	m.terrain.clear_stumps(spot, 16.0)
	m.terrain.clear_undergrowth(spot, 16.0)
	m.terrain.add_flat(spot.x, spot.z, 6.0, 1.0)   # Bauplatz eben wie im Spiel
	spot.y = m.terrain.height(spot.x, spot.z)
	m.get_node("Kamera").target = spot   # Baum-Detailstufe und Gras richten sich nach dem Kamera-Ziel
	print("Platz ", spot, " Unebenheit ", best)
func _plain(on: bool):
	# für Figuren: Gras und Bodenpflanzen ausblenden, damit nichts die Figur verdeckt
	m.get_node("Gras").visible = not on
	for mi in m.terrain.get_children():
		if mi is MultiMeshInstance3D and not (mi.name.begins_with("Baeume") or mi.name.begins_with("Neuwald") or mi.name == "Felsen"):
			mi.visible = not on
func _show():
	if holder:
		holder.queue_free()
	holder = Node3D.new()
	m.add_child(holder)
	holder.position = spot
	var job: Array = JOBS[i]
	_plain(job[0] == "w")
	if job[0] == "w":
		m.get_node("Gras").extra_blocks = []
		m.get_node("Gras").extra_masks = []
		_size(480, 640)
		var n: Node3D = load("res://models/w_%s.glb" % job[1]).instantiate()
		Figure.dress(n, 7)
		holder.add_child(n)
		n.rotation.y = 0.45
		return
	_size(960, 720)
	var ty: String = "wohnhaus" if job[1].begins_with("wohnhaus") else job[1]
	var n: Node3D = m.builder.model(ty, job[2])
	holder.add_child(n)
	# Gras genau wie im Spiel aussparen: Grundfläche, Trampelfleck, runde Plätze und Bodenmaske des Modells
	var G = m.get_node("Gras")
	var half: float = float(m.economy.data.types[ty].get("r", 2)) * 1.5 * 0.75
	var want: Array = [Vector3(spot.x, spot.z, half), Vector3(spot.x, spot.z + half + 0.7, 0.6)]
	if G.PLAZA_R.has(ty):
		want.append(Vector3(spot.x, spot.z, -G.PLAZA_R[ty]))
	G.extra_blocks = want
	var gm = G.ground_mask(holder)
	G.extra_masks = [gm] if gm else []
	G._center = Vector2(spot.x, spot.z)
	G._scatter()   # sofort komplett neu streuen (statt verteilt über viele Bilder)
	if not G._job.is_empty():
		G._job.first = true
		G._scatter_step()
	if Workshops.has(ty):
		var ws = Workshops.new()
		holder.add_child(ws)
		ws._setup({"type": ty, "node": n})
	if ty in Farms.TYPES:
		var pen: Node3D = Farms.pen(ty, Farms.PEN_R)
		pen.position = Vector3(0, 0, -Farms.PEN_BACK)
		pen.rotation.y = -PI / 2
		holder.add_child(pen)
		for k in 3:
			var a: Node3D = Farms.animal(ty)
			a.position = pen.position + Vector3(k - 1.0, 0, (k % 2) * 1.2 - 0.6) * 1.5
			a.rotation.y = k * 1.7
			holder.add_child(a)
func _size(w: int, h: int):
	DisplayServer.window_set_size(Vector2i(w, h))
	root.size = Vector2i(w, h)
func _frame():
	var bx := _aabb(holder)
	var c := bx.get_center()
	var r := bx.size.length() * 0.5
	if JOBS[i][0] == "w":
		cam.fov = 20.0
		var d := Vector3(0.45, 0.22, 1.0).normalized()
		cam.global_position = c + d * r / tan(deg_to_rad(10.0)) * 1.0
	else:
		cam.fov = 30.0
		var dir := Vector3(0.62, 0.52, 0.78).normalized()
		cam.global_position = c + dir * r / tan(deg_to_rad(15.0)) * 0.95
	cam.look_at(c, Vector3.UP)
func _process(dt) -> bool:
	t += dt
	if m == null:
		if t > 1.0 and current_scene:
			m = current_scene
			_setup_world()
			_show()
		return false
	if not m.get_node("Gras")._job.is_empty():
		return false   # Gras wird gerade neu gestreut
	f += 1
	if f % 14 == 6:
		_frame()
	if f % 14 == 0:
		var im := root.get_texture().get_image()
		var p: String = ("b_" if JOBS[i][0] == "b" else "w_") + JOBS[i][1]
		im.save_png(OUT + p + ".png")
		i += 1
		if i >= JOBS.size():
			quit()
			return false
		_show()
	return false
