extends Node3D
# Tiere & Boote: Vogelschwärme über dem Wald, Rehe auf Lichtungen, Boote auf Fluss und Seen

var terrain
var settlers
var economy
var _birds: Array = []    # {node, wings, c, r, h, a, sp}
var _deer: Array = []     # {node, legs, head, target, state, t}
var _boats: Array = []    # {node, oars, kind, s, dir, lake}

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(col)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _ready() -> void:
	call_deferred("_spawn_all")

# ---------- Fischgründe wie addFish im Browser: Ringe, springende Fische, 6 Fische, wachsen nach ----------
var fish_spots: Array = []
func _add_fish(x: float, z: float) -> void:
	if terrain.height(x, z) > terrain.WATER_Y - 0.5:
		return
	var g := Node3D.new()
	add_child(g)
	g.position = Vector3(x, terrain.WATER_Y + 0.03, z)
	var rings: Array = []
	for k in 2:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.5
		tm.outer_radius = 0.62
		tm.rings = 20
		tm.ring_segments = 3
		r.mesh = tm
		r.scale = Vector3(1, 0.05, 1)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.95, 1.0, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		r.material_override = m
		g.add_child(r)
		rings.append(r)
	var fish := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.14
	cm.height = 0.55
	cm.radial_segments = 5
	fish.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.55, 0.62, 0.68)
	fm.metallic = 0.4
	fish.material_override = fm
	fish.visible = false
	g.add_child(fish)
	fish_spots.append({"pos": Vector3(x, 0, z), "g": g, "rings": rings, "fish": fish, "amount": 6, "max": 6, "reserved": false, "regen": 0.0, "jump": randf() * 5.0, "jt": 0.0, "ja": 0.0})

