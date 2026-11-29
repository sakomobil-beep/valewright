extends Node
# Leben im Dorf: spielende Kinder an den Wohnhäusern und Nachbarn, die vor der Tür plaudern

var settlers
var economy
var hud
var _t := 2.0
var _kids := {}          # Haus-Index -> Liste von Kindern
var _talks: Array = []
const ADULTS := ["traeger", "baeckerei", "schneider", "weberei", "metzger", "brauerei", "kaeserei"]

func _houses() -> Array:
	return economy.buildings.filter(func(b): return b.type == "wohnhaus" and b.build >= 1.0 and not b.get("removed", false))

func _is_day() -> bool:
	return true   # es ist immer Tag
	if hud == null:
		hud = get_parent().get("hud")
	if hud == null:
		return true
	var h: float = hud.day_t / hud.DAY_SECONDS * 24.0
	return h >= 7.0 and h < 19.5

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or economy == null:
		return
	_t = 1.0
	if settlers == null:
		settlers = get_parent().get("settlers")
		if settlers == null:
			return
	var day := _is_day()
	var houses := _houses()
	# Kinder: 1 je Haus, ab Bauernhaus 2 – nachts gehen sie heim
	for b in houses:
		var kids: Array = b.get("kids", [])
		kids = kids.filter(func(k): return not k.get("dead", false))
		var want: int = (1 + (1 if int(b.get("lvl", 0)) >= 1 else 0)) if day else 0
		while kids.size() < want:
			kids.append(_spawn_kid(b))
		if kids.size() > want:
			for k in kids:
				if not k.get("going", false):
					k.going = true
					k.q = [{"go": settlers.door_of(b)}, {"fn": func(): settlers._remove(k)}]
		b.kids = kids
	_tavern_step()
	# Plaudern: ab 2 Häusern ab und zu zwei Nachbarn vor einer Tür
	_talks = _talks.filter(func(t): return not t.done)
	if day and houses.size() >= 2 and _talks.size() < 1 + houses.size() / 4 and randf() < 0.12:
		_start_talk(houses[randi() % houses.size()])

func _spawn_kid(b: Dictionary) -> Dictionary:
	var k: Dictionary = settlers.spawn("traeger", settlers.door_of(b))
	k.role = "kind"
	k.node.scale = Vector3.ONE * settlers.WORKER_SCALE * 0.62
	_tint(k.node, [Color(0.95, 0.55, 0.45), Color(0.5, 0.7, 0.95), Color(0.95, 0.85, 0.4), Color(0.6, 0.85, 0.5)][randi() % 4])
	_kid_play(k, b)
	return k

func _tint(n: Node, c: Color) -> void:
	# Kinderkleidung: alle Teile in Träger-Hemdfarbe (8a5a2a) bunt einfärben
	var shirt := Color("8a5a2a")
	var nm := StandardMaterial3D.new()
	nm.albedo_color = c
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		var mat := mi.mesh.surface_get_material(0)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_color.is_equal_approx(shirt.srgb_to_linear()) or (mat is BaseMaterial3D and _close((mat as BaseMaterial3D).albedo_color, shirt)):
			mi.set_surface_override_material(0, nm)

func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02

# Kinder rennen herum, hüpfen und spielen Fangen um das Haus
func _kid_play(k: Dictionary, b: Dictionary) -> void:
	if k.get("dead", false) or k.get("going", false):
		return
	var q: Array = []
	for i in 3:
		var a := randf() * TAU
		var r := randf_range(4.5, 8.0)
		var p: Vector3 = b.pos + Vector3(cos(a) * r, 0, sin(a) * r)
		if settlers.grid.is_point_solid(settlers._cell(p)) or not settlers.clear_of_buildings(p):
			continue   # Ziel läge in einem Haus
		p.y = settlers.terrain.walk_height(p.x, p.z)
		q.append({"go": p})
		if randf() < 0.5:
			q.append({"anim": "hop", "wait": randf_range(0.8, 1.8)})
	q.append({"fn": func(): _kid_play(k, b)})
	k.q = q

func _start_talk(b: Dictionary) -> void:
	var d: Vector3 = settlers.door_of(b)
	var out: Vector3 = (d - b.pos).normalized()
	var side := out.cross(Vector3.UP)
	var spot := d + out * 2.2
	if not settlers.clear_of_buildings(spot + side * 0.65, 0.5) or not settlers.clear_of_buildings(spot - side * 0.65, 0.5):
		return   # vor dieser Tür ist kein Platz zum Plaudern
	var a: Dictionary = settlers.spawn(ADULTS[randi() % ADULTS.size()], d)
	var c: Dictionary = settlers.spawn(ADULTS[randi() % ADULTS.size()], d)
	for w in [a, c]:
		w.role = "dorf"
	var pa := spot + side * 0.65
	var pc := spot - side * 0.65
	pa.y = settlers.terrain.walk_height(pa.x, pa.z)
	pc.y = settlers.terrain.walk_height(pc.x, pc.z)
	var talk := {"done": false}
	_talks.append(talk)
	var dur := randf_range(8.0, 14.0)
	var bubble := Label3D.new()
	bubble.text = "💬"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 64
	bubble.pixel_size = 0.01
	bubble.visible = false
	bubble.position = spot + Vector3(0, 3.0, 0)
	settlers.add_child(bubble)
	a.q = [{"walk": pa}, {"face": pc}, {"fn": func(): bubble.visible = true}, {"anim": "talk", "wait": dur},
		{"fn": func(): bubble.queue_free()}, {"walk": d}, {"fn": func(): settlers._remove(a); talk.done = true}]
	c.q = [{"wait": 0.6}, {"walk": pc}, {"face": pa}, {"anim": "talk", "wait": dur - 0.4}, {"walk": d}, {"fn": func(): settlers._remove(c)}]


