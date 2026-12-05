extends Node3D
class_name Military
## Etappe 5: Gebiet, Wachtürme, Wächter, Kampf und KI-Gegner.
## Spieler = Besitzer 0, KI-Gegner = 1..3.

const CELL := 4.0
const START_RADIUS := 43.2   # Anfangsgebiet um das Haupthaus (2× +20 %)
const CLAIM := {"lager": 43.2, "wachstube": 30.0, "wachturm": 40.0, "wehrturm": 40.0, "burg": 48.0}
# Plätze je Turm wie POSTS im Browser (Schwert / Bogen getrennt)
# Nur Schwertkampf (Kingman, 03.12.): Bogenschützen kommen später als Add-on zurück – ARCHERS auf true und die
# alten Besetzungen (Wachturm 4 Bogen, Wehrturm 3+2, Burg 6+4) wieder eintragen. Der Wachturm erweitert vor allem das Gebiet.
const ARCHERS := false
const POSTS := {"wachstube": {"schwert": 2}, "wachturm": {"schwert": 2}, "wehrturm": {"schwert": 5}, "burg": {"schwert": 10}}
const GARRISON := {"wachstube": 2, "wachturm": 2, "wehrturm": 5, "burg": 10}
const OWNER_COL := [Color(0.2, 0.45, 0.95), Color(0.85, 0.15, 0.12), Color(0.95, 0.8, 0.15), Color(0.6, 0.25, 0.75)]
const AI_NAMES := ["AI_RABENECK", "AI_HOHENSTEIN", "AI_WALDBRUNN"]
const DIFF := {
	"leicht": {"start": 2, "grow": 90.0, "expand": 150.0, "attack": 600.0, "wave": 2},
	"mittel": {"start": 3, "grow": 60.0, "expand": 110.0, "attack": 420.0, "wave": 3},
	"schwer": {"start": 5, "grow": 40.0, "expand": 80.0, "attack": 240.0, "wave": 5},
}
const GRACE := 240.0
# erster Angriff wie im Browser erst spät: Leicht nach 60 Min., Mittel nach 45 Min., Schwer nach 25 Min. Spielzeit
# Neue Kriegsregeln (Kingman 05.12., nach dem Militärtest):
const HQ_MIN := {"leicht": 4, "mittel": 6, "schwer": 10}        # feste Haupthaus-Wache der KI
const HQ_REGEN := {"leicht": 150.0, "mittel": 90.0, "schwer": 60.0}   # Sekunden je neuer Wache, wenn welche gefallen sind
const REACH := 30.0
# Übung bei der KI: wie die Spieler-Soldaten auf dem Kasernenhof steigen auch ihre Kämpfer auf – alle 10 Min. ein Rang,
# solange sie eine Kaserne hat (höchster Rang je Schwierigkeit)
const AI_DRILL_T := 600.0
const AI_MAX_RANK := {"leicht": 1, "mittel": 2, "schwer": 3}   # angreifen nur, was höchstens so weit hinter der eigenen Grenze liegt
const FIRST_ATTACK := {"leicht": 3600.0, "mittel": 2700.0, "schwer": 1500.0}

var terrain: Node3D
var economy: Node
var settlers: Node3D
var aie: AiEconomy   # KI-Wirtschaft nach Spielerregeln (scripts/ai_economy.gd)
var builder: Node3D

var n := 0
var _half := 0.0
var owner_grid := PackedInt32Array()
var stable := true
var _hq_was_alarm := false   # beim Laden aus: dann zählt nur der nächste Turm (der alte Verlauf ist nicht gespeichert)
var claims: Array = []          # {pos, r, owner, b}
var soldiers: Array = []        # {w (settlers-Eintrag), owner, str, home, state}
var ais: Array = []             # {id, name, lager, buildings, reserve, timers, diff}
var _border: MultiMeshInstance3D
var _caps: MultiMeshInstance3D
var _seam: MeshInstance3D
var _seam_mat: ShaderMaterial
var time := 0.0
var game_over := false

# ---------- Aufbau ----------
func _ready() -> void:
	aie = AiEconomy.new(self)
	_half = terrain.SIZE * 0.5
	n = int(terrain.SIZE / CELL)
	owner_grid.resize(n * n)
	owner_grid.fill(-1)
	# Grenze: weicher Saum am Boden + alle paar Meter ein Grenzstein mit Kappe in Spielerfarbe
	_seam = MeshInstance3D.new()
	_seam_mat = ShaderMaterial.new()
	_seam_mat.shader = load("res://shaders/border_seam.gdshader")
	_seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seam.visible = false   # nur Grenzsteine, kein farbiger Saum mehr
	add_child(_seam)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/fogged.gdshader")
	smat.set_shader_parameter("albedo", Color(0.62, 0.6, 0.56))
	var stone := BoxMesh.new()
	stone.size = Vector3(0.5, 0.85, 0.36)
	stone.material = smat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stone
	_border = MultiMeshInstance3D.new()
	_border.multimesh = mm
	add_child(_border)
	var cmat := ShaderMaterial.new()
	cmat.shader = load("res://shaders/fogged.gdshader")
	cmat.set_shader_parameter("use_instance_color", true)
	var cap := BoxMesh.new()
	cap.size = Vector3(0.56, 0.16, 0.42)
	cap.material = cmat
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.use_colors = true
	cm.mesh = cap
	_caps = MultiMeshInstance3D.new()
	_caps.multimesh = cm
	_caps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_caps)
	claims.append({"pos": Vector3.ZERO, "r": START_RADIUS, "owner": 0, "b": null})

func start_ais(count: int, diff: String, list: Array = []) -> void:
	var spots := _ai_spots(count)
	for i in spots.size():
		var d := diff
		var peaceful := false
		if i < list.size():
			d = String(list[i].diff)
			peaceful = bool(list[i].peaceful)
		_spawn_ai(i + 1, spots[i], d)
		ais[-1].peaceful = peaceful
	recompute()

func _ai_spots(count: int) -> Array:
	# neue freie Spiele: Plätze mit Berg in Reichweite, von terrain.gd geplant (dort entsteht notfalls eine Kuppe)
	if int(terrain.get("dep_v")) >= 2 and terrain.enemy_starts.size() >= count:
		var planned: Array = []
		for k in count:
			planned.append(Vector3(terrain.enemy_starts[k].x, 0, terrain.enemy_starts[k].y))
		return planned
	var out: Array = _ai_spots_at(count, 0.78)
	if out.size() < count:
		out = _ai_spots_at(count, 0.62)   # Ersatz, falls am Rand kein Platz ist
	return out

func _ai_spots_at(count: int, base: float) -> Array:
	var out: Array = []
	for k in 72:
		if out.size() >= count:
			break
		var ang := k * TAU / 72.0 * 7.0
		var r: float = _half * (base + (k % 3) * 0.05)   # weit weg vom Spieler, nahe am Kartenrand
		var p := Vector3(cos(ang) * r, 0, sin(ang) * r)
		if absf(p.x) > _half - 18 or absf(p.z) > _half - 18:
			continue
		if not _good_spot(p):
			continue
		if p.x > terrain.river_x(p.z) - 14.0:
			continue   # gleiche Flussseite wie der Spieler, damit man sich erreicht
		var ok := true
		for q in out:
			if q.distance_to(p) < 110.0:
				ok = false
		if ok:
			out.append(p)
	return out

func _good_spot(p: Vector3) -> bool:
	for a in 8:
		var q := p + Vector3(cos(a * TAU / 8), 0, sin(a * TAU / 8)) * 7.0
		var h: float = terrain.height(q.x, q.z)
		if h < terrain.WATER_Y + 0.5 or terrain.mountain(q.x, q.z) > 1.0 or absf(h - terrain.height(p.x, p.z)) > 1.5:
			return false
	return true

func _spawn_ai(id: int, p: Vector3, diff: String) -> void:
	p.y = terrain.height(p.x, p.z)
	var ai := {"id": id, "name": AI_NAMES[id - 1], "pos": p, "buildings": [], "reserve": DIFF[diff].start,
		"t_grow": 0.0, "t_expand": 0.0, "t_attack": 0.0, "diff": diff, "alive": true}
	ais.append(ai)
	var lager := _ai_building(ai, "lager", p, 0)
	lager.garrison = int(HQ_MIN.get(diff, 6)) + START_FREE   # feste Haupthaus-Wache + 4 Schwertkämpfer für die ersten Türme
	ai.lager = lager
	ai.reserve = 0
	claims.append({"pos": p, "r": CLAIM.lager, "owner": id, "b": lager})
	if aie == null:
		aie = AiEconomy.new(self)
	aie.setup(ai)   # gleicher Startvorrat, 8 Einwohner, 2 Träger, 1 Baumeister – alles weitere muss sie selbst bauen

func _ai_building(ai: Dictionary, type: String, p: Vector3, garrison: int) -> Dictionary:
	p.y = terrain.height(p.x, p.z)
	var node: Node3D
	var bld = get_parent().get("builder")
	if type != "lager" and bld != null:
		node = bld.model(type)
	else:
		var file := "lager" if type == "lager" else ("wohnhaus_1" if type == "wohnhaus" else type)
		node = load("res://models/%s.glb" % file).instantiate()
	node.scale = Vector3.ONE * 1.5
	node.position = p
	node.rotation.y = atan2(-p.x, -p.z)   # zur Kartenmitte gedreht
	add_child(node)
	_flag(node, OWNER_COL[ai.id], type == "lager")
	settlers.block_area(p, 3.0)
	var b := {"type": type, "pos": p, "node": node, "owner": ai.id, "garrison": garrison, "ai": ai}
	ai.buildings.append(b)
	return b

# Ausbau kleiner → großer Wachturm (builder.upgrade_tower): Wachen während des Umbaus unsichtbar im Turm,
# danach auf die Plattform des großen Turms; Gebiet auf den neuen Radius
func hide_post(b: Dictionary) -> void:
	for s in soldiers:
		if s.get("home") == b and s.state == "garrison":
			s.spot = -1
			s.w.on_post = false
			s.w.node.visible = false

func tower_upgraded(b: Dictionary) -> void:
	_flag(b.node, OWNER_COL[int(b.get("owner", 0))], false)
	for c in claims:
		if c.b == b:
			c.r = CLAIM[b.type]
	recompute()
	for s in soldiers:
		if s.get("home") == b and s.state == "garrison":
			_place_on_post(s, b)
	if int(b.garrison) + int(b.get("incoming", 0)) < GARRISON[b.type]:
		_man_tower(b)
	economy.message.emit(tr("MSG_TERRITORY"))

