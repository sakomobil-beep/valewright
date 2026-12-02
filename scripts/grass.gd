extends Node3D
# Gras & Blumen rund um den Blickpunkt – wird beim Verschieben der Kamera neu gestreut
# (gleiches Verfahren wie in der Browser-Version: dicht, im Wind, unter Gebäuden ausgespart)

var terrain: Node3D
var rig: Node3D
var economy
var quality := "hoch"           # hoch / mittel / niedrig / aus
const RADIUS := 55.0
var _center := Vector2(1e9, 1e9)
var _nb := -1
var _grass := MultiMeshInstance3D.new()
var _flowers := MultiMeshInstance3D.new()
var _rng := RandomNumberGenerator.new()
var _clover := MultiMeshInstance3D.new()
var _ferns := MultiMeshInstance3D.new()
var _gmat: ShaderMaterial
var _push_t := 0.0

func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	_gmat = mat
	_grass.multimesh = _make_mm(_blade_mesh(), mat)
	_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grass)
	var fm := SphereMesh.new()
	fm.radius = 0.08
	fm.height = 0.14
	fm.radial_segments = 6
	fm.rings = 3
	var fmat := ShaderMaterial.new()
	fmat.shader = mat.shader
	var stem := ArrayMesh.new()
	# Blütenkopf auf 0,32 m Höhe (wippt mit)
	var arr := fm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] += Vector3(0, 0.32, 0)
	arr[Mesh.ARRAY_VERTEX] = v
	stem.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_flowers.multimesh = _make_mm(stem, fmat)
	_flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flowers)
	# Klee: kleine flache Kleeblätter (3 Blättchen); Farn: Wedel-Fächer am Waldrand
	var cmat := ShaderMaterial.new(); cmat.shader = mat.shader; cmat.set_shader_parameter("strength", 0.05)
	_clover.multimesh = _make_mm(_clover_mesh(), cmat)
	_clover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_clover)
	var fe := ShaderMaterial.new(); fe.shader = mat.shader; fe.set_shader_parameter("strength", 0.12)
	_ferns.multimesh = _make_mm(_fern_mesh(), fe)
	_ferns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ferns)
	_pmats = [mat, fmat, cmat, fe]

var _pmats: Array = []

func _clover_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * TAU / 3.0
		var c := Vector3(cos(a), 0, sin(a)) * 0.05 + Vector3(0, 0.06, 0)
		for j in 6:
			var b1 := j * TAU / 6.0
			var b2 := (j + 1) * TAU / 6.0
			st.set_normal(Vector3.UP)
			st.add_vertex(c); st.add_vertex(c + Vector3(cos(b1), 0, sin(b1)) * 0.045); st.add_vertex(c + Vector3(cos(b2), 0, sin(b2)) * 0.045)
	return st.commit()

func _fern_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var a := k * TAU / 7.0
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var prev := Vector3(0, 0.02, 0)
		for seg in 4:
			var u := (seg + 1) / 4.0
			var p := dir * 0.55 * u + Vector3(0, 0.42 * sin(u * 2.2), 0)
			var wdt := 0.09 * (1.0 - u * 0.8)
			st.set_normal(Vector3.UP)
			st.add_vertex(prev - side * wdt); st.add_vertex(prev + side * wdt); st.add_vertex(p)
			prev = p
	return st.commit()

