extends Node
## Speichern & Laden. Spielstände liegen als JSON unter user://saves/ (auto, 1, 2, 3).

const VERSION := 1
var main: Node3D

func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

func _p(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func save(slot: String) -> void:
	var e: Node = main.economy
	var t: Node3D = main.terrain
	var m: Node3D = main.military
	var d := {"version": VERSION, "cfg": Session.cfg, "date": Time.get_datetime_string_from_system(false, true),
		"time": m.time, "stock": e.stock, "unl": e.unl, "builders_n": e.builders_n, "residents": e.residents, "trained": e.trained, "carriers_n": e.carriers_n, "hq_carriers": true, "stock_limit": e.stock_limit, "mission": main.missions.mission, "step": main.missions.step,
		"mission_done": main.missions.done, "won": main.missions.won,
		"fog": Marshalls.raw_to_base64(main.fog.explored.compress(FileAccess.COMPRESSION_DEFLATE)), "fog_n": main.fog.explored.size()}
	var bl: Array = []
	for b in e.buildings:
		if b.get("destroyed", false):
			continue
		bl.append({"type": b.type, "pos": _v(b.pos), "rot": snappedf(b.node.rotation.y, 0.001), "build": b.build,
			"lvl": b.get("lvl", 0), "sat": b.get("sat", 0), "garrison": main.military.soldiers.filter(func(x): return x.get("home") == b and x.state == "garrison").map(func(x): return [x.kind, x.rank, x.get("militia", false)] + main.military.soldier_save(x)) if b.get("owner", 0) == 0 and main.military.is_military(b.type) else b.get("garrison", 0), "claimed": b.get("claimed", false), "site_in": b.get("site_in", {}), "site_level": b.get("site_level", 1.0), "in": b.get("in", {}), "out": b.get("out", {}), "orders": b.get("orders", 0), "wo": b.get("wo", {}), "trS": b.get("trS", 0), "trB": b.get("trB", 0), "promo": b.get("promo", 0), "tq": b.get("tq", []), "tq_t": b.get("tq_t", 0.0), "plots": b.get("plots", []).map(func(q): return [q.state, q.growth]), "pigs": b.get("pigs", []).map(func(q): return q.growth), "wname": b.get("wname", ""), "wtrait": b.get("wtrait", ""), "cyc": b.get("cyc", 0), "reno": b.get("reno_save", {})})
	d.buildings = bl
	d.trails = main.trails.pack()
	d.bridges = t.bridges.map(func(br): return {"a": _v(br.a), "b": _v(br.b), "y": br.y, "len": br.get("len", 0.0)})
	var dead: Array = []
	for i in t.trees.size():
		if not t.trees[i].alive:
			dead.append(i)
	d.trees_dead = dead
	d.new_trees = t.new_trees.duplicate()
	var rocks: Array = []
	for i in t.rocks.size():
		if t.rocks[i].left < t.rocks[i].max or t.rocks[i].get("gone", false):
			rocks.append([i, -1 if t.rocks[i].get("gone", false) else t.rocks[i].left])
	d.rocks = rocks
	d.rocks_v = 2   # Felsgruppen mit 100 Schlägen (ab 0.0.0.4.87)
	var dep: Array = []
	for i in t.deposits.size():
		if t.deposits[i].found:
			dep.append(i)
	d.deposits = dep
	var dl := {}   # Rest begrenzter Vorkommen (Eisen, Kohle, Gold)
	for i in t.deposits.size():
		if t.deposits[i].has("left"):
			dl[str(i)] = int(t.deposits[i].left)
	d.dep_left = dl
	d.hq_wall = [m.wall, m.wall_t]
	d.hq_want = m.hq_want
	d.guild_xp = main.settlers.guild_xp()
	d.soldiers = m.soldiers.filter(func(s): return s.owner == 0 and s.state != "garrison").map(func(s): return [s.kind, s.rank, s.state == "hq"] + m.soldier_save(s) + [float(s.get("xp", 0.0))])
	d.fight_stats = m.fstats
	d.ais = m.ais.map(func(a): return {"id": a.id, "diff": a.diff, "alive": a.alive, "pos": _v(a.pos),
		"lager": a.lager.garrison, "peaceful": a.get("peaceful", false), "t_grow": a.t_grow, "t_expand": a.t_expand, "t_attack": a.t_attack,
		"rank": int(a.get("rank", 0)), "drill": float(a.get("drill", 0.0)), "hq_lost": int(a.get("hq_lost", 0)),
		"towers": a.buildings.filter(func(b): return b.type == "wachturm").map(func(b): return {"pos": _v(b.pos), "g": b.garrison}),
		"eco": m.aie.save(a) if a.alive and a.has("eco") else {}})
	# Absturzschutz: erst in eine Temp-Datei schreiben, dann umbenennen –
	# so bleibt bei einem Absturz mitten im Speichern der alte Stand heil.
	var path := Session.save_path(slot)
	if slot == "auto":
		_rotate_auto()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(tmp, path)
	if not slot.begins_with("auto"):
		main._toast(tr("MSG_SAVED"))

func apply(d: Dictionary) -> void:
	if d.has("fog") and int(d.get("fog_n", 0)) == main.fog.explored.size():
		main.fog.explored = Marshalls.base64_to_raw(d.fog).decompress(int(d.fog_n), FileAccess.COMPRESSION_DEFLATE)
		main.fog._dirty = true
	if d.has("trails"):
		main.trails.unpack(d.trails)
	var e: Node = main.economy
	var t: Node3D = main.terrain
	var m: Node3D = main.military
	var bld: Node3D = main.builder
	m.stable = false
	for k in d.stock:
		e.stock[k] = int(d.stock[k])
	if int(e.stock.get("kampfstock", 0)) > 0:   # Kampfstöcke gibt es nicht mehr → je 1 Brett zurück
		e.stock["bretter"] = int(e.stock.get("bretter", 0)) + int(e.stock.kampfstock)
		e.stock.kampfstock = 0
	if main.settlers.PARK_WAGNER and int(e.stock.get("karren", 0)) > 0:   # Karren geparkt → Material zurück
		e.stock["bretter"] = int(e.stock.get("bretter", 0)) + 2 * int(e.stock.karren)
		e.stock["eisenbarren"] = int(e.stock.get("eisenbarren", 0)) + int(e.stock.karren)
		e.stock.karren = 0
	e.unl = int(d.unl)
	e.builders_n = int(d.get("builders_n", 1))
	e.residents = int(d.get("residents", 99))
	e.trained = {}
	for k in d.get("trained", {}):
		e.trained[String(k)] = int(d.trained[k])
	e.carriers_n = maxi(0, int(d.get("carriers_n", 4)) - (4 if not d.has("hq_carriers") else 0))
	e.stock_limit = {}
	for k in d.get("stock_limit", {}):
		e.stock_limit[String(k)] = int(d.stock_limit[k])   # alte Stände: die 4 Start-Träger stecken jetzt im Haupthaus
	m.time = float(d.time)
	for nt in d.get("new_trees", []):
		var tt = t.new_tree(float(nt[1]), float(nt[2]), String(nt[0]), float(nt[3]), float(nt[4]))
		if tt:
			t.plant_tree(tt, 0.0)
	for i in d.trees_dead:
		if int(i) < t.trees.size():
			t.fell_tree(t.trees[int(i)], null, true)
	if int(d.get("rocks_v", 1)) >= 2:   # ältere Spielstände: andere Felsen – dort starten alle Vorkommen voll
		for r in d.rocks:
			if int(r[0]) >= t.rocks.size():
				continue
			var k: Dictionary = t.rocks[int(r[0])]
			if int(r[1]) < 0:
				t._rock_remove(k)
			else:
				k.left = int(r[1])
				t._rock_show(k)
	for i in d.deposits:
		if int(i) < t.deposits.size():   # ältere Spielstände hatten andere Berge
			t.reveal_deposit(t.deposits[int(i)])
	for k in d.get("dep_left", {}):
		if int(k) < t.deposits.size():
			t.deposits[int(k)]["left"] = int(d.dep_left[k])
	for br in d.bridges:
		bld.place_bridge({"a": _p(br.a), "b": _p(br.b), "y": float(br.y), "len": float(br.len)}, false)
	for b in d.buildings:
		if b.get("type", "") in ["wirtshaus", "waffenschnitzer"]:   # entfernt (Kingman 04.12.): Baukosten zurück, Bier im Wirtshaus ins Lager
			if int(b.get("owner", 0)) == 0:
				var rc: Dictionary = e.type_info(b.type).cost
				for k in rc:
					e.add(k, int(rc[k]))
				for bk in ["in", "out"]:
					var bb: Dictionary = b.get(bk, {})
					for k in bb:
						e.add("bretter" if k == "kampfstock" else k, int(bb[k]))
			continue
		if b.get("type", "") == "umschlag":   # Umschlagplatz entfernt (Kingman 04.12.): Baukosten + abgelegte Waren zurück
			if int(b.get("owner", 0)) == 0:
				var uc: Dictionary = e.type_info("umschlag").cost
				for k in uc:
					e.add(k, int(uc[k]))
				var uo: Dictionary = b.get("out", {})
				for k in uo:
					e.add(k, int(uo[k]))
			continue
		if b.get("type", "") == "wagner" and main.settlers.PARK_WAGNER:   # Wagner geparkt: Baukosten + Karren zurück, Gebäude fällt weg
			if int(b.get("owner", 0)) == 0:
				var wc: Dictionary = e.type_info("wagner").cost
				for k in wc:
					e.add(k, int(wc[k]))
				var nk: int = int(b.get("out", {}).get("karren", 0))
				e.add("bretter", 2 * nk)
				e.add("eisenbarren", nk)
			continue
		bld.place_loaded(b)
		var nb: Dictionary = e.buildings[-1] if not e.buildings.is_empty() else {}
		if nb.get("type", "") != b.type:
			continue
		for k in ["wname", "wtrait"]:   # Siedler mit Namen behalten ihren Namen
			if String(b.get(k, "")) != "":
				nb[k] = String(b[k])
		nb.cyc = int(b.get("cyc", 0))
	if d.has("guild_xp"):
		main.settlers.pending_xp = Array(d.guild_xp)
	if d.has("hq_wall"):
		m.set_wall(int(d.hq_wall[0]), float(d.hq_wall[1]))
	m.hq_want = maxi(int(d.get("hq_want", m.HQ_START_GUARDS)), d.soldiers.filter(func(st): return st is Array and st.size() > 2 and bool(st[2])).size())
	for st in d.soldiers:
		if st is Array:
			var ns: Dictionary = m._new_soldier(0, main.settlers.lager_door(), int(st[1]), String(st[0]))
			m.soldier_load(ns, st, 3)
			if st.size() > 6:
				ns.xp = float(st[6])
			if st.size() > 2 and bool(st[2]):
				m.hq_post(ns)
		else:
			m._new_soldier(0, main.settlers.lager_door(), int(st))
	if d.has("fight_stats"):
		for k in d.fight_stats:
			m.fstats[k] = int(d.fight_stats[k])
	for a in d.ais:
		m.load_ai(a)
	m.recompute()
	m.stable = true
	main.missions.mission = int(d.get("mission", 0))
	main.missions.step = int(d.get("step", 0))
	main.missions.done = bool(d.get("mission_done", false))
	main.missions.won = bool(d.get("won", false))
	# Baumenü an die geladene Freischaltstufe anpassen – sonst blieben Kategorien wie „Lebensmittel“ ausgegraut,
	# obwohl ihre Gebäude frei sind (Kingman, 03.12.: Tutorial-Spielstand nach dem Laden nicht weiterspielbar)
	main.builder._update_cat_marks()
	main.builder._update_goal()
	var cons = main.get_node_or_null("Baustellen")
	if cons:
		for b in e.buildings:
			if b.has("reno_save"):
				cons.start_reno(b)   # Umbau lief beim Speichern – geht weiter
	e.changed.emit()

# drei automatische Spielstände im Wechsel: auto (neu) → auto2 → auto3 (alt)
func _rotate_auto() -> void:
	for pair in [["auto2", "auto3"], ["auto", "auto2"]]:
		for ext in [".json", ".png"]:
			var a: String = Session.save_path(pair[0]).replace(".json", ext)
			var b: String = Session.save_path(pair[1]).replace(".json", ext)
			if FileAccess.file_exists(a):
				if FileAccess.file_exists(b):
					DirAccess.remove_absolute(b)
				DirAccess.rename_absolute(a, b)