# Fahne des Gebäudes: direktes Kind „Fahne“ oder die eigene Dachfahne eines Turms (builder._own_flag)
func flag_of(node: Node3D) -> MeshInstance3D:
	var fl = node.get_node_or_null("Fahne")
	if fl == null:
		fl = node.find_child("Fahne", true, false)
	return fl as MeshInstance3D

func _flag(node: Node3D, col: Color, big := false) -> void:
	var own := flag_of(node)
	if own and own.material_override is StandardMaterial3D:
		own.material_override.albedo_color = col   # Gebäude hat schon eine Fahne – nur einfärben, kein zweiter Mast
		return
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.04
	pm.bottom_radius = 0.04
	pm.height = 3.0 if big else 2.0
	pole.mesh = pm
	pole.position = Vector3(1.6, pm.height * 0.5 + 2.0, 1.6)
	node.add_child(pole)
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.9, 0.55, 0.04)
	fl.mesh = fm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	fl.material_override = mat
	fl.position = pole.position + Vector3(0.48, pm.height * 0.5 - 0.3, 0)
	fl.name = "Fahne"
	node.add_child(fl)

# ---------- Gebiet ----------
func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + _half) / CELL), 0, n - 1), clampi(int((p.z + _half) / CELL), 0, n - 1))

func owner_at(p: Vector3) -> int:
	return owner_grid[_cell(p).y * n + _cell(p).x]

func recompute() -> void:
	for j in n:
		for i in n:
			var x := -_half + (i + 0.5) * CELL
			var z := -_half + (j + 0.5) * CELL
			var best := -1
			var bd := 1.0
			var prev: int = owner_grid[j * n + i] if stable else -1
			var keep := false
			for c in claims:
				var d: float = Vector2(c.pos.x - x, c.pos.z - z).length() / c.r
				if d < bd:
					bd = d
					best = c.owner
				if prev >= 0 and c.owner == prev and d < 1.0:
					keep = true
			# Land, das schon jemandem gehört, nimmt ein neuer Turm nicht weg (wie bei Die Siedler) –
			# es wechselt nur, wenn der alte Besitzer es nicht mehr hält (Turm erobert oder abgerissen)
			owner_grid[j * n + i] = prev if keep and best != prev else best
	_draw_border()

# Grenze als weiche Linie (Marching Squares über das Besitzraster) statt Treppenstufen
func _corner(o: int, ci: int, cj: int) -> float:
	var c := 0
	for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var x: int = ci + d.x
		var y: int = cj + d.y
		if x >= 0 and y >= 0 and x < n and y < n and owner_grid[y * n + x] == o:
			c += 1
	return c / 4.0

func _field(o: int, x: float, z: float, cache: Dictionary) -> float:
	var gx: float = (x + _half) / CELL
	var gz: float = (z + _half) / CELL
	var i := clampi(int(floor(gx)), 0, n - 1)
	var j := clampi(int(floor(gz)), 0, n - 1)
	var u := clampf(gx - i, 0.0, 1.0)
	var v := clampf(gz - j, 0.0, 1.0)
	var f := func(a: int, b: int) -> float:
		var key := a * 100000 + b
		if not cache.has(key):
			cache[key] = _corner(o, a, b)
		return cache[key]
	return lerpf(lerpf(f.call(i, j), f.call(i + 1, j), u), lerpf(f.call(i, j + 1), f.call(i + 1, j + 1), u), v)

func _draw_border() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stones: Array = []
	var W := 2.4
	var any := false
	var owners := {}
	for v in owner_grid:
		if v >= 0:
			owners[v] = true
	for o in owners:
		var col: Color = OWNER_COL[o]
		var cache := {}
		var cv := func(a: int, b: int) -> float:
			var key := a * 100000 + b
			if not cache.has(key):
				cache[key] = _corner(o, a, b)
			return cache[key]
		var cnt := 0
		for j in n:
			for i in n:
				var c00: float = cv.call(i, j)
				var c10: float = cv.call(i + 1, j)
				var c11: float = cv.call(i + 1, j + 1)
				var c01: float = cv.call(i, j + 1)
				var x0: float = -_half + i * CELL
				var z0: float = -_half + j * CELL
				var P: Array = []
				for e in [[c00, c10, Vector2(x0, z0), Vector2(x0 + CELL, z0)], [c10, c11, Vector2(x0 + CELL, z0), Vector2(x0 + CELL, z0 + CELL)], [c11, c01, Vector2(x0 + CELL, z0 + CELL), Vector2(x0, z0 + CELL)], [c01, c00, Vector2(x0, z0 + CELL), Vector2(x0, z0)]]:
					var a: float = e[0]
					var b2: float = e[1]
					if (a - 0.45) * (b2 - 0.45) < 0.0:
						var t: float = (0.45 - a) / (b2 - a)
						P.append((e[2] as Vector2).lerp(e[3], t))
				var segs: Array = []
				if P.size() == 2:
					segs.append([P[0], P[1]])
				elif P.size() == 4:
					segs.append([P[0], P[1]])
					segs.append([P[2], P[3]])
				for sg in segs:
					var p0: Vector2 = sg[0]
					var p1: Vector2 = sg[1]
					var dirv := (p1 - p0)
					if dirv.length() < 0.01:
						continue
					var nn := Vector2(-dirv.y, dirv.x).normalized()
					var mid := (p0 + p1) * 0.5
					if _field(o, mid.x + nn.x * 1.0, mid.y + nn.y * 1.0, cache) < _field(o, mid.x - nn.x * 1.0, mid.y - nn.y * 1.0, cache):
						nn = -nn      # nn zeigt nach innen
					var pts := [p0, p1, p1 + nn * W, p0 + nn * W]
					var vs: Array = []
					var under := false
					for m in 4:
						var pp: Vector2 = pts[m]
						var h: float = terrain.height(pp.x, pp.y)
						if h < terrain.WATER_Y:
							under = true
						vs.append(Vector3(pp.x, h + 0.12, pp.y))
					if under:
						continue
					any = true
					var uvy := [0.0, 0.0, 1.0, 1.0]
					for idx in [0, 1, 2, 0, 2, 3]:
						st.set_color(col)
						st.set_uv(Vector2(0, uvy[idx]))
						st.add_vertex(vs[idx])
					cnt += 1
					if cnt % 3 == 0:
						var sp := mid + nn * 0.35
						var h2: float = terrain.height(sp.x, sp.y)
						stones.append([Vector3(sp.x, h2, sp.y), atan2(dirv.x, dirv.y), col])
	if any:
		var mesh := st.commit()
		mesh.surface_set_material(0, _seam_mat)
		_seam.mesh = mesh
	else:
		_seam.mesh = null
	var mm := _border.multimesh
	var cm := _caps.multimesh
	mm.instance_count = stones.size()
	cm.instance_count = stones.size()
	for k in stones.size():
		var bas := Basis(Vector3.UP, stones[k][1])
		mm.set_instance_transform(k, Transform3D(bas, stones[k][0] + Vector3(0, 0.35, 0)))
		cm.set_instance_transform(k, Transform3D(bas, stones[k][0] + Vector3(0, 0.82, 0)))
		cm.set_instance_color(k, stones[k][2])

# ---------- Spieler: Militärgebäude besetzen ----------
func count_available(owner: int) -> int:
	return available(owner).size()

func is_military(t: String) -> bool:
	return GARRISON.has(t)

func on_player_built(b: Dictionary) -> void:
	b.owner = 0
	b.garrison = 0
	b.status = "ST_WAIT_GUARD"
	_flag(b.node, OWNER_COL[0], b.type == "burg")
	_man_tower(b)

func _man_tower(b: Dictionary) -> void:
	if b.get("removed", false) or b.owner != 0:
		return
	if b.garrison + b.get("incoming", 0) >= GARRISON[b.type]:
		return
	var s = null
	for c in soldiers:
		if c.owner == 0 and c.state == "idle" and slot_free(b, c):
			s = c
			break
	if s == null:   # sonst ein zusätzlicher Wächter vom Haupthaus-Tor
		for c in hq_spare():
			if slot_free(b, c):
				s = c
				s.state = "idle"
				_place_hq_guards()
				break
	if s == null:
		# keine Miliz mehr (Waffenschnitzer geparkt, Kingman 04.12.) – nur Schwertkämpfer besetzen Türme
		b.status = "ST_GUARDED" if int(b.garrison) > 0 else "ST_WAIT_GUARD"
		get_tree().create_timer(5.0).timeout.connect(func(): _man_tower(b))
		return
	s.state = "moving"
	b.incoming = b.get("incoming", 0) + 1
	s.w.q = [
		{"go": settlers.door_of(b)},
		{"fn": func(): b.incoming = maxi(0, b.get("incoming", 1) - 1)},
		{"fn": func(): _enter(s, b)},
	]
	get_tree().create_timer(1.0).timeout.connect(func(): _man_tower(b))

# Passt der Kämpfer noch in den Turm? (Miliz nur in leere Türme)
func slot_free(b: Dictionary, s: Dictionary) -> bool:
	if not POSTS.has(b.type):
		return false
	if b.get("owner", 0) != 0:
		return int(b.garrison) < GARRISON[b.type]
	var here: Array = soldiers.filter(func(x): return x != s and x.get("home") == b and x.state == "garrison")
	if s.get("militia", false):
		return here.is_empty()
	var same := here.filter(func(x): return x.get("kind", "schwert") == s.get("kind", "schwert") and not x.get("militia", false)).size()
	return same < int(POSTS[b.type].get(s.get("kind", "schwert"), 0)) and here.size() < GARRISON[b.type]

# Kämpfer gezielt in einen Turm schicken (wie sendToPost im Browser); holt den stärksten passenden
func send_to_post(b: Dictionary) -> bool:
	var best = null
	var spare := hq_spare()
	for c in soldiers:
		if c.owner != 0 or not slot_free(b, c) or c.get("home") == b:
			continue
		if c.state == "garrison" and c.home and int(c.home.garrison) <= 1:
			continue
		if c.state != "idle" and c.state != "garrison" and not (c in spare):
			continue
		if best == null or c.rank > best.rank:
			best = c
	if best == null:
		return false
	if best.state == "garrison" and best.home:
		best.home.garrison -= 1
		settlers_pos(best)
	var was_gate: bool = best.state == "hq"
	best.home = null
	best.state = "moving"
	if was_gate:
		_place_hq_guards()
	b.incoming = b.get("incoming", 0) + 1
	best.w.q = [{"go": settlers.door_of(b)}, {"fn": func(): b.incoming = maxi(0, b.get("incoming", 1) - 1)}, {"fn": func(): _enter(best, b)}]
	return true

