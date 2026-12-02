extends Node3D
# Federvieh (Kingman, 02.12.): Enten paddeln in kleinen Gruppen auf dem Wasser, Hühner scharren vor den Wohnhäusern
# und Bauernhöfen. Reine Zierde – kostet nichts und macht Dorf und Ufer lebendiger.

const DUCK_GROUPS := 9
const HENS_PER_HOUSE := 2
const HEN_MAX := 24
var terrain
var economy
var fog
var _ducks: Array = []   # {node, home, r, a, sp, ph}
var _hens: Array = []    # {node, head, home, key, pos, target, t, state}
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _chk := 0.0
var _spawned := false

func _duck(drake: bool) -> Node3D:
	var n := Node3D.new()
	var body := Color(0.55, 0.42, 0.3) if not drake else Color(0.72, 0.7, 0.66)
	var fm := Farms._m(body)
	Farms._p(n, Farms._sph(0.13, 10), Vector3(0, 0.05, 0), fm, Vector3.ZERO, Vector3(1.0, 0.72, 1.55))
	Farms._p(n, Farms._sph(0.07, 8), Vector3(0, 0.07, 0.2), Farms._m(body.darkened(0.25)), Vector3(-0.5, 0, 0), Vector3(0.7, 0.5, 1.2))   # Bürzel
	Farms._p(n, Farms._cyl(0.035, 0.045, 0.12, 8), Vector3(0, 0.15, -0.14), fm, Vector3(0.25, 0, 0))   # Hals
	Farms._p(n, Farms._sph(0.062, 10), Vector3(0, 0.23, -0.17), Farms._m(Color(0.1, 0.36, 0.2) if drake else body.darkened(0.12), 0.5))
	Farms._p(n, Farms._box(0.045, 0.018, 0.08), Vector3(0, 0.215, -0.25), Farms._m(Color(0.93, 0.7, 0.16)))
	for sx in [-1, 1]:
		Farms._p(n, Farms._sph(0.01, 6), Vector3(sx * 0.04, 0.25, -0.2), Farms._m(Color(0.04, 0.04, 0.04), 0.2))
	add_child(n)
	return n

func _hen(col: Color) -> Dictionary:
	var n := Node3D.new()
	var fm := Farms._m(col)
	Farms._p(n, Farms._sph(0.11, 10), Vector3(0, 0.17, 0), fm, Vector3.ZERO, Vector3(0.9, 0.9, 1.25))
	Farms._p(n, Farms._box(0.1, 0.12, 0.03), Vector3(0, 0.27, 0.14), fm, Vector3(-0.6, 0, 0))   # Schwanzfedern
	var head := Node3D.new()
	head.position = Vector3(0, 0.24, -0.1)
	n.add_child(head)
	Farms._p(head, Farms._cyl(0.03, 0.04, 0.1, 8), Vector3(0, 0.04, -0.01), fm)
	Farms._p(head, Farms._sph(0.045, 8), Vector3(0, 0.11, -0.02), fm)
	Farms._p(head, Farms._cyl(0.0, 0.014, 0.05, 5), Vector3(0, 0.105, -0.075), Farms._m(Color(0.92, 0.68, 0.15)), Vector3(-PI / 2, 0, 0))
	Farms._p(head, Farms._box(0.012, 0.035, 0.05), Vector3(0, 0.16, -0.02), Farms._m(Color(0.8, 0.12, 0.1)))   # Kamm
	for sx in [-1, 1]:
		Farms._p(n, Farms._cyl(0.008, 0.008, 0.1, 5), Vector3(sx * 0.04, 0.05, 0), Farms._m(Color(0.85, 0.62, 0.15)))
	add_child(n)
	return {"node": n, "head": head}

