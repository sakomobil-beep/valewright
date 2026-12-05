class_name Barracks
# Kaserne (eigener Entwurf, aus Code gebaut – Kingman, 05.12.): niedriges Langhaus mit Steinsockel,
# Fachwerk und rotem Ziegeldach mit zwei richtigen Giebeln; davor ein umzäunter Übungshof
# mit drei Strohpuppen, Waffenständer, Zielscheibe und Wimpel. Vorn ist +z (Tor).

const STONE := Color(0.55, 0.53, 0.5)
const STONE2 := Color(0.46, 0.44, 0.42)
const DARKWOOD := Color(0.32, 0.21, 0.13)
const WOOD := Color(0.5, 0.35, 0.2)
const RAIL := Color(0.58, 0.42, 0.26)
const PLASTER := Color(0.95, 0.9, 0.78)
const BEAM := Color(0.62, 0.2, 0.14)
const ROOF := Color(0.8, 0.32, 0.17)
const IRON := Color(0.35, 0.36, 0.38)
const STRAW := Color(0.86, 0.72, 0.36)
const EARTH := Color(0.52, 0.43, 0.32)
const HZ := -1.35   # Mitte des Langhauses

# Strohpuppen (lokal x, z) und die Übungsplätze davor
const DUMMIES := [[0.75, 0.25], [1.35, 0.25], [1.95, 0.25]]
const DRILL_Z := 0.95
const HALL := 1.28   # Haus im Verhältnis zum Hof (Kingman: „noch etwas größer“)
const IN := 1.22   # innerer Maßstab

static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Kaserne"
	var r := Node3D.new()   # innen größer, damit sie neben den anderen Gebäuden nicht mickrig wirkt
	r.name = "Bau"
	r.scale = Vector3.ONE * IN
	root.add_child(r)
	var M := Sawmill.mat
	var h := Sawmill.node(r, "Haus", Vector3(0, 0, -0.6 + HALL * 0.6))   # Haus größer, Vorderwand bleibt am Hof
	h.scale = Vector3.ONE * HALL
	_hall(h, M)
	_yard(r, M)
	return root