func _make_mm(m: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	m.surface_set_material(0, mat)
	return mm

# ein Büschel aus 5 feinen, leicht gebogenen Halmen (je 2 Segmente, spitz zulaufend)
func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := k * TAU / 5.0 + 0.4
		var side := Vector3(cos(a), 0, sin(a)) * 0.03
		var out := Vector3(-sin(a), 0, cos(a))
		var h := 0.36 + 0.06 * (k % 3)
		var base := out * 0.025 * (k % 2)
		var mid := base + out * 0.02 + Vector3(0, h * 0.55, 0)
		var tip := base + out * 0.06 + Vector3(0, h, 0)
		st.set_normal(Vector3.UP)
		st.add_vertex(base - side); st.add_vertex(base + side); st.add_vertex(mid + side * 0.6)
		st.add_vertex(base - side); st.add_vertex(mid + side * 0.6); st.add_vertex(mid - side * 0.6)
		st.add_vertex(mid - side * 0.6); st.add_vertex(mid + side * 0.6); st.add_vertex(tip)
	return st.commit()

func set_quality(q: String) -> void:
	quality = q
	_reset()

# ── Kachel-Wiese (02.12., Kingman: „die Wiese lädt beim Scrollen ständig neu“) ──
# Früher: ein Graskreis um die Kamera, alle 6 m komplett neu gestreut (~40 Bilder) – beim Scrollen wurde der Auftrag
# immer wieder verworfen und nie fertig. Jetzt: die Karte ist in feste Kacheln geteilt, jede wird einmal gestreut und
# bleibt stehen. Beim Scrollen kommen nur am Rand neue Kacheln dazu; Bauen/Abreißen erneuert nur die Kacheln daneben.
const TILE_M := 12.0      # ungefähre Kachelgröße (wird auf ganze Rasterzellen gerundet)
const NEED_R := 54.0      # so weit um das Kamera-Ziel stehen Kacheln bereit (sichtbar bis 42 m, Rest ist Vorlauf)
const KEEP_R := 90.0      # weiter weg werden Kacheln wieder freigegeben
const BUDGET_US := 5000   # höchstens ca. 5 ms Rechenzeit pro Bild für neue Kacheln
var _tiles := {}          # Vector2i → {"mm": [4 × MultiMeshInstance3D/null], "dirty": bool}
var _job: Dictionary = {} # nicht leer, solange noch Kacheln fehlen (das Lexikon-Werkzeug wartet darauf)
var _cs := 0.4            # Rasterzelle in m (hängt von der Gras-Einstellung ab)
var _n := 30              # Zellen je Kachelseite
var _gn := 0
var _seen := {}           # Gebäude-Merkzettel: was stand zuletzt wo (für „nur diese Kacheln erneuern“)
var _chk_t := 0.0
var _meshes: Array = []
var _fnoise := FastNoiseLite.new()   # Blumeninseln
var _cnoise := FastNoiseLite.new()   # Farbe je Insel

func _reset() -> void:
	for k in _tiles:
		for mi in _tiles[k].mm:
			if mi:
				mi.queue_free()
	_tiles.clear()
	_seen.clear()
	_gn = {"hoch": 52000, "mittel": 28000, "niedrig": 12000, "aus": 0}.get(quality, 28000)
	if _gn > 0:
		_cs = sqrt(PI * RADIUS * RADIUS / (_gn * 1.2))
		_n = maxi(4, int(round(TILE_M / _cs)))
	_job = {}

# alles sofort neu streuen (Lexikon-Bilder, Wechsel der Einstellung)
func _scatter() -> void:
	_reset()
	if rig and terrain and _gn > 0:
		_update_tiles(Vector2(rig.target.x, rig.target.z), true)

func _process(_dt: float) -> void:
	if not rig or not terrain:
		return
	if _meshes.is_empty():
		_meshes = [_grass.multimesh.mesh, _flowers.multimesh.mesh, _clover.multimesh.mesh, _ferns.multimesh.mesh]
		_fnoise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_fnoise.frequency = 0.065
		_fnoise.seed = 77
		_cnoise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_cnoise.frequency = 0.05
		_cnoise.seed = 5
		_reset()
	_push_t -= _dt
	if _push_t <= 0.0:
		_push_t = 0.1
		_update_pushers()
	var c := Vector2(rig.target.x, rig.target.z)
	for m in _pmats:
		m.set_shader_parameter("fade_center", c)
	if _gn == 0:
		return
	_chk_t -= _dt
	if _chk_t <= 0.0:
		_chk_t = 0.25
		_check_buildings()
	_update_tiles(c, _tiles.is_empty())

# Hat sich an einem Gebäude etwas geändert (neu, fertig gebaut, Feld dazu, Haus aufgestiegen, abgerissen)?
# Dann nur die Kacheln daneben neu streuen.
func _check_buildings() -> void:
	var now := {}
	if economy:
		for b in economy.buildings:
			var p: Vector3 = b.pos
			var key := "%s|%.1f|%.1f" % [b.type, p.x, p.z]
			var nid: int = b.node.get_instance_id() if is_instance_valid(b.get("node")) else 0
			var sig := "%d|%s|%d|%s|%d" % [b.get("plots", []).size(), str(b.has("ws")), int(b.get("lvl", 0)), str(float(b.get("build", 1.0)) >= 1.0), nid]
			var old = _seen.get(key)
			if old != null and old.sig == sig:
				now[key] = old
				continue
			var pts: Array = [Vector2(p.x, p.z)]
			for pl in b.get("plots", []):
				pts.append(Vector2(pl.pos.x, pl.pos.z))
			if old != null:
				_dirty_near(old.pts)
			_dirty_near(pts)
			now[key] = {"sig": sig, "pts": pts}
	for key in _seen:
		if not now.has(key):
			_dirty_near(_seen[key].pts)
	_seen = now

func _dirty_near(pts: Array) -> void:
	var ts: float = _n * _cs
	for k in _tiles:
		var r := Rect2(k.x * ts, k.y * ts, ts, ts).grow(9.0)
		for p in pts:
			if r.has_point(p):
				_tiles[k].dirty = true
				break

func _update_tiles(c: Vector2, all_now: bool) -> void:
	var ts: float = _n * _cs
	var want: Array = []
	for tz in range(int(floor((c.y - NEED_R) / ts)), int(floor((c.y + NEED_R) / ts)) + 1):
		for tx in range(int(floor((c.x - NEED_R) / ts)), int(floor((c.x + NEED_R) / ts)) + 1):
			var d := Vector2(clampf(c.x, tx * ts, (tx + 1) * ts), clampf(c.y, tz * ts, (tz + 1) * ts)).distance_to(c)
			if d > NEED_R:
				continue
			var t = _tiles.get(Vector2i(tx, tz))
			if t == null or t.dirty:
				want.append([d, Vector2i(tx, tz)])
	if want.is_empty():
		_job = {}
	else:
		want.sort_custom(func(a, b): return a[0] < b[0])   # das Nächste zuerst
		var t0 := Time.get_ticks_usec()
		var done := 0
		for w in want:
			_build_tile(w[1])
			done += 1
			if not all_now and Time.get_ticks_usec() - t0 > BUDGET_US:
				break
		_job = {"pending": want.size() - done} if done < want.size() else {}
	if Engine.get_process_frames() % 30 == 0:
		for k in _tiles.keys():
			if (Vector2(k.x + 0.5, k.y + 0.5) * ts).distance_to(c) > KEEP_R:
				for mi in _tiles[k].mm:
					if mi:
						mi.queue_free()
				_tiles.erase(k)

func _update_pushers() -> void:
	var arr: Array = []
	var cam := Vector2(rig.target.x, rig.target.z)
	var st = get_parent().get_node_or_null("Siedler")
	var cand: Array = []
	if st:
		for w in st.workers:
			if w.get("dead", false) or not is_instance_valid(w.node) or not w.node.visible:
				continue
			var p: Vector3 = w.node.global_position
			cand.append([Vector2(p.x, p.z).distance_to(cam), Vector4(p.x, p.z, 0.0, 0.85)])
	var ct = get_parent().get_node_or_null("Katzen")
	if ct:
		for c in ct._cats:
			var p: Vector3 = c.node.global_position
			cand.append([Vector2(p.x, p.z).distance_to(cam), Vector4(p.x, p.z, 0.0, 0.45)])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in 16:
		if i < cand.size():
			var v: Vector4 = cand[i][1]
			arr.append(Vector4(v.x, v.y, 0.0, v.w))
		else:
			arr.append(Vector4.ZERO)
	for m in _pmats:
		m.set_shader_parameter("pushers", PackedVector4Array(arr))

# Streuen in Häppchen über mehrere Bilder verteilt (früher alles in einem Bild → Ruckler bis 1,5 s,
# sobald ein Gebäude dazukam, ein Feld sich änderte oder die Kamera 14 m weiterzog).
# Das alte Gras bleibt sichtbar, bis das neue fertig ist, dann wird in einem Schritt getauscht.
# Gebäude mit rundem, gepflastertem Platz (Halbmesser in m): dort wächst kein Gras
const PLAZA_R := {"markt": 3.8, "denkmal": 3.5}
var extra_masks: Array = []   # zusätzliche Bodenmasken (siehe ground_mask)
var extra_blocks: Array = []   # zusätzliche freie Flächen (Vector3 x, z, Halbmaß; negativ = Kreis), z. B. für Lexikon-Bilder
func _plaza_center(b: Dictionary) -> Vector2:
	if b.has("plaza_c"):
		return b.plaza_c
	var p: Vector3 = b.pos
	var c := Vector2(p.x, p.z)
	if is_instance_valid(b.get("node")) and b.node.is_inside_tree():
		var bx := AABB()
		var first := true
		for mi in b.node.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = mi.global_transform * mi.get_aabb()
			if a.size.y > 0.5:
				continue   # nur flache Teile (Pflaster, Steinweg)
			bx = a if first else bx.merge(a)
			first = false
		if not first:
			c = Vector2(bx.get_center().x, bx.get_center().z)
			b.plaza_c = c
	return c

# Bodenmaske eines Gebäudes: Rasterzellen (25 cm), die ein Teil des Modells am Boden bedeckt –
# Böden, Plätze, Podeste, Werkbänke, Stapel. Dort wächst kein Gras durch das Modell.
const MASK_CELL := 0.25
func ground_mask_of(b: Dictionary):
	var n = b.get("node")
	if not is_instance_valid(n) or not n.is_inside_tree():
		return null
	var key := "%d:%d:%.2f:%s" % [n.get_instance_id(), int(b.get("lvl", 0)), float(b.get("build", 1.0)), str(b.has("ws"))]   # Werkstatt-Zubehör (Beete) kommt erst nach dem Bau dazu
	if b.get("gmask_key", "") == key:
		return b.gmask
	if float(b.get("build", 1.0)) < 1.0 and b.has("gmask"):
		return b.gmask   # während des Baus nicht ständig neu rechnen
	b.gmask = ground_mask(n, terrain)
	b.gmask_key = key
	return b.gmask

static func ground_mask(n: Node3D, ter = null):
	var boxes: Array = []
	var base := INF
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		boxes.append(a)
		base = minf(base, a.position.y)
	if boxes.is_empty():
		return null
	var x0 := INF
	var z0 := INF
	var x1 := -INF
	var z1 := -INF
	var low: Array = []
	for a in boxes:
		var gy: float = base if ter == null else minf(base + 3.0, ter.height(a.get_center().x, a.get_center().z))   # am Hang: Geländehöhe an dieser Stelle
		if a.position.y > gy + 0.45 or a.size.x > 30.0 or a.size.z > 30.0:
			continue   # schwebende Teile (Dach, Schilder) und Riesenflächen nicht
		var g := 0.08
		low.append(Rect2(a.position.x - g, a.position.z - g, a.size.x + g * 2.0, a.size.z + g * 2.0))
		x0 = minf(x0, a.position.x - g)
		z0 = minf(z0, a.position.z - g)
		x1 = maxf(x1, a.end.x + g)
		z1 = maxf(z1, a.end.z + g)
	if low.is_empty():
		return null
	var w := int(ceil((x1 - x0) / MASK_CELL))
	var h := int(ceil((z1 - z0) / MASK_CELL))
	var bits := PackedByteArray()
	bits.resize(w * h)
	for r: Rect2 in low:
		for cz in range(int((r.position.y - z0) / MASK_CELL), mini(h, int(ceil((r.end.y - z0) / MASK_CELL)))):
			for cx in range(int((r.position.x - x0) / MASK_CELL), mini(w, int(ceil((r.end.x - x0) / MASK_CELL)))):
				bits[cz * w + cx] = 1
	return {"x0": x0, "z0": z0, "w": w, "h": h, "bits": bits}

static func _put(buf: PackedFloat32Array, t: Transform3D, col: Color) -> void:
	var b := t.basis
	buf.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, col.r, col.g, col.b, col.a])