func settlers_pos(s: Dictionary) -> void:
	if s.home:
		s.w.node.position = settlers.door_of(s.home)
	s.w.node.visible = true
	s.w.on_post = false
	s.spot = -1

# Heimweg nach dem Kampf (wie homeUnit im Browser): zur Kaserne, sonst zurück in den eigenen Turm
func _retreat(s: Dictionary) -> void:
	if s.owner != 0:
		s.state = "returning"
		s.w.q = [{"go": _home_point(s.owner)}]
		return
	s.state = "idle"
	var fr = s.get("from")
	s.erase("from")
	var k = _kaserne()
	if k != null:
		s.w.q = [{"go": Barracks.gate(k)}]
		return
	if fr != null and not fr.get("destroyed", false) and fr.get("owner", 0) == 0 and slot_free(fr, s):
		s.state = "moving"
		fr.incoming = fr.get("incoming", 0) + 1
		s.w.q = [{"go": settlers.door_of(fr)}, {"fn": func(): fr.incoming = maxi(0, fr.get("incoming", 1) - 1)}, {"fn": func(): _enter(s, fr)}]
		return
	s.w.q = [{"go": _home_point(0)}]

func _enter(s: Dictionary, b: Dictionary) -> void:
	if b.owner != s.owner or (GARRISON.has(b.type) and not slot_free(b, s)):
		_retreat(s)
		return
	if s.get("ai_out", false) and s.owner > 0:
		s.ai_out = false
		ais[s.owner - 1].eco.out = maxi(0, int(ais[s.owner - 1].eco.get("out", 0)) - 1)
	s.home = b
	s.state = "garrison"
	s.w.node.visible = false
	_place_on_post(s, b)
	b.garrison += 1
	b.status = "ST_GUARDED"
	if not b.get("claimed", false):
		b.claimed = true
		claims.append({"pos": b.pos, "r": CLAIM[b.type], "owner": b.owner, "b": b})
		recompute()
		economy.message.emit(tr("MSG_TERRITORY"))

# Ränge wie im Browser
const RANKS := {"schwert": ["RANK_WAECHTER", "RANK_LANDSKNECHT", "RANK_WAFFENKNECHT", "RANK_RITTER", "RANK_BURGMANN"], "bogen": ["RANK_JAEGER", "RANK_SCHUETZE", "RANK_MEISTERSCHUETZE"]}

# Kampfbuch-Statistik (Kingman 04.12.): nur Spieler, nur Anzeige
var fstats := {"won": 0, "lost": 0, "captured": 0, "fallen": 0}

func _best_defender_s(b: Dictionary):
	var best = null
	for d in soldiers:
		if d.owner != 0:
			continue
		var ok: bool = (d.state == "hq" or d.state == "idle") if (b.type == "lager" and b.owner == 0) else (d.state == "garrison" and d.home == b)
		if ok and (best == null or float(d.get("str", 1.0)) > float(best.get("str", 1.0))):
			best = d
	return best

func _won(d) -> void:
	if d is Dictionary:
		d.wins = int(d.get("wins", 0)) + 1
		d.foes = int(d.get("foes", 0)) + 1
	fstats.won += 1

func soldier_save(s: Dictionary) -> Array:
	return [String(s.w.get("pname", "")), int(s.get("wins", 0)), int(s.get("foes", 0))]

func soldier_load(s: Dictionary, e: Array, at: int) -> void:
	if e.size() > at and String(e[at]) != "":
		s.w.pname = String(e[at])
	if e.size() > at + 2:
		s.wins = int(e[at + 1])
		s.foes = int(e[at + 2])

func max_rank(kind: String) -> int:
	return RANKS[kind].size() - 1

func promo_cost(s: Dictionary) -> int:
	return 3 if s.rank >= 3 else (2 if s.rank >= 2 else 1)

# Stärke: Schwert 10, Bogen 8, je Rang +60 %, hungrig die Hälfte (für Zweikämpfe /10)
func strength(s: Dictionary) -> float:
	return roundf((8.0 if s.kind == "bogen" else 10.0) * (1.0 + s.rank * 0.6))

func _new_soldier(owner: int, at: Vector3, strength_or_rank: int, kind := "") -> Dictionary:
	# alte Spielstände: 1 = Kampfstock-Wächter, 2 = Schwertkämpfer, 3 = Bogenschütze
	if kind == "":
		kind = "bogen" if strength_or_rank == 3 else "schwert"
		strength_or_rank = 0 if strength_or_rank <= 2 else 0
	if kind == "bogen" and not ARCHERS:
		kind = "schwert"   # Bogenschützen aus alten Spielständen werden Schwertkämpfer gleichen Rangs
	var model := "waechter"
	if kind == "bogen" and ResourceLoader.exists("res://models/w_bogenschuetze.glb"):
		model = "bogenschuetze"
	elif kind == "schwert" and strength_or_rank > 0 and ResourceLoader.exists("res://models/w_schwertkaempfer.glb"):
		model = "schwertkaempfer"
	var w: Dictionary = settlers.spawn(model, at)
	w.role = "soldat"
	_sash(w.node, OWNER_COL[owner])
	var s := {"w": w, "owner": owner, "kind": kind, "rank": strength_or_rank, "xp": 0.0, "home": null, "state": "idle"}
	s.str = strength(s) / 10.0
	soldiers.append(s)
	dress_rank(s)
	return s

# Rüstung, Umhang, Helmspitze und Rangstreifen (wie dressRank im Browser)
func dress_rank(s: Dictionary) -> void:
	var node: Node3D = s.w.node
	var old = node.get_node_or_null("Rang")
	if old:
		old.free()
	s.str = strength(s) / 10.0
	var g := Node3D.new()
	g.name = "Rang"
	node.add_child(g)
	var cols := [null, Color("8a6a45"), Color("9aa0aa"), Color("b8bec8"), Color("d8dce4")]
	var r: int = mini(2, s.rank) if s.kind == "bogen" else s.rank
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.78, 0.3)
	gold.metallic = 0.6
	if cols[r] != null:
		var a := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.17
		cy.bottom_radius = 0.21
		cy.height = 0.38
		a.mesh = cy
		var am := StandardMaterial3D.new()
		am.albedo_color = cols[r]
		am.metallic = 0.5 if r >= 2 else 0.0
		am.roughness = 0.45
		a.material_override = am
		a.position = Vector3(0, 0.68, 0)
		g.add_child(a)
	if s.rank >= 3 or (s.kind == "bogen" and s.rank >= 2):
		var c := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.38, 0.55, 0.03)
		c.mesh = bx
		var cm := StandardMaterial3D.new()
		cm.albedo_color = OWNER_COL[s.owner]
		c.material_override = cm
		c.position = Vector3(0, 0.6, -0.2)
		c.rotation.x = 0.12
		g.add_child(c)
	if s.rank >= 4:
		var t := MeshInstance3D.new()
		var cn := CylinderMesh.new()
		cn.top_radius = 0.0
		cn.bottom_radius = 0.06
		cn.height = 0.16
		t.mesh = cn
		t.material_override = gold
		t.position = Vector3(0, 1.35, 0)
		g.add_child(t)
	for i in s.rank + 1:
		var st := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.06, 0.02, 0.02)
		st.mesh = sb
		st.material_override = gold
		st.position = Vector3(0.12, 0.55 + i * 0.05, 0.19)
		g.add_child(st)

func _sash(node: Node3D, col: Color) -> void:
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.34, 0.08, 0.26)
	m.mesh = bx
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	m.position = Vector3(0, 0.62, 0)
	node.add_child(m)

# ---------- Wache am Haupthaus ----------
const HQ_SLOTS := 4          # so viele Wächter passen ans Tor (ohne Mauer)
const HQ_START_GUARDS := 2   # ab Spielbeginn zugeteilt
const START_FREE := 4        # dazu freie Schwertkämpfer für die ersten Türme (keine Miliz mehr, Kingman 04.12.)

# ---------- Wehrmauer ums Haupthaus (teurer Ausbau in 2 Stufen) ----------
const WALL := [
	{},
	{"name": "WALL_1", "cost": {"stamm": 40, "bretter": 30, "muenzen": 25}, "time": 90.0, "slots": 2, "def": 0.35},
	{"name": "WALL_2", "cost": {"stein": 80, "ziegel": 40, "eisenbarren": 10, "muenzen": 80}, "time": 180.0, "slots": 4, "def": 0.8},
]
var wall := 0          # fertige Stufe
var wall_t := 0.0      # Restzeit des laufenden Ausbaus (0 = keiner)
var _wall_node: Node3D

var hq_want := HQ_START_GUARDS   # Regler im Reiter „Wache“: so viele Soldaten bewachen das Haupthaus (Kingman, 05.12.)
func hq_max() -> int:
	return 8 + hq_slots()

func hq_slots() -> int:
	var n := HQ_SLOTS
	for i in range(1, wall + 1):
		n += int(WALL[i].slots)
	return n

func wall_def() -> float:
	return 1.0 + (float(WALL[wall].def) if wall > 0 else 0.0)

func wall_can_build() -> bool:
	if wall >= WALL.size() - 1 or wall_t > 0.0:
		return false
	for k in WALL[wall + 1].cost:
		if int(economy.stock.get(k, 0)) < int(WALL[wall + 1].cost[k]):
			return false
	return true

func wall_start() -> bool:
	if not wall_can_build():
		return false
	for k in WALL[wall + 1].cost:
		economy.stock[k] = int(economy.stock.get(k, 0)) - int(WALL[wall + 1].cost[k])
	economy.changed.emit()
	wall_t = float(WALL[wall + 1].time)
	_wall_mesh(wall, true)
	return true

func _wall_tick(dt: float) -> void:
	if wall_t <= 0.0:
		return
	wall_t -= dt * float(economy.tf())
	if wall_t <= 0.0:
		wall_t = 0.0
		wall += 1
		_wall_mesh(wall, false)
		economy.message.emit(tr("MSG_WALL_DONE") % tr(WALL[wall].name))

func set_wall(level: int, rest := 0.0) -> void:
	wall = clampi(level, 0, WALL.size() - 1)
	wall_t = rest
	_wall_mesh(wall, rest > 0.0)