static func _hall(r: Node3D, M: Callable) -> void:
	var W := 3.6
	var D := 1.5
	# Steinsockel mit versetzten Quadern
	Sawmill.box(r, Vector3(W, 0.5, D), Vector3(0, 0.25, HZ), M.call(STONE2))
	for lay in 3:
		for i in 13:
			var x := -1.68 + i * 0.28 + (0.14 if lay % 2 else 0.0)
			if x > 1.7: continue
			for sz in [-1, 1]:
				if sz == 1 and absf(x) < 0.34: continue   # Tür
				Sawmill.box(r, Vector3(0.26, 0.155, 0.06), Vector3(x, 0.085 + lay * 0.165, HZ + sz * (D / 2 + 0.01)), M.call(STONE if (i + lay) % 3 else STONE2.lightened(0.08)))
		for j in 5:
			for sx in [-1, 1]:
				Sawmill.box(r, Vector3(0.06, 0.155, 0.27), Vector3(sx * (W / 2 + 0.01), 0.085 + lay * 0.165, HZ - 0.6 + j * 0.3 + (0.1 if lay % 2 else 0.0)), M.call(STONE if (j + lay) % 2 else STONE2.lightened(0.08)))
	# Fachwerk-Geschoss
	Sawmill.box(r, Vector3(W + 0.1, 0.6, D + 0.1), Vector3(0, 0.8, HZ), M.call(PLASTER))
	for y in [0.52, 1.08]:
		Sawmill.box(r, Vector3(W + 0.16, 0.06, D + 0.16), Vector3(0, y, HZ), M.call(BEAM))
	for i in 9:
		var x := -1.82 + i * 0.455
		for sz in [-1, 1]:
			Sawmill.box(r, Vector3(0.06, 0.6, 0.04), Vector3(x, 0.8, HZ + sz * (D / 2 + 0.06)), M.call(BEAM))
	for z in [-0.78, -0.26, 0.26, 0.78]:
		for sx in [-1, 1]:
			Sawmill.box(r, Vector3(0.04, 0.6, 0.06), Vector3(sx * (W / 2 + 0.06), 0.8, HZ + z), M.call(BEAM))
	for d in [[-1.59, 1], [1.59, -1]]:   # Streben an den Ecken
		Sawmill.box(r, Vector3(0.05, 0.68, 0.03), Vector3(d[0], 0.8, HZ + D / 2 + 0.065), M.call(BEAM), Vector3(0, 0, d[1] * 0.62))
	# Fenster mit grünen Läden
	for x in [-1.14, -0.68, 0.68, 1.14]:
		Sawmill.box(r, Vector3(0.2, 0.24, 0.02), Vector3(x, 0.82, HZ + D / 2 + 0.065), M.call(Color(0.12, 0.16, 0.24)))
		for sx in [-1, 1]:
			Sawmill.box(r, Vector3(0.07, 0.26, 0.025), Vector3(x + sx * 0.14, 0.82, HZ + D / 2 + 0.07), M.call(Color(0.25, 0.4, 0.3)))
	# Tor mit Eisenbeschlägen, Sturz und Wappenschild
	Sawmill.box(r, Vector3(0.56, 0.72, 0.05), Vector3(0, 0.36, HZ + D / 2 + 0.03), M.call(DARKWOOD))
	Sawmill.box(r, Vector3(0.02, 0.7, 0.06), Vector3(0, 0.36, HZ + D / 2 + 0.035), M.call(DARKWOOD.darkened(0.3)))
	for y in [0.16, 0.54]:
		Sawmill.box(r, Vector3(0.58, 0.035, 0.06), Vector3(0, y, HZ + D / 2 + 0.04), M.call(IRON, 0.5, 0.6))
	Sawmill.box(r, Vector3(0.76, 0.1, 0.1), Vector3(0, 0.77, HZ + D / 2 + 0.05), M.call(STONE))
	for sx in [-1, 1]:
		Sawmill.box(r, Vector3(0.1, 0.74, 0.1), Vector3(sx * 0.33, 0.37, HZ + D / 2 + 0.05), M.call(STONE))
	var sh := Sawmill.cyl(r, 0.14, 0.14, 0.03, Vector3(0, 0.98, HZ + D / 2 + 0.09), M.call(Color(0.62, 0.12, 0.1)), Vector3(PI / 2, 0, 0), 12)
	Sawmill.box(sh, Vector3(0.03, 0.035, 0.22), Vector3.ZERO + Vector3(0, 0.02, 0), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6))
	Sawmill.box(sh, Vector3(0.22, 0.035, 0.03), Vector3(0, 0.02, 0), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6))
	# Vordach über dem Tor
	Sawmill.box(r, Vector3(0.95, 0.05, 0.42), Vector3(0, 1.2, HZ + D / 2 + 0.24), M.call(ROOF.darkened(0.1)), Vector3(deg_to_rad(24), 0, 0))
	for sx in [-1, 1]:
		Sawmill.box(r, Vector3(0.05, 0.05, 0.42), Vector3(sx * 0.42, 1.0, HZ + D / 2 + 0.2), M.call(DARKWOOD), Vector3(deg_to_rad(-38), 0, 0))
	# Satteldach mit Ziegelreihen, First längs – beide Giebel voll ausgebaut
	for sz in [-1, 1]:
		var rf := Sawmill.box(r, Vector3(W + 0.42, 0.06, 1.26), Vector3(0, 1.47, HZ + sz * 0.47), M.call(ROOF), Vector3(sz * deg_to_rad(40), 0, 0))
		for k in 7:
			Sawmill.box(rf, Vector3(W + 0.42, 0.025, 0.03), Vector3(0, 0.04, -0.56 + k * 0.18), M.call(ROOF.darkened(0.18)))
	Sawmill.box(r, Vector3(W + 0.46, 0.08, 0.1), Vector3(0, 1.88, HZ), M.call(ROOF.darkened(0.25)))
	for sx in [-1, 1]:
		for k in 6:
			var w := 1.5 - k * 0.255
			Sawmill.box(r, Vector3(0.04, 0.125, w), Vector3(sx * (W / 2 + 0.03), 1.16 + k * 0.122, HZ), M.call(PLASTER))
		# Giebelbalken und rundes Giebelfenster
		Sawmill.box(r, Vector3(0.05, 0.62, 0.05), Vector3(sx * (W / 2 + 0.06), 1.4, HZ), M.call(BEAM))
		Sawmill.cyl(r, 0.09, 0.09, 0.03, Vector3(sx * (W / 2 + 0.07), 1.36, HZ), M.call(Color(0.12, 0.16, 0.24)), Vector3(0, 0, PI / 2), 10)
	# Schornstein
	Sawmill.box(r, Vector3(0.24, 0.6, 0.24), Vector3(-1.1, 1.75, HZ - 0.3), M.call(STONE2))
	Sawmill.box(r, Vector3(0.3, 0.06, 0.3), Vector3(-1.1, 2.06, HZ - 0.3), M.call(STONE))
	# Fackeln neben dem Tor
	for sx in [-1, 1]:
		Sawmill.cyl(r, 0.02, 0.02, 0.26, Vector3(sx * 0.5, 0.82, HZ + D / 2 + 0.12), M.call(DARKWOOD), Vector3(deg_to_rad(18), 0, 0), 6)
		var fl := StandardMaterial3D.new()
		fl.albedo_color = Color(1.0, 0.62, 0.15)
		fl.emission_enabled = true
		fl.emission = Color(1.0, 0.5, 0.1)
		fl.emission_energy_multiplier = 2.5
		Sawmill.cyl(r, 0.0, 0.04, 0.1, Vector3(sx * 0.5, 0.99, HZ + D / 2 + 0.16), fl, Vector3.ZERO, 6)

