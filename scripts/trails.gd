extends Node
# Trampelpfade (Kingman, 02.12.): Wo Siedler oft laufen, wird das Gras niedrig und der Boden erdig –
# zwischen Lager und Betrieben entstehen von selbst Pfade. Unbenutzte Wege wachsen langsam wieder zu.
# Abnutzung liegt als Raster (0,5 m) in einer Textur; Boden- und Gras-Shader lesen sie (trail_tex / trail_size).

const CELL := 0.5
const STEP_ADD := 4         # Abnutzung je Durchgang in der Mitte (mit Nachbarn ~8; 255 = ganz kahl, also ~30 Durchgänge)
const SIDE_ADD := 2         # … und in den vier Nachbarzellen (Pfad wird etwa 1,5 m breit)
const REGROW_S := 7.0       # alle 7 s wächst jede Zelle um 1 zu (voller Pfad ist nach ~30 min ohne Betrieb weg)
var terrain
var settlers
var n := 720
var buf := PackedByteArray()   # je Zelle 2 Bytes: [Abnutzung, Pflaster]
var economy
var _pave_sig := ""
var _pave_t := 0.0
var _img: Image
var _tex: ImageTexture
var _dirty := false
var _t := 0.0
var _tex_t := 0.0
var _last := {}             # Siedler → letzter Stempelpunkt
var _act: Array = []        # Zellen mit Abnutzung (für das Zuwachsen)
var _in_act := {}
var _ri := 0
var _racc := 0.0

func setup(t) -> void:
	terrain = t
	n = int(ceil(terrain.SIZE / CELL))
	buf.resize(n * n * 2)
	buf.fill(0)
	_img = Image.create_from_data(n, n, false, Image.FORMAT_RG8, buf)
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("trail_tex", _tex)
	RenderingServer.global_shader_parameter_set("trail_size", float(n) * CELL)

func _add(ix: int, iz: int, a: int) -> void:
	if ix < 0 or iz < 0 or ix >= n or iz >= n:
		return
	var i := (iz * n + ix) * 2
	var v := buf[i]
	if v >= 255:
		return
	buf[i] = mini(255, v + a)
	if not _in_act.has(i):
		_in_act[i] = true
		_act.append(i)
	_dirty = true

func stamp(p: Vector3) -> void:
	var ix := int(floor(p.x / CELL)) + n / 2
	var iz := int(floor(p.z / CELL)) + n / 2
	_add(ix, iz, STEP_ADD)
	_add(ix + 1, iz, SIDE_ADD)
	_add(ix - 1, iz, SIDE_ADD)
	_add(ix, iz + 1, SIDE_ADD)
	_add(ix, iz - 1, SIDE_ADD)

func _process(dt: float) -> void:
	if terrain == null:
		return
	_t -= dt
	if _t <= 0.0 and settlers:
		_t = 0.1
		var seen := {}
		for w in settlers.workers:
			if not is_instance_valid(w.node):
				continue
			var id: int = w.node.get_instance_id()
			if w.get("dead", false) or not w.node.visible:
				_last.erase(id)   # im Haus: beim Herauskommen neu ansetzen
				continue
			var p: Vector3 = w.node.position
			seen[id] = true
			if not _last.has(id) or String(w.get("anim", "")) != "walk":
				_last[id] = p   # nur echtes Gehen zählt – Arbeitsbewegungen auf der Stelle treten nichts platt
				continue
			var q: Vector3 = _last[id]
			var d: float = Vector2(p.x - q.x, p.z - q.z).length()
			if d < 0.3:
				continue
			_last[id] = p
			if d > 8.0 or p.y - terrain.mesh_height(p.x, p.z) > 0.5 or p.y < terrain.WATER_Y + 0.2:
				continue   # Sprung, Brücke oder Steg
			# die ganze Strecke seit dem letzten Mal abstempeln (auch bei wenigen Bildern pro Sekunde lückenlos),
			# jede Zelle zählt je Durchgang nur einmal
			var steps := int(ceil(d / 0.35))
			var lc := Vector2i(int(floor(q.x / CELL)), int(floor(q.z / CELL)))
			for k in range(1, steps + 1):
				var pt: Vector3 = q.lerp(p, float(k) / steps)
				var c := Vector2i(int(floor(pt.x / CELL)), int(floor(pt.z / CELL)))
				if c != lc:
					lc = c
					stamp(pt)
		if _last.size() > seen.size() + 40:
			for id in _last.keys():
				if not seen.has(id):
					_last.erase(id)
	# langsam zuwachsen: reihum über alle abgenutzten Zellen
	if not _act.is_empty():
		_racc += dt * _act.size() / REGROW_S
		var k := int(_racc)
		_racc -= k
		for j in mini(k, _act.size()):
			if _ri >= _act.size():
				_ri = 0
			var i: int = _act[_ri]
			var v := buf[i]
			if v <= 1:
				buf[i] = 0
				_in_act.erase(i)
				_act[_ri] = _act[-1]
				_act.pop_back()
			else:
				buf[i] = v - 1
				_ri += 1
			_dirty = true
	_pave_t -= dt
	if _pave_t <= 0.0:
		_pave_t = 1.0
		_pave_check()
	_tex_t -= dt
	if _dirty and _tex_t <= 0.0:
		_tex_t = 0.5
		_dirty = false
		_img.set_data(n, n, false, Image.FORMAT_RG8, buf)
		_tex.update(_img)