func _spawn_ducks() -> void:
	_rng.seed = 909
	var half: float = terrain.SIZE * 0.5 - 8.0
	var found := 0
	for k in 4000:
		if found >= DUCK_GROUPS:
			break
		var x := _rng.randf_range(-half, half)
		var z := _rng.randf_range(-half, half)
		var ok := true
		for o in [Vector2(0, 0), Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
			if terrain.height(x + o.x, z + o.y) > terrain.WATER_Y - 0.35:
				ok = false
				break
		if not ok or terrain.height(x + 9.0, z) < terrain.WATER_Y and terrain.height(x - 9.0, z) < terrain.WATER_Y and terrain.height(x, z + 9.0) < terrain.WATER_Y and terrain.height(x, z - 9.0) < terrain.WATER_Y:
			continue   # nicht mitten auf dem See – in Ufernähe
		found += 1
		for j in _rng.randi_range(2, 4):
			var n := _duck(j == 0)
			_ducks.append({"node": n, "home": Vector3(x, terrain.WATER_Y + 0.02, z), "r": _rng.randf_range(0.8, 2.2), "a": _rng.randf() * TAU, "sp": _rng.randf_range(0.12, 0.25) * (1.0 if _rng.randf() < 0.5 else -1.0), "ph": _rng.randf() * 10.0})

# Hühner gehören zu Wohnhäusern und Bauernhöfen; kommen und gehen mit den Gebäuden
func _sync_hens() -> void:
	var want := {}
	for b in economy.buildings:
		if not (b.type == "wohnhaus" or b.type == "bauernhof") or float(b.get("build", 1.0)) < 1.0 or b.get("owner", 0) != 0 or not is_instance_valid(b.get("node")):
			continue
		want["%.1f|%.1f" % [b.pos.x, b.pos.z]] = b
	for i in range(_hens.size() - 1, -1, -1):
		if not want.has(_hens[i].key):
			_hens[i].node.queue_free()
			_hens.remove_at(i)
	var have := {}
	for h in _hens:
		have[h.key] = true
	for key in want:
		if have.has(key) or _hens.size() + HENS_PER_HOUSE > HEN_MAX:
			continue
		var b: Dictionary = want[key]
		# scharren seitlich vor dem Haus (nicht im Türweg)
		var home: Vector3 = b.pos + Vector3(2.6, 0, 3.4).rotated(Vector3.UP, b.node.rotation.y)
		for j in HENS_PER_HOUSE:
			var h := _hen([Color(0.93, 0.9, 0.84), Color(0.62, 0.38, 0.2), Color(0.25, 0.22, 0.2)][_rng.randi() % 3])
			h.key = key
			h.home = home
			h.pos = home + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
			h.target = h.pos
			h.t = _rng.randf() * 3.0
			h.state = "peck"
			h.ph = _rng.randf() * 10.0
			_hens.append(h)

func _seen(p: Vector3) -> bool:
	if fog == null or fog.all_visible:
		return true
	var ix := int((p.x + fog.n * fog.CELL * 0.5) / fog.CELL)
	var iz := int((p.z + fog.n * fog.CELL * 0.5) / fog.CELL)
	if ix < 0 or iz < 0 or ix >= fog.n or iz >= fog.n:
		return false
	return fog.explored[iz * fog.n + ix] > 0

func _process(dt: float) -> void:
	if terrain == null or economy == null:
		return
	if not _spawned:
		_spawned = true
		_spawn_ducks()
	_t += dt
	_chk -= dt
	if _chk <= 0.0:
		_chk = 1.5
		_sync_hens()
		for d in _ducks:
			d.node.visible = _seen(d.home)
	for d in _ducks:
		d.a += d.sp * dt
		var p: Vector3 = d.home + Vector3(cos(d.a) * d.r, sin(_t * 1.7 + d.ph) * 0.012, sin(d.a * 0.8 + d.ph) * d.r * 0.7)
		var dir: Vector3 = p - d.node.position
		d.node.position = p
		if Vector2(dir.x, dir.z).length() > 0.0003:
			d.node.rotation.y = lerp_angle(d.node.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 3.0))
		d.node.rotation.z = sin(_t * 1.3 + d.ph) * 0.05   # sanftes Schaukeln
	for h in _hens:
		h.t -= dt
		var n: Node3D = h.node
		if h.state == "walk":
			var to: Vector3 = h.target - h.pos
			to.y = 0
			if to.length() < 0.06 or h.t <= 0.0:
				h.state = "peck"
				h.t = _rng.randf_range(1.5, 4.0)
			else:
				h.pos += to.normalized() * 0.55 * dt
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 6.0))
			h.head.rotation.x = sin(_t * 12.0 + h.ph) * 0.12   # Kopfnicken beim Laufen
		else:
			# picken: Kopf geht ruckartig zum Boden
			var k: float = fmod(_t * 1.6 + h.ph, 2.0)
			h.head.rotation.x = -1.1 * clampf(sin(k * PI) * 1.6, 0.0, 1.0) if k < 1.0 else 0.0
			if h.t <= 0.0:
				h.state = "walk"
				h.t = 4.0
				h.target = h.home + Vector3(_rng.randf_range(-1.3, 1.3), 0, _rng.randf_range(-1.0, 1.2))
		h.pos.y = terrain.mesh_height(h.pos.x, h.pos.z)
		n.position = h.pos