func _fish_step(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var tf: float = economy.tf() if economy else 1.0
	for f in fish_spots:
		if f.amount < f.max:
			f.regen += dt
			if f.regen > 90.0 * tf:
				f.regen = 0.0
				f.amount += 1
		var k: float = float(f.amount) / f.max
		for i in 2:
			var ph := fmod(now * 0.5 + i * 0.5, 1.0)
			var r: MeshInstance3D = f.rings[i]
			var sc := 0.4 + ph * 1.6 * (0.3 + k)
			r.scale = Vector3(sc, 0.05, sc)
			r.material_override.albedo_color.a = 0.45 * (1.0 - ph) * (1.0 if k > 0 else 0.0)
		f.jump -= dt
		if f.jump < 0 and f.amount > 0:
			f.jump = 3.0 + randf() * 6.0
			f.jt = 0.0
			f.fish.visible = true
			f.ja = randf() * 6.0
		if f.fish.visible:
			f.jt += dt
			var u: float = f.jt / 0.8
			f.fish.position = Vector3(cos(f.ja) * (u - 0.5) * 1.2, sin(u * PI) * 0.9, sin(f.ja) * (u - 0.5) * 1.2)
			f.fish.rotation = Vector3(0, -f.ja, PI / 2 + (0.5 - u) * 2.0)
			if u >= 1.0:
				f.fish.visible = false

func _spawn_all() -> void:
	var half: float = terrain.SIZE * 0.5
	var z := -half + 10.0
	while z <= half - 10.0:
		_add_fish(terrain.river_x(z), z)
		z += 22.0
	for l in terrain.lakes:
		_add_fish(l.p.x, l.p.y)
		if l.r > 9.0:
			_add_fish(l.p.x + l.r * 0.45, l.p.y - l.r * 0.2)
			_add_fish(l.p.x - l.r * 0.4, l.p.y + l.r * 0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(terrain.world_seed) + 501
	var sc: float = terrain.SIZE / 360.0
	# Vogelschwärme kreisen über Waldstücken
	for f in int(4 * sc):
		var t = terrain.trees[rng.randi() % terrain.trees.size()] if terrain.trees.size() else null
		var c: Vector3 = t.pos if t else Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
		for k in rng.randi_range(4, 7):
			_birds.append(_make_bird(c, rng))
	# Rehe in kleinen Gruppen an Waldrändern, weit weg vom Startplatz
	var groups := 0
	for tries in 200:
		if groups >= int(5 * sc):
			break
		var t = terrain.trees[rng.randi() % terrain.trees.size()] if terrain.trees.size() else null
		if t == null or Vector2(t.pos.x, t.pos.z).length() < 60.0:
			continue
		groups += 1
		for k in rng.randi_range(2, 3):
			var p: Vector3 = t.pos + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
			if terrain.height(p.x, p.z) < terrain.WATER_Y + 0.5:
				continue
			_deer.append(_make_deer(p, k == 0, rng))

# ---------- Vögel ----------
# Singvogel/Krähe: runder Körper, Kopf mit Schnabel und Augen, Flügel aus zwei Gliedern, Schwanzfächer (fliegt Richtung -z)
func _make_bird(c: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var dark: bool = rng.randf() < 0.7
	var col := Color(0.16, 0.15, 0.15) if dark else Color(0.5, 0.38, 0.27)
	var belly := col.lightened(0.18) if dark else Color(0.82, 0.72, 0.58)
	var fm := Farms._m(col, 0.7)
	Farms._p(n, Farms._cap(0.07, 0.32), Vector3.ZERO, fm, Vector3(PI / 2, 0, 0))
	Farms._p(n, Farms._sph(0.06, 8), Vector3(0, -0.025, -0.02), Farms._m(belly), Vector3.ZERO, Vector3(1, 0.8, 1.6))
	Farms._p(n, Farms._sph(0.065, 10), Vector3(0, 0.035, -0.17), fm)
	Farms._p(n, Farms._cyl(0.0, 0.022, 0.08, 6), Vector3(0, 0.03, -0.25), Farms._m(Color(0.25, 0.22, 0.18) if dark else Color(0.85, 0.65, 0.25)), Vector3(-PI / 2, 0, 0))
	for sx in [-1, 1]:
		Farms._p(n, Farms._sph(0.012, 6), Vector3(sx * 0.045, 0.05, -0.2), Farms._m(Color(0.05, 0.05, 0.05), 0.2))
	Farms._p(n, Farms._box(0.12, 0.012, 0.14), Vector3(0, 0.0, 0.2), fm, Vector3(0.1, 0, 0))   # Schwanzfächer
	var wings: Array = []
	for sx in [-1, 1]:
		var w := Node3D.new()
		w.position = Vector3(sx * 0.05, 0.03, -0.03)
		n.add_child(w)
		Farms._p(w, Farms._sph(0.1, 8), Vector3(sx * 0.12, 0, 0.01), fm, Vector3.ZERO, Vector3(1.25, 0.12, 0.6))
		var tip := Node3D.new()
		tip.position = Vector3(sx * 0.24, 0, 0)
		w.add_child(tip)
		Farms._p(tip, Farms._sph(0.1, 8), Vector3(sx * 0.1, 0, 0.04), fm, Vector3(0, sx * 0.35, 0), Vector3(1.1, 0.1, 0.45))
		wings.append([w, tip])
	n.scale = Vector3.ONE * 1.15
	return {"node": n, "wl": wings[1][0], "wr": wings[0][0], "tl": wings[1][1], "tr": wings[0][1], "c": c, "r": rng.randf_range(6.0, 14.0), "h": rng.randf_range(14.0, 22.0),
		"a": rng.randf() * TAU, "sp": rng.randf_range(0.35, 0.6) * (1.0 if rng.randf() < 0.5 else -1.0), "ph": rng.randf() * 10.0}

# ---------- Rehe ----------
# Reh wie im Odenwald: schlanker rotbrauner Körper, heller Bauch, weißer Spiegel mit Wedel, langer Hals,
# schmaler Kopf mit dunkler Nase, große Lauscher, Augen, Gelenkbeine mit Knie und schwarzen Hufen; Bock mit Gehörn
func _make_deer(p: Vector3, buck: bool, rng: RandomNumberGenerator) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var fur := Farms._m(Color(0.56, 0.32, 0.17).lerp(Color(0.5, 0.33, 0.2), rng.randf() * 0.5), 0.95)
	var light := Farms._m(Color(0.86, 0.76, 0.6), 0.95)
	var white := Farms._m(Color(0.96, 0.94, 0.9), 0.95)
	var dark := Farms._m(Color(0.12, 0.09, 0.07), 0.4)
	var hoof := Farms._m(Color(0.16, 0.12, 0.1), 0.5)
	# Rumpf: Rücken leicht abfallend, Brust vorn, kräftige Keule hinten, heller Bauch
	Farms._p(n, Farms._cap(0.155, 0.86), Vector3(0, 0.8, 0.0), fur, Vector3(PI / 2 - 0.06, 0, 0), Vector3(0.88, 1.0, 1.0))
	Farms._p(n, Farms._sph(0.17, 12), Vector3(0, 0.82, 0.27), fur, Vector3.ZERO, Vector3(0.85, 1.0, 1.0))
	Farms._p(n, Farms._sph(0.18, 12), Vector3(0, 0.79, -0.27), fur, Vector3.ZERO, Vector3(0.95, 1.0, 1.05))
	Farms._p(n, Farms._cap(0.1, 0.55), Vector3(0, 0.68, 0.02), light, Vector3(PI / 2, 0, 0), Vector3(1.2, 1.0, 0.7))
	Farms._p(n, Farms._sph(0.13, 10), Vector3(0, 0.82, -0.4), white, Vector3.ZERO, Vector3(1.0, 1.05, 0.4))   # Spiegel
	var tail := Node3D.new()
	tail.position = Vector3(0, 0.9, -0.44)
	n.add_child(tail)
	Farms._p(tail, Farms._sph(0.045, 8), Vector3(0, -0.03, -0.02), white, Vector3.ZERO, Vector3(1, 1.4, 0.8))
	# Hals mit Kopf (dreht sich beim Äsen nach unten)
	var neck := Node3D.new()
	neck.position = Vector3(0, 0.88, 0.36)
	n.add_child(neck)
	Farms._p(neck, Farms._cap(0.06, 0.44), Vector3(0, 0.16, 0.06), fur, Vector3(0.45, 0, 0))
	Farms._p(neck, Farms._cap(0.05, 0.3), Vector3(0, 0.12, 0.1), light, Vector3(0.45, 0, 0), Vector3(1, 1, 0.6))
	var head := Node3D.new()
	head.position = Vector3(0, 0.36, 0.14)
	head.scale = Vector3.ONE * 0.88
	neck.add_child(head)
	Farms._p(head, Farms._sph(0.085, 12), Vector3(0, 0, 0), fur, Vector3.ZERO, Vector3(0.95, 1.0, 1.1))
	Farms._p(head, Farms._cap(0.055, 0.2), Vector3(0, -0.035, 0.1), fur, Vector3(PI / 2 + 0.25, 0, 0))   # Schnauze
	Farms._p(head, Farms._sph(0.038, 8), Vector3(0, -0.06, 0.19), dark, Vector3.ZERO, Vector3(1.1, 0.8, 0.8))   # Nase
	Farms._p(head, Farms._sph(0.035, 8), Vector3(0, -0.085, 0.15), white, Vector3.ZERO, Vector3(1.2, 0.6, 1.0))   # helles Kinn
	for sx in [-1, 1]:
		Farms._p(head, Farms._sph(0.019, 8), Vector3(sx * 0.062, 0.02, 0.06), dark)   # Augen
		var ear := Node3D.new()
		ear.position = Vector3(sx * 0.06, 0.07, -0.02)
		ear.rotation = Vector3(-0.2, 0, -sx * 0.75)
		head.add_child(ear)
		Farms._p(ear, Farms._sph(0.06, 8), Vector3(0, 0.06, 0), fur, Vector3.ZERO, Vector3(0.6, 1.25, 0.22))
		Farms._p(ear, Farms._sph(0.045, 8), Vector3(0, 0.06, 0.012), light, Vector3.ZERO, Vector3(0.55, 1.1, 0.12))
		if buck:   # Gehörn mit drei Enden
			var ant := Node3D.new()
			ant.position = Vector3(sx * 0.035, 0.07, 0.01)
			ant.rotation = Vector3(-0.15, 0, -sx * 0.18)
			head.add_child(ant)
			var bone := Farms._m(Color(0.78, 0.7, 0.55), 0.6)
			Farms._p(ant, Farms._cyl(0.012, 0.02, 0.22, 6), Vector3(0, 0.11, 0), bone)
			Farms._p(ant, Farms._cyl(0.006, 0.012, 0.08, 6), Vector3(0, 0.12, 0.04), bone, Vector3(0.9, 0, 0))
			Farms._p(ant, Farms._cyl(0.005, 0.01, 0.07, 6), Vector3(0, 0.2, -0.03), bone, Vector3(-0.8, 0, 0))
			Farms._p(ant, Farms._sph(0.024, 6), Vector3(0, 0.0, 0), bone, Vector3.ZERO, Vector3(1, 0.6, 1))   # Rose
	# Läufe: Oberschenkel + Knie-Gelenk + schlanker Unterlauf + Huf
	var legs: Array = []
	var knees: Array = []
	for q in [[0.09, 0.3, true], [-0.09, 0.3, true], [0.09, -0.3, false], [-0.09, -0.3, false]]:
		var lg := Node3D.new()
		lg.position = Vector3(q[0], 0.74, q[1])
		n.add_child(lg)
		var front: bool = q[2]
		Farms._p(lg, Farms._cap(0.045 if front else 0.065, 0.36), Vector3(0, -0.14, 0.0 if front else -0.02), fur)
		var kn := Node3D.new()
		kn.position = Vector3(0, -0.33, 0.0 if front else -0.03)
		lg.add_child(kn)
		Farms._p(kn, Farms._cyl(0.022, 0.03, 0.36, 8), Vector3(0, -0.18, 0), fur)
		Farms._p(kn, Farms._cyl(0.026, 0.03, 0.05, 8), Vector3(0, -0.385, 0.01), hoof)
		legs.append(lg)
		knees.append(kn)
	n.position = p
	n.position.y = terrain.height(p.x, p.z)
	n.rotation.y = rng.randf() * TAU
	n.scale = Vector3.ONE * (1.2 if buck else 1.08)
	return {"node": n, "neck": neck, "head": head, "tail": tail, "legs": legs, "knees": knees, "home": p, "target": p, "state": "graze", "t": rng.randf_range(1, 5), "ph": rng.randf() * 5.0}

# ---------- Boote ----------
# Ruderboot aus Planken: spitzer Bug, Spiegelheck, Spanten, Ruderbank, Dollborde
func _hull_pt(z: float, f: float, side: float) -> Vector3:
	# z: -1.2 (Heck) … 1.35 (Bug); f: 0 = Kiel … 1 = Bordkante
	var u := clampf((z + 1.2) / 2.55, 0.0, 1.0)
	var hw := 0.5 * (1.0 - pow(maxf(u - 0.45, 0.0) / 0.55, 1.6)) * (0.82 + 0.18 * sin(u * PI))
	var sheer := 0.4 + pow(u, 3.0) * 0.22 + (1.0 - u) * 0.04
	var y := f * sheer
	var w := hw * (0.35 + 0.65 * sin(f * PI * 0.5))
	return Vector3(w * side, y, z)

func _hull_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [Color(0.47, 0.31, 0.18), Color(0.55, 0.37, 0.21), Color(0.5, 0.33, 0.19), Color(0.58, 0.4, 0.23)]
	var NZ := 16
	var strakes := 4
	for side in [-1.0, 1.0]:
		for k in strakes:
			for i in NZ:
				var z0 := -1.2 + 2.55 * i / NZ
				var z1 := -1.2 + 2.55 * (i + 1) / NZ
				var f0 := float(k) / strakes
				var f1 := float(k + 1) / strakes
				var a := _hull_pt(z0, f0, side); var b := _hull_pt(z1, f0, side)
				var c := _hull_pt(z0, f1, side); var e := _hull_pt(z1, f1, side)
				var col: Color = cols[k]
				for tri in [[a, b, c], [b, e, c]]:
					var nrm: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized() * side
					st.set_color(col); st.set_normal(nrm)
					for v in tri: st.add_vertex(v)
	# Boden zwischen den Kielplanken
	for i in NZ:
		var z0 := -1.2 + 2.55 * i / NZ
		var z1 := -1.2 + 2.55 * (i + 1) / NZ
		var a := _hull_pt(z0, 0, -1); var b := _hull_pt(z1, 0, -1); var c := _hull_pt(z0, 0, 1); var e := _hull_pt(z1, 0, 1)
		for tri in [[a, c, b], [b, c, e]]:
			st.set_color(Color(0.36, 0.24, 0.14)); st.set_normal(Vector3.UP)
			for v in tri: st.add_vertex(v)
	# Spiegelheck
	for k in strakes:
		var f0 := float(k) / strakes
		var f1 := float(k + 1) / strakes
		var a := _hull_pt(-1.2, f0, -1); var b := _hull_pt(-1.2, f0, 1); var c := _hull_pt(-1.2, f1, -1); var e := _hull_pt(-1.2, f1, 1)
		for tri in [[a, b, c], [b, e, c]]:
			st.set_color(cols[(k + 1) % 4]); st.set_normal(Vector3.BACK)
			for v in tri: st.add_vertex(v)
	return st.commit()

func _make_boat(d: Dictionary) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var hull := MeshInstance3D.new()
	hull.mesh = _hull_mesh()
	var hm := StandardMaterial3D.new()
	hm.vertex_color_use_as_albedo = true
	hm.roughness = 0.9
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	hull.material_override = hm
	n.add_child(hull)
	var dark := Color(0.34, 0.22, 0.12)
	var light := Color(0.66, 0.48, 0.3)
	# Dollbord (Bordkante) als Leisten entlang der Seiten
	for side in [-1.0, 1.0]:
		for i in 8:
			var z0 := -1.2 + 2.55 * i / 8.0
			var z1 := -1.2 + 2.55 * (i + 1) / 8.0
			var a := _hull_pt(z0, 1.0, side)
			var b := _hull_pt(z1, 1.0, side)
			var mid := (a + b) * 0.5
			var len := a.distance_to(b)
			var bx := _box(n, Vector3(0.05, 0.05, len + 0.02), mid + Vector3(0, 0.02, 0), dark)
			bx.look_at_from_position(n.global_position + mid + Vector3(0, 0.02, 0), n.global_position + b + Vector3(0, 0.02, 0), Vector3.UP)
			# Spanten innen
			if i > 0 and i < 7:
				var bot := _hull_pt(z0, 0.0, side)
				var top := _hull_pt(z0, 0.95, side)
				var sp := _box(n, Vector3(0.04, bot.distance_to(top), 0.04), (bot + top) * 0.5 - Vector3(side * 0.03, 0, 0), dark)
				sp.rotation.z = -side * atan2(absf(top.x - bot.x), top.y - bot.y)
	# Steven am Bug, Kiel, Ruderbänke, Bodenbretter
	_box(n, Vector3(0.06, 0.66, 0.08), Vector3(0, 0.32, 1.33), dark, Vector3(-0.25, 0, 0))
	_box(n, Vector3(0.06, 0.06, 2.4), Vector3(0, -0.01, 0.05), dark)
	for zz in [-0.55, 0.25]:
		var hw := absf(_hull_pt(zz, 0.75, 1).x) * 2.0
		_box(n, Vector3(hw, 0.04, 0.22), Vector3(0, 0.3, zz), light)
	_box(n, Vector3(0.5, 0.03, 1.6), Vector3(0, 0.04, -0.05), light.darkened(0.1))
	# Fischer im Boot: Siedlerfigur, sitzend auf der Ruderbank
	var man := Node3D.new()
	man.position = Vector3(0, 0.14, -0.55)
	n.add_child(man)
	var fm: Node3D = load("res://models/w_fischer.glb").instantiate()
	Figure.dress(fm)
	fm.scale = Vector3.ONE * 1.25
	man.add_child(fm)
	for leg in ["leg_l", "leg_r"]:
		var l: Node3D = fm.find_child(leg, true, false)
		if l: l.rotation.x = -1.45
	for arm in ["arm_l", "arm_r"]:
		var ar: Node3D = fm.find_child(arm, true, false)
		if ar: ar.rotation.x = -1.0
	var wk: Node3D = fm.find_child("worker", true, false)
	if wk: wk.position.y = -0.3
	# Riemen mit Blatt, in Dollen
	var oars: Array = []
	for sx in [-1, 1]:
		var o := Node3D.new()
		o.position = Vector3(_hull_pt(-0.2, 1.0, sx).x, 0.45, -0.2)
		n.add_child(o)
		_box(o, Vector3(0.05, 0.12, 0.05), Vector3(0, -0.04, 0), dark)   # Dolle
		_box(o, Vector3(1.4, 0.04, 0.04), Vector3(0.55 * sx, -0.12, 0), Color(0.6, 0.45, 0.28), Vector3(0, 0, -0.22 * sx))
		_box(o, Vector3(0.36, 0.02, 0.13), Vector3(1.2 * sx, -0.27, 0), light, Vector3(0, 0, -0.22 * sx))
		oars.append(o)
	# kleine Fischkiste und Netz
	_box(n, Vector3(0.3, 0.14, 0.24), Vector3(0, 0.12, 0.75), dark)
	_box(n, Vector3(0.28, 0.06, 0.3), Vector3(0.12, 0.08, -0.95), Color(0.72, 0.68, 0.55))
	d.node = n
	d.man = man
	d.oars = oars
	d.t = 0.0
	return d

func _process(dt: float) -> void:
	_fish_step(dt)
	var t := Time.get_ticks_msec() / 1000.0
	# Vögel kreisen und flattern
	for b in _birds:
		b.a += b.sp * dt
		var n: Node3D = b.node
		var p: Vector3 = b.c + Vector3(cos(b.a) * b.r, 0, sin(b.a) * b.r)
		p.y = terrain.height(p.x, p.z) * 0.3 + b.h + sin(t * 0.7 + b.ph) * 1.2
		n.position = p
		n.rotation.y = -b.a + (PI if b.sp > 0 else 0.0)
		var f := sin(t * 11.0 + b.ph) * 0.7
		var g := sin(t * 11.0 + b.ph - 0.8) * 0.45   # Handschwinge folgt etwas später – weicher Flügelschlag
		b.wl.rotation.z = f
		b.wr.rotation.z = -f
		b.tl.rotation.z = g
		b.tr.rotation.z = -g
	# Rehe grasen, ziehen weiter und flüchten vor Menschen
	for d in _deer:
		_deer_step(d, dt, t)
	# Boote der Fischer: rudern zum Fangplatz, angeln, rudern zurück
	for bt in _boats:
		_fisher_boat_step(bt, dt, t)

func _deer_step(d: Dictionary, dt: float, t: float) -> void:
	var n: Node3D = d.node
	var scared := false
	if settlers and Engine.get_process_frames() % 20 == 0:
		for w in settlers.workers:
			if not is_instance_valid(w.node):
				continue
			if w.node.visible and w.node.position.distance_to(n.position) < 12.0:
				scared = true
				var away: Vector3 = (n.position - w.node.position)
				away.y = 0
				d.target = n.position + away.normalized() * 20.0
				d.state = "flee"
				break
	d.t -= dt
	if d.state == "graze" and d.t <= 0.0:
		d.state = "walk"
		var a := randf() * TAU
		d.target = d.home + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 10.0)
	var to: Vector3 = d.target - n.position
	to.y = 0
	if d.state != "graze":
		var sp := 4.5 if d.state == "flee" else 0.8
		if to.length() < 0.3 or terrain.height(n.position.x + to.normalized().x, n.position.z + to.normalized().z) < terrain.WATER_Y + 0.4:
			d.state = "graze"
			d.t = randf_range(4.0, 9.0)
			if d.state == "flee":
				d.home = n.position
		else:
			n.position += to.normalized() * minf(to.length(), sp * dt)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 6.0))
			var k := sin(t * (14.0 if sp > 2.0 else 6.0) + d.ph) * (0.6 if sp > 2.0 else 0.35)
			for i in 4:
				d.legs[i].rotation.x = k if i % 3 == 0 else -k
				# Knie knickt beim Vorschwingen ein (vorn nach hinten, hinten nach vorn)
				var sw: float = d.legs[i].rotation.x
				d.knees[i].rotation.x = (-maxf(0.0, -sw) * 1.4) if i < 2 else (maxf(0.0, sw) * 1.2)
		if d.state == "flee" and to.length() < 1.0:
			d.home = n.position
	if d.state == "graze":
		# äsen: Kopf runter, ab und zu sichern (Kopf hoch, Lauscher drehen)
		var alert: bool = fmod(t * 0.23 + d.ph, 3.0) > 2.55
		d.neck.rotation.x = lerpf(d.neck.rotation.x, (0.05 if alert else 1.1 + sin(t * 1.5 + d.ph) * 0.08), dt * 3.0)
		d.head.rotation.y = lerpf(d.head.rotation.y, sin(t * 0.9 + d.ph) * 0.5 if alert else 0.0, dt * 2.0)
		for i in 4:
			d.legs[i].rotation.x = lerpf(d.legs[i].rotation.x, 0.0, dt * 5.0)
			d.knees[i].rotation.x = lerpf(d.knees[i].rotation.x, 0.0, dt * 5.0)
		d.tail.rotation.x = sin(t * 7.0 + d.ph) * 0.25 if fmod(t + d.ph, 4.0) < 0.8 else 0.0
	else:
		d.neck.rotation.x = lerpf(d.neck.rotation.x, 0.0, dt * 4.0)
	n.position.y = terrain.height(n.position.x, n.position.z)