# Pflaster vor den Haustüren (Kingman, 02.12.): kleiner gepflasterter Vorplatz vor jeder fertigen Tür,
# der in die Trampelpfade übergeht. Wird neu gesetzt, sobald sich an den Gebäuden etwas ändert.
const NO_PAVE := ["bruecke", "markt", "denkmal", "umschlag", "brunnen"]
func _pave_check() -> void:
	if economy == null or settlers == null:
		return
	var sig := ""
	var spots: Array = []
	for b in economy.buildings:
		if b.type in NO_PAVE or float(b.get("build", 1.0)) < 1.0 or not is_instance_valid(b.get("node")) or b.get("owner", 0) != 0:
			continue
		var d: Vector3 = settlers.door_of(b)
		var inward: Vector3 = (Vector3(b.pos.x, 0, b.pos.z) - Vector3(d.x, 0, d.z)).normalized()
		spots.append([d, inward])
		sig += "%.1f,%.1f;" % [d.x, d.z]
	if sig == _pave_sig:
		return
	_pave_sig = sig
	for i in range(1, buf.size(), 2):
		buf[i] = 0
	for sp in spots:
		var d: Vector3 = sp[0]
		var inw: Vector3 = sp[1]
		var side := Vector3(-inw.z, 0, inw.x)
		# ovaler Vorplatz: ~2,6 m breit, vom Haus (1,6 m Richtung Tür) bis 1,3 m davor, Rand weich
		for ix in range(-9, 10):
			for iz in range(-9, 10):
				var o := Vector3(ix * CELL, 0, iz * CELL)
				var u: float = o.dot(side) / 1.25
				var w: float = (o.dot(inw) - 1.0) / 2.3   # reicht bis ans Haus heran
				var r: float = u * u + w * w
				if r > 1.0:
					continue
				var cx := int(floor((d.x + o.x) / CELL)) + n / 2
				var cz := int(floor((d.z + o.z) / CELL)) + n / 2
				if cx < 0 or cz < 0 or cx >= n or cz >= n:
					continue
				var j := (cz * n + cx) * 2 + 1
				buf[j] = maxi(buf[j], int(255.0 * clampf((1.0 - r) * 2.2, 0.0, 1.0)))
	_dirty = true

# Spielstand (nur die Abnutzung – das Pflaster ergibt sich aus den Gebäuden)
func pack() -> Dictionary:
	var w := PackedByteArray()
	w.resize(n * n)
	for i in _act:
		w[i / 2] = buf[i]
	return {"n": w.size(), "d": Marshalls.raw_to_base64(w.compress(FileAccess.COMPRESSION_DEFLATE))}

func unpack(d: Dictionary) -> void:
	if int(d.get("n", 0)) != n * n:
		return   # andere Kartengröße
	var w: PackedByteArray = Marshalls.base64_to_raw(String(d.d)).decompress(n * n, FileAccess.COMPRESSION_DEFLATE)
	_act.clear()
	_in_act.clear()
	for i in w.size():
		buf[i * 2] = w[i]
		if w[i] > 0:
			_act.append(i * 2)
			_in_act[i * 2] = true
	_dirty = true