# Ring um das Haupthaus mit Tor zur Tür (+Z). Stufe 1 Holzpalisade, Stufe 2 Steinmauer mit Türmen.
func _wall_mesh(level: int, building: bool) -> void:
	if _wall_node:
		_wall_node.queue_free()
		_wall_node = null
	if level <= 0 and not building:
		return
	_wall_node = Node3D.new()
	_wall_node.name = "Wehrmauer"
	add_child(_wall_node)
	var stone := level >= 2 or (building and level >= 1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.47, 0.45, 0.41) if stone else Color(0.45, 0.31, 0.18)
	mat.roughness = 0.95
	if building:
		mat.albedo_color = mat.albedo_color.lerp(Color(0.8, 0.75, 0.6), 0.35)
	var R := 9.5
	var gate := 0.42   # halbe Torbreite (Winkel)
	var n := 44
	for i in n:
		var a := TAU * (float(i) + 0.5) / n
		var d := wrapf(a - PI / 2.0, -PI, PI)   # +Z liegt bei a = PI/2
		if absf(d) < gate:
			continue
		var p := Vector3(cos(a) * R, 0, sin(a) * R)
		p.y = terrain.height(p.x, p.z)
		var m := MeshInstance3D.new()
		if stone:
			var bx := BoxMesh.new()
			bx.size = Vector3(1.45, 2.2 if not building else 1.1, 0.7)
			m.mesh = bx
			m.position = p + Vector3(0, bx.size.y / 2.0 - 0.1, 0)
		else:
			var cy := CylinderMesh.new()
			cy.top_radius = 0.14; cy.bottom_radius = 0.2
			cy.height = 2.4 if not building else 1.2
			m.mesh = cy
			m.position = p + Vector3(0, cy.height / 2.0 - 0.1, 0)
		m.material_override = mat
		_wall_node.add_child(m)
		m.look_at_from_position(m.position, Vector3(0, m.position.y, 0), Vector3.UP)
		if not stone:
			# Palisade: dichte Pfähle, je Segment drei
			for k in [-0.45, 0.45]:
				var m2 := m.duplicate()
				m2.position = m.position + m.global_transform.basis.x * k if m.is_inside_tree() else m.position
				_wall_node.add_child(m2)
				m2.translate_object_local(Vector3(k, 0, 0))
		elif not building and i % 11 == 5:
			var t := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 1.0; tc.bottom_radius = 1.15; tc.height = 3.6
			t.mesh = tc
			t.material_override = mat
			t.position = p + Vector3(0, 1.7, 0)
			_wall_node.add_child(t)
	# Torpfosten
	for sgn in [-1.0, 1.0]:
		var a: float = PI / 2.0 + sgn * gate
		var p := Vector3(cos(a) * R, 0, sin(a) * R)
		p.y = terrain.height(p.x, p.z)
		var g := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(1.2, 3.4 if not building else 1.6, 1.2)
		g.mesh = gb
		g.material_override = mat
		g.position = p + Vector3(0, gb.size.y / 2.0 - 0.1, 0)
		_wall_node.add_child(g)

var _hq_chk := 4.0
func hq_guards() -> Array:
	return soldiers.filter(func(x): return x.owner == 0 and x.state == "hq")

func start_hq_guards() -> void:
	for i in HQ_START_GUARDS:
		var s := _new_soldier(0, settlers.lager_door(), 0, "schwert")
		hq_post(s)
	for i in START_FREE:
		_new_soldier(0, settlers.lager_door() + Vector3(randf_range(-3, 3), 0, randf_range(1.5, 3.5)), 0, "schwert")

func hq_post(s: Dictionary) -> void:
	s.state = "hq"
	s.home = null
	_place_hq_guards()

# Wache am Haupthaus läuft automatisch (Kingman 04.12.): 2 Wächter stehen immer am Tor.
# Fertig geübte freie Soldaten (oder alle, wenn es keine Kaserne gibt) stellen sich dazu, bis alle Plätze voll sind.
# Braucht ein Turm oder ein Angriff Leute, gehen zuerst die zusätzlichen Wächter – 2 bleiben immer.
func hq_auto() -> void:
	hq_want = clampi(hq_want, HQ_START_GUARDS, hq_max())
	var g := hq_guards()
	if g.size() > hq_want:   # Regler heruntergesetzt: die Schwächsten gehen zurück (in die Kaserne)
		for x in hq_spare():
			x.state = "idle"
			x.w.q = []
		_place_hq_guards()
		return
	if g.size() >= hq_want:
		return
	var cand: Array = soldiers.filter(func(x): return x.owner == 0 and x.state == "idle")
	cand.sort_custom(func(a, b): return float(a.str) > float(b.str))
	var n := g.size()
	for x in cand:
		if n >= hq_want:
			break
		_kas_leave(x)
		x.state = "hq"
		x.home = null
		x.w.q = []
		n += 1
	if n != g.size():
		_place_hq_guards()

# Wächter über der eingestellten Zahl (nur nach dem Herunterregeln) – die Wache selbst bleibt immer am Haupthaus
func hq_spare() -> Array:
	var g := hq_guards()
	if g.size() <= hq_want:
		return []
	g.sort_custom(func(a, b): return float(a.str) < float(b.str))
	return g.slice(0, g.size() - hq_want)

func hq_call_up() -> bool:
	if hq_guards().size() >= hq_max():
		return false
	hq_want = maxi(hq_want, hq_guards().size() + 1)
	var best = null
	for x in soldiers:
		if x.owner == 0 and x.state == "idle" and (best == null or float(x.str) > float(best.str)):
			best = x
	if best == null:
		return false
	hq_post(best)
	return true

func hq_dismiss() -> bool:
	var g := hq_guards()
	if g.is_empty():
		return false
	var s: Dictionary = g[-1]
	s.state = "idle"
	_place_hq_guards()
	return true

# Wächter stehen links und rechts der Tür und schauen nach draußen
func _place_hq_guards() -> void:
	var door: Vector3 = settlers.lager_door()
	var out := door - Vector3.ZERO
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3(0, 0, 1)
	var side := Vector3(out.z, 0, -out.x)
	var g := hq_guards()
	var alarm := _hq_alarm()
	for i in g.size():
		var gs: Dictionary = g[i]
		if not alarm:
			# Friedenszeit (Kingman 05.12.): die Wachen sind im Haupthaus stationiert – sie gehen hinein
			if gs.get("hq_in", false) and not gs.w.node.visible:
				continue
			gs.w.q = [{"go": door}, {"fn": _go_inside.bind(gs)}]
			continue
		# Angriff aufs Haupthaus: die Wachen kommen heraus, links und rechts vom Eingang
		if not gs.w.node.visible:
			gs.w.node.position = door
			gs.w.node.visible = true
		gs.hq_in = false
		var k: float = (2.4 + float(i / 2) * 1.0) * (1.0 if i % 2 == 0 else -1.0)
		var p: Vector3 = door + side * k + out * 0.9
		p.y = terrain.height(p.x, p.z)
		gs.w.q = [{"go": p}, {"face": p + out * 10.0}]

func _idle_inside(s: Dictionary) -> void:
	if s.state == "idle" and not _hq_alarm() and _kaserne() == null:
		s.hq_in = true
		s.w.node.visible = false

func _go_inside(gs: Dictionary) -> void:
	if gs.state == "hq" and not _hq_alarm():
		gs.hq_in = true
		gs.w.node.visible = false

# Feinde unterwegs zum Haupthaus oder schon davor?
func _hq_alarm() -> bool:
	return soldiers.any(func(x): return x.owner != 0 and (x.state == "attack" or x.state == "arrived") and x.get("target") is Dictionary and x.target.get("type", "") == "lager" and int(x.target.get("owner", 0)) == 0)

func _free_soldier(owner: int):
	for s in soldiers:
		if s.owner == owner and s.state == "idle":
			return s
	return null

# Kaserne (wie im Browser): Aufträge Schwertkämpfer / Bogenschütze / Beförderung,
# Material bringen die Träger ins Eingangslager. Dazu Sold (Essen) und Übung.
var _barracks_t := 0.0
func _barracks(dt: float) -> void:
	var tf: float = economy.tf()
	for b in economy.buildings:
		if b.type != "kaserne" or b.build < 1.0 or b.get("removed", false):
			continue
		economy.bufs(b)
		if b.get("paused", false):
			continue
		if b.get("train_t", 0.0) > 0.0:
			b.train_t -= dt
			if b.train_t <= 0.0:
				_train_done(b)
			continue
		if not ARCHERS and int(b.get("trB", 0)) > 0:
			b.trB = 0   # alte Bogenschützen-Aufträge (Spielstände vor 0.0.0.4.90) verfallen
		var people_ok: bool = economy.free_people() > 0 or ((int(b.get("trS", 0)) > 0 or int(b.get("trB", 0)) > 0) and economy.take_person())
		if (int(b.get("trS", 0)) > 0 or int(b.get("trB", 0)) > 0) and not people_ok and int(b.get("promo", 0)) == 0:
			b.running = false
			b.status = "ST_NO_PEOPLE"
			continue
		if int(b.get("trS", 0)) > 0 and people_ok and economy.has_in(b, {"schwert": 1, "schild": 1}):
			economy.take_in(b, {"schwert": 1, "schild": 1})
			b.trS -= 1
			b.train = "schwert"
			b.train_t = 6.0 * 2.5 * tf
			b.status = "ST_TRAIN_SWORD"
			b.running = true
		elif ARCHERS and int(b.get("trB", 0)) > 0 and people_ok and economy.has_in(b, {"bogen": 1, "pfeile": 5}):
			economy.take_in(b, {"bogen": 1, "pfeile": 5})
			b.trB -= 1
			b.train = "bogen"
			b.train_t = 6.0 * 2.5 * tf
			b.status = "ST_TRAIN_BOW"
			b.running = true
		else:
			var cand = _promo_cand()
			if int(b.get("promo", 0)) > 0 and cand != null and economy.has_in(b, {"muenzen": promo_cost(cand)}):
				economy.take_in(b, {"muenzen": promo_cost(cand)})
				b.promo -= 1
				b.train = "promo"
				b.cand = cand
				b.train_t = 3.0 * 2.5 * tf
				b.status = "ST_PROMOTE"
				b.running = true
			else:
				b.running = false
				b.status = "ST_WAIT_GEAR" if (int(b.get("trS", 0)) + int(b.get("trB", 0)) + int(b.get("promo", 0))) > 0 else "ST_BARRACKS_READY"
	# Übung, automatisch Posten besetzen
	for s in soldiers:
		if s.owner != 0:
			continue
		# Soldaten essen nichts mehr (Kingman, 03.12.) – kein Hunger, keine halbe Stärke
		var kz = kas_of(s)
		if s.state != "idle" and (s.get("kas_in", false) or s.has("kas")):
			_kas_leave(s)   # zu Turm, Angriff oder Wache: kommt sichtbar aus der Kaserne
		if s.state == "idle" and kz == null and (s.get("kas_in", false) or s.get("drilling", false)):
			_kas_leave(s)   # Kaserne abgerissen oder erobert: zurück zum Haupthaus
		if s.state == "idle" and kz != null:
			if _hq_alarm():
				_kas_leave(s)
			else:
				_drill(s, kz)
		if s.state == "idle" and s.rank < mini(2, max_rank(s.kind)) and kz != null:
			s.xp = float(s.get("xp", 0.0)) + dt / (300.0 * tf)
			if s.xp >= 1.0:
				s.xp = 0.0
				s.rank += 1
				dress_rank(s)
				economy.message.emit(tr("MSG_RANK_UP") % tr(RANKS[s.kind][s.rank]))
	_barracks_t += dt
	if _barracks_t >= 20.0:
		_barracks_t = 0.0
		for b in economy.buildings:
			if GARRISON.has(b.type) and b.build >= 1.0 and b.get("owner", 0) == 0 and int(b.garrison) + int(b.get("incoming", 0)) < GARRISON[b.type] and (soldiers.any(func(c): return c.owner == 0 and c.state == "idle" and slot_free(b, c)) or hq_spare().any(func(c): return slot_free(b, c))):
				_man_tower(b)
		hq_auto()

