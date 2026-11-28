class_name Well
# Ziehbrunnen im Odenwälder Fachwerkstil (eigener Entwurf, aus Code gebaut):
# runde Bruchsteinmauer, zwei Eichenpfosten mit kleinem Ziegeldach und Fachwerkgiebel,
# Seilwelle mit Kurbel, Eimer am Seil, Wassertrog und Fässer zum Abfüllen.
# Bewegliche Teile (Namen): Welle, Welle/Kurbel, Seil, Eimer, Wasser

const STONE := Color(0.58, 0.55, 0.5)
const STONE2 := Color(0.5, 0.47, 0.43)
const TIMBER := Color(0.3, 0.19, 0.11)
const PLASTER := Color(0.95, 0.9, 0.78)
const ROOF := Color(0.78, 0.3, 0.17)
const WOOD := Color(0.6, 0.42, 0.25)
const WATER := Color(0.25, 0.48, 0.62)
const RIM_Y := 0.85      # Oberkante der Brunnenmauer
const AXLE_Y := 1.75     # Höhe der Seilwelle

static func build() -> Node3D:
	var r := Node3D.new()
	r.name = "Brunnen"
	# Pflaster rund um den Brunnen
	Sawmill.cyl(r, 1.55, 1.6, 0.06, Vector3(0, 0.03, 0), Sawmill.mat(Color(0.55, 0.52, 0.47)), Vector3.ZERO, 18)
	# Brunnenmauer aus Bruchsteinen, zwei Lagen versetzt
	for lay in 4:
		var n := 14
		for i in n:
			var a := (i + (lay % 2) * 0.5) * TAU / n
			var st := Sawmill.box(r, Vector3(0.42, 0.22, 0.24), Vector3(cos(a) * 0.9, 0.11 + lay * 0.2, sin(a) * 0.9), Sawmill.mat(STONE if (i + lay) % 3 else STONE2))
			st.rotation.y = -a + PI / 2
	# Abdeckstein als Ring – der Schacht bleibt offen, man sieht den Eimer hochkommen
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.74
	tm.outer_radius = 1.04
	tm.rings = 18
	tm.ring_segments = 6
	rim.mesh = tm
	rim.material_override = Sawmill.mat(STONE.lightened(0.08))
	rim.scale = Vector3(1, 0.5, 1)
	rim.position = Vector3(0, RIM_Y, 0)
	r.add_child(rim)
	Sawmill.cyl(r, 0.72, 0.72, 0.02, Vector3(0, 0.55, 0), Sawmill.mat(WATER, 0.15), Vector3.ZERO, 16)   # Wasser tief unten
	Sawmill.cyl(r, 0.74, 0.74, 0.5, Vector3(0, 0.6, 0), Sawmill.mat(Color(0.12, 0.1, 0.09)), Vector3.ZERO, 16)   # dunkler Schacht
	# zwei Eichenpfosten mit Kopfbändern
	for x in [-1, 1]:
		Sawmill.box(r, Vector3(0.16, 2.3, 0.16), Vector3(x * 0.95, 1.15 + 0.05, 0), Sawmill.mat(TIMBER))
		for z in [-1, 1]:
			Sawmill.box(r, Vector3(0.08, 0.5, 0.08), Vector3(x * 0.95, 2.05, z * 0.22), Sawmill.mat(TIMBER), Vector3(z * 0.6, 0, 0))
	# Dach: First quer, Fachwerkgiebel vorne und hinten
	Sawmill.box(r, Vector3(2.3, 0.12, 0.12), Vector3(0, 2.32, 0), Sawmill.mat(TIMBER))   # Rähm
	for z in [-1, 1]:
		Sawmill.box(r, Vector3(2.5, 0.07, 1.0), Vector3(0, 2.62, z * 0.42), Sawmill.mat(ROOF, 0.85), Vector3(z * 0.62, 0, 0))
		# Ziegelreihen
		for k in 4:
			Sawmill.box(r, Vector3(2.52, 0.03, 0.05), Vector3(0, 2.56 + k * 0.1, z * (0.78 - k * 0.17)), Sawmill.mat(ROOF.darkened(0.2)), Vector3(z * 0.62, 0, 0))
	for x in [-1, 1]:
		# Giebeldreieck: heller Putz mit dunklen Balken
		var g := Sawmill.box(r, Vector3(0.06, 0.5, 0.9), Vector3(x * 1.08, 2.55, 0), Sawmill.mat(PLASTER))
		g.scale = Vector3(1, 1, 1)
		Sawmill.box(r, Vector3(0.08, 0.6, 0.07), Vector3(x * 1.1, 2.58, 0), Sawmill.mat(TIMBER))
		Sawmill.box(r, Vector3(0.08, 0.07, 0.95), Vector3(x * 1.1, 2.33, 0), Sawmill.mat(TIMBER))
		for z in [-1, 1]:
			Sawmill.box(r, Vector3(0.08, 0.07, 0.55), Vector3(x * 1.1, 2.55, z * 0.2), Sawmill.mat(TIMBER), Vector3(z * 0.7, 0, 0))
	Sawmill.box(r, Vector3(0.05, 0.12, 0.05), Vector3(0, 2.95, 0), Sawmill.mat(Color(0.85, 0.7, 0.2), 0.4, 0.5))   # kleine Wetterfahne
	# Seilwelle mit Kurbel (dreht sich beim Schöpfen)
	var welle := Sawmill.node(r, "Welle", Vector3(0, AXLE_Y, 0))
	Sawmill.cyl(welle, 0.11, 0.11, 1.75, Vector3.ZERO, Sawmill.mat(WOOD), Vector3(0, 0, PI / 2), 10)
	Sawmill.cyl(welle, 0.14, 0.14, 0.3, Vector3.ZERO, Sawmill.mat(Color(0.75, 0.65, 0.45)), Vector3(0, 0, PI / 2), 10)   # aufgewickeltes Seil
	var kurbel := Sawmill.node(welle, "Kurbel", Vector3(1.05, 0, 0))
	Sawmill.box(kurbel, Vector3(0.05, 0.45, 0.06), Vector3(0, -0.2, 0), Sawmill.mat(Color(0.3, 0.3, 0.32), 0.4, 0.6))
	Sawmill.cyl(kurbel, 0.035, 0.035, 0.25, Vector3(0.12, -0.4, 0), Sawmill.mat(WOOD), Vector3(0, 0, PI / 2), 8)   # Griff
	# Seil und Eimer
	var seil := Sawmill.box(r, Vector3(0.025, 1.0, 0.025), Vector3(0, AXLE_Y - 0.5, 0), Sawmill.mat(Color(0.78, 0.68, 0.45)), Vector3.ZERO, "Seil")
	var eimer := Sawmill.node(r, "Eimer", Vector3(0, 0.75, 0))
	Sawmill.cyl(eimer, 0.16, 0.13, 0.25, Vector3(0, 0, 0), Sawmill.mat(WOOD.darkened(0.15)), Vector3.ZERO, 10)
	for y in [-0.07, 0.07]:
		Sawmill.cyl(eimer, 0.165, 0.165, 0.025, Vector3(0, y, 0), Sawmill.mat(Color(0.3, 0.3, 0.32), 0.4, 0.6), Vector3.ZERO, 10)
	Sawmill.cyl(eimer, 0.14, 0.14, 0.01, Vector3(0, 0.1, 0), Sawmill.mat(WATER, 0.15), Vector3.ZERO, 10).name = "Wasser"
	# Trog und Fässer vorne
	Sawmill.box(r, Vector3(1.0, 0.35, 0.4), Vector3(-0.25, 0.18, 1.55), Sawmill.mat(WOOD.darkened(0.2)))
	Sawmill.box(r, Vector3(0.9, 0.02, 0.3), Vector3(-0.25, 0.33, 1.55), Sawmill.mat(WATER, 0.15))
	for i in 2:
		Sawmill.cyl(r, 0.22, 0.2, 0.5, Vector3(1.25 + i * 0.1, 0.25, 1.1 - i * 0.5), Sawmill.mat(WOOD), Vector3.ZERO, 12)
		for y in [0.1, 0.4]:
			Sawmill.cyl(r, 0.23, 0.23, 0.03, Vector3(1.25 + i * 0.1, y, 1.1 - i * 0.5), Sawmill.mat(Color(0.3, 0.3, 0.32), 0.4, 0.6), Vector3.ZERO, 12)
	set_bucket(r, 0.0, 0.0)
	return r

# Eimer hochkurbeln: k 0 = unten im Schacht, 1 = oben an der Welle
static func set_bucket(r: Node3D, k: float, turn: float) -> void:
	var eimer: Node3D = r.get_node_or_null("Eimer")
	var seil: Node3D = r.get_node_or_null("Seil")
	var welle: Node3D = r.get_node_or_null("Welle")
	if eimer == null:
		return
	var y := lerpf(0.55, AXLE_Y - 0.45, k)
	eimer.position.y = y
	var len := AXLE_Y - y - 0.12
	seil.scale.y = maxf(0.02, len)
	seil.position.y = AXLE_Y - len / 2.0
	welle.rotation.x = turn