# eine Kachel streuen. Weltfestes Raster: jeder Halm hat seinen festen Platz (Zufall aus der Zellen-Koordinate).
func _build_tile(k: Vector2i) -> void:
	var cs := _cs
	var ts: float = _n * cs
	var tc := Vector2(k.x + 0.5, k.y + 0.5) * ts
	var reach: float = ts * 0.71 + 12.0
	# Gebäude in der Nähe (Gras dort aussparen)
	var blocks: Array = []
	var masks: Array = []
	if economy:
		for b in economy.buildings:
			var p: Vector3 = b.pos
			var near: bool = Vector2(p.x, p.z).distance_to(tc) < reach
			for pl in b.get("plots", []):
				if Vector2(pl.pos.x, pl.pos.z).distance_to(tc) < reach:
					blocks.append(Vector3(pl.pos.x, pl.pos.z, 1.6))   # kein Gras im Acker
			if not near:
				continue
			# nur die echte Grundfläche aussparen + kleiner Trampelfleck vor der Tür
			var half: float = float(economy.data.types[b.type].get("r", 2)) * 1.5 * 0.75 if economy.data.types.has(b.type) else 2.5
			if PLAZA_R.has(b.type):
				var pc := _plaza_center(b)
				blocks.append(Vector3(pc.x, pc.y, -PLAZA_R[b.type]))   # runder Platz: ganze Kreisfläche frei (negativ = Kreis)
			blocks.append(Vector3(p.x, p.z, half))
			var gm = ground_mask_of(b)
			if gm:
				masks.append(gm)   # alles, was vom Modell den Boden berührt (Böden, Plätze, Hof-Zubehör)
			if is_instance_valid(b.get("node")):
				var dp: Vector3 = p + Vector3(0, 0, half + 0.7).rotated(Vector3.UP, b.node.rotation.y)
				blocks.append(Vector3(dp.x, dp.z, 0.6))
				if b.type in Farms.TYPES:
					var pc2: Vector3 = Farms.pen_points(p, b.node.rotation.y)[0]
					blocks.append(Vector3(pc2.x, pc2.z, 2.6))
	blocks.append_array(extra_blocks)
	masks.append_array(extra_masks)
	var rng := RandomNumberGenerator.new()
	var fcols := [Color(1, 1, 1), Color(0.96, 0.82, 0.25), Color(0.69, 0.49, 0.85), Color(0.9, 0.3, 0.24), Color(0.5, 0.7, 0.94)]
	var bufs := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for iz in range(k.y * _n, k.y * _n + _n):
		for ix in range(k.x * _n, k.x * _n + _n):
			rng.seed = hash(Vector2i(ix, iz))
			var x := (ix + rng.randf()) * cs
			var z := (iz + rng.randf()) * cs
			if not terrain.grass_ok(x, z):
				continue
			var bad := false
			for bl in blocks:
				if bl.z < 0.0:
					if Vector2(bl.x - x, bl.y - z).length() < -bl.z:
						bad = true
						break
				elif absf(bl.x - x) < bl.z and absf(bl.y - z) < bl.z:
					bad = true
					break
			if not bad:
				for mk in masks:
					if x >= mk.x0 and z >= mk.z0:
						var cx := int((x - mk.x0) / MASK_CELL)
						var cz := int((z - mk.z0) / MASK_CELL)
						if cx < mk.w and cz < mk.h and mk.bits[cz * mk.w + cx] == 1:
							bad = true
							break
			if bad:
				continue
			var y: float = terrain.mesh_height(x, z)
			var ek: float = terrain.earth_k(x, z)
			if ek > 0.25 and rng.randf() < ek * 0.85:
				continue   # auf kahlen Erdstellen wächst kaum Gras
			var forest: bool = terrain.noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0 - 20.0) > terrain.forest_k - 0.02
			var rr := rng.randf()
			if forest and rr < 0.035:
				var fs := rng.randf_range(0.8, 1.4)
				_put(bufs[3], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * fs), Vector3(x, y - 0.02, z)), Color.from_hsv(0.28 + rng.randf() * 0.04, 0.55, 0.58 + rng.randf() * 0.1).srgb_to_linear())
				continue
			if not forest and rr < 0.07:
				_put(bufs[2], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(x, y - 0.01, z)), Color.from_hsv(0.29, 0.5, 0.6 + rng.randf() * 0.12).srgb_to_linear())
				continue
			# Blumeninseln (Kingman, 02.12.): Blumen stehen in Flecken einer Farbe, dazwischen ruhige Wiese
			var isl: float = _fnoise.get_noise_2d(x, z)
			var fprob: float = 0.003 + 0.5 * smoothstep(0.22, 0.45, isl)
			if rng.randf() < fprob:
				var ci: int = absi(hash(Vector2i(int(floor((x + 7.0 * _cnoise.get_noise_2d(x, z)) / 17.0)), int(floor((z + 7.0 * _cnoise.get_noise_2d(z + 40.0, x)) / 17.0))))) % fcols.size()   # eine Farbe je Insel
				if rng.randf() < 0.12:
					ci = rng.randi() % fcols.size()   # ein paar Einzelgänger in anderer Farbe
				var fsz := rng.randf_range(0.7, 0.95)
				_put(bufs[1], Transform3D(Basis().scaled(Vector3(fsz + 0.15, fsz, fsz + 0.15)), Vector3(x, y, z)), fcols[ci].srgb_to_linear())
			else:
				# kürzer und weicher als früher (ging den Siedlern bis ans Knie), Farbe näher am Boden
				var sc := rng.randf_range(0.85, 1.35)
				var msh: float = terrain.meadow_shade(x, z)   # Halme folgen den hellen/dunklen Bodenflecken
				var tall := 1.0
				for bl in blocks:   # direkt am Gebäude kurz (sticht nicht durch Wände), nach außen normal hoch
					var dd: float = maxf(absf(bl.x - x), absf(bl.y - z)) - bl.z
					if dd < 1.5:
						tall = lerpf(0.5, 1.0, clampf(dd / 1.5, 0.0, 1.0))
						break
				var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, rng.randf_range(0.42, 0.78) * tall, sc)), Vector3(x, y - 0.02, z))
				_put(bufs[0], tr, Color.from_hsv(0.222 + rng.randf() * 0.04 - msh * 0.012, 0.54, 0.74 + rng.randf() * 0.13 + msh * 0.07).srgb_to_linear())
	var t: Dictionary = _tiles.get(k, {"mm": [null, null, null, null]})
	for i in 4:
		var cnt: int = bufs[i].size() / 16
		var mi: MultiMeshInstance3D = t.mm[i]
		if cnt == 0:
			if mi:
				mi.visible = false
			continue
		if mi == null:
			mi = MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _meshes[i]
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			t.mm[i] = mi
		mi.multimesh.instance_count = cnt
		mi.multimesh.buffer = bufs[i]
		mi.visible = true
	t.dirty = false
	_tiles[k] = t