# Bogenschützen stehen sichtbar auf der Turmplattform (wie placeOnPost im Browser)
const PLAT := {"wachstube": [1.888, [[-0.32, 0.19], [0.32, -0.19]]], "wachturm": [2.66, [[-0.6, 0.6], [0.6, 0.6], [0.6, -0.6], [-0.6, -0.6]]], "wehrturm": [3.36, [[-0.45, 0.45], [0.45, 0.45]]], "burg": [2.62, [[-1.4, 1.4], [-0.2, 1.5], [0.9, 1.5], [1.5, 0.2], [1.4, -1.4], [0.2, -1.5], [-1.4, -1.4], [-1.5, -0.1]]]}   # Burghof ohne Haus: 8 Plätze, Ecke +x/+z bleibt für den Fahnenmast frei
func _place_on_post(s: Dictionary, b: Dictionary) -> void:
	# Alle Soldaten (auch Schwertkämpfer und Wächter) stehen oben auf der Plattform und halten Ausschau (Kingman, 03.12.);
	# sind alle Plätze belegt, warten die übrigen im Turm
	if not PLAT.has(b.type) or not is_instance_valid(b.get("node")):
		return
	var used: Array = soldiers.filter(func(x): return x != s and x.get("home") == b and x.get("spot", -1) >= 0).map(func(x): return x.spot)
	var P: Array = PLAT[b.type]
	for i in P[1].size():
		if i in used:
			continue
		s.spot = i
		var sc: float = b.node.scale.x
		var off := Vector3(P[1][i][0], 0, P[1][i][1]).rotated(Vector3.UP, b.node.rotation.y) * sc
		s.w.q = []
		s.w.node.position = Vector3(b.pos.x + off.x, b.node.position.y + float(P[0]) * sc, b.pos.z + off.z)
		s.w.node.rotation.y = atan2(off.x, off.z)
		s.w.node.visible = true
		s.w.on_post = true
		return

# ---------- Kaserne: freie Soldaten warten im Haus, zwei bis drei üben sichtbar an den Strohpuppen (Kingman, 05.12.) ----------
const DRILL_SHIFT := 50.0   # Sekunden, dann wird an den Puppen gewechselt
func _kas_ok(k) -> bool:
	return k is Dictionary and k.get("type", "") == "kaserne" and float(k.get("build", 0.0)) >= 1.0 and not k.get("removed", false) and int(k.get("owner", 0)) == 0 and is_instance_valid(k.get("node"))

# In welcher Kaserne ist der freie Soldat zu Hause? (die nächste; null = keine Kaserne → Haupthaus)
func kas_of(s: Dictionary):
	if s.state != "idle":
		return null
	var k = s.get("kas")
	if _kas_ok(k):
		return k
	var best = null
	for b in economy.buildings:
		if _kas_ok(b) and (best == null or b.pos.distance_squared_to(s.w.node.position) < best.pos.distance_squared_to(s.w.node.position)):
			best = b
	s.kas = best
	return best

func kas_soldiers(k: Dictionary) -> Array:
	return soldiers.filter(func(x): return x.owner == 0 and x.state == "idle" and x.get("kas") == k and not x.w.get("dead", false))

# Soldat verlässt die Kaserne (Turm, Angriff, Wache, Alarm): sichtbar an der Tür
func _kas_leave(s: Dictionary) -> void:
	if s.get("kas_in", false):
		var k = s.get("kas")
		if not s.w.node.visible:
			var p: Vector3 = Barracks.gate(k) if (k is Dictionary and is_instance_valid(k.get("node"))) else settlers.lager_door()
			p.y = terrain.height(p.x, p.z)
			s.w.node.position = p
			s.w.node.visible = true
	s.kas_in = false
	s.drilling = false
	s.erase("kas")

func _kas_inside(s: Dictionary, k: Dictionary) -> void:
	if s.state == "idle" and s.get("kas") == k and _kas_ok(k) and not _hq_alarm():
		s.kas_in = true
		s.w.node.visible = false

func _drill(s: Dictionary, k: Dictionary) -> void:
	var w: Dictionary = s.w
	var mates: Array = kas_soldiers(k)
	var n: int = mates.size()
	var i: int = maxi(0, mates.find(s))
	var slots: int = Barracks.DUMMIES.size()
	var off: int = int(time / DRILL_SHIFT) % maxi(1, n)
	var pos: int = (i - off + n) % maxi(1, n)
	var active: bool = pos < mini(slots, 3) and (n > 1 or true)
	if active != s.get("drilling", false) and (active or not w.q.is_empty()):
		w.q = []   # Schichtwechsel
	s.drilling = active
	if not w.q.is_empty():
		return
	if active:
		if s.get("kas_in", false) and not w.node.visible:
			var d: Vector3 = Barracks.house_door(k)
			d.y = terrain.height(d.x, d.z)
			w.node.position = d
			w.node.visible = true
		s.kas_in = false
		var spot: Vector3 = Barracks.drill_spot(k, pos)
		spot.y = terrain.height(spot.x, spot.z)
		var look: Vector3 = Barracks.dummy_pos(k, pos)
		if w.node.position.distance_to(spot) > 0.5:
			var far: bool = w.node.position.distance_to(k.pos) > 9.0
			w.q = ([{"go": Barracks.gate(k)}] if far else []) + [{"walk": spot, "checked": true}, {"face": look}]
		else:
			w.q = [{"face": look}, {"anim": "chop", "wait": 2.0 + randf() * 2.0}, {"wait": 0.6 + randf()}]
	elif not s.get("kas_in", false):
		var far2: bool = w.node.position.distance_to(k.pos) > 9.0
		w.q = ([{"go": Barracks.gate(k)}] if far2 else []) + [{"walk": Barracks.house_door(k), "checked": true}, {"fn": _kas_inside.bind(s, k)}]

# KI-Kasernen: zwei Kämpfer üben sichtbar an den Strohpuppen (nur Schau – zählen nicht als Soldaten)
var _deko: Array = []
var _deko_t := 0.0
func _ai_deko(dt: float) -> void:
	_deko_t -= dt
	if _deko_t > 0.0:
		return
	_deko_t = 3.0
	for d in _deko.duplicate():
		var b: Dictionary = d.b
		var ai: Dictionary = b.ai
		if b.get("destroyed", false) or not is_instance_valid(b.get("node")) or not ai.alive or not (b in ai.buildings):
			for w in d.ws:
				settlers._remove(w)
			_deko.erase(d)
			continue
		for i in d.ws.size():
			var w: Dictionary = d.ws[i]
			if w.q.is_empty():
				w.q = [{"face": Barracks.dummy_pos(b, i)}, {"anim": "chop", "wait": 2.0 + randf() * 2.0}, {"wait": 0.5 + randf()}]
	for ai in ais:
		if not ai.alive:
			continue
		for b in ai.buildings:
			if b.type != "kaserne" or b.get("destroyed", false) or float(b.get("build", 1.0)) < 1.0 or not is_instance_valid(b.get("node")) or _deko.any(func(d): return d.b == b):
				continue
			var ws: Array = []
			for i in 2:
				var p: Vector3 = Barracks.drill_spot(b, i)
				p.y = terrain.height(p.x, p.z)
				var w: Dictionary = settlers.spawn("waechter", p)
				w.role = "soldat"
				_sash(w.node, OWNER_COL[ai.id])
				ws.append(w)
			_deko.append({"b": b, "ws": ws})

func _kaserne():
	for b in economy.buildings:
		if b.type == "kaserne" and b.build >= 1.0 and not b.get("removed", false):
			return b
	return null

func _promo_cand():
	var best = null
	for s in soldiers:
		if s.owner == 0 and s.rank < max_rank(s.kind) and (best == null or s.rank < best.rank):
			best = s
	return best

func _train_done(b: Dictionary) -> void:
	b.running = false
	match String(b.get("train", "")):
		"schwert":
			_new_soldier(0, settlers.door_of(b), 0, "schwert")
			economy.message.emit(tr("MSG_SWORDSMAN"))
		"bogen":
			_new_soldier(0, settlers.door_of(b), 0, "bogen")
			economy.message.emit(tr("MSG_ARCHER"))
		"promo":
			var c = b.get("cand")
			if c != null and soldiers.has(c) and c.rank < max_rank(c.kind):
				c.rank += 1
				c.xp = 0.0
				dress_rank(c)
				economy.message.emit(tr("MSG_PROMOTED") % tr(RANKS[c.kind][c.rank]))
			b.erase("cand")
	economy.changed.emit()

# ---------- Angriff ----------
func enemy_at(p: Vector3):
	for ai in ais:
		if not ai.alive:
			continue
		for b in ai.buildings:
			if (b.type == "lager" or GARRISON.has(b.type)) and Vector2(b.pos.x - p.x, b.pos.z - p.z).length() < 4.5:
				return b
	return null

# Wie viele Wachen ein Turm beim Angreifen mindestens behält: die Hälfte der vollen Besatzung (aufgerundet)
func keep_of(b: Dictionary) -> int:
	return maxi(1, ceili(float(GARRISON.get(b.type, 2)) / 2.0))

func hq_min(ai: Dictionary) -> int:
	return int(HQ_MIN.get(String(ai.diff), 6))

# Erreichbar, wenn das Gebiet des Ziels höchstens REACH Meter von der eigenen Grenze entfernt ist
# (ein Turm steht ja mitten in seinem Gebiet – bei aneinanderstoßenden Grenzen ist er immer erreichbar)
func in_reach(owner: int, b: Dictionary) -> bool:
	var tr_: float = float(CLAIM.get(b.type, 30.0))
	for c in claims:
		if c.owner == owner and Vector2(c.pos.x - b.pos.x, c.pos.z - b.pos.z).length() - float(c.r) - tr_ <= REACH:
			return true
	return false

