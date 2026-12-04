extends Node3D
class_name MenuVillage
## Dorf rund ums Haupthaus als Kulisse fürs Hauptmenü und fürs Valewright-Intro (Kingman 05.12.).
## Echte Gebäudemodelle aus dem Spiel, aber reine Kulisse: nichts davon zählt zur Wirtschaft.
## Die Plätze werden auf jeder Karte neu gesucht (eben, trocken, nicht am Berg), Bäume und Felsen weichen.
## Fürs Intro lässt sich jedes Gebäude einzeln „hochziehen“: rise(i, k) mit k von 0 (weg) bis 1 (steht).

const LIST := [["brunnen", 0], ["wohnhaus", 1], ["baeckerei", 0], ["wohnhaus", 2], ["schmied", 0], ["wohnhaus", 3],
	["muehle", 0], ["brauerei", 0], ["wohnhaus", 2], ["markt", 0], ["saegewerk", 0], ["wohnhaus", 1],
	["wachturm", 0], ["bauernhof", 0], ["wohnhaus", 3], ["wohnhaus", 2]]
var items: Array = []   # {hold, pos, r, dust, fired}

func build(main: Node3D) -> void:
	var ter = main.terrain
	var bd = main.builder
	var types: Dictionary = main.economy.data.types
	var placed: Array = [[Vector2.ZERO, 6.5]]   # Haupthaus in der Mitte
	for e in LIST:
		var t: String = e[0]
		if not types.has(t):
			continue
		var rad: float = float(types[t].get("r", 2.0)) + 0.6
		var spot = _spot(ter, placed, rad)
		if spot == null:
			continue
		var p: Vector3 = spot
		placed.append([Vector2(p.x, p.z), rad])
		for k in 60:   # Bäume, Stümpfe, Felsen und Büsche räumen
			var tr = ter.nearest_tree(p, rad + 1.6)
			if tr == null:
				break
			ter.fell_tree(tr, null, true)
		ter.clear_stumps(p, rad + 2.0)
		ter.clear_rocks(p, rad + 1.0)
		ter.clear_undergrowth(p, rad + 1.0)
		var hold := Node3D.new()
		hold.position = p
		hold.rotation.y = atan2(-p.x, -p.z)   # Front zum Haupthaus
		add_child(hold)
		var n: Node3D = bd.model(t, int(e[1]))
		hold.add_child(n)
		if Workshops.has(t) or t in Workshops.DECO_ONLY:   # Zubehör wie im Spiel (Amboss, Fässer, Backtrog …)
			var ws = Workshops.new()
			hold.add_child(ws)
			ws._setup({"type": t, "node": n, "preview": true})
		items.append({"hold": hold, "pos": p, "r": rad, "dust": _dust(p, rad), "fired": false})

# ebenen, trockenen Platz in einer Spirale ums Haupthaus suchen
func _spot(ter, placed: Array, rad: float):
	for i in 700:
		var a := i * 2.39996
		var r := 9.5 + sqrt(float(i)) * 1.25
		if r > 40.0:
			break
		var x := cos(a) * r
		var z := sin(a) * r
		var ok := true
		for q in placed:
			if Vector2(x, z).distance_to(q[0]) < rad + float(q[1]) + 2.4:
				ok = false
				break
		if not ok or ter.mountain(x, z) > 0.15:
			continue
		var lo := 99.0
		var hi := -99.0
		for k in 9:
			var d := Vector2.ZERO if k == 8 else Vector2(cos(k * PI / 4.0), sin(k * PI / 4.0)) * (rad + 0.8)
			var h: float = ter.height(x + d.x, z + d.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
		if lo < 1.0 or hi - lo > 0.45:
			continue
		return Vector3(x, (lo + hi) * 0.5 - 0.03, z)
	return null

func _dust(p: Vector3, rad: float) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.one_shot = true
	d.emitting = false
	d.amount = 34
	d.lifetime = 1.5
	d.explosiveness = 0.92
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	d.emission_ring_axis = Vector3.UP
	d.emission_ring_radius = rad
	d.emission_ring_inner_radius = rad * 0.6
	d.emission_ring_height = 0.1
	d.direction = Vector3.UP
	d.spread = 75.0
	d.initial_velocity_min = 0.8
	d.initial_velocity_max = 2.2
	d.gravity = Vector3(0, -0.4, 0)
	d.damping_min = 1.2
	d.damping_max = 2.4
	d.scale_amount_min = 0.7
	d.scale_amount_max = 1.6
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = m
	d.mesh = sm
	var g := Gradient.new()
	g.set_color(0, Color(0.86, 0.78, 0.62, 0.6))
	g.set_color(1, Color(0.86, 0.78, 0.62, 0.0))
	d.color_ramp = g
	d.position = p + Vector3(0, 0.3, 0)
	add_child(d)
	return d

func count() -> int:
	return items.size()

# Gebäude i hochziehen: wächst aus dem Boden, federt kurz über, Staub wirbelt auf
func rise(i: int, k: float) -> bool:
	var it: Dictionary = items[i]
	var hold: Node3D = it.hold
	hold.visible = k > 0.0
	if k <= 0.0:
		it.fired = false
		return false
	k = clampf(k, 0.0, 1.0)
	var c := 2.2
	var y := 1.0 + (c + 1.0) * pow(k - 1.0, 3) + c * pow(k - 1.0, 2)   # überschwingend
	var w := 0.82 + 0.18 * (k * k * (3.0 - 2.0 * k))
	hold.scale = Vector3(w, maxf(0.02, y), w)
	if not it.fired:
		it.fired = true
		it.dust.restart()
		it.dust.emitting = true
		return true   # gerade ausgelöst (für den Ton)
	return false

func set_all(k: float) -> void:
	for i in items.size():
		rise(i, k)
		if k >= 1.0:
			items[i].dust.emitting = false