# ---------- Wirtshaus: Tische im Halbkreis vor der Tür, ab und zu sitzen Siedler da und trinken ein Bier ----------
func _tavern_step() -> void:
	for b in economy.buildings:
		if b.type != "wirtshaus" or int(b.get("owner", 0)) != 0:
			continue
		if b.get("removed", false):
			if b.has("tav_node") and is_instance_valid(b.tav_node):
				b.tav_node.queue_free()
			continue
		if b.build < 1.0 or not is_instance_valid(b.get("node")):
			continue
		if not b.has("tav_node"):
			_build_tavern(b)
		var guests: Array = b.get("guests", [])
		guests = guests.filter(func(g): return not g.get("dead", false))
		b.guests = guests
		var free: Array = []
		for i in b.seats.size():
			if not b.seat_used[i]:
				free.append(i)
		if free.size() > 0 and guests.size() < 5 and randf() < 0.2:
			_seat_guest(b, free[randi() % free.size()])

func _build_tavern(b: Dictionary) -> void:
	var root := Node3D.new()
	settlers.get_parent().add_child(root)
	b.tav_node = root
	b.seats = []
	b.seat_used = []
	var rot: float = b.node.rotation.y
	var fwd := Vector3(0, 0, 1).rotated(Vector3.UP, rot)
	var c: Vector3 = b.pos + fwd * 1.6
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.34, 0.19)
	var wood2 := StandardMaterial3D.new()
	wood2.albedo_color = Color(0.4, 0.27, 0.15)
	for k in 4:
		var ang: float = rot + deg_to_rad([-62.0, -22.0, 22.0, 62.0][k])
		var dirk := Vector3(sin(ang), 0, cos(ang))
		var tp: Vector3 = c + dirk * 3.5
		tp.y = settlers.terrain.height(tp.x, tp.z)
		var tn := Node3D.new()
		tn.position = tp
		tn.rotation.y = ang
		root.add_child(tn)
		Farms._p(tn, Farms._cyl(0.42, 0.42, 0.06, 16), Vector3(0, 0.74, 0), wood)   # runde Tischplatte
		Farms._p(tn, Farms._cyl(0.06, 0.08, 0.72, 8), Vector3(0, 0.36, 0), wood2)
		Farms._p(tn, Farms._cyl(0.25, 0.28, 0.05, 10), Vector3(0, 0.025, 0), wood2)
		if k % 2 == 0:   # Bierkrug und Brettchen als Deko
			Farms._p(tn, Farms._cyl(0.05, 0.05, 0.12, 8), Vector3(0.12, 0.83, 0.1), Farms._m(Color(0.75, 0.7, 0.62)))
		for sx in [-1, 1]:   # zwei Schemel auf der Außenseite, Blick zum Tisch
			var sp: Vector3 = tp + dirk * 0.62 + Vector3(cos(ang), 0, -sin(ang)) * 0.33 * sx
			sp.y = settlers.terrain.height(sp.x, sp.z)
			var st := Node3D.new()
			st.position = sp
			root.add_child(st)
			Farms._p(st, Farms._cyl(0.2, 0.2, 0.05, 10), Vector3(0, settlers.SEAT_Y - 0.025, 0), wood)
			for l in 3:
				var la := l * TAU / 3.0
				Farms._p(st, Farms._cyl(0.025, 0.03, settlers.SEAT_Y, 5), Vector3(cos(la) * 0.12, settlers.SEAT_Y * 0.5, sin(la) * 0.12), wood2)
			b.seats.append({"pos": sp, "table": tp})
			b.seat_used.append(false)

func _seat_guest(b: Dictionary, i: int) -> void:
	var seat: Dictionary = b.seats[i]
	b.seat_used[i] = true
	var g: Dictionary = settlers.spawn(ADULTS[randi() % ADULTS.size()], settlers.door_of(b))
	g.role = "gast"
	var sp: Vector3 = seat.pos
	var tbl: Vector3 = seat.table
	var away: Vector3 = (sp - tbl).normalized()
	var dur := randf_range(22.0, 45.0)
	g.q = [{"walk": sp + away * 0.45}, {"face": tbl},
		{"fn": func():
			g.node.position = sp
			var swk: float = g.root.scale.y if g.get("root") else 1.0
			var ns: float = g.node.scale.y
			g.sit_bob = (settlers.SEAT_Y + 0.055 * swk * ns - (Figure.HIP - 0.04) * swk * ns) / ns
			g.sitting = true
			settlers._idle_props(g, "sit_drink")},
		{"anim": "sit_drink", "wait": dur},
		{"fn": func(): settlers._stand_up(g)},
		{"walk": sp + away * 0.6},
		{"go": settlers.door_of(b)},
		{"fn": func(): b.seat_used[i] = false; settlers._remove(g)}]
	b.guests.append(g)