# Freie Soldaten + Turmbesatzung über der halben Besatzung (jeder Turm behält die Hälfte, Kingman 05.12.)
func available(owner: int) -> Array:
	var out: Array = soldiers.filter(func(s): return s.owner == owner and s.state == "idle")
	if owner == 0:
		out.append_array(hq_spare())   # zusätzliche Wächter am Tor dürfen mit – 2 bleiben immer
	var spare := {}
	for s in soldiers:
		if s.owner == owner and s.state == "garrison" and s.home:
			var key := str(s.home.pos)
			var left: int = spare.get(key, s.home.garrison)
			if left > keep_of(s.home):
				out.append(s)
				spare[key] = left - 1
	return out

func avail_kinds(owner: int) -> Dictionary:
	var av := available(owner)
	return {"S": av.filter(func(x): return x.get("kind", "schwert") != "bogen").size(), "B": av.filter(func(x): return x.get("kind", "") == "bogen").size()}

# Angriff mit gewählter Zahl Schwertkämpfer und Bogenschützen (wie im Browser), stärkste zuerst
func attack_mix(target: Dictionary, n_s: int, n_b: int) -> int:
	var av := available(0)
	av.sort_custom(func(a, c): return a.rank > c.rank)
	var pick: Array = av.filter(func(x): return x.get("kind", "schwert") != "bogen").slice(0, n_s) + av.filter(func(x): return x.get("kind", "") == "bogen").slice(0, n_b)
	return _attack_list(target, pick)

func attack(owner: int, target: Dictionary, count: int) -> int:
	return _attack_list(target, available(owner).slice(0, count))

func _attack_list(target: Dictionary, list: Array) -> int:
	if peace():
		economy.message.emit(tr("MSG_PEACE"))
		return 0
	if list.size() and int(list[0].owner) == 0 and not in_reach(0, target):
		economy.message.emit(tr("MSG_TOO_FAR"))
		return 0
	if int(target.get("owner", 0)) > 0 and list.size():
		ais[int(target.owner) - 1].angry = true   # angegriffene KI schlägt eher zurück
	# Formation: Schwertkämpfer vorne, Bogenschützen dahinter
	list.sort_custom(func(a, c): return a.get("kind", "schwert") == "schwert" and c.get("kind", "schwert") == "bogen")
	var i := 0
	var from_gate := list.any(func(s): return s.state == "hq")
	for s in list:
		if s.state == "garrison" and s.home:
			s.home.garrison -= 1
		s.slot = i
		i += 1
		_send(s, target)
	if from_gate:
		_place_hq_guards()
	return list.size()

func _send(s: Dictionary, target: Dictionary) -> void:
	var start: Vector3
	if s.state == "garrison" or not s.w.node.visible:
		start = settlers.door_of(s.home) if s.home else s.w.node.position
		s.w.node.position = start
	if s.home and s.owner == 0 and POSTS.has(s.home.type):
		s.from = s.home
	s.home = null
	s.spot = -1
	s.w.on_post = false
	s.w.node.visible = true
	s.state = "attack"
	s.target = target
	# Aufstellung vor dem Ziel: Reihen zu 4, Bogenschützen 4 m weiter hinten
	var d: Vector3 = _door(target)
	var away: Vector3 = (d - target.pos)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3(0, 0, 1)
	var side := away.cross(Vector3.UP)
	var k: int = int(s.get("slot", 0))
	var back: float = (k / 4) * 1.1 + (4.0 if s.get("kind", "schwert") == "bogen" else 0.0)
	var spot: Vector3 = d + away * back + side * ((k % 4) - 1.5) * 1.0
	spot.y = terrain.height(spot.x, spot.z)
	s.w.q = [
		{"go": spot},
		{"face": target.pos},
		{"fn": func(): s.state = "arrived"},
		{"anim": "shoot" if s.get("kind", "") == "bogen" else "chop", "until": func(): return s.state != "arrived"},
	]

func _door(b: Dictionary) -> Vector3:
	var p: Vector3 = b.pos + Vector3(0, 0, 3.6).rotated(Vector3.UP, b.node.rotation.y)
	p.y = terrain.height(p.x, p.z)
	return p

func _fight(dt: float) -> void:
	_wall_tick(dt)
	for s in soldiers.duplicate():
		if s.state != "arrived":
			continue
		var b: Dictionary = s.target
		if b.get("destroyed", false) or b.owner == s.owner:
			_retreat(s)
			continue
		if b.type == "lager" and b.owner == 0:
			b.garrison = soldiers.filter(func(d): return d.owner == 0 and (d.state == "idle" or d.state == "hq")).size()
		s.fight_t = s.get("fight_t", 0.0) + dt
		if s.fight_t < 2.5:
			continue
		s.fight_t = 0.0
		if s.get("kind", "") == "bogen":
			_arrow(s.w.node.position + Vector3(0, 1.0, 0), b.pos + Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)))
		if b.garrison <= 0:
			if s.get("kind", "") == "bogen" and soldiers.any(func(o): return o.state == "arrived" and o.target == b and o.get("kind", "") != "bogen"):
				continue   # einnehmen müssen die Schwertkämpfer
			_capture(b, s)
			continue
		# Zweikampf: Verteidiger hat einen kleinen Vorteil
		var att: float = s.str
		var dfn: float = 1.2 * (1.0 + 0.6 * int(ais[int(b.owner) - 1].get("rank", 0))) if b.owner != 0 else 1.2   # KI-Wache mit ihrem Übungsrang
		if b.owner == 0:
			dfn = 1.2 * _best_defender(b)
			if b.type == "lager":
				dfn *= wall_def()   # Wehrmauer stärkt die Verteidiger am Haupthaus
		if randf() < att / (att + dfn):
			if s.owner == 0:
				_won(s)
			elif b.owner == 0:
				fstats.lost += 1
			b.garrison -= 1
			if b.owner != 0 and b.type == "lager":
				var aw: Dictionary = ais[int(b.owner) - 1]
				aw.hq_lost = int(aw.get("hq_lost", 0)) + 1   # nur im Kampf gefallene Haupthaus-Wachen wachsen nach
			if b.owner != 0:
				_person_died(int(b.owner))   # KI-Verteidiger ist nur eine Zahl: Einwohner abziehen
			_kill_defender(b)
		else:
			if s.owner == 0:
				fstats.lost += 1
			elif b.owner == 0:
				_won(_best_defender_s(b))
			_kill(s)

func _best_defender(b: Dictionary) -> float:
	var best := 1.0
	if b.type == "lager" and b.owner == 0:
		# Haupthaus: der stärkste Wächter bzw. freie Soldat kämpft – mit seinem Rang
		for d in soldiers:
			if d.owner == 0 and (d.state == "hq" or d.state == "idle"):
				best = maxf(best, float(d.get("str", 1.0)))
		return best
	for d in soldiers:
		if d.owner == 0 and d.state == "garrison" and d.home == b:
			best = maxf(best, float(d.get("str", 1.0)))
	return best

func _kill_defender(b: Dictionary) -> void:
	if b.type == "lager" and b.owner == 0:
		var g := hq_guards()   # zuerst fallen die Wächter am Tor, dann freie Soldaten
		var d = g[0] if not g.is_empty() else _free_soldier(0)
		if d:
			_kill(d)
		return
	for d in soldiers:
		if d.state == "garrison" and d.home == b:
			_kill(d)
			return

func _kill(s: Dictionary) -> void:
	if s.owner == 0 and s in soldiers:
		fstats.fallen += 1
	soldiers.erase(s)
	_person_died(int(s.owner), s.get("ai_out", false))
	var w: Dictionary = s.w
	w.q = []
	w.node.visible = true
	var tw := create_tween()
	tw.tween_property(w.node, "rotation:z", PI / 2, 0.4)
	tw.tween_interval(2.0)
	tw.tween_callback(func(): settlers._remove(w))

# Ein gefallener Kämpfer war ein Einwohner: er fehlt danach wirklich (Spieler und KI gleich).
# Sein Platz im Haus wird frei, neue Einwohner kommen wie üblich über zufriedene Wohnhäuser nach.
func _person_died(owner: int, was_out := false) -> void:
	if owner == 0:
		economy.residents = maxi(0, economy.residents - 1)
		economy.changed.emit()
	elif owner - 1 < ais.size() and ais[owner - 1].has("eco"):
		var E: Dictionary = ais[owner - 1].eco
		E.residents = maxi(0, int(E.residents) - 1)
		if was_out:
			E.out = maxi(0, int(E.get("out", 0)) - 1)

func _capture(b: Dictionary, s: Dictionary) -> void:
	var old: int = b.owner
	if b.type == "lager":
		if old == 0:
			_lose()
		else:
			_defeat_ai(ais[old - 1])
		_retreat(s)
		return
	# Turm wechselt den Besitzer
	if s.owner == 0:
		fstats.captured += 1
	b.owner = s.owner
	if old > 0:
		ais[old - 1].buildings.erase(b)
		b.erase("ai")
		economy.buildings.append(b)
		builder.buildings.append(b)
		b.build = 1.0
		b.s = 1.5
		b.t = 0.0
	else:
		if s.owner > 0:
			economy.buildings.erase(b)
			builder.buildings.erase(b)
			ais[s.owner - 1].buildings.append(b)
	var fl: MeshInstance3D = flag_of(b.node)
	if fl:
		fl.material_override.albedo_color = OWNER_COL[s.owner]
	for c in claims:
		if c.b == b:
			c.owner = s.owner
	_enter(s, b)
	recompute()
	_take_over_outside()
	economy.message.emit(tr("MSG_CAPTURED") if s.owner == 0 else tr("MSG_LOST_TOWER"))

func _home_point(owner: int) -> Vector3:
	if owner == 0:
		return settlers.lager_door()
	return _door(ais[owner - 1].lager)

# Pfeil fliegt im Bogen zum Ziel
func _arrow(from: Vector3, to: Vector3) -> void:
	var a := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.04, 0.7)
	a.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.45, 0.32, 0.2)
	a.material_override = mt
	get_parent().add_child(a)
	a.position = from
	var dur := clampf(from.distance_to(to) / 18.0, 0.25, 1.2)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * from.distance_to(to) * 0.18
		if t > 0.01:
			a.look_at(p + (p - a.position).normalized() * 0.1 if (p - a.position).length() > 0.001 else p + Vector3.FORWARD, Vector3.UP)
		a.position = p, 0.0, 1.0, dur)
	tw.tween_interval(1.5)
	tw.tween_callback(a.queue_free)