static func _yard(r: Node3D, M: Callable) -> void:
	var y := Sawmill.node(r, "Hof", Vector3.ZERO)
	# gestampfte Erde, Weg vom Tor zur Tür
	Sawmill.box(y, Vector3(4.5, 0.04, 3.05), Vector3(0, 0.02, 0.95), M.call(EARTH))
	Sawmill.box(y, Vector3(0.6, 0.045, 3.0), Vector3(0, 0.022, 0.95), M.call(EARTH.lightened(0.12)))
	# Zaun: Pfosten und zwei Riegel, vorn das Tor
	var X := 2.2
	var Z0 := -0.52
	var Z1 := 2.45
	for sx in [-1, 1]:
		for i in 8:
			var z := Z0 + i * (Z1 - Z0) / 7.0
			Sawmill.box(y, Vector3(0.08, 0.5, 0.08), Vector3(sx * X, 0.25, z), M.call(WOOD))
		for h in [0.2, 0.4]:
			Sawmill.box(y, Vector3(0.04, 0.06, Z1 - Z0), Vector3(sx * X, h, (Z0 + Z1) / 2), M.call(RAIL))
		for i in 4:
			var x: float = sx * (0.62 + i * (X - 0.62) / 4.0)
			Sawmill.box(y, Vector3(0.08, 0.5, 0.08), Vector3(x, 0.25, Z1), M.call(WOOD))
		for h in [0.2, 0.4]:
			Sawmill.box(y, Vector3(X - 0.62, 0.06, 0.04), Vector3(sx * (X + 0.62) / 2, h, Z1), M.call(RAIL))
		# Torpfosten
		Sawmill.box(y, Vector3(0.12, 1.15, 0.12), Vector3(sx * 0.62, 0.575, Z1), M.call(DARKWOOD))
	Sawmill.box(y, Vector3(1.5, 0.1, 0.12), Vector3(0, 1.16, Z1), M.call(DARKWOOD))
	var gs := Sawmill.cyl(y, 0.13, 0.13, 0.03, Vector3(0, 0.98, Z1 + 0.02), M.call(Color(0.62, 0.12, 0.1)), Vector3(PI / 2, 0, 0), 12)
	Sawmill.box(gs, Vector3(0.2, 0.035, 0.03), Vector3(0, 0.02, 0), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6), Vector3(0, PI / 4, 0))
	Sawmill.box(gs, Vector3(0.2, 0.035, 0.03), Vector3(0, 0.02, 0), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6), Vector3(0, -PI / 4, 0))
	# drei Strohpuppen
	for i in DUMMIES.size():
		_dummy(y, Vector3(DUMMIES[i][0], 0, DUMMIES[i][1]), M, i)
	# Waffenständer links am Haus
	var ws := Sawmill.node(y, "Staender", Vector3(-1.35, 0, -0.3))
	for sx in [-1, 1]:
		Sawmill.box(ws, Vector3(0.06, 0.62, 0.06), Vector3(sx * 0.42, 0.31, 0), M.call(DARKWOOD))
	for h in [0.22, 0.56]:
		Sawmill.box(ws, Vector3(0.9, 0.05, 0.05), Vector3(0, h, 0), M.call(WOOD))
	for i in 4:
		var x := -0.3 + i * 0.2
		if i % 2 == 0:   # Schwert
			Sawmill.box(ws, Vector3(0.035, 0.5, 0.012), Vector3(x, 0.4, 0.05), M.call(Color(0.75, 0.77, 0.8), 0.35, 0.7), Vector3(deg_to_rad(-8), 0, 0))
			Sawmill.box(ws, Vector3(0.12, 0.025, 0.025), Vector3(x, 0.62, 0.085), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6))
			Sawmill.box(ws, Vector3(0.03, 0.1, 0.03), Vector3(x, 0.68, 0.095), M.call(DARKWOOD))
		else:   # Speer
			Sawmill.cyl(ws, 0.015, 0.015, 1.05, Vector3(x, 0.52, 0.05), M.call(WOOD), Vector3(deg_to_rad(-6), 0, 0), 6)
			Sawmill.cyl(ws, 0.0, 0.03, 0.1, Vector3(x, 1.09, -0.01), M.call(Color(0.75, 0.77, 0.8), 0.35, 0.7), Vector3(deg_to_rad(-6), 0, 0), 6)
	# Schilde am Zaun
	for i in 2:
		var sd := Sawmill.cyl(y, 0.15, 0.15, 0.03, Vector3(-X + 0.07, 0.3, 0.25 + i * 0.45), M.call(Color(0.2, 0.32, 0.55) if i else Color(0.62, 0.12, 0.1)), Vector3(0, 0, PI / 2), 12)
		Sawmill.cyl(sd, 0.04, 0.04, 0.05, Vector3.ZERO, M.call(IRON, 0.5, 0.6), Vector3.ZERO, 8)
	# Zielscheibe auf Dreibein (für die Bogenschützen später)
	var tg := Sawmill.node(y, "Scheibe", Vector3(-1.75, 0, 1.75), Vector3(0, deg_to_rad(90), 0))
	for sx in [-1, 1]:
		Sawmill.box(tg, Vector3(0.04, 0.8, 0.04), Vector3(sx * 0.16, 0.38, -0.08), M.call(WOOD), Vector3(deg_to_rad(-12), 0, sx * deg_to_rad(-10)))
	Sawmill.box(tg, Vector3(0.04, 0.8, 0.04), Vector3(0, 0.36, -0.26), M.call(WOOD), Vector3(deg_to_rad(22), 0, 0))
	var cols := [STRAW, Color(0.85, 0.2, 0.15), Color(0.95, 0.95, 0.9), Color(0.85, 0.2, 0.15)]
	for k in 4:
		Sawmill.cyl(tg, 0.26 - k * 0.065, 0.26 - k * 0.065, 0.06 + k * 0.01, Vector3(0, 0.55, 0), M.call(cols[k]), Vector3(deg_to_rad(78), 0, 0), 14)
	# Fass, Bank und Wimpel
	Sawmill.cyl(y, 0.13, 0.11, 0.3, Vector3(-0.62, 0.15, -0.36), M.call(WOOD.darkened(0.15)), Vector3.ZERO, 10)
	for h in [0.07, 0.23]:
		Sawmill.cyl(y, 0.135, 0.135, 0.025, Vector3(-0.62, h, -0.36), M.call(IRON, 0.5, 0.6), Vector3.ZERO, 10)
	Sawmill.box(y, Vector3(0.7, 0.04, 0.18), Vector3(1.35, 0.2, -0.38), M.call(WOOD))
	for sx in [-1, 1]:
		Sawmill.box(y, Vector3(0.05, 0.2, 0.16), Vector3(1.35 + sx * 0.28, 0.1, -0.38), M.call(DARKWOOD))
	Sawmill.cyl(y, 0.025, 0.03, 2.3, Vector3(-X + 0.02, 1.15, Z1 - 0.02), M.call(DARKWOOD), Vector3.ZERO, 6)
	var fm := StandardMaterial3D.new()   # eigenes Material: military.gd färbt die Fahne in der Besitzerfarbe
	fm.albedo_color = Color(0.72, 0.14, 0.12)
	fm.roughness = 0.9
	var fl := Sawmill.box(y, Vector3(0.5, 0.26, 0.02), Vector3(-X + 0.29, 2.12, Z1 - 0.02), fm, Vector3.ZERO, "Fahne")
	Sawmill.box(fl, Vector3(0.5, 0.05, 0.022), Vector3(0, 0, 0), M.call(Color(0.9, 0.8, 0.35)))