# Boot gehört zu einer Fischerhütte; liegt am Ufer, bis der Fischer einsteigt
func make_fisher_boat(at: Vector3, yaw: float) -> Dictionary:
	var d := _make_boat({})
	var n: Node3D = d.node
	n.position = Vector3(at.x, terrain.WATER_Y + 0.02, at.z)
	n.rotation.y = yaw
	d.man.visible = false
	# Angelrute mit Schnur
	var rod := Node3D.new()
	rod.position = Vector3(0.15, 0.95, 0.0)
	rod.rotation.x = -0.6
	d.man.add_child(rod)
	_box(rod, Vector3(0.03, 0.03, 1.8), Vector3(0, 0, 0.9), Color(0.45, 0.32, 0.2))
	_box(rod, Vector3(0.01, 1.1, 0.01), Vector3(0, -0.55, 1.8), Color(0.9, 0.9, 0.9), Vector3(0.6, 0, 0))
	rod.visible = false
	d.rod = rod
	# Fang im Boot
	var c := Sprite3D.new()
	c.texture = UiIcons.item_tex("fisch")
	c.pixel_size = 0.006
	c.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	c.position = Vector3(0, 0.6, 0.7)
	c.visible = false
	n.add_child(c)
	d.catch = c
	d.goto = null
	d.fishing = false
	_boats.append(d)
	return d

func _fisher_boat_step(b: Dictionary, dt: float, t: float) -> void:
	var n: Node3D = b.node
	var moving := false
	if b.goto != null:
		var to: Vector3 = b.goto - n.position
		to.y = 0
		if to.length() < 0.3:
			b.goto = null
		else:
			n.position += to.normalized() * minf(to.length(), 1.6 * dt)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 3.0))
			moving = true
	n.position.y = terrain.WATER_Y + 0.02 + sin(t * 1.8 + n.position.x) * 0.04
	n.rotation.z = sin(t * 1.3) * 0.04
	b.rod.visible = b.fishing
	var r := sin(t * 3.0) if moving else 0.0
	for i in 2:
		b.oars[i].rotation.y = r * 0.5 * (1 if i == 0 else -1)
		b.oars[i].rotation.x = (cos(t * 3.0) * 0.15) if moving else 0.0
	if b.fishing:
		b.rod.rotation.x = -0.6 + sin(t * 1.1) * 0.06