# Gebäude versinkt in Rauch und Flammen (wie im Browser)
func sink(b: Dictionary, fire := false) -> void:
	b.destroyed = true
	if not is_instance_valid(b.get("node")):
		return
	var n: Node3D = b.node
	var fx := CPUParticles3D.new()
	fx.local_coords = false
	fx.amount = 28
	fx.lifetime = 2.2
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.material = smat
	fx.mesh = sm
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fx.emission_box_extents = Vector3(1.6, 0.4, 1.6)
	fx.direction = Vector3(0, 1, 0)
	fx.spread = 20.0
	fx.initial_velocity_min = 1.0
	fx.initial_velocity_max = 2.2
	fx.gravity = Vector3(0.3, 0.4, 0)
	fx.scale_amount_min = 1.0
	fx.scale_amount_max = 2.4
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.55, 0.15, 0.9) if fire else Color(0.55, 0.5, 0.45, 0.7))
	g.add_point(0.35, Color(0.35, 0.32, 0.3, 0.6))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.6, 0.6, 0.0))
	fx.color_ramp = g
	get_parent().add_child(fx)
	fx.position = b.pos + Vector3(0, 0.5, 0)
	fx.emitting = true
	var tw := create_tween()
	if fire:
		tw.tween_interval(2.5)
	tw.tween_property(n, "position:y", n.position.y - 4.0, 3.0).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "rotation:z", randf_range(-0.12, 0.12), 3.0)
	tw.tween_callback(n.queue_free)
	tw.tween_callback(func(): fx.emitting = false)
	tw.tween_interval(2.5)
	tw.tween_callback(fx.queue_free)

# KI-Gebäude außerhalb des eigenen Gebiets brennen nieder
# Nach einer Turm-Übernahme: Wirtschaftsgebäude, die jetzt im Gebiet eines anderen liegen, wechseln den Besitzer
# (Kingman 05.12.: „Übernehmen wäre besser“) – für beide Seiten gleich. Baustellen brennen ab.
func _take_over_outside() -> void:
	var won := 0
	var lost := {}
	for ai in ais:
		if not ai.alive:
			continue
		for b in ai.buildings.duplicate():
			if b.type == "lager" or GARRISON.has(b.type) or b.get("destroyed", false):
				continue
			var o := owner_at(b.pos)
			if o == ai.id:
				continue
			ai.buildings.erase(b)
			if o == 0 and float(b.get("build", 1.0)) >= 1.0 and is_instance_valid(b.get("node")):
				_to_player(b)
				won += 1
			elif o > 0 and ais[o - 1].alive and float(b.get("build", 1.0)) >= 1.0:
				_to_ai(b, ais[o - 1])
			else:
				sink(b, true)
	for b in economy.buildings.duplicate():
		if int(b.get("owner", 0)) != 0 or GARRISON.has(b.type) or b.get("hq", false) or b.type in ["lager", "bruecke"] or b.get("removed", false) or b.get("destroyed", false):
			continue
		if b == economy.buildings[0]:
			continue   # Haupthaus
		var o := owner_at(b.pos)
		if o <= 0 or not ais[o - 1].alive:
			continue
		var ai: Dictionary = ais[o - 1]
		var keep: Dictionary = economy.stock.duplicate()
		builder._demolish(b)   # räumt Arbeiter, Tiere, Felder, Bringplatz … weg
		economy.stock = keep   # keine Erstattung – das Gebäude ist verloren
		if float(b.get("build", 1.0)) >= 1.0:
			var nb := _ai_building(ai, b.type, b.pos, 0)
			nb.node.rotation.y = b.node.rotation.y
		lost[tr(ai.name)] = int(lost.get(tr(ai.name), 0)) + 1
	if won > 0:
		economy.message.emit(tr("MSG_TAKEN_OVER") % won)
	for nm in lost:
		economy.message.emit(tr("MSG_LOST_BUILDINGS") % [lost[nm], nm])

# KI-Gebäude wird ein fertiges Spieler-Gebäude (mit eigenem Arbeiter, Zubehör, Bringplatz wie gebaut)
func _to_player(b: Dictionary) -> void:
	var rot: float = b.node.rotation.y
	settlers.unblock_area(b.pos, 3.0)
	b.node.queue_free()
	builder.place_loaded({"type": b.type, "pos": [b.pos.x, b.pos.y, b.pos.z], "rot": rot, "build": 1.0, "lvl": int(b.get("lvl", 0))})
	var nb: Dictionary = economy.buildings[-1]
	nb.erase("loaded")

# Gebäude geht an eine KI über (Arbeiten übernimmt deren Wirtschaft)
func _to_ai(b: Dictionary, ai: Dictionary) -> void:
	var rot: float = b.node.rotation.y
	settlers.unblock_area(b.pos, 3.0)
	b.node.queue_free()
	var nb := _ai_building(ai, b.type, b.pos, 0)
	nb.node.rotation.y = rot

func _defeat_ai(ai: Dictionary) -> void:
	ai.alive = false
	for b in ai.buildings:
		sink(b, true)
	claims = claims.filter(func(c): return c.owner != ai.id)
	for s in soldiers.duplicate():
		if s.owner == ai.id:
			_kill(s)
	recompute()
	economy.message.emit(tr("MSG_AI_DEFEATED") % tr(ai.name))
	if ais.all(func(a): return not a.alive):
		economy.message.emit(tr("MSG_VICTORY"))
		game_won.emit()

signal game_won
signal game_lost

func _lose() -> void:
	if game_over:
		return
	game_over = true
	economy.message.emit(tr("MSG_DEFEAT"))
	game_lost.emit()

# ---------- KI ----------
func _ai_tick(ai: Dictionary, dt: float) -> void:
	if not ai.alive:
		return
	var D: Dictionary = DIFF[ai.diff]
	ai.t_attack += dt
	# Wirtschaft, Bauen, Einwohner, Soldaten – nach denselben Regeln wie beim Spieler
	aie.tick(ai, dt)
	# Übung: mit Kaserne alle AI_DRILL_T Sekunden ein Rang mehr
	if ai.buildings.any(func(x): return x.type == "kaserne" and float(x.get("build", 1.0)) >= 1.0 and not x.get("destroyed", false)):
		ai.drill = float(ai.get("drill", 0.0)) + dt
		if ai.drill >= AI_DRILL_T and int(ai.get("rank", 0)) < int(AI_MAX_RANK.get(String(ai.diff), 2)):
			ai.drill = 0.0
			ai.rank = int(ai.get("rank", 0)) + 1
	# Haupthaus-Wache wächst langsam nach, wenn welche gefallen sind (nicht während eines Angriffs aufs Haupthaus)
	if int(ai.lager.garrison) < hq_min(ai) and int(ai.get("hq_lost", 0)) > 0:
		var hit: bool = soldiers.any(func(x): return x.owner != ai.id and x.get("target") == ai.lager)
		if not hit:
			ai.regen = float(ai.get("regen", 0.0)) + dt
			if ai.regen >= float(HQ_REGEN.get(String(ai.diff), 90.0)):
				ai.regen = 0.0
				ai.lager.garrison += 1
				ai.hq_lost = int(ai.hq_lost) - 1
	# Türme mit ausgebildeten Kämpfern aus dem Lager auffüllen – die Haupthaus-Wache bleibt; erst wenn genug
	# Kämpfer übrig sind, werden Türme voll besetzt (vorher je 1 Wache, damit die KI sich ausbreiten kann)
	if ai.lager.garrison > hq_min(ai) + 2:
		for b in ai.buildings:
			if GARRISON.has(b.type) and b.get("build", 1.0) >= 1.0 and not b.get("destroyed", false) and int(b.garrison) < GARRISON[b.type]:
				b.garrison += 1
				ai.lager.garrison -= 1
				break
	var early: bool = ai.get("angry", false) and ai.diff != "leicht"
	if (time > FIRST_ATTACK.get(ai.diff, 2700.0) or early) and ai.t_attack >= D.attack and not ai.get("peaceful", false):
		ai.t_attack = D.attack * randf_range(-0.2, 0.2)
		_ai_attack(ai, D.wave)

func _ai_expand(ai: Dictionary) -> void:
	# neuer Wachturm am Rand des eigenen Gebiets, Richtung Spieler
	var towers: Array = ai.buildings.filter(func(b): return b.type == "lager" or GARRISON.has(b.type))
	for tries in 30:
		var base: Dictionary = towers[randi() % towers.size()]
		var dir: Vector3 = (Vector3.ZERO - base.pos).normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2))
		var p: Vector3 = base.pos + dir * randf_range(18.0, 24.0)
		if not _good_spot(p) or owner_at(p) not in [ai.id, -1]:
			continue
		if ai.buildings.any(func(b): return b.pos.distance_to(p) < 9.0):
			continue
		var b := _ai_building(ai, "wachturm", p, 1)
		ai.lager.garrison -= 1
		claims.append({"pos": b.pos, "r": CLAIM.wachturm, "owner": ai.id, "b": b})
		recompute()
		return

# Ziele wie aiTargets im Browser: besetzte Posten des Spielers in Reichweite (70 m vom KI-Gebiet), sonst das Lager
func _ai_targets(ai: Dictionary) -> Array:
	var posts: Array = economy.buildings.filter(func(b): return b.get("owner", 0) == 0 and GARRISON.has(b.type) and b.get("claimed", false) and not b.get("destroyed", false))
	var list: Array = posts
	if posts.is_empty():
		var pl := {"type": "lager", "pos": Vector3.ZERO, "node": get_parent().get_node("Haupthaus"), "owner": 0, "garrison": soldiers.filter(func(x): return x.owner == 0 and (x.state == "idle" or x.state == "hq")).size()}
		list = [pl]
	var out: Array = []
	for b in list:
		var near := 1e9
		for c in claims:
			if c.owner == ai.id:
				near = minf(near, Vector2(c.pos.x - b.pos.x, c.pos.z - b.pos.z).length() - c.r)
		near = minf(near, Vector2(ai.pos.x - b.pos.x, ai.pos.z - b.pos.z).length() - CLAIM.lager)
		var defs: Array = soldiers.filter(func(x): return x.get("home") == b and x.state == "garrison")
		var dsum := 0.0
		for d in defs:
			dsum += strength(d)
		if b.type == "lager":
			dsum = 10.0 * int(b.garrison)
		out.append({"b": b, "near": near, "def": dsum, "arch": defs.any(func(x): return x.get("kind", "") == "bogen"), "n": maxi(defs.size(), int(b.get("garrison", 0)))})
	return out.filter(func(t): return t.near - float(CLAIM.get(t.b.type, 30.0)) <= REACH)   # gleiche Reichweite wie für den Spieler