static func _dummy(par: Node3D, pos: Vector3, M: Callable, i: int) -> void:
	var d := Sawmill.node(par, "Puppe%d" % i, pos)
	Sawmill.cyl(d, 0.035, 0.045, 1.0, Vector3(0, 0.5, 0), M.call(DARKWOOD), Vector3.ZERO, 6)
	Sawmill.box(d, Vector3(0.3, 0.04, 0.3), Vector3(0, 0.02, 0), M.call(WOOD), Vector3(0, PI / 4, 0))
	Sawmill.box(d, Vector3(0.66, 0.05, 0.05), Vector3(0, 0.78, 0), M.call(WOOD))
	Sawmill.cyl(d, 0.13, 0.15, 0.42, Vector3(0, 0.62, 0), M.call(STRAW), Vector3.ZERO, 10)
	for h in [0.5, 0.74]:
		Sawmill.cyl(d, 0.145, 0.15, 0.03, Vector3(0, h, 0), M.call(Color(0.5, 0.4, 0.25)), Vector3.ZERO, 10)
	for sx in [-1, 1]:
		Sawmill.cyl(d, 0.05, 0.06, 0.2, Vector3(sx * 0.24, 0.78, 0), M.call(STRAW.darkened(0.06)), Vector3(0, 0, PI / 2), 8)
	Sawmill.cyl(d, 0.1, 0.1, 0.2, Vector3(0, 0.96, 0), M.call(STRAW.lightened(0.08)), Vector3.ZERO, 10)
	if i != 1:   # alter Topfhelm
		Sawmill.cyl(d, 0.09, 0.115, 0.1, Vector3(0, 1.08, 0), M.call(IRON, 0.5, 0.6), Vector3.ZERO, 10)
	if i != 0:   # Holzschild am Arm
		var s := Sawmill.cyl(d, 0.14, 0.14, 0.03, Vector3(-0.26, 0.7, 0.09), M.call(WOOD.lightened(0.1)), Vector3(PI / 2, 0, 0), 10)
		Sawmill.cyl(s, 0.04, 0.04, 0.05, Vector3.ZERO, M.call(IRON, 0.5, 0.6), Vector3.ZERO, 8)

# Punkte im Weltmaßstab (b = Gebäude mit node/pos): Übungsplatz i, Puppe i, Haustür, Hoftor
static func _w(b: Dictionary, x: float, z: float) -> Vector3:
	var sc: float = b.node.scale.x * IN
	return b.pos + (Vector3(x, 0, z) * sc).rotated(Vector3.UP, b.node.rotation.y)
static func drill_spot(b: Dictionary, i: int) -> Vector3:
	return _w(b, DUMMIES[i % DUMMIES.size()][0], DRILL_Z)
static func dummy_pos(b: Dictionary, i: int) -> Vector3:
	return _w(b, DUMMIES[i % DUMMIES.size()][0], DUMMIES[i % DUMMIES.size()][1])
static func house_door(b: Dictionary) -> Vector3:
	return _w(b, 0.0, -0.4)
static func gate(b: Dictionary) -> Vector3:
	return _w(b, 0.0, 2.75)