# Was die KI zum Angriff schicken kann: Lager über der Haupthaus-Wache + Türme über der halben Besatzung (wie beim Spieler)
func _ai_avail(ai: Dictionary) -> Array:
	var out: Array = []
	for k in maxi(0, int(ai.lager.garrison) - hq_min(ai)):
		out.append(ai.lager)
	for b in ai.buildings:
		if GARRISON.has(b.type) and not b.get("destroyed", false) and float(b.get("build", 1.0)) >= 1.0:
			for k in maxi(0, int(b.garrison) - keep_of(b)):
				out.append(b)
	return out

func _ai_send(ai: Dictionary, target: Dictionary, n: int) -> void:
	var src := _ai_avail(ai)
	# nächstgelegene Türme zuerst
	src.sort_custom(func(a, c): return a.pos.distance_to(target.pos) < c.pos.distance_to(target.pos))
	n = mini(n, src.size())
	if n <= 0:
		return
	ai.eco.out = int(ai.eco.get("out", 0)) + n   # unterwegs, zählen weiter als eingesetzte Einwohner
	var rk: int = int(ai.get("rank", 0))   # Rang aus der Übung in der Kaserne (wie beim Spieler)
	for i in n:
		var from: Dictionary = src[i]
		from.garrison -= 1
		var s := _new_soldier(ai.id, _door(from), rk, "schwert")
		s.slot = i
		s.ai_out = true
		_send(s, target)
	economy.message.emit(tr("MSG_AI_ATTACK") % tr(ai.name))
	if int(target.get("owner", 0)) == 0:
		_attack_warning(ai, target, n)

# ---------- Angriffswarnung: roter Balken oben mit Countdown + Kriegshorn ----------
var _warn_layer: CanvasLayer
var _warns: Array = []   # {panel, label, text_key, args, eta, until}

func _attack_warning(ai: Dictionary, target: Dictionary, n: int) -> void:
	if _warn_layer == null:
		_warn_layer = CanvasLayer.new()
		_warn_layer.layer = 5
		add_child(_warn_layer)
	var dist: float = Vector2(_door(ai.lager).x - target.pos.x, _door(ai.lager).z - target.pos.z).length()
	var eta: float = dist / (settlers.SPEED * 0.85) + 2.0
	var hq: bool = target.type == "lager"
	var what: String = tr("BLD_HAUPTHAUS") if hq else tr("BLD_" + String(target.type).to_upper())
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.62, 0.07, 0.04, 0.93)
	sb.border_color = Color(1, 0.85, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 8; sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.anchor_left = 0.5; pc.anchor_right = 0.5
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.offset_top = 104 + 52 * _warns.size()
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color.WHITE)
	pc.add_child(l)
	_warn_layer.add_child(pc)
	_warns.append({"panel": pc, "label": l, "n": n, "who": tr(ai.name), "what": what, "hq": hq, "eta": eta, "until": eta + 25.0})
	settlers.sfx("horn")
	get_tree().create_timer(1.2).timeout.connect(func(): settlers.sfx("horn"))

func _warn_step(dt: float) -> void:
	for w in _warns.duplicate():
		w.eta -= dt
		w.until -= dt
		var pc: PanelContainer = w.panel
		if w.until <= 0.0:
			pc.queue_free()
			_warns.erase(w)
			continue
		if w.eta > 0.0:
			w.label.text = tr("MSG_WARN_MARCH") % [w.what, int(w.n), w.who, int(ceil(w.eta))]
		else:
			w.label.text = tr("MSG_WARN_FIGHT") % [w.what, w.who]
		pc.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)   # pulsiert
	for i in _warns.size():
		_warns[i].panel.offset_top = 104 + 52 * i

# Angriffslogik je Schwierigkeit wie aiWar im Browser
func peace() -> bool:
	return String(Session.cfg.get("modus", "kampf")) == "frieden"

func _ai_attack(ai: Dictionary, _wave: int) -> void:
	if peace():
		return
	var avail: int = _ai_avail(ai).size()   # nur, was über der Haupthaus-Wache und der halben Turm-Besatzung liegt
	var T := _ai_targets(ai)
	if T.is_empty() or avail < 2:
		return
	var angry: bool = ai.get("angry", false)
	match String(ai.diff):
		"leicht":
			if not angry and randf() < 0.7:
				return
			T.sort_custom(func(x, y): return x.near < y.near)
			_ai_send(ai, T[0].b, mini(3, avail / 2))
		"mittel":
			T.sort_custom(func(x, y): return x.near < y.near)
			if avail < T[0].n + 2:
				return
			_ai_send(ai, T[0].b, ceili(avail * 0.5))
		_:
			var sc := func(t): return t.def + (25.0 if t.arch else 0.0) + t.near * 0.3 - (100.0 if t.n == 0 else 0.0)
			T.sort_custom(func(x, y): return sc.call(x) < sc.call(y))
			var main_t: Dictionary = T[0]
			if avail < main_t.n + 2:
				return
			if T.size() > 1 and avail >= 6:
				_ai_send(ai, T[1].b, 2)   # Ablenkung
				get_tree().create_timer(25.0).timeout.connect(func():
					if ai.alive and not main_t.b.get("destroyed", false):
						_ai_send(ai, main_t.b, ceili(avail * 0.7)))
			else:
				_ai_send(ai, main_t.b, ceili(avail * 0.75))

func _process(dt: float) -> void:
	if game_over:
		return
	time += dt
	_warn_step(dt)
	_barracks(dt)
	_fight(dt)
	for ai in ais:
		_ai_tick(ai, dt)
	_ai_deko(dt)
	# zurückgekehrte KI-Kämpfer gehen wieder ins Lager
	for s in soldiers.duplicate():
		if s.owner > 0 and s.state == "returning" and s.w.q.is_empty():
			var ai: Dictionary = ais[s.owner - 1]
			if ai.alive:
				ai.lager.garrison += 1
				if s.get("ai_out", false):
					ai.eco.out = maxi(0, int(ai.eco.get("out", 0)) - 1)
			soldiers.erase(s)
			settlers._remove(s.w)
	# Haupthaus-Wachen: zurück auf den Posten, wenn sie nach einem Kampf woanders stehen
	_hq_chk -= dt
	if _hq_chk <= 0.0:
		_hq_chk = 4.0
		var g := hq_guards()
		var alarm := _hq_alarm()
		if alarm != _hq_was_alarm or g.any(func(s): return s.w.q.is_empty() and (s.w.node.position.distance_to(settlers.lager_door()) > 4.5 or (not alarm and s.w.node.visible))):
			_hq_was_alarm = alarm
			_place_hq_guards()
	# Spieler-Lager wird von freien Soldaten verteidigt: Gegner am Lager kämpfen gegen sie
	var al := _hq_alarm()
	var kz = _kaserne()
	# wer das Haupthaus verlässt (Turm, Angriff, Übung in der Kaserne), kommt sichtbar zur Tür heraus
	for s in soldiers:
		if s.get("hq_in", false) and (s.state not in ["hq", "idle"] or al or (s.state == "idle" and kz != null)):
			s.hq_in = false
			if not s.w.node.visible and s.state != "garrison":
				s.w.node.position = settlers.lager_door()
				s.w.node.visible = true
	for s in soldiers:
		if s.owner != 0 or s.state != "idle" or not s.w.q.is_empty():
			continue
		if not al and kz == null and s.w.node.visible:
			s.w.q = [{"go": settlers.lager_door()}, {"fn": _idle_inside.bind(s)}]   # freie Kämpfer warten im Haupthaus (ohne Kaserne)
		elif al and s.w.node.position.distance_to(settlers.lager_door()) > 6.0:
			s.w.q = [{"go": settlers.lager_door() + Vector3(randf_range(-3, 3), 0, randf_range(1, 3))}]

# ---------- Laden ----------
func load_tower(b: Dictionary, g) -> void:
	b.owner = 0
	b.garrison = 0
	_flag(b.node, OWNER_COL[0], b.type == "burg")
	var lst: Array = g if g is Array else []
	if not g is Array:
		for i in int(g):
			lst.append(["schwert", 0, i == 0])
	for e in lst:
		var s := _new_soldier(0, settlers.door_of(b), int(e[0 + 1]), String(e[0]))
		s.militia = bool(e[2]) if e.size() > 2 else false
		soldier_load(s, e, 3)
		s.state = "idle"
		_enter(s, b)
	if lst.size() < GARRISON[b.type]:
		_man_tower(b)

func load_ai(a: Dictionary) -> void:
	var id := int(a.id)
	var pos := Vector3(a.pos[0], a.pos[1], a.pos[2])
	if not a.alive:
		ais.append({"id": id, "name": AI_NAMES[id - 1], "pos": pos, "buildings": [], "alive": false, "diff": a.diff, "lager": {"garrison": 0}})
		return
	_spawn_ai(id, pos, a.diff)
	var ai: Dictionary = ais[-1]
	ai.lager.garrison = int(a.lager)
	ai.t_grow = float(a.t_grow)
	ai.t_expand = float(a.t_expand)
	ai.t_attack = float(a.t_attack)
	ai.peaceful = bool(a.get("peaceful", false))
	ai.rank = int(a.get("rank", 0))
	ai.drill = float(a.get("drill", 0.0))
	ai.hq_lost = int(a.get("hq_lost", 0))
	if a.get("eco", {}).has("stock"):
		aie.restore(ai, a.eco)
		return
	for tw in a.towers:
		var b := _ai_building(ai, "wachturm", Vector3(tw.pos[0], tw.pos[1], tw.pos[2]), int(tw.g))
		claims.append({"pos": b.pos, "r": CLAIM.wachturm, "owner": id, "b": b})

var _land_mask := PackedByteArray()   # bebaubares Land je Zelle – einmal berechnet (vorher alle 20 s komplett neu = Ruckler)
func land_share(owner: int) -> float:
	if _land_mask.size() != n * n:
		_land_mask.resize(n * n)
		for j in n:
			for i in n:
				var x := -_half + (i + 0.5) * CELL
				var z := -_half + (j + 0.5) * CELL
				_land_mask[j * n + i] = 0 if (terrain.height(x, z) <= terrain.WATER_Y or terrain.mountain(x, z) > 6.0) else 1
	var land := 0
	var mine := 0
	for k in n * n:
		if _land_mask[k] == 1:
			land += 1
			if owner_grid[k] == owner:
				mine += 1
	return float(mine) / maxf(1.0, land)
