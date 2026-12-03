class_name Workshops
extends Node3D
# Werkstätten: detaillierte, animierte Arbeitsabläufe direkt am Haus.
# Jedes Handwerk bekommt eine eigene Werkstatt (Esse, Amboss, Ofen, Presse, Webstuhl …) und einen
# Ablauf in Schritten. Der Arbeiter läuft die Schritte ab (settlers._seq_next), die Werkstatt zeigt
# passend dazu, was gerade mit der Ware passiert: glühen, schmieden, abschrecken, gären, pressen …
# Alles aus einfachen Formen gebaut und weich animiert. Koordinaten = Modell-Koordinaten des Hauses.

var economy
var settlers
var rig
var _mats: Dictionary = {}

# ---------- Abläufe ----------
# id: Schrittname (steuert die Werkstatt), p: Standplatz, l: Blickpunkt, a: Bewegung, t: Zeitanteil, h: Ware in der Hand
const FETCH := {"id": "fetch", "p": [-0.5, 1.5], "l": [-0.5, 0.5], "a": "push", "t": 0.08, "h": "IN"}
const OUT := {"id": "out", "p": [0.4, 1.5], "l": [0.4, 0.5], "a": "push", "t": 0.08, "h": "OUT"}

const STEPS := {
	"muehle": [
		{"id": "take", "direct": true, "p": [-2.85, 1.3], "l": [-2.85, 0.45], "a": "push", "t": 0.1},
		{"id": "pour", "hw": "getreide", "p": [-1.75, 1.15], "l": [-1.75, 0.35], "a": "push", "t": 0.14},
		{"id": "grind", "direct": true, "p": [0.6, 1.75], "l": [0.6, 0.75], "a": "carve", "t": 0.34},
		{"id": "chute", "p": [2.45, 2.35], "l": [2.75, 1.75], "a": "push", "t": 0.2},
		{"id": "stack", "hw": "mehl", "p": [1.0, 2.75], "l": [1.7, 2.25], "a": "push", "t": 0.14}],
	"saegewerk": [
		{"id": "take", "p": [-2.95, 1.6], "l": [-2.95, 0.55], "a": "push", "t": 0.1},
		{"id": "load", "hw": "stamm", "p": [-1.75, 2.05], "l": [-1.75, 1.0], "a": "push", "t": 0.1},
		{"id": "saw", "p": [-1.75, 1.9], "l": [-1.75, 0.5], "a": "push", "t": 0.4},
		{"id": "unload", "via": [-2.5, 1.9], "p": [-2.5, -0.85], "l": [-1.75, -0.85], "a": "push", "h": "bretter2", "t": 0.1},
		{"id": "stack", "hw": "bretter2", "via": [-2.5, 2.1], "p": [1.3, 2.9], "l": [2.1, 2.55], "a": "push", "t": 0.14}],
	"schmied": [
		{"id": "heat", "direct": true, "via": [2.5, 1.5], "p": [2.15, 0.4], "l": [2.15, -0.45], "a": "stoke", "t": 0.3},
		{"id": "forge", "hw": "eisenbarren", "p": [1.72, 1.4], "l": [1.8, 0.8], "a": "hammer", "t": 0.5},
		{"id": "finish", "p": [1.72, 1.4], "l": [1.8, 0.8], "a": "carve", "t": 0.14}],
	"goldschmied": [
		{"id": "melt", "direct": true, "via": [2.5, 1.5], "p": [2.25, 0.4], "l": [2.25, -0.15], "a": "stoke", "t": 0.24},
		{"id": "pour", "p": [2.55, 0.25], "l": [2.6, -0.3], "a": "push", "t": 0.14},
		{"id": "craft", "p": [1.8, 1.55], "l": [1.8, 0.85], "a": "carve", "t": 0.34},
		{"id": "polish", "hw": "schmuck", "p": [1.8, 1.55], "l": [1.8, 0.85], "a": "push", "t": 0.12}],
	"muenzpraege": [
		{"id": "melt", "direct": true, "via": [2.55, 1.5], "p": [2.4, 0.35], "l": [2.4, -0.2], "a": "stoke", "t": 0.24},
		{"id": "cast", "p": [2.65, 0.25], "l": [2.75, -0.35], "a": "push", "t": 0.12},
		{"id": "press", "p": [1.75, 1.45], "l": [1.75, 0.85], "a": "hammer", "t": 0.44},
		{"id": "count", "hw": "muenzen", "p": [1.75, 1.45], "l": [1.75, 0.85], "a": "carve", "t": 0.1}],
	"schmelze": [
		{"id": "charge", "p": [0.0, 1.7], "l": [0.0, 0.85], "a": "stoke", "t": 0.26},
		{"id": "tap", "p": [1.2, 2.25], "l": [1.7, 1.65], "a": "push", "t": 0.2},
		{"id": "cool", "hw": "eisenbarren", "p": [2.55, 2.2], "l": [2.6, 1.6], "a": "hammer", "t": 0.24}],
	"koehler": [
		{"id": "stack", "p": [0.6, 2.9], "l": [1.6, 2.9], "a": "carve", "t": 0.22},
		{"id": "cover", "p": [0.65, 2.35], "l": [1.6, 2.9], "a": "shovel", "t": 0.18},
		{"id": "burn", "p": [0.6, 3.5], "l": [1.6, 2.9], "a": "stoke", "t": 0.28},
		{"id": "rake", "hw": "OUT", "p": [2.85, 2.35], "l": [2.85, 1.75], "a": "shovel", "t": 0.2}],
	"metzger": [
		{"id": "cut", "p": [1.8, 1.35], "l": [1.8, 0.8], "a": "hammer", "t": 0.36},
		{"id": "salt", "p": [1.8, 1.35], "l": [1.8, 0.8], "a": "carve", "t": 0.16},
		{"id": "hang", "hw": "schinken", "p": [2.2, 0.15], "l": [2.62, 0.1], "a": "push", "t": 0.2,
			"back": [[2.35, 0.75], [2.55, 1.7]]}],   # rechts am Schlachttisch vorbei direkt zum Abholplatz (kein Umweg um die Kammer)
	"raeucherei": [
		{"id": "gut", "direct": true, "p": [2.6, 1.75], "l": [2.6, 1.2], "a": "carve", "t": 0.2},
		{"id": "load", "hw": "fisch", "p": [1.95, 0.95], "l": [1.95, 0.2], "a": "push", "t": 0.14},
		{"id": "smoke", "p": [1.95, 0.95], "l": [1.95, 0.2], "a": "stoke", "t": 0.32},
		{"id": "unload", "hw": "raeucherfisch", "p": [1.95, 0.95], "l": [1.95, 0.2], "a": "push", "t": 0.14}],
	"brauerei": [
		{"id": "mash", "p": [1.85, 1.45], "l": [1.85, 0.55], "a": "push", "t": 0.14},
		{"id": "boil", "p": [1.85, 1.45], "l": [1.85, 0.55], "a": "stoke", "t": 0.36},
		{"id": "fill", "hw": "bier", "p": [2.6, 0.75], "l": [2.85, 0.45], "a": "push", "t": 0.2,
			"back": [[2.4, 1.7]]}],   # vom Gärbottich direkt nach vorn zum Abholplatz (nicht rechts ums Eck)
	"kelterei": [
		{"id": "stomp", "direct": true, "p": [2.15, 1.2], "l": [2.55, 1.15], "a": "push", "t": 0.3},
		{"id": "press", "p": [1.85, 1.15], "l": [1.85, 0.3], "a": "push", "t": 0.36},
		{"id": "fill", "hw": "wein", "p": [1.85, 1.15], "l": [1.85, 0.78], "a": "push", "t": 0.14}],
	"kaeserei": [
		{"id": "heat", "p": [1.85, 1.45], "l": [1.85, 0.55], "a": "stir", "t": 0.3},   # Milch im Kessel mit dem Rührlöffel umrühren
		{"id": "mould", "p": [2.55, 1.75], "l": [2.55, 1.15], "a": "push", "t": 0.24},
		{"id": "shelf", "hw": "kaese", "p": [2.15, 1.65], "l": [2.45, 1.5], "a": "push", "t": 0.14}],
	"konditorei": [
		{"id": "mix", "p": [1.85, 1.4], "l": [1.85, 0.9], "a": "carve", "t": 0.2},
		{"id": "knead", "p": [1.85, 1.4], "l": [1.85, 0.9], "a": "push", "t": 0.14},
		{"id": "bake", "p": [2.45, 0.45], "l": [2.45, -0.2], "a": "stoke", "t": 0.26},
		{"id": "decor", "hw": "kuchen", "p": [1.85, 1.4], "l": [1.85, 0.9], "a": "carve", "t": 0.14}],
	"baeckerei": [
		{"id": "knead", "direct": true, "p": [2.55, 1.6], "l": [2.55, 1.15], "a": "push", "t": 0.18},
		{"id": "shape", "p": [2.55, 1.6], "l": [2.55, 1.15], "a": "carve", "t": 0.14},
		{"id": "bake", "p": [1.95, 0.95], "l": [1.95, 0.15], "a": "stoke", "t": 0.3},
		{"id": "take", "hw": "brot", "p": [1.95, 0.95], "l": [1.95, 0.15], "a": "push", "t": 0.12}],
	"toepfer": [
		{"id": "wedge", "p": [-1.6, 1.85], "l": [-1.6, 1.2], "a": "push", "t": 0.18},
		{"id": "mould", "p": [-0.45, 1.85], "l": [-0.45, 1.25], "a": "carve", "t": 0.22},
		{"id": "dry", "direct": true, "p": [1.55, 1.75], "l": [2.25, 1.75], "a": "push", "t": 0.12},
		{"id": "fire", "p": [2.15, 0.15], "l": [2.6, -0.55], "a": "stoke", "t": 0.3},
		{"id": "take", "hw": "ziegel", "back": [[1.55, 1.75]], "p": [2.15, 0.15], "l": [2.6, -0.55], "a": "push", "t": 0.1}],
	"weberei": [
		{"id": "spin", "direct": true, "p": [2.65, 1.62], "l": [2.65, 1.15], "a": "carve", "t": 0.24},   # vom Bringplatz direkt zum Spinnrad
		{"id": "weave", "p": [1.85, 1.05], "l": [1.85, 0.3], "a": "push", "t": 0.42},
		{"id": "roll", "hw": "stoff", "p": [1.85, 1.05], "l": [1.85, 0.3], "a": "carve", "t": 0.1}],
	"schneider": [
		{"id": "cut", "direct": true, "p": [1.85, 1.2], "l": [1.85, 0.75], "a": "carve", "t": 0.3},
		{"id": "sew", "p": [2.6, 1.62], "l": [2.6, 1.3], "a": "carve", "t": 0.34},
		{"id": "fold", "hw": "kleidung", "p": [2.6, 1.62], "l": [2.6, 1.3], "a": "push", "t": 0.1}],
	"seilerei": [
		{"id": "comb", "direct": true, "p": [2.3, 1.6], "l": [2.3, 1.15], "a": "carve", "t": 0.22},
		{"id": "twist", "p": [1.68, 0.62], "l": [1.68, 0.2], "a": "push", "t": 0.38},
		{"id": "coil", "hw": "sehne", "p": [1.8, 1.0], "l": [1.8, 1.35], "a": "carve", "t": 0.14}],
	"bogenbauer": [
		{"id": "plane", "p": [1.75, 1.22], "l": [1.95, 0.8], "a": "saw", "t": 0.3},
		{"id": "fletch", "p": [1.75, 1.22], "l": [1.95, 0.8], "a": "carve", "t": 0.18},
		{"id": "tiller", "back": [[2.3, 0.5], [2.45, 1.6]], "p": [2.3, -0.1], "l": [2.75, -0.1], "a": "push", "t": 0.24}],
	"waffenschnitzer": [
		{"id": "split", "direct": true, "p": [2.6, 1.75], "l": [2.6, 1.15], "a": "chop", "t": 0.2},
		{"id": "shave", "p": [1.75, 1.22], "l": [1.95, 0.8], "a": "saw", "t": 0.3},
		{"id": "sand", "hw": "kampfstock", "p": [1.75, 1.22], "l": [1.95, 0.8], "a": "carve", "t": 0.14}],
	"wagner": [
		{"id": "spokes", "direct": true, "p": [2.3, 0.75], "l": [1.85, 0.75], "a": "hammer", "t": 0.3},
		{"id": "heat", "p": [2.45, 0.1], "l": [2.45, -0.45], "a": "stoke", "t": 0.22},
		{"id": "rim", "back": [[2.4, 1.6]], "p": [2.3, 0.75], "l": [1.85, 0.75], "a": "hammer", "t": 0.3}],
	"eisenmine": [
		{"id": "dig", "direct": true, "via": [1.05, 0.9], "p": [0.8, 0.7], "l": [0.49, 0.3], "a": "push", "t": 0.42, "vanish": true},   # direkt vom Bringplatz zum Stollen (Kohlemine lief sonst einmal ums Gelände)
		{"id": "unload", "p": [1.05, 1.6], "l": [0.49, 1.6], "a": "push", "t": 0.14},
		{"id": "sort", "hw": "OUT", "p": [-0.95, 1.6], "l": [-0.45, 1.6], "a": "hammer", "t": 0.26}],
	"goldmine": [
		{"id": "dig", "direct": true, "vias": [[0.6, 2.1], [0.35, 1.0]], "p": [-0.3, 0.95], "l": [-0.3, 0.4], "a": "push", "t": 0.42, "vanish": true},   # direkt vom Bringplatz zum Stollen, nicht den Hang hinunter und wieder hinauf
		{"id": "unload", "p": [0.15, 1.3], "l": [-0.3, 1.3], "a": "push", "t": 0.14},
		{"id": "sort", "hw": "OUT", "p": [1.0, 1.45], "l": [1.0, 1.9], "a": "hammer", "t": 0.26}],
	"steinmine": [
		# fester Weg (Kingman, 01.12.): rechts an den Quadern vorbei in den Bruch – nicht hinten um den Schuppen herum
		{"id": "wedge", "direct": true, "vias": [[2.25, 1.85], [2.25, 0.3], [1.0, 0.3]], "p": [0.6, -0.35], "l": [0.6, -0.95], "a": "hammer", "t": 0.42},
		{"id": "lift", "hw": "OUT", "direct": true, "p": [1.35, 0.35], "l": [1.35, -0.35], "a": "push", "t": 0.3,
			"back": [[2.25, 0.3], [2.25, 1.85]]}],
	"imker": [   # mittlerer Kasten – jeder der 3 Kästen ist ein eigener Durchgang mit Ruhezeit (HIVE_REST)
		{"id": "smoke", "p": [1.0, 2.05], "l": [1.0, 2.75], "a": "push", "t": 0.14},
		{"id": "open", "p": [1.0, 2.05], "l": [1.0, 2.75], "a": "carve", "t": 0.26},
		{"id": "extract", "direct": true, "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "push", "t": 0.3},   # vom Kasten direkt zur Honigschleuder
		{"id": "jar", "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "carve", "t": 0.16},
		{"id": "lid", "hw": "honig", "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "push", "t": 0.05}],
	"imker_0": [
		{"id": "smoke", "p": [0.15, 2.05], "l": [0.15, 2.75], "a": "push", "t": 0.14},
		{"id": "open", "p": [0.15, 2.05], "l": [0.15, 2.75], "a": "carve", "t": 0.26},
		{"id": "extract", "direct": true, "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "push", "t": 0.3},   # vom Kasten direkt zur Honigschleuder
		{"id": "jar", "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "carve", "t": 0.16},
		{"id": "lid", "hw": "honig", "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "push", "t": 0.05}],
	"imker_2": [
		{"id": "smoke", "p": [1.85, 2.05], "l": [1.85, 2.75], "a": "push", "t": 0.14},
		{"id": "open", "p": [1.85, 2.05], "l": [1.85, 2.75], "a": "carve", "t": 0.26},
		{"id": "extract", "direct": true, "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "push", "t": 0.3},   # vom Kasten direkt zur Honigschleuder
		{"id": "jar", "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "carve", "t": 0.16},
		{"id": "lid", "hw": "honig", "p": [2.4, 1.6], "l": [2.4, 1.0], "a": "push", "t": 0.05}],
	"winzer": [   # Rebzeile 0 – jede der 4 Zeilen ist ein eigener Durchgang (UNITS): rechts am Haus vorbei in die Gasse
		# links neben den Rebzeilen, Zeile lesen, auf demselben Weg zurück und direkt zum Abholplatz (Kingman, 30.11.)
		{"id": "pick0", "direct": true, "vias": [[1.5, 1.6], [1.45, 0.3]], "p": [1.75, -0.15], "l": [2.6, -0.5], "a": "reap", "t": 0.4, "min": 3.0,
			"back": [[1.45, 0.3]]}],
	"winzer_1": [
		{"id": "pick1", "direct": true, "vias": [[1.5, 1.6], [1.45, 0.3], [1.45, -1.0]], "p": [2.55, -1.15], "l": [3.4, -1.5], "a": "reap", "t": 0.4, "min": 3.0,
			"back": [[1.45, -1.0], [1.45, 0.3]]}],
	"winzer_2": [
		{"id": "pick2", "direct": true, "vias": [[1.5, 1.6], [1.45, 0.3]], "p": [1.35, -1.55], "l": [2.2, -1.9], "a": "reap", "t": 0.4, "min": 3.0,
			"back": [[1.45, 0.3]]}],
	"winzer_3": [
		{"id": "pick3", "direct": true, "vias": [[1.5, 1.6], [1.45, 0.3], [1.3, -2.4]], "p": [2.15, -2.55], "l": [3.0, -2.9], "a": "reap", "t": 0.4, "min": 3.0,
			"back": [[1.3, -2.4], [1.45, 0.3]]}],
	"hopfenbauer": [   # Ernte: alle 8 Reben der Reihe nach (1–4 links, vorne ums Haus, 5–8 rechts), dann direkt abliefern (Kingman, 30.11.)
		{"id": "pull0", "via": [-1.9, 1.9], "p": [-1.7, -0.32], "l": [-2.1, -0.57], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull1", "p": [-1.7, 0.42], "l": [-2.1, 0.17], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull2", "p": [-2.7, -0.02], "l": [-3.1, -0.27], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull3", "p": [-2.7, 0.72], "l": [-3.1, 0.47], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull4", "vias": [[-2.3, 1.7], [-0.9, 2.3], [1.0, 2.3], [2.6, 1.6]], "p": [3.3, 0.28], "l": [2.9, 0.03], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull5", "p": [3.3, 1.02], "l": [2.9, 0.77], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull6", "p": [4.3, 0.08], "l": [3.9, -0.17], "a": "reap", "t": 0.1, "min": 2.6},
		{"id": "pull7", "p": [4.3, 0.82], "l": [3.9, 0.57], "a": "reap", "t": 0.1, "min": 2.6}],   # nach der letzten Rebe direkt mit dem Hopfen zum Abholplatz (kein Bündeln am Boden)
	"hopfenbauer_plant": [   # Pflanzen: 1–4 links, vorne ums Haus, 5–8 rechts – danach sitzt er auf dem Schemel, bis alles reif ist
		{"id": "sow0", "via": [-1.9, 1.9], "p": [-1.7, -0.32], "l": [-2.1, -0.57], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow1", "p": [-1.7, 0.42], "l": [-2.1, 0.17], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow2", "p": [-2.7, -0.02], "l": [-3.1, -0.27], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow3", "p": [-2.7, 0.72], "l": [-3.1, 0.47], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow4", "vias": [[-2.3, 1.7], [-0.9, 2.3], [1.0, 2.3], [2.6, 1.6]], "p": [3.3, 0.28], "l": [2.9, 0.03], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow5", "p": [3.3, 1.02], "l": [2.9, 0.77], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow6", "p": [4.3, 0.08], "l": [3.9, -0.17], "a": "sow", "t": 0.1, "min": 1.8},
		{"id": "sow7", "p": [4.3, 0.82], "l": [3.9, 0.57], "a": "sow", "t": 0.1, "min": 1.8}],
	"flachsbauer_plant": [   # Säen: alle 4 Beete (ohne Ware) – danach wächst alles gemeinsam (CROP_GROW)
		{"id": "sow0", "p": [-2.9, 1.15], "l": [-2.9, 0.3], "a": "sow", "t": 0.2, "min": 2.2},
		{"id": "sow1", "via": [0.0, 2.75], "p": [2.3, 3.85], "l": [2.3, 3.05], "a": "sow", "t": 0.2, "min": 2.2},
		{"id": "sow2", "via": [3.6, 2.2], "p": [4.05, 0.85], "l": [3.05, 0.85], "a": "sow", "t": 0.2, "min": 2.2},
		{"id": "sow3", "via": [3.6, 2.2], "p": [4.05, -1.25], "l": [3.05, -1.25], "a": "sow", "t": 0.2, "min": 2.2}],
	"flachsbauer": [   # Ernte Beet 0 – jedes Beet ein eigener Durchgang
		{"id": "pull0", "p": [-2.9, 1.15], "l": [-2.9, 0.3], "a": "reap", "t": 0.6, "min": 3.2},
		{"id": "bundle", "hw": "flachs", "p": [-2.9, 1.15], "l": [-2.9, 0.3], "a": "push", "t": 0.25, "min": 1.2}],
	"flachsbauer_1": [
		{"id": "pull1", "via": [0.0, 2.75], "p": [2.3, 3.85], "l": [2.3, 3.05], "a": "reap", "t": 0.6, "min": 3.2},
		{"id": "bundle", "hw": "flachs", "p": [2.3, 3.85], "l": [2.3, 3.05], "a": "push", "t": 0.25, "min": 1.2}],
	"flachsbauer_2": [
		{"id": "pull2", "via": [3.6, 2.2], "p": [4.05, 0.85], "l": [3.05, 0.85], "a": "reap", "t": 0.6, "min": 3.2},
		{"id": "bundle", "hw": "flachs", "p": [4.05, 0.85], "l": [3.05, 0.85], "a": "push", "t": 0.25, "min": 1.2}],
	"flachsbauer_3": [
		{"id": "pull3", "via": [3.6, 2.2], "p": [4.05, -1.25], "l": [3.05, -1.25], "a": "reap", "t": 0.6, "min": 3.2},
		{"id": "bundle", "hw": "flachs", "p": [4.05, -1.25], "l": [3.05, -1.25], "a": "push", "t": 0.25, "min": 1.2}],
	"lehmgrube": [
		{"id": "dig", "p": [1.45, 2.4], "l": [1.45, 1.6], "a": "shovel", "t": 0.3},
		{"id": "dig2", "p": [0.75, 1.75], "l": [1.45, 1.6], "a": "shovel", "t": 0.18},
		{"id": "load", "p": [2.25, 1.15], "l": [2.55, 0.5], "a": "shovel", "t": 0.14},
		{"id": "knead", "p": [1.25, -0.0], "l": [1.25, -0.55], "a": "push", "t": 0.2},
		{"id": "form", "hw": "lehm", "p": [1.25, -0.0], "l": [1.25, -0.55], "a": "carve", "t": 0.1,
			"back": [[0.6, 0.5], [0.55, 1.7], [0.7, 2.8]]}],   # links an der Grube vorbei direkt zum Abholplatz (keine Runde ums Haus)
}
const SAME := {"waffenschmied": "schmied", "kohlemine": "eisenmine"}
# Gebäude, deren Hof-Ausstattung bleibt (Werkstatt kommt dazu statt an ihre Stelle)
const KEEP := ["eisenmine", "goldmine", "steinmine", "muehle", "saegewerk", "schmelze", "imker", "winzer", "hopfenbauer", "flachsbauer", "lehmgrube"]
# nur Geräte am Haus, ohne eigenen Ablauf (der Arbeiter arbeitet im Gelände, settlers.gd)
const DECO_ONLY := ["steinmetz", "holzfaeller", "foerster", "fischer", "bauernhof", "rutengaenger"]
# kurzer Arbeitsschritt am Hof-Gerät: [steh x, z, blick x, z, Bewegung, Sekunden]
const YARD := {"holzfaeller": [2.0, 1.25, 2.3, 0.75, "saw", 2.5],
	"fischer": [2.04, 0.95, 2.04, 0.49, "push", 1.5], "bauernhof": [2.3, 1.15, 2.3, 0.6, "push", 2.0], "rutengaenger": [2.2, 1.05, 2.2, 0.6, "carve", 2.0]}
# ohne Eingangsware (holen nichts aus dem Lager)
const NO_FETCH := ["muehle", "saegewerk", "imker", "imker_0", "imker_2", "winzer", "winzer_1", "winzer_2", "winzer_3", "hopfenbauer", "flachsbauer", "flachsbauer_1", "flachsbauer_2", "flachsbauer_3", "flachsbauer_plant", "hopfenbauer_plant", "lehmgrube"]

static func kind(t: String) -> String:
	return String(SAME.get(t, t))

# Ablauf des laufenden Durchgangs: Hopfen links/rechts, Imker Kasten 0/1/2 (je ein eigener Durchgang)
static func cur_kind(b: Dictionary) -> String:
	if b.type in UNITS and int(b.get("unit_cur", 0)) < 0:
		return "%s_plant" % b.type   # Pflanzrunde
	if b.type in UNITS and int(b.get("unit_cur", 0)) > 0:
		return "%s_%d" % [b.type, int(b.get("unit_cur", 0))]
	if b.type == "imker" and int(b.get("hive_cur", 1)) != 1:
		return "imker_%d" % int(b.get("hive_cur", 1))
	return String(b.type)

# Betriebe, bei denen jedes Gerüst/Beet/jede Rebzeile ein eigener Durchgang ist (abwechselnd der Reihe nach)
const UNITS := {"hopfenbauer": 1, "winzer": 4, "flachsbauer": 4}   # Hopfen: eine Ernte-Runde über alle 8 Reben
const HARVEST_ALL := {"hopfenbauer": 4}   # Ernte in einer Runde, Ertrag

const HIVE_REST := 60.0
const VINE_RIPEN := 75.0   # Sekunden, bis nach der Lese aller 4 Zeilen wieder überall reife Trauben hängen
# Feldbetriebe (Kingman, 30.11.): alles wächst gemeinsam; erst wenn alles reif ist, wird Einheit für Einheit geerntet
# (je ein Durchgang mit Ware); danach Neupflanzung (Hopfen, Flachs) bzw. Nachwachsen (Wein)
const CROP_GROW := {"hopfenbauer": 75.0, "flachsbauer": 60.0, "winzer": VINE_RIPEN}
const CROP_PLANT := ["hopfenbauer", "flachsbauer"]
static func grow_time(t: String) -> float:
	return float(CROP_GROW.get(t, 60.0)) * (0.2 if OS.get_environment("VW_FAST") != "" else 1.0)   # VW_FAST nur für Tests
# Wachstum 0–1 des Feldes gerade jetzt (für die Animation)
func crop_growth(b: Dictionary) -> float:
	var ph := String(b.get("crop", "plant"))
	if ph == "harvest":
		return 1.0
	if ph != "grow":
		return 0.0
	var now: float = economy.gtime if economy != null else 0.0
	return clampf(1.0 - (float(b.get("crop_ready", 0.0)) - now) / grow_time(b.type), 0.0, 1.0)   # Sekunden Ruhezeit je Bienenkasten nach der Honigernte

static func has(t: String) -> bool:
	return STEPS.has(kind(t))

static func steps(t: String) -> Array:
	var k := kind(t)
	var out: Array = []
	if not k in NO_FETCH:
		out.append(FETCH)
	out.append_array(STEPS[k])
	# kein eigener „Ware raus“-Schritt mehr: der Arbeiter trägt das fertige Produkt nach dem letzten Schritt
	# selbst zum Abholplatz (settlers._seq_next), sonst hätte er danach noch einmal Ware in der Hand
	return out

# ---------- Bausteine ----------
func _mat(c: Color, em := 0.0, metal := 0.0, rough := 0.85) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [c.to_html(), em, metal, rough]
	if em == 0.0 and _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if em > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em
		return m   # leuchtende Materialien werden einzeln animiert – nicht teilen
	_mats[key] = m
	return m

func _mi(par: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	par.add_child(m)
	return m

func box(par: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(par, b, pos, mat, rot)

func cyl(par: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, seg := 14) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return _mi(par, c, pos, mat, rot)

func ball(par: Node3D, r: float, pos: Vector3, mat: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	var m := _mi(par, s, pos, mat)
	m.scale = sc
	return m

func torus(par: Node3D, ri: float, ro: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = 18
	t.ring_segments = 6
	return _mi(par, t, pos, mat, rot)

func pivot(par: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	par.add_child(n)
	return n

# detailliertes Arbeitsgerät aus dem Geräte-Baukasten (Tools3D, Maße in Metern) – auf Weltgröße umgerechnet
func tool(par: Node3D, k: String, pos: Vector3, ry := 0.0, sc := 1.0) -> MeshInstance3D:
	var mi := Tools3D.make(k)
	var hs: float = maxf(0.001, par.get_parent().scale.x) if par.get_parent() else 1.0
	mi.scale = Vector3.ONE * sc / hs
	mi.position = pos
	mi.rotation.y = ry
	par.add_child(mi)
	return mi

func item(par: Node3D, k: String, pos: Vector3, sc := 1.0) -> Node3D:
	var n: Node3D = Items3D.make(k) if Items3D.has(k) else null
	if n == null:
		n = MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 0.18
		(n as MeshInstance3D).mesh = b
	n.position = pos
	n.scale = Vector3.ONE * sc
	par.add_child(n)
	return n

# Partikel: Funken, Dampf, Rauch, Späne, Mehl, Bienen
func fx(par: Node3D, kind: String, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.local_coords = false
	p.emitting = false
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh: Mesh
	var g := Gradient.new()
	match kind:
		"sparks":
			var bm := BoxMesh.new(); bm.size = Vector3.ONE * 0.035; mesh = bm
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			p.amount = 26; p.lifetime = 0.55; p.explosiveness = 0.7
			p.direction = Vector3(0, 1, 0); p.spread = 70.0
			p.initial_velocity_min = 1.6; p.initial_velocity_max = 3.2
			p.gravity = Vector3(0, -7, 0)
			g.set_color(0, Color(1, 0.9, 0.4, 1)); g.set_color(1, Color(1, 0.35, 0.05, 0))
		"steam", "smoke":
			var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24; sm.radial_segments = 6; sm.rings = 3; mesh = sm
			p.amount = 14; p.lifetime = 1.8
			p.direction = Vector3(0, 1, 0); p.spread = 14.0
			p.initial_velocity_min = 0.5; p.initial_velocity_max = 0.9
			p.gravity = Vector3(0.15, 0.25, 0.05)
			var c := Curve.new(); c.add_point(Vector2(0, 0.5)); c.add_point(Vector2(1, 2.4)); p.scale_amount_curve = c
			if kind == "steam":
				g.set_color(0, Color(1, 1, 1, 0.55)); g.set_color(1, Color(1, 1, 1, 0))
			else:
				g.set_color(0, Color(0.45, 0.42, 0.4, 0.6)); g.set_color(1, Color(0.7, 0.7, 0.7, 0))
		"chips", "flour", "straw":
			var bm2 := BoxMesh.new(); bm2.size = Vector3(0.05, 0.012, 0.03); mesh = bm2
			p.amount = 18; p.lifetime = 0.9
			p.direction = Vector3(0, 1, 0.4); p.spread = 60.0
			p.initial_velocity_min = 0.7; p.initial_velocity_max = 1.5
			p.gravity = Vector3(0, -4, 0)
			p.angular_velocity_min = -300; p.angular_velocity_max = 300
			var col: Color = {"chips": Color(0.85, 0.68, 0.42), "flour": Color(0.98, 0.96, 0.9), "straw": Color(0.85, 0.78, 0.4)}[kind]
			g.set_color(0, Color(col, 1)); g.set_color(1, Color(col, 0.0))
		"bees":
			var bm3 := SphereMesh.new(); bm3.radius = 0.025; bm3.height = 0.05; mesh = bm3
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			p.amount = 22; p.lifetime = 2.2
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.5
			p.direction = Vector3(0, 1, 0); p.spread = 180.0
			p.initial_velocity_min = 0.3; p.initial_velocity_max = 0.8
			p.gravity = Vector3.ZERO
			p.orbit_velocity_min = 0.4; p.orbit_velocity_max = 0.9
			g.set_color(0, Color(0.95, 0.75, 0.1, 1)); g.set_color(1, Color(0.2, 0.15, 0.0, 1))
	mesh.surface_set_material(0, m)
	p.mesh = mesh
	p.color_ramp = g
	par.add_child(p)
	return p

static func seg(f: float, a: float, b: float) -> float:
	return clampf((f - a) / (b - a), 0.0, 1.0)

static func ss(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

static func glow(n: MeshInstance3D, k: float, hot := Color(1.0, 0.45, 0.08), cold := Color(0.25, 0.25, 0.27)) -> void:
	var m: StandardMaterial3D = n.material_override
	m.albedo_color = cold.lerp(hot, k)
	m.emission = hot
	m.emission_energy_multiplier = k * 2.6

# Farben
const WOOD := Color(0.55, 0.38, 0.2)
const DARK := Color(0.33, 0.22, 0.12)
const STONE := Color(0.46, 0.44, 0.41)
const IRON := Color(0.24, 0.24, 0.26)
const COPPER := Color(0.72, 0.42, 0.22)
const WATER := Color(0.28, 0.45, 0.6)
const CLAY := Color(0.7, 0.42, 0.28)

# ---------- Aufbau ----------
func _setup(b: Dictionary) -> void:
	if b.has("ws") and is_instance_valid(b.ws.root):
		b.ws.root.queue_free()
	var k := kind(b.type)
	var root := Node3D.new()
	root.name = "Werkstatt"
	b.node.add_child(root)
	if not k in KEEP:
		_hide_yard(b.node, root)
	var P := {"root": root, "type": b.type}
	call("_b_" + k, root, P)
	if not b.get("preview", false):   # Bau-Vorschau: nichts ans Gelände setzen, keine Büsche entfernen
		_snap_ground.call_deferred(root)
	b.ws = {"root": root, "P": P, "k": k, "fx": root.find_children("*", "CPUParticles3D", true, false)}

# Beete/Stangen, die weiter vom Haus weg liegen, auf die echte Geländehöhe setzen
# (sonst versinken sie im Hang oder schweben über einer Senke)
func _snap_ground(root: Node3D) -> void:
	if not is_instance_valid(root) or not root.is_inside_tree() or economy == null or economy.terrain == null:
		return
	for n in root.find_children("*", "Node3D", true, false):
		if n.has_meta("snap"):
			var g: Vector3 = n.global_position
			n.global_position.y = economy.terrain.height(g.x, g.z)
			economy.terrain.clear_stumps(g, 1.1)   # Büsche, Farne und Bäume unter Beeten, Stangen und Reben weg

# alte, starre Hof-Ausstattung rechts neben dem Haus ausblenden (die neue Werkstatt ersetzt sie)
func _hide_yard(n: Node3D, keep: Node3D) -> void:
	var inv := n.global_transform.affine_inverse()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if keep.is_ancestor_of(m):
			continue
		var a: AABB = inv * m.global_transform * m.get_aabb()
		var c := a.get_center()
		if c.x > 1.42 and c.y < 1.45 and a.size.y < 1.3 and a.size.x < 1.7 and a.size.z < 1.7:
			m.visible = false

# ---------- Ablauf ----------
func _process(dt: float) -> void:
	if economy == null:
		return
	var cp: Vector3 = rig.target if rig and "target" in rig else Vector3.ZERO
	var far: float = (rig.dist * 1.6 + 40.0) if rig and "dist" in rig else 120.0
	for b in economy.buildings:
		if b.get("owner", 0) != 0 or b.build < 1.0 or b.get("removed", false) or not (has(b.type) or b.type in DECO_ONLY):
			continue
		if not is_instance_valid(b.node):
			continue
		if not b.has("ws") or not is_instance_valid(b.ws.root):
			_setup(b)
		if b.type in DECO_ONLY:
			continue
		if Vector2(b.pos.x - cp.x, b.pos.z - cp.z).length() > far:
			continue
		var working: bool = b.get("running", false) and not b.get("paused", false)
		var sid := ""
		var f := 0.0
		if b.has("ws_i"):
			b.ws_el = float(b.get("ws_el", 0.0)) + dt
		# der Ablauf läuft weiter, solange der Arbeiter noch im aktuellen Schritt ist (auch wenn die Ware schon fertig ist)
		if b.has("ws_i") and (working or float(b.ws_el) < float(b.get("ws_d", 1.0)) + 1.5):
			var st: Array = steps(cur_kind(b))
			var i: int = clampi(int(b.ws_i), 0, st.size() - 1)
			sid = String(st[i].id)
			f = clampf(float(b.ws_el) / maxf(0.2, float(b.get("ws_d", 1.0))), 0.0, 1.0)
		var ws: Dictionary = b.ws
		ws.t = float(ws.get("t", 0.0)) + dt
		call("_a_" + String(ws.k), b, ws.P, sid, f, dt, float(ws.t), working)
		if not _fx_on():
			for p in ws.fx:
				p.emitting = false

var _fx_t := 0.0
var _fx_cache := true
func _fx_on() -> bool:
	# Partikel nur, wenn „Effekte“ in den Einstellungen an sind
	var e = get_parent().get_node_or_null("Effekte") if get_parent() else null
	return e == null or bool(e.enabled)

func _out_item(b: Dictionary) -> String:
	var c = b.get("cur")
	if c is Array and c.size() > 1:
		return String(c[1])
	var o: Array = economy.outputs(b.type)
	return String(o[0]) if o.size() else ""

func _set_item(P: Dictionary, slot: String, par: Node3D, k: String, pos: Vector3, sc := 1.0, rot := Vector3.ZERO) -> Node3D:
	if P.get(slot + "_k", "") == k and is_instance_valid(P.get(slot)):
		return P[slot]
	if is_instance_valid(P.get(slot)):
		P[slot].queue_free()
	var n := item(par, k, pos, sc)
	n.rotation = rot
	P[slot] = n
	P[slot + "_k"] = k
	return n

func _clear_item(P: Dictionary, slot: String) -> void:
	if is_instance_valid(P.get(slot)):
		P[slot].queue_free()
	P.erase(slot)
	P.erase(slot + "_k")

# =====================================================================
# SCHMIED (auch Waffenschmied): Esse mit Blasebalg, Amboss, Löschtrog
# =====================================================================
func _b_schmied(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten (Schmiede-Satz): Esse mit Blasebalg, Amboss, Löschtrog, Schleifstein, Werkzeugwand mit Werkbank
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.85 / hs   # Meter → Modellmaß (Geräte etwas kompakter, damit alles in den Hof passt)
	tool(r, "esse", Vector3(2.15, 0, -0.45), 0.0, 0.85)
	tool(r, "amboss", Vector3(1.8, 0, 0.8), 0.3, 1.0)
	tool(r, "loeschtrog", Vector3(2.6, 0, 1.05), PI / 2, 0.8)
	tool(r, "werkzeugwand", Vector3(3.05, 0, 0.35), -PI / 2, 0.75)
	tool(r, "schleifstein", Vector3(1.6, 0, -0.55), PI / 2, 0.8)
	# bewegliche Teile: Glut in der Feuermulde, Werkstück, Funken, Dampf
	P.coal = cyl(r, 0.15 * k, 0.15 * k, 0.03, Vector3(2.15 + 0.05 * k, 0.83 * k, -0.45 + 0.05 * k), _mat(Color(0.9, 0.3, 0.05), 0.6))
	P.bar = box(r, Vector3(0.3, 0.045, 0.05), Vector3(2.15, 0.88 * k, -0.42), _mat(IRON, 0.01))
	P.bar.visible = false
	P.anvil_y = 0.8 / hs + 0.03
	P.water_y = 0.5 * 0.8 / hs
	P.sparks = fx(r, "sparks", Vector3(1.8, 0.85 / hs, 0.8))
	P.steam = fx(r, "steam", Vector3(2.6, 0.45 * 0.8 / hs, 1.05))
	# Blasebalg-Bewegung über unsichtbare Platzhalter (Gerät ist Teil der Esse)
	P.bellows_top = pivot(r, Vector3(2.1, 0.7 * k, -0.45 - 0.95 * k))
	P.bellows_bag = MeshInstance3D.new()
	r.add_child(P.bellows_bag)

func _a_schmied(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var fire := 0.35 + 0.08 * sin(t * 7.0) + 0.05 * sin(t * 13.0)
	var bar: MeshInstance3D = P.bar
	P.sparks.emitting = false
	P.steam.emitting = false
	var pump := 0.0
	match s:
		"heat":
			bar.visible = true
			bar.position = Vector3(2.15, P.coal.position.y + 0.04, -0.42)
			bar.scale = Vector3.ONE
			pump = absf(sin(t * 3.2))
			fire = 0.7 + pump * 0.5
			glow(bar, ss(seg(f, 0.15, 1.0)))
		"forge":
			bar.visible = true
			bar.position = Vector3(1.8, float(P.anvil_y), 0.8)
			var flat := ss(f)
			bar.scale = Vector3(1.0 + flat * 0.35, 1.0 - flat * 0.45, 1.0 + flat * 0.6)
			glow(bar, 1.0 - f * 0.45)
			# Schlag im Takt des Hammers
			P.sparks.emitting = fmod(t * 1.8, 1.0) > 0.72
		"quench":
			bar.visible = true
			var dip := ss(seg(f, 0.0, 0.35))
			bar.position = Vector3(2.6, lerpf(float(P.water_y) + 0.3, float(P.water_y) - 0.06, dip), 1.05)
			glow(bar, (1.0 - dip) * 0.55)
			P.steam.emitting = dip > 0.6 and f < 0.85
		"finish":
			bar.visible = false
			_set_item(P, "prod", P.root, _out_item(b), Vector3(1.8, float(P.anvil_y) + 0.03, 0.8), 0.9, Vector3(0, 0.4, 0))
		"out", "fetch", "":
			bar.visible = false
			if s != "finish":
				_clear_item(P, "prod")
	P.bellows_top.rotation.z = -0.05 - pump * 0.28
	P.bellows_bag.scale.y = 1.0 - pump * 0.6
	glow(P.coal, clampf(fire, 0.2, 1.2) / 1.2, Color(1.0, 0.35, 0.05), Color(0.12, 0.1, 0.1))

# =====================================================================
# GOLDSCHMIED: kleiner Schmelzofen mit Tiegel, Gussform, Feinwerkbank
# =====================================================================
func _b_goldschmied(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Tiegelofen mit Gießbank (Barren- und Ringform); Tiegel selbst ist beweglich
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.9 / hs
	tool(r, "tiegelofen", Vector3(2.25, 0, -0.15), 0.0, 0.9)
	tool(r, "werkzeugwand", Vector3(3.05, 0, 0.75), -PI / 2, 0.7)
	P.coal = cyl(r, 0.2 * k, 0.2 * k, 0.012, Vector3(2.25, 0.445 * k, -0.15), _mat(Color(0.9, 0.3, 0.05), 0.6))
	P.cru_home = Vector3(2.25, 0.45 * k, -0.15)
	P.cru = pivot(r, P.cru_home)
	P.cru.scale = Vector3.ONE * 0.6
	cyl(P.cru, 0.1, 0.07, 0.16, Vector3(0, 0.08, 0), _mat(Color(0.25, 0.23, 0.23)))
	P.melt = cyl(P.cru, 0.08, 0.08, 0.02, Vector3(0, 0.15, 0), _mat(Color(1, 0.75, 0.2), 0.01))
	P.nug = ball(P.cru, 0.06, Vector3(0, 0.18, 0), _mat(Color(0.85, 0.68, 0.2), 0.0, 0.3, 0.3))
	P.mould_pos = Vector3(2.25 + 0.78 * k, 0.478 * k, -0.15 - 0.25 * k)   # Ringform auf der Gießbank
	P.stream = cyl(r, 0.008, 0.008, 0.14, P.mould_pos + Vector3(-0.03, 0.08, 0), _mat(Color(1, 0.7, 0.15), 2.5))
	P.stream.visible = false
	P.mould = cyl(r, 0.03 * k, 0.03 * k, 0.006, P.mould_pos, _mat(Color(1, 0.7, 0.15), 0.01))
	# Feinwerkbank mit Lupe und Lampe
	box(r, Vector3(0.8, 0.06, 0.42), Vector3(1.8, 0.78, 0.85), _mat(WOOD))
	for x in [-0.34, 0.34]:
		for z in [-0.16, 0.16]:
			box(r, Vector3(0.06, 0.76, 0.06), Vector3(1.8 + x, 0.38, 0.85 + z), _mat(DARK))
	box(r, Vector3(0.12, 0.06, 0.1), Vector3(1.75, 0.84, 0.85), _mat(IRON, 0.0, 0.6, 0.4))
	P.ring = torus(r, 0.035, 0.05, Vector3(1.75, 0.9, 0.85), _mat(Color(0.98, 0.78, 0.28), 0.0, 0.3, 0.3), Vector3(PI / 2, 0, 0))
	P.ring.visible = false
	P.gem = ball(r, 0.025, Vector3(1.75, 0.95, 0.85), _mat(Color(0.3, 0.6, 1.0), 0.6, 0.2, 0.1))
	P.gem.visible = false
	P.lamp = cyl(r, 0.03, 0.05, 0.08, Vector3(2.08, 0.86, 0.95), _mat(Color(1, 0.85, 0.5), 1.5))
	P.sparks = fx(r, "sparks", Vector3(1.75, 0.9, 0.85))
	P.sparks.amount = 8
	P.sparks.initial_velocity_max = 1.2

func _a_goldschmied(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var fire := 0.3 + 0.06 * sin(t * 8.0)
	P.stream.visible = false
	P.sparks.emitting = false
	P.cru.rotation.z = 0.0
	P.cru.position = P.cru_home
	match s:
		"melt":
			fire = 0.85 + 0.15 * sin(t * 6.0)
			P.nug.visible = true
			P.nug.scale = Vector3.ONE * (1.0 - ss(f) * 0.85)
			P.melt.scale = Vector3(1, 1 + ss(f) * 2.0, 1)
			glow(P.melt, ss(f), Color(1, 0.75, 0.2))
			glow(P.mould, 0.0, Color(1, 0.7, 0.15), Color(0.3, 0.28, 0.25))
		"pour":
			P.nug.visible = false
			var lift := ss(seg(f, 0.0, 0.3))
			P.cru.position = (P.cru_home as Vector3).lerp((P.mould_pos as Vector3) + Vector3(-0.08, 0.2, 0), lift)
			P.cru.rotation.z = ss(seg(f, 0.3, 0.55)) * 1.3
			P.stream.visible = f > 0.45 and f < 0.85
			glow(P.mould, ss(seg(f, 0.45, 0.85)), Color(1, 0.7, 0.15), Color(0.3, 0.28, 0.25))
		"craft":
			glow(P.mould, 1.0 - ss(f), Color(1, 0.7, 0.15), Color(0.85, 0.68, 0.2))
			P.ring.visible = true
			P.ring.scale = Vector3.ONE * lerpf(0.5, 1.0, ss(f))
			P.gem.visible = false
			P.sparks.emitting = fmod(t * 2.2, 1.0) > 0.8
		"polish":
			P.ring.visible = true
			P.gem.visible = false
			P.ring.rotation.y += dt * 4.0
		_:
			P.ring.visible = false
			P.gem.visible = false
			P.nug.visible = s == "fetch"
			glow(P.mould, 0.0, Color(1, 0.7, 0.15), Color(0.3, 0.28, 0.25))
	glow(P.coal, fire, Color(1.0, 0.35, 0.05), Color(0.12, 0.1, 0.1))

# =====================================================================
# MÜNZPRÄGE: Schmelzofen, Streifenguss, Spindelpresse, Münzstapel
# =====================================================================
func _b_muenzpraege(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Tiegelofen (Rohlinge gießen) und Prägestock mit Hammer
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.9 / hs
	tool(r, "tiegelofen", Vector3(2.4, 0, -0.2), 0.0, 0.9)
	tool(r, "praegestock", Vector3(1.75, 0, 0.85), PI, 1.0)
	P.coal = cyl(r, 0.2 * k, 0.2 * k, 0.012, Vector3(2.4, 0.445 * k, -0.2), _mat(Color(0.9, 0.3, 0.05), 0.6))
	P.pot = cyl(r, 0.06, 0.045, 0.1, Vector3(2.4, 0.45 * k + 0.05, -0.2), _mat(Color(0.25, 0.23, 0.23)))
	P.strip = box(r, Vector3(0.09, 0.012, 0.03), Vector3(2.4 + 0.58 * k, 0.478 * k, -0.2 - 0.25 * k), _mat(Color(1, 0.75, 0.2), 0.01))
	# Prägehammer: dreht um den Griff in der Hand des Münzers, Kopf schlägt auf den Oberstempel
	var top := 0.94 / hs
	P.screw = pivot(r, Vector3(1.75, top + 0.02, 0.85 + 0.3))
	cyl(P.screw, 0.012, 0.012, 0.3, Vector3(0, 0, -0.15), _mat(Color(0.62, 0.47, 0.3)), Vector3(PI / 2, 0, 0))
	box(P.screw, Vector3(0.06, 0.1, 0.06), Vector3(0, 0.02, -0.3), _mat(IRON, 0.0, 0.35, 0.45))
	P.blank = cyl(r, 0.018, 0.018, 0.006, Vector3(1.75, 0.765 / hs, 0.85), _mat(Color(0.95, 0.78, 0.25), 0.0, 0.3, 0.25))
	# Zählbrett mit Münzstapeln
	box(r, Vector3(0.44, 0.05, 0.3), Vector3(2.5, 0.62, 1.05), _mat(WOOD))
	box(r, Vector3(0.36, 0.6, 0.22), Vector3(2.5, 0.3, 1.05), _mat(DARK))
	P.stacks = []
	for i in 3:
		var st := pivot(r, Vector3(2.38 + i * 0.12, 0.645, 1.05))
		for j in 8:
			cyl(st, 0.04, 0.04, 0.012, Vector3(0, j * 0.014, 0), _mat(Color(0.95, 0.78, 0.25), 0.0, 0.3, 0.25))
		P.stacks.append(st)
	P.sparks = fx(r, "sparks", Vector3(1.75, 0.55, 0.85))
	P.sparks.amount = 10

func _a_muenzpraege(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var fire := 0.3 + 0.06 * sin(t * 8.0)
	P.sparks.emitting = false
	var down := 0.0
	var coins := 0.0
	match s:
		"melt":
			fire = 0.9 + 0.12 * sin(t * 7.0)
			glow(P.pot, ss(f) * 0.8, Color(1, 0.6, 0.15), Color(0.4, 0.37, 0.35))
			glow(P.strip, 0.0, Color(1, 0.75, 0.2), Color(0.3, 0.28, 0.25))
		"cast":
			glow(P.pot, 0.8 - f * 0.6, Color(1, 0.6, 0.15), Color(0.4, 0.37, 0.35))
			P.strip.scale.x = maxf(0.05, ss(f))
			glow(P.strip, 1.0, Color(1, 0.75, 0.2))
		"press":
			# vier Prägungen: Spindel dreht hinab, Münze springt aufs Brett
			var c := fmod(f * 4.0, 1.0)
			down = ss(seg(c, 0.1, 0.45)) * (1.0 - ss(seg(c, 0.6, 0.95)))
			P.sparks.emitting = c > 0.4 and c < 0.5
			coins = floor(f * 4.0) / 4.0
			glow(P.strip, maxf(0.0, 0.6 - f), Color(1, 0.75, 0.2), Color(0.85, 0.68, 0.2))
			P.strip.scale.x = maxf(0.05, 1.0 - f)
		"count":
			coins = 1.0
		_:
			coins = 1.0 if s == "out" else 0.0
	P.screw.rotation.x = (1.0 - down) * 0.9   # Hammer hoch – und auf den Stempel
	P.blank.visible = s == "press"
	for i in 3:
		var st: Node3D = P.stacks[i]
		st.scale.y = clampf(coins * 3.0 - i, 0.05, 1.0)
		st.visible = coins * 3.0 - i > 0.02
	glow(P.coal, fire, Color(1.0, 0.35, 0.05), Color(0.12, 0.1, 0.1))

# =====================================================================
# SCHMELZE: Ofen beschicken, Abstich in die Rinne, Barren kühlen
# =====================================================================
func _b_schmelze(r: Node3D, P: Dictionary) -> void:
	P.mouth = box(r, Vector3(0.36, 0.3, 0.04), Vector3(0.0, 0.45, 0.92), _mat(Color(1, 0.4, 0.05), 1.0))
	box(r, Vector3(0.5, 0.06, 0.12), Vector3(0.0, 0.64, 0.92), _mat(STONE.darkened(0.3)))
	# Ablaufrinne und Gussbett vor dem Unterstand
	P.channel = []
	for i in 6:
		var x := 0.35 + i * 0.22
		box(r, Vector3(0.24, 0.06, 0.12), Vector3(x, 0.03, 1.55), _mat(STONE.darkened(0.25)))
		var lav := box(r, Vector3(0.22, 0.02, 0.06), Vector3(x, 0.065, 1.55), _mat(Color(1, 0.5, 0.08), 2.0))
		lav.visible = false
		P.channel.append(lav)
	box(r, Vector3(0.75, 0.08, 0.5), Vector3(1.9, 0.04, 1.6), _mat(Color(0.32, 0.28, 0.25)))
	P.bars = []
	for i in 3:
		var bar := box(r, Vector3(0.18, 0.05, 0.09), Vector3(1.68 + i * 0.22, 0.1, 1.6), _mat(IRON, 0.01))
		P.bars.append(bar)
	# Erzkorb
	P.ore = pivot(r, Vector3(-0.45, 0.0, 1.2))
	cyl(P.ore, 0.17, 0.13, 0.22, Vector3(0, 0.11, 0), _mat(Color(0.6, 0.45, 0.25)))
	for i in 5:
		ball(P.ore, 0.06, Vector3(randf_range(-0.08, 0.08), 0.24, randf_range(-0.08, 0.08)), _mat(Color(0.45, 0.3, 0.25)))
	P.sparks = fx(r, "sparks", Vector3(0.0, 0.5, 1.0))
	P.steam = fx(r, "steam", Vector3(1.9, 0.15, 1.6))
	# Geräte-Baukasten: Amboss neben dem Gussbett – hier wird die Luppe zum Barren geschlagen
	tool(r, "amboss", Vector3(2.6, 0, 1.6), -0.4, 1.0)
	P.sparks2 = fx(r, "sparks", Vector3(2.6, 0.85 / maxf(0.001, r.get_parent().scale.x), 1.6))

func _a_schmelze(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var heat := 0.45 + 0.1 * sin(t * 5.0) if working else 0.15
	P.sparks.emitting = false
	P.steam.emitting = false
	P.sparks2.emitting = false
	var flow := -1.0
	var barglow := 0.0
	match s:
		"charge":
			heat = 0.7 + 0.3 * ss(f) + 0.1 * sin(t * 9.0)
			P.ore.scale = Vector3.ONE * (1.0 - ss(seg(f, 0.3, 0.8)) * 0.6)
			P.sparks.emitting = f > 0.35 and f < 0.75
		"tap":
			heat = 1.0
			flow = ss(f)
			barglow = ss(seg(f, 0.6, 1.0))
		"cool":
			flow = 1.0 - ss(seg(f, 0.0, 0.4)) * 2.0
			barglow = 1.0 - ss(f)
			P.steam.emitting = f < 0.4
			P.sparks2.emitting = fmod(t * 1.8, 1.0) > 0.72   # Schläge auf dem Amboss
		_:
			P.ore.scale = Vector3.ONE
	for i in P.channel.size():
		var lav: MeshInstance3D = P.channel[i]
		lav.visible = flow > float(i) / P.channel.size()
		if lav.visible:
			(lav.material_override as StandardMaterial3D).emission_energy_multiplier = 1.6 + 0.5 * sin(t * 6.0 + i)
	for bar in P.bars:
		glow(bar, barglow, Color(1, 0.45, 0.08), Color(0.35, 0.35, 0.37))
	(P.mouth.material_override as StandardMaterial3D).emission_energy_multiplier = heat * 2.2

# =====================================================================
# KÖHLER: Meiler aufschichten, abdecken, schwelen lassen, Kohle ausziehen
# =====================================================================
func _b_koehler(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Meilerstapel (wächst), Meiler mit Erdmantel (brennt), Kohlenplatz (Kohle ausziehen)
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 1.08 / hs
	var m := Vector3(1.6, 0, 2.9)
	P.logs = pivot(r, Vector3(0.45, 0.0, 2.1))
	for i in 4:
		for j in 3 - i / 2:
			cyl(P.logs, 0.08, 0.08, 0.7, Vector3(-0.2 + j * 0.17 + (i % 2) * 0.08, 0.08 + i * 0.14, 0), _mat(WOOD), Vector3(PI / 2, 0, 0))
	P.stack = tool(r, "meilerstapel", m, 0.0, 1.08)
	P.meiler = tool(r, "meiler", m, 0.0, 1.08)
	P.vents = []
	for i in 10:
		var a := i * TAU / 10.0
		var v := ball(r, 0.05, m + Vector3(cos(a) * sin(0.95) * 1.01, cos(0.95) * 1.26, sin(a) * sin(0.95) * 1.01) * k, _mat(Color(1, 0.35, 0.05), 0.01))
		P.vents.append(v)
	P.smoke = fx(r, "smoke", m + Vector3(0, 1.3 * k, 0))
	P.smoke.amount = 20
	P.k = k
	var kp := Vector3(2.85, 0, 1.75)
	tool(r, "kohlenplatz_w", kp, PI / 2, 0.8)
	P.heap = pivot(r, kp + Vector3(0, 0.02, 0))
	var coal := [_mat(Color(0.08, 0.08, 0.09)), _mat(Color(0.13, 0.12, 0.13))]
	for i in 26:
		var rr := sqrt(randf()) * 0.33
		var a := randf() * TAU
		box(P.heap, Vector3(0.065, 0.035, 0.04), Vector3(cos(a) * rr, 0.02 + (0.33 - rr) * 0.15 * randf(), sin(a) * rr), coal[i % 2], Vector3(randf(), randf() * 3, randf()))

func _a_koehler(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var vent := 0.0
	P.smoke.emitting = false
	var logs := 1.0
	var stack := 0.0
	var cover := 0.0
	var heap := 0.0
	match s:
		"fetch":
			logs = 1.0
		"stack":
			logs = 1.0 - ss(f) * 0.7
			stack = ss(f)
		"cover":
			logs = 0.3
			stack = 1.0
			cover = ss(f)
			vent = ss(seg(f, 0.6, 1.0)) * 0.3
			P.smoke.emitting = f > 0.7
		"burn":
			logs = 0.3
			cover = 1.0
			vent = 0.6 + 0.4 * sin(t * 2.3) * sin(t * 1.1)
			P.smoke.emitting = true
		"rake":
			logs = 0.3
			cover = 1.0 - ss(seg(f, 0.0, 0.5))
			heap = ss(f)
			vent = (1.0 - f) * 0.4
		_:
			heap = 0.0
	P.logs.scale = Vector3(1, maxf(0.05, logs), 1)
	P.stack.visible = stack > 0.02 and cover < 0.95
	P.stack.scale = Vector3(1, maxf(0.05, stack), 1) * P.k
	P.meiler.visible = cover > 0.02
	P.meiler.scale = Vector3(lerpf(0.75, 1.0, cover), maxf(0.05, cover), lerpf(0.75, 1.0, cover)) * P.k
	P.heap.visible = heap > 0.02
	P.heap.scale = Vector3(1, heap, 1) * lerpf(0.5, 1.0, heap)
	for v in P.vents:
		v.visible = cover > 0.9
		glow(v, clampf(vent, 0.0, 1.0), Color(1, 0.35, 0.05), Color(0.06, 0.05, 0.05))

# =====================================================================
# METZGER: Hackklotz, Beil, Salzfass, Räucherstange mit Schinken
# =====================================================================
func _b_metzger(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Schlachttisch mit Pökelfass und Hakengestell, Rauchkammer
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.8 / hs
	tool(r, "schlachttisch_w", Vector3(1.8, 0, 0.8), 0.0, 0.8)
	var kr := 0.62 / hs
	tool(r, "rauchkammer_w", Vector3(2.62, 0, 0.1), -PI / 2, 0.62)
	var top := 0.855 * k
	P.meat = box(r, Vector3(0.24, 0.1, 0.16), Vector3(1.75, top + 0.05, 0.8), _mat(Color(0.86, 0.5, 0.48)))
	P.pieces = []
	for i in 3:
		var pc := box(r, Vector3(0.07, 0.09, 0.15), Vector3(1.66 + i * 0.09, top + 0.045, 0.8), _mat(Color(0.86, 0.5, 0.48)))
		pc.visible = false
		P.pieces.append(pc)
	P.cleaver = pivot(r, Vector3(1.95, top + 0.04, 0.72))
	box(P.cleaver, Vector3(0.1, 0.07, 0.01), Vector3(0, 0.0, 0), _mat(IRON, 0.0, 0.35, 0.3))
	box(P.cleaver, Vector3(0.025, 0.025, 0.12), Vector3(0, 0.0, 0.06), _mat(DARK))
	P.cleaver_y = top + 0.04
	# Schinken hängen in der Rauchkammer (Tür zeigt zum Hof)
	P.hams = []
	for i in 3:
		var hp := pivot(r, Vector3(2.62, 1.6 * kr, 0.1 + (i - 1) * 0.17))
		cyl(hp, 0.004, 0.004, 0.1, Vector3(0, -0.05, 0), _mat(IRON))
		var ham: Node3D = item(hp, "schinken", Vector3(0, -0.2, 0), 0.6)
		ham.rotation = Vector3(0, 0, PI / 2)
		P.hams.append(hp)
	P.n_hams = 1
	P.smoke = fx(r, "smoke", Vector3(2.62, 2.25 * kr, 0.1))

func _a_metzger(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var chop := 0.0
	match s:
		"cut":
			var c := fmod(t * 1.8, 1.0)
			chop = ss(seg(c, 0.0, 0.6)) * (1.0 - ss(seg(c, 0.7, 0.85)))
			P.meat.visible = f < 0.5
			for i in 3:
				P.pieces[i].visible = f >= 0.5 or f > 0.2 + i * 0.1
				P.pieces[i].position.x = 1.68 + i * 0.12 + ss(seg(f, 0.3, 1.0)) * (i - 1) * 0.04
			if f < 0.5:
				P.meat.scale.x = 1.0 - f
		"salt":
			for pc in P.pieces:
				var m: StandardMaterial3D = pc.material_override
				m.albedo_color = Color(0.86, 0.5, 0.48).lerp(Color(0.92, 0.78, 0.74), ss(f))
		"hang":
			for pc in P.pieces:
				pc.visible = f < 0.5
			P.n_hams = 2 if f < 0.6 else 3
		"fetch":
			P.meat.visible = true
			P.meat.scale.x = 1.0
			for pc in P.pieces:
				pc.visible = false
				(pc.material_override as StandardMaterial3D).albedo_color = Color(0.86, 0.5, 0.48)
		"out":
			P.n_hams = 1
		"":
			P.meat.visible = false
	P.cleaver.position.y = float(P.cleaver_y) + chop * 0.25
	P.cleaver.rotation.x = -chop * 1.2
	P.smoke.emitting = working
	for i in 3:
		var hp: Node3D = P.hams[i]
		hp.visible = i < int(P.n_hams)
		hp.rotation.x = sin(t * 1.3 + i) * 0.08

# =====================================================================
# RÄUCHEREI: Fische ausnehmen, in den Räucherschrank hängen, räuchern
# =====================================================================
func _b_raeucherei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: gemauerter Räucherofen (Tür und Fische beweglich), Spießbank
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.78 / hs
	var cab := Vector3(1.95, 0.0, 0.2)
	tool(r, "raeucherofen_w", cab, 0.0, 0.78)
	P.fire = box(r, Vector3(0.75 * k, 0.04, 0.6 * k), cab + Vector3(0, 0.2 * k, 0), _mat(Color(1, 0.35, 0.05), 0.6))
	P.door = pivot(r, cab + Vector3(-0.5 * k, 0.0, 0.48 * k))
	box(P.door, Vector3(1.0 * k, 1.5 * k, 0.03), Vector3(0.5 * k, 0.95 * k, 0), _mat(WOOD.darkened(0.1)))
	box(P.door, Vector3(0.03, 0.05, 0.04), Vector3(0.92 * k, 0.95 * k, 0.03), _mat(IRON))
	P.fish = []
	P.tint = StandardMaterial3D.new()
	P.tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	P.tint.albedo_color = Color(0.85, 0.5, 0.12, 0.0)
	for i in 4:
		var fp := pivot(r, cab + Vector3((-0.3 + i * 0.2) * k, 1.6 * k, 0.05 * k))
		var fsh := item(fp, "fisch", Vector3(0, -0.14, 0), 0.6)
		fsh.rotation = Vector3(0, PI / 2, PI / 2)
		if fsh is MeshInstance3D:
			(fsh as MeshInstance3D).material_overlay = P.tint   # goldbraun geräuchert
		P.fish.append(fp)
	P.smoke = fx(r, "smoke", cab + Vector3(0, 2.4 * k, -0.15 * k))
	P.inner = fx(r, "smoke", cab + Vector3(0, 0.4 * k, 0.4 * k))
	P.inner.amount = 6
	# Spießbank zum Ausnehmen
	var kb := 0.85 / hs
	tool(r, "spiessbank", Vector3(2.6, 0, 1.2), 0.0, 0.85)
	P.table_fish = item(r, "fisch", Vector3(2.5, 0.82 * kb + 0.03, 1.2), 0.8)

func _a_raeucherei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var door := 0.0
	var fire := 0.25 + 0.05 * sin(t * 6.0)
	var hung := 0
	var col := 0.0
	P.smoke.emitting = working
	P.inner.emitting = false
	match s:
		"gut":
			P.table_fish.visible = true
			P.table_fish.rotation.y = sin(t * 4.0) * 0.1
		"load":
			P.table_fish.visible = false
			door = ss(seg(f, 0.0, 0.3)) * (1.0 - ss(seg(f, 0.75, 1.0)))
			hung = int(ceil(f * 4.0))
		"smoke":
			hung = 4
			fire = 0.7 + 0.25 * sin(t * 4.0) * sin(t * 2.7)
			col = ss(f)
			P.inner.emitting = true
		"unload":
			hung = 4 - int(f * 4.0)
			col = 1.0
			door = ss(seg(f, 0.0, 0.25)) * (1.0 - ss(seg(f, 0.8, 1.0)))
			P.inner.emitting = f < 0.4
		"fetch":
			P.table_fish.visible = f > 0.5
	P.door.rotation.y = -door * 1.7
	for i in 4:
		var fp: Node3D = P.fish[i]
		fp.visible = i < hung
		fp.rotation.x = sin(t * 1.1 + i) * 0.05
		fp.scale = Vector3.ONE * (1.0 - col * 0.12)
	(P.tint as StandardMaterial3D).albedo_color.a = col * 0.65
	glow(P.fire, fire, Color(1.0, 0.35, 0.05), Color(0.15, 0.12, 0.1))

# =====================================================================
# BRAUEREI: Malz einmaischen, Sud kochen und rühren, Fass abfüllen
# =====================================================================
func _b_brauerei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Kupfer-Sudkessel auf gemauertem Feuer, Gärbottich mit Fasslager, Kühlschiff + Maischbottich (Deko)
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.8 / hs
	tool(r, "sudkessel_w", Vector3(1.85, 0, 0.55), 0.0, 0.8)
	tool(r, "gaerbottich", Vector3(2.5, 0, -0.35), PI / 2, 0.62)
	tool(r, "kuehlschiff", Vector3(2.0, 0, 1.55), PI, 0.55)
	P.fire = box(r, Vector3(0.26 * k, 0.18 * k, 0.04), Vector3(1.85, 0.12 * k, 0.55 + 0.6 * k), _mat(Color(1, 0.35, 0.05), 0.8))
	P.wort = cyl(r, 0.53 * k, 0.53 * k, 0.012, Vector3(1.85, 1.05 * k, 0.55), _mat(Color(0.75, 0.55, 0.2), 0.0, 0.1, 0.2), Vector3.ZERO, 20)
	P.wort_lo = 0.7 * k
	P.wort_hi = 1.06 * k
	P.paddle = pivot(r, Vector3(1.85, 1.0 * k, 0.55))
	cyl(P.paddle, 0.014, 0.014, 0.75, Vector3(0.14, 0.25, 0), _mat(WOOD), Vector3(0, 0, 0.35))
	box(P.paddle, Vector3(0.08, 0.16, 0.015), Vector3(0.08, -0.08, 0), _mat(WOOD))
	P.steam = fx(r, "steam", Vector3(1.85, 1.15 * k, 0.55))
	P.grain = pivot(r, Vector3(1.4, 0.0, 1.05))
	cyl(P.grain, 0.12, 0.14, 0.3, Vector3(0, 0.15, 0), _mat(Color(0.82, 0.72, 0.5)))
	ball(P.grain, 0.12, Vector3(0, 0.31, 0), _mat(Color(0.85, 0.72, 0.38)), Vector3(1, 0.4, 1))
	# Fass zum Abfüllen am Zapfhahn des Gärbottichs
	P.keg = pivot(r, Vector3(2.85, 0.0, 0.45))
	cyl(P.keg, 0.16, 0.16, 0.38, Vector3(0, 0.19, 0), _mat(WOOD), Vector3.ZERO, 14)
	for y in [0.06, 0.32]:
		torus(P.keg, 0.155, 0.175, Vector3(0, y, 0), _mat(IRON))
	P.foam = cyl(P.keg, 0.14, 0.14, 0.01, Vector3(0, 0.385, 0), _mat(Color(0.98, 0.96, 0.88)))
	P.pour = cyl(r, 0.015, 0.015, 0.25, Vector3(2.85, 0.52, 0.42), _mat(Color(0.85, 0.6, 0.15), 0.4), Vector3(0.3, 0, 0))
	P.pour.visible = false

func _a_brauerei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var lvl := 0.15
	var fire := 0.2 + 0.05 * sin(t * 6.0)
	var stir := 0.0
	P.steam.emitting = false
	P.pour.visible = false
	P.foam.visible = false
	match s:
		"mash":
			lvl = 0.15 + ss(f) * 0.6
			P.grain.scale = Vector3.ONE * (1.0 - ss(f) * 0.5)
		"boil":
			lvl = 0.75
			fire = 0.8 + 0.2 * sin(t * 5.0)
			stir = 1.0
			P.steam.emitting = true
			(P.wort.material_override as StandardMaterial3D).albedo_color = Color(0.75, 0.55, 0.2).lerp(Color(0.55, 0.32, 0.1), ss(f))
		"fill":
			lvl = 0.75 - ss(f) * 0.6
			P.pour.visible = f > 0.15 and f < 0.85
			P.foam.visible = f > 0.5
		"fetch":
			P.grain.scale = Vector3.ONE
			(P.wort.material_override as StandardMaterial3D).albedo_color = Color(0.75, 0.55, 0.2)
		"out":
			P.foam.visible = true
	P.wort.position.y = lerpf(float(P.wort_lo), float(P.wort_hi), lvl)
	P.paddle.rotation.y += dt * stir * 2.2
	glow(P.fire, fire, Color(1.0, 0.35, 0.05), Color(0.15, 0.12, 0.1))

# =====================================================================
# KELTEREI: Trauben in die Baumpresse, Spindel drehen, Saft ins Fass
# =====================================================================
func _b_kelterei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Traubenbottich (stampfen) + Spindelkelter (pressen), Fasslager als Deko
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var grape := _mat(Color(0.36, 0.13, 0.33))
	var must := _mat(Color(0.42, 0.1, 0.25))
	# Bottich
	var kb := 0.8 / hs
	var bo := Vector3(2.55, 0.0, 1.15)
	tool(r, "traubenbottich_w", bo, -PI / 2, 0.8)
	P.bmust = cyl(r, 0.47 * kb, 0.47 * kb, 0.02, bo + Vector3(0, 0.3 * kb, 0), must)
	P.bgr = pivot(r, bo + Vector3(0, 0.56 * kb, 0))
	for i in 18:
		var rr := sqrt(randf()) * 0.4 * kb
		var a := randf() * TAU
		ball(P.bgr, 0.055 * kb, Vector3(cos(a) * rr, randf() * 0.04 * kb, sin(a) * rr), grape)
	P.stamp = pivot(r, bo + Vector3(0.05, 0.6, 0.0) * kb)
	cyl(P.stamp, 0.025 * kb, 0.025 * kb, 0.8 * kb, Vector3(0, 0.4 * kb, 0), _mat(WOOD))
	cyl(P.stamp, 0.09 * kb, 0.09 * kb, 0.08 * kb, Vector3.ZERO, _mat(WOOD.darkened(0.15)))
	P.bo = bo
	P.kb = kb
	# Spindelkelter
	var k := 0.65 / hs
	var o := Vector3(1.85, 0.0, 0.3)
	tool(r, "spindelkelter_w", o, 0.0, 0.65)
	P.mash = pivot(r, o + Vector3(0, 0.33, 0) * k)
	cyl(P.mash, 0.38 * k, 0.38 * k, 0.5 * k, Vector3(0, 0.25 * k, 0), _mat(Color(0.3, 0.1, 0.25)))
	for i in 10:
		ball(P.mash, 0.06 * k, Vector3(randf_range(-0.28, 0.28), 0.5, randf_range(-0.28, 0.28)) * k, grape)
	P.lid = pivot(r, o + Vector3(0, 0.86, 0) * k)
	cyl(P.lid, 0.38 * k, 0.38 * k, 0.06 * k, Vector3.ZERO, _mat(WOOD))
	for i in 2:
		box(P.lid, Vector3(0.7, 0.1, 0.12) * k, Vector3(0, 0.08 + i * 0.1, 0) * k, _mat(WOOD.darkened(0.1)), Vector3(0, i * PI / 2, 0))
	P.screw = pivot(r, o + Vector3(0, 1.2, 0) * k)
	cyl(P.screw, 0.07 * k, 0.07 * k, 1.2 * k, Vector3(0, 0.4, 0) * k, _mat(WOOD.darkened(0.2)))
	for i in 14:
		torus(P.screw, 0.065 * k, 0.085 * k, Vector3(0, 0.2 + i * 0.05, 0) * k, _mat(WOOD), Vector3(0.12, 0, 0))
	cyl(P.screw, 0.11 * k, 0.11 * k, 0.16 * k, Vector3.ZERO, _mat(WOOD))
	cyl(P.screw, 0.03 * k, 0.03 * k, 1.8 * k, Vector3.ZERO, _mat(WOOD), Vector3(0, 0, PI / 2))
	P.juice = cyl(r, 0.02 * k, 0.02 * k, 0.12 * k, o + Vector3(0, 0.24, 0.93) * k, must)
	P.zl = cyl(r, 0.21 * k, 0.21 * k, 0.01, o + Vector3(0, 0.08, 1.12) * k, must)
	P.o = o
	P.k = k
	tool(r, "fasslager", Vector3(2.75, 0, -0.25), -PI / 2, 0.7)

func _a_kelterei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var o: Vector3 = P.o
	var k: float = P.k
	var bo: Vector3 = P.bo
	var kb: float = P.kb
	var down := 0.0
	var mash := 0.0
	var tub := 0.0
	var lvl := 0.0
	var stamp := 0.0
	var flow := false
	match s:
		"stomp":
			tub = 1.0
			stamp = absf(sin(t * 4.0))
			lvl = ss(f)
			P.bgr.scale = Vector3(1, maxf(0.2, 1.0 - ss(f) * 0.8), 1)
		"press":
			mash = 1.0
			down = ss(f)
			flow = f > 0.12 and f < 0.95
			lvl = 1.0 - ss(seg(f, 0.0, 0.2))
			P.zlv = ss(seg(f, 0.12, 1.0))
		"fill":
			mash = 1.0
			down = 1.0 - ss(seg(f, 0.4, 1.0))
			P.zlv = 1.0 - ss(f)
		"fetch", "":
			P.zlv = 0.0
	P.bgr.visible = tub > 0.0
	if s != "stomp":
		P.bgr.scale = Vector3.ONE
	P.bmust.visible = lvl > 0.02
	P.bmust.position.y = bo.y + lerpf(0.2, 0.55, lvl) * kb
	P.stamp.position.y = bo.y + (0.6 + stamp * 0.35) * kb
	P.stamp.visible = s == "stomp"
	P.mash.visible = mash > 0.0
	var sc := lerpf(1.0, 0.4, down)
	P.mash.scale = Vector3(1, sc, 1)
	P.lid.position.y = o.y + (0.33 + 0.5 * sc + 0.03) * k
	P.screw.position.y = P.lid.position.y + (0.34 - 0.86 + 0.86) * k
	P.screw.rotation.y = down * 12.0
	P.juice.visible = flow
	var z: float = float(P.get("zlv", 0.0))
	P.zl.visible = z > 0.02
	P.zl.position.y = o.y + lerpf(0.04, 0.22, z) * k

# =====================================================================
# KÄSEREI: Milch im Kessel erwärmen, Bruch in die Form, ins Reiferegal
# =====================================================================
func _b_kaeserei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Kupferkessel am Schwenkgalgen über offenem Feuer, Käsepresse mit Reiferegal
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.85 / hs
	tool(r, "kaesekessel", Vector3(1.9, 0, 0.55), 0.0, 0.85)
	var kp := 0.7 / hs
	tool(r, "kaesepresse", Vector3(2.55, 0, 1.15), PI, 0.7)
	P.fire = box(r, Vector3(0.24 * k, 0.05, 0.24 * k), Vector3(1.9, 0.07 * k, 0.55), _mat(Color(1, 0.35, 0.05), 0.8))
	P.milk_y = 0.735 * k
	P.milk = cyl(r, 0.355 * k, 0.355 * k, 0.012, Vector3(1.9, P.milk_y, 0.55), _mat(Color(0.98, 0.97, 0.92)), Vector3.ZERO, 18)
	P.curd = pivot(r, Vector3(1.9, P.milk_y + 0.01, 0.55))
	for i in 6:
		ball(P.curd, 0.04, Vector3(randf_range(-0.14, 0.14), 0.0, randf_range(-0.14, 0.14)), _mat(Color(0.98, 0.93, 0.7)), Vector3(1, 0.5, 1))
	P.stick = pivot(r, Vector3(1.9, P.milk_y, 0.55))
	cyl(P.stick, 0.012, 0.012, 0.55, Vector3(0.12, 0.18, 0), _mat(WOOD), Vector3(0, 0, 0.4))
	P.steam = fx(r, "steam", Vector3(1.9, P.milk_y + 0.1, 0.55))
	# beweglicher Pressdeckel + frischer Laib in der Form (Presse ist um 180° gedreht)
	P.press = pivot(r, Vector3(2.55 + 0.15 * kp, 0.95 * kp, 1.15))
	cyl(P.press, 0.09, 0.09, 0.03, Vector3(0, 0, 0), _mat(WOOD))
	P.press_y = 0.95 * kp
	P.wheel = cyl(r, 0.085, 0.085, 0.08, Vector3(2.55 + 0.15 * kp, 0.78 * kp, 1.15), _mat(Color(0.98, 0.9, 0.6)))
	P.wheel.visible = false
	P.shelf = []
	for i in 6:   # Laibe kommen auf das unterste Reifebrett
		var w := cyl(r, 0.075, 0.075, 0.07, Vector3(2.55 + (-0.39 + (i % 4) * 0.26) * kp, (0.52 + 0.06) * kp + 0.035, 1.15 + 0.55 * kp), _mat(Color(0.95, 0.78, 0.35).darkened(i * 0.04)))
		w.visible = false
		P.shelf.append(w)
	P.n_shelf = 0

func _a_kaeserei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var fire := 0.2 + 0.05 * sin(t * 6.0)
	var down := 0.0
	P.steam.emitting = false
	P.curd.visible = false
	P.wheel.visible = false
	match s:
		"heat":
			fire = 0.75 + 0.2 * sin(t * 5.0)
			P.steam.emitting = f > 0.3
			P.curd.visible = f > 0.5
			P.curd.scale = Vector3.ONE * ss(seg(f, 0.5, 1.0))
			P.stick.rotation.y += dt * 2.0
		"mould":
			P.milk.position.y = float(P.milk_y) - ss(f) * 0.1
			P.wheel.visible = true
			down = ss(seg(f, 0.2, 0.7))
		"shelf":
			P.wheel.visible = f < 0.4
			if f > 0.6:
				P.n_shelf = mini(6, int(P.n_shelf) + 0) if P.get("placed", false) else mini(6, int(P.n_shelf) + 1)
				P.placed = true
		"fetch":
			P.milk.position.y = float(P.milk_y)
			P.placed = false
			if int(P.n_shelf) >= 4:
				P.n_shelf = 0
	P.press.position.y = float(P.press_y) - down * 0.08
	for i in 6:
		P.shelf[i].visible = i < mini(4, int(P.n_shelf))
	glow(P.fire, fire, Color(1.0, 0.35, 0.05), Color(0.15, 0.12, 0.1))

# =====================================================================
# KONDITOREI: Teig rühren, kneten, im kleinen Ofen backen, verzieren
# =====================================================================
func _b_konditorei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Rührtisch (Schüssel, Teig und Kuchen beweglich) und kleiner Holzbackofen
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.85 / hs
	tool(r, "ruehrtisch_w", Vector3(1.85, 0, 0.9), 0.0, 0.85)
	var top := 0.85 * k
	P.bowl = cyl(r, 0.1, 0.07, 0.08, Vector3(1.66, top + 0.04, 0.9), _mat(Color(0.35, 0.45, 0.6)))
	P.spoon = pivot(r, Vector3(1.66, top + 0.07, 0.9))
	cyl(P.spoon, 0.008, 0.008, 0.18, Vector3(0.04, 0.06, 0), _mat(WOOD), Vector3(0, 0, 0.4))
	P.dough = ball(r, 0.08, Vector3(1.85, top + 0.04, 0.95), _mat(Color(0.96, 0.88, 0.68)), Vector3(1, 0.6, 1))
	P.cake = pivot(r, Vector3(2.05, top + 0.005, 0.97))
	cyl(P.cake, 0.11, 0.11, 0.09, Vector3(0, 0.045, 0), _mat(Color(0.72, 0.45, 0.22)))
	P.icing = cyl(P.cake, 0.115, 0.115, 0.025, Vector3(0, 0.1, 0), _mat(Color(0.98, 0.9, 0.92)))
	P.cherries = []
	for i in 6:
		var a := TAU * i / 6.0
		P.cherries.append(ball(P.cake, 0.02, Vector3(cos(a) * 0.075, 0.12, sin(a) * 0.075), _mat(Color(0.8, 0.05, 0.1), 0.0, 0.1, 0.2)))
	# kleiner Holzbackofen (gleiches Modell wie in der Bäckerei, kleiner)
	var ko := 0.55 / hs
	var o := Vector3(2.45, 0, -0.2)
	tool(r, "backofen_w", o, 0.0, 0.55)
	P.glow = box(r, Vector3(0.36 * ko, 0.3 * ko, 0.02), o + Vector3(0, 0.88 * ko, 0.64 * ko), _mat(Color(1, 0.45, 0.1), 0.4))
	P.door = pivot(r, o + Vector3(-0.2 * ko, 0.66 * ko, 0.68 * ko))
	box(P.door, Vector3(0.4 * ko, 0.42 * ko, 0.02), Vector3(0.2 * ko, 0.21 * ko, 0), _mat(IRON))
	P.flour = fx(r, "flour", Vector3(1.85, top + 0.08, 0.95))

func _a_konditorei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var heat := 0.15
	var door := 0.0
	P.flour.emitting = false
	P.dough.visible = false
	P.cake.visible = false
	match s:
		"mix":
			P.spoon.rotation.y += dt * 6.0
			P.flour.emitting = f < 0.3
		"knead":
			P.dough.visible = true
			var k := absf(sin(t * 5.0))
			P.dough.scale = Vector3(1.0 + k * 0.35, 0.6 - k * 0.25, 1.0 + k * 0.2)
			P.flour.emitting = k > 0.9
		"bake":
			heat = 0.5 + 0.5 * ss(seg(f, 0.1, 0.4))
			door = ss(seg(f, 0.0, 0.15)) * (1.0 - ss(seg(f, 0.2, 0.3))) + ss(seg(f, 0.85, 0.95))
		"decor":
			P.cake.visible = true
			P.icing.visible = f > 0.2
			P.icing.scale = Vector3(1, 1, 1) * ss(seg(f, 0.2, 0.6))
			for i in 6:
				P.cherries[i].visible = f > 0.55 + i * 0.06
		"out":
			P.cake.visible = f < 0.3
	P.door.rotation.x = door * 1.4
	glow(P.glow, heat, Color(1, 0.45, 0.1), Color(0.1, 0.08, 0.07))

# =====================================================================
# BÄCKEREI: Teig kneten, Laibe formen, mit dem Schieber in den Holzofen
# =====================================================================
func _b_baeckerei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Holzbackofen mit Schutzdach (Tür beweglich), Backtrog mit Gärkörben
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.8 / hs
	var o := Vector3(1.95, 0.0, -0.2)
	tool(r, "backofen_w", o, 0.0, 0.8)
	P.glow = box(r, Vector3(0.36 * k, 0.3 * k, 0.02), o + Vector3(0, 0.88 * k, 0.64 * k), _mat(Color(1, 0.45, 0.1), 0.4))
	P.door = pivot(r, o + Vector3(-0.2 * k, 0.66 * k, 0.68 * k))
	box(P.door, Vector3(0.4 * k, 0.42 * k, 0.02), Vector3(0.2 * k, 0.21 * k, 0), _mat(IRON))
	P.smoke = fx(r, "smoke", o + Vector3(0, 1.55 * k, 0.35 * k))
	# Brotschieber (beweglich) vor dem Ofenmund
	P.peel = pivot(r, o + Vector3(0, 0.88 * k, 0.64 * k + 0.45))
	cyl(P.peel, 0.012, 0.012, 0.9, Vector3(0, 0, 0.25), _mat(WOOD), Vector3(PI / 2, 0, 0))
	box(P.peel, Vector3(0.18, 0.012, 0.16), Vector3(0, 0, -0.25), _mat(WOOD.lightened(0.1)))
	# Backtrog
	var kt := 0.9 / hs
	var tp := Vector3(2.55, 0, 1.15)
	tool(r, "backtrog_w", tp, 0.0, 0.9)
	var top := 0.74 * kt
	P.dough = ball(r, 0.11, tp + Vector3(-0.08, top + 0.02, 0), _mat(Color(0.96, 0.88, 0.68)), Vector3(1, 0.6, 1))
	P.loaves = []
	for i in 3:
		var l := ball(r, 0.055, tp + Vector3(0.05 + i * 0.1, top + 0.02, 0.0), _mat(Color(0.96, 0.88, 0.68)), Vector3(1.3, 0.7, 0.9))
		P.loaves.append(l)
	# Brotregal neben dem Ofen
	box(r, Vector3(0.45, 0.035, 0.26), Vector3(2.75, 0.42, 0.45), _mat(WOOD))
	box(r, Vector3(0.45, 0.035, 0.26), Vector3(2.75, 0.8, 0.45), _mat(WOOD))
	for x in [-0.21, 0.21]:
		box(r, Vector3(0.035, 0.85, 0.26), Vector3(2.75 + x, 0.42, 0.45), _mat(DARK))
	P.rack = []
	for i in 6:
		var bb: Node3D = item(r, "brot", Vector3(2.61 + (i % 3) * 0.14, 0.49 + floor(i / 3.0) * 0.38, 0.45), 0.65)
		P.rack.append(bb)
	P.n_rack = 2
	P.flour = fx(r, "flour", tp + Vector3(0, top + 0.05, 0))

func _a_baeckerei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var heat := 0.35 + 0.08 * sin(t * 5.0) if working else 0.1
	var door := 0.0
	var peel := 0.0
	P.flour.emitting = false
	P.smoke.emitting = working
	P.dough.visible = false
	for l in P.loaves:
		l.visible = false
	match s:
		"knead":
			P.dough.visible = true
			var k := absf(sin(t * 4.5))
			P.dough.scale = Vector3(1.0 + k * 0.4, 0.6 - k * 0.25, 1.0 + k * 0.15)
			P.flour.emitting = k > 0.85
		"shape":
			P.dough.visible = f < 0.8
			P.dough.scale = Vector3.ONE * (1.0 - f) * Vector3(1, 0.6, 1)
			for i in 3:
				P.loaves[i].visible = f > 0.2 + i * 0.2
		"bake":
			door = ss(seg(f, 0.0, 0.12)) * (1.0 - ss(seg(f, 0.3, 0.4)))
			peel = ss(seg(f, 0.05, 0.2)) * (1.0 - ss(seg(f, 0.25, 0.35)))
			heat = 0.8 + 0.2 * sin(t * 6.0)
			for i in 3:
				P.loaves[i].visible = f < 0.22
		"take":
			door = ss(seg(f, 0.0, 0.2)) * (1.0 - ss(seg(f, 0.8, 1.0)))
			peel = ss(seg(f, 0.15, 0.4)) * (1.0 - ss(seg(f, 0.55, 0.8)))
			if f > 0.7 and not P.get("taken", false):
				P.taken = true
				P.n_rack = mini(6, int(P.n_rack) + 1)
		"fetch":
			P.taken = false
			if int(P.n_rack) >= 6:
				P.n_rack = 2
	P.door.rotation.x = door * 1.4
	P.peel.position.z = -0.05 + 0.95 - peel * 0.55
	for i in 6:
		P.rack[i].visible = i < int(P.n_rack)
	glow(P.glow, heat, Color(1, 0.45, 0.1), Color(0.1, 0.08, 0.07))

# =====================================================================
# TÖPFER: Ton schlagen, auf der Scheibe hochziehen, im Brennofen brennen
# =====================================================================
func _b_toepfer(r: Node3D, P: Dictionary) -> void:
	# Ziegelmacher: Lehm im Trog treten → auf dem Streichtisch in die Holzform streichen → Rohlinge im
	# überdachten Trockengestell → im gemauerten Ziegelofen brennen → fertige Dachziegel heraus
	var clay := _mat(Color(0.66, 0.4, 0.25), 0.0, 0.0, 0.95)
	var green := _mat(Color(0.6, 0.42, 0.3), 0.0, 0.0, 0.95)
	var tile := _mat(Color(0.72, 0.3, 0.18))
	var brick := _mat(Color(0.62, 0.3, 0.2))
	var brick2 := _mat(Color(0.52, 0.25, 0.17))
	# Tretkasten links vor dem Haus
	var tr := pivot(r, Vector3(-1.6, 0, 1.05))
	tr.set_meta("snap", true)
	for sz in [-1, 1]:
		box(tr, Vector3(0.9, 0.22, 0.05), Vector3(0, 0.11, sz * 0.3), _mat(WOOD))
	for sx in [-1, 1]:
		box(tr, Vector3(0.05, 0.22, 0.6), Vector3(sx * 0.45, 0.11, 0), _mat(WOOD))
	P.knead = box(tr, Vector3(0.84, 0.06, 0.55), Vector3(0, 0.14, 0), clay)
	for k in 6:
		ball(tr, 0.05, Vector3(-0.3 + k * 0.12, 0.18, (k % 2) * 0.12 - 0.06), green, Vector3(1.3, 0.4, 1.0))   # Fußabdrücke/Klumpen
	# Streichtisch mit Holzform (Model) und Abstreichholz
	var tb := pivot(r, Vector3(-0.45, 0, 1.05))
	tb.set_meta("snap", true)
	box(tb, Vector3(0.8, 0.06, 0.45), Vector3(0, 0.72, 0), _mat(WOOD))
	for x in [-0.34, 0.34]:
		for z in [-0.17, 0.17]:
			box(tb, Vector3(0.06, 0.7, 0.06), Vector3(x, 0.35, z), _mat(DARK))
	P.mould = pivot(tb, Vector3(0.05, 0.76, 0))
	for sz in [-1, 1]:
		box(P.mould, Vector3(0.36, 0.05, 0.02), Vector3(0, 0, sz * 0.09), _mat(Color(0.5, 0.35, 0.2)))
	for sx in [-1, 0, 1]:
		box(P.mould, Vector3(0.02, 0.05, 0.2), Vector3(sx * 0.17, 0, 0), _mat(Color(0.5, 0.35, 0.2)))
	P.mould_clay = box(P.mould, Vector3(0.32, 0.04, 0.16), Vector3(0, 0.0, 0), clay)
	P.strike = box(tb, Vector3(0.04, 0.02, 0.3), Vector3(-0.28, 0.77, 0), _mat(Color(0.6, 0.45, 0.28)))   # Abstreichholz
	P.lump = ball(tb, 0.08, Vector3(0.28, 0.8, 0.05), clay, Vector3(1.3, 0.8, 1))
	# Trockengestell mit Pultdach rechts vor dem Haus
	var dr := pivot(r, Vector3(2.4, 0, 1.75), Vector3(0, PI / 2, 0))
	dr.set_meta("snap", true)
	for x in [-0.45, 0.45]:
		for z in [-0.22, 0.22]:
			box(dr, Vector3(0.06, 1.05 + (0.1 if z < 0 else 0.0), 0.06), Vector3(x, 0.52, z), _mat(DARK))
	box(dr, Vector3(1.1, 0.04, 0.6), Vector3(0, 1.1, 0), _mat(Color(0.75, 0.62, 0.38)), Vector3(0.15, 0, 0))   # Strohdach
	P.racks = []
	for lv in 3:
		box(dr, Vector3(0.92, 0.025, 0.4), Vector3(0, 0.22 + lv * 0.3, 0), _mat(WOOD))
		var row := []
		for k in 5:
			row.append(box(dr, Vector3(0.14, 0.04, 0.24), Vector3(-0.34 + k * 0.17, 0.255 + lv * 0.3, 0), green))
		P.racks.append(row)
	# gemauerter Ziegelofen mit Feuerloch und Schornstein, rechts hinten
	var kn := pivot(r, Vector3(2.6, 0, -0.75))
	kn.set_meta("snap", true)
	for lv in 6:   # Mauerwerk in Schichten, versetzt
		for sx in [-1, 1]:
			box(kn, Vector3(0.04, 0.12, 0.8), Vector3(sx * 0.4, 0.06 + lv * 0.125, 0), brick if lv % 2 else brick2)
		for sz in [-1, 1]:
			box(kn, Vector3(0.84, 0.12, 0.04), Vector3(0, 0.06 + lv * 0.125, sz * 0.4), brick2 if lv % 2 else brick)
	box(kn, Vector3(0.8, 0.7, 0.8), Vector3(0, 0.37, 0), brick2)
	cyl(kn, 0.08, 0.4, 0.3, Vector3(0, 0.88, 0), brick, Vector3.ZERO, 4).rotation.y = PI / 4   # Kuppel
	box(kn, Vector3(0.2, 0.5, 0.2), Vector3(0.1, 1.15, -0.1), brick2)   # Schornstein
	box(kn, Vector3(0.3, 0.26, 0.02), Vector3(0, 0.22, 0.42), _mat(Color(0.1, 0.07, 0.05)))   # Feuerloch
	P.glow = box(kn, Vector3(0.24, 0.18, 0.02), Vector3(0, 0.2, 0.425), _mat(Color(1, 0.45, 0.1), 0.4))
	P.smoke = fx(kn, "smoke", Vector3(0.1, 1.42, -0.1))
	box(kn, Vector3(0.2, 0.15, 0.15), Vector3(0.55, 0.08, 0.25), _mat(DARK))   # Holzscheite
	# fertige Dachziegel (Biberschwanz) auf der Ofenbank
	P.tiles = []
	for k in 6:
		var tl := pivot(kn, Vector3(-0.2 + (k % 3) * 0.2, 0.75 + 0.0, 0.47 + (k / 3) * 0.0))
		box(tl, Vector3(0.16, 0.02, 0.26), Vector3(0, 0, 0), tile, Vector3(0.3, 0, 0))
		P.tiles.append(tl)
	box(kn, Vector3(0.7, 0.04, 0.12), Vector3(0, 0.72, 0.48), _mat(WOOD))

func _a_toepfer(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var heat := float(P.get("heat", 0.15))
	var dried := int(P.get("dried", 0))
	P.smoke.emitting = false
	P.mould_clay.visible = false
	P.lump.visible = true
	match s:
		"wedge":
			P.knead.position.y = 0.14 + absf(sin(t * 6.0)) * 0.02
			heat = maxf(0.15, heat - dt * 0.2)
		"mould":
			P.mould_clay.visible = f > 0.2
			P.mould_clay.scale = Vector3(1, maxf(0.1, ss(seg(f, 0.2, 0.6))), 1)
			P.strike.position.x = -0.28 + ss(seg(f, 0.6, 0.95)) * 0.56
			P.lump.scale = Vector3(1.3, 0.8, 1) * (1.0 - ss(f) * 0.6)
		"dry":
			dried = 15 if f > 0.5 else dried
		"fire":
			P.smoke.emitting = true
			heat = lerpf(0.3, 1.0, ss(seg(f, 0.0, 0.4)))
			dried = int(15 * (1.0 - ss(seg(f, 0.0, 0.3))))
		"take":
			heat = lerpf(1.0, 0.3, ss(f))
	P.heat = heat
	P.dried = dried
	glow(P.glow, heat, Color(1.0, 0.45, 0.1), Color(0.15, 0.1, 0.08))
	var n := 0
	for row in P.racks:
		for bk in row:
			bk.visible = n < dried
			n += 1
	for i in P.tiles.size():
		P.tiles[i].visible = (s == "take" and i < int(6 * (1.0 - ss(f)))) or (s == "fire" and f > 0.85 and i < 6)

# =====================================================================
# WEBEREI: Spinnrad, Webstuhl mit Schiffchen und Lade, Tuchrolle
# =====================================================================
func _b_weberei(r: Node3D, P: Dictionary) -> void:
	# Geräte-Baukasten: Trittwebstuhl (Lade + Schiffchen beweglich), Spinnrad (Rad, Spule, Wolle beweglich), Waschzuber als Deko
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var kw := 0.75 / hs
	var o := Vector3(1.85, 0.0, 0.3)
	tool(r, "webstuhl_w", o, 0.0, 0.75)
	P.beater = pivot(r, o + Vector3(0, 1.58, 0.15) * kw)
	box(P.beater, Vector3(0.92, 0.07, 0.06) * kw, Vector3(0, -0.7, 0.1) * kw, _mat(WOOD))
	for x in [-0.45, 0.45]:
		box(P.beater, Vector3(0.035, 0.7, 0.035) * kw, Vector3(x, -0.35, 0.05) * kw, _mat(DARK))
	P.shuttle = box(r, Vector3(0.2, 0.03, 0.05) * kw, o + Vector3(0, 0.945, 0.2) * kw, _mat(Color(0.55, 0.35, 0.18)))
	P.roll = cyl(r, 0.075 * kw, 0.075 * kw, 0.78 * kw, o + Vector3(0, 0.55, 0.45) * kw, _mat(Color(0.82, 0.75, 0.6)), Vector3(0, 0, PI / 2))
	P.o = o
	P.kw = kw
	var ks := 0.9 / hs
	var sp := Vector3(2.65, 0.0, 1.15)
	tool(r, "spinnrad_w", sp, 0.0, 0.9)
	P.swheel = pivot(r, sp + Vector3(-0.2, 0.78, 0) * ks)
	torus(P.swheel, 0.27 * ks, 0.3 * ks, Vector3.ZERO, _mat(WOOD), Vector3(PI / 2, 0, 0))
	for i in 5:
		box(P.swheel, Vector3(0.54 * ks, 0.014 * ks, 0.014 * ks), Vector3.ZERO, _mat(WOOD), Vector3(0, 0, i * PI / 5))
	cyl(P.swheel, 0.035 * ks, 0.035 * ks, 0.08 * ks, Vector3.ZERO, _mat(DARK), Vector3(PI / 2, 0, 0))
	P.yarn = cyl(r, 0.035 * ks, 0.035 * ks, 0.1 * ks, sp + Vector3(0.27, 0.72, 0) * ks, _mat(Color(0.88, 0.82, 0.68)), Vector3(0, 0, PI / 2))
	P.wool = ball(r, 0.09 * ks, sp + Vector3(0.45, 1.05, 0.12) * ks, _mat(Color(0.95, 0.93, 0.86)), Vector3(0.8, 1.4, 0.8))
	tool(r, "waschzuber", Vector3(1.55, 0, -0.45), 0.0, 0.55)

func _a_weberei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var o: Vector3 = P.o
	var kw: float = P.kw
	var beat := 0.0
	match s:
		"spin":
			P.swheel.rotation.z -= dt * 6.0
			var y := lerpf(0.4, 1.5, ss(f))
			P.yarn.scale = Vector3(y, 1, y)
			P.wool.scale = Vector3(0.8, 1.4, 0.8) * (1.0 - ss(f) * 0.7)
		"weave":
			var c := fmod(f * 8.0, 1.0)
			var dir := 1.0 if int(f * 8.0) % 2 == 0 else -1.0
			P.shuttle.position.x = o.x + dir * lerpf(-0.38, 0.38, ss(seg(c, 0.0, 0.5))) * kw
			beat = ss(seg(c, 0.55, 0.75)) * (1.0 - ss(seg(c, 0.8, 1.0)))
			var rr := lerpf(1.0, 1.3, f)
			P.roll.scale = Vector3(rr, 1, rr)
		"roll":
			P.roll.scale = Vector3(1.3, 1, 1.3)
		"fetch":
			P.wool.scale = Vector3(0.8, 1.4, 0.8)
			P.yarn.scale = Vector3(0.4, 1, 0.4)
			P.roll.scale = Vector3.ONE
	P.beater.rotation.x = -0.05 - beat * 0.22

# =====================================================================
# SCHNEIDER: am Zuschneidetisch zuschneiden, an der Nähbank nähen (Puppe = Deko)
# =====================================================================
func _b_schneider(r: Node3D, P: Dictionary) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var kt := 0.75 / hs
	var o := Vector3(1.85, 0.0, 0.75)
	tool(r, "zuschneidetisch_w", o, 0.0, 0.75)
	var blue := _mat(Color(0.28, 0.4, 0.62))
	P.cloth = box(r, Vector3(1.0, 0.008, 0.6) * kt, o + Vector3(-0.1, 0.855, 0) * kt, blue)
	P.piece = box(r, Vector3(0.45, 0.012, 0.55) * kt, o + Vector3(0.2, 0.858, 0) * kt, blue)
	P.scissors = pivot(r, o + Vector3(-0.4, 0.87, 0.1) * kt)
	P.blade_a = box(P.scissors, Vector3(0.2, 0.006, 0.02) * kt, Vector3(0.1, 0, 0) * kt, _mat(IRON, 0.0, 0.8, 0.3))
	P.blade_b = box(P.scissors, Vector3(0.2, 0.006, 0.02) * kt, Vector3(0.1, 0, 0) * kt, _mat(IRON, 0.0, 0.8, 0.3))
	P.o = o
	P.kt = kt
	var kn := 0.8 / hs
	var nb := Vector3(2.6, 0.0, 1.3)
	tool(r, "naehbank_w", nb, 0.0, 0.8)
	P.shirt = box(r, Vector3(0.45, 0.02, 0.3) * kn, nb + Vector3(0.12, 0.49, 0.02) * kn, blue)
	P.needle = cyl(r, 0.004, 0.004, 0.08, nb + Vector3(0.12, 0.56, 0.02) * kn, _mat(IRON, 0.0, 0.8, 0.3))
	P.thread = cyl(r, 0.004, 0.004, 0.16, nb + Vector3(0.12, 0.66, 0.02) * kn, _mat(Color(0.9, 0.85, 0.3)))
	P.nb = nb
	P.kn = kn
	tool(r, "schneiderpuppe", Vector3(2.75, 0, 0.15), 0.0, 0.8)

func _a_schneider(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var o: Vector3 = P.o
	var kt: float = P.kt
	var nb: Vector3 = P.nb
	var kn: float = P.kn
	var open := 0.0
	P.needle.visible = false
	P.thread.visible = false
	match s:
		"cut":
			P.cloth.visible = true
			P.shirt.visible = false
			open = absf(sin(t * 7.0)) * 0.5
			P.scissors.position.x = o.x + lerpf(-0.45, 0.3, f) * kt
			P.piece.visible = f > 0.3
		"sew":
			P.cloth.visible = false
			P.piece.visible = false
			P.shirt.visible = true
			P.shirt.scale = Vector3.ONE
			P.needle.visible = true
			P.thread.visible = true
			var k := sin(t * 8.0)
			P.needle.position = nb + Vector3(lerpf(-0.05, 0.3, f), 0.56 + k * 0.06, 0.02) * kn
			P.thread.position = P.needle.position + Vector3(0, 0.1 * kn, 0)
		"fold":
			P.shirt.visible = f < 0.85
			P.shirt.scale = Vector3(1.0 - ss(f) * 0.5, 1.0 + ss(f) * 2.0, 1.0 - ss(f) * 0.4)
		"fetch", "out", "":
			P.cloth.visible = s == "fetch" and f > 0.6
			P.piece.visible = false
			P.shirt.visible = false
	P.blade_a.rotation.y = open
	P.blade_b.rotation.y = -open

# =====================================================================
# SEILEREI: Flachs an der Hechelbank kämmen, am Seilerrad zum Seil drehen, Seil aufschießen
# =====================================================================
func _b_seilerei(r: Node3D, P: Dictionary) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var kr := 0.55 / hs
	var o := Vector3(1.68, 0.0, 0.2)
	tool(r, "seilerrad_w", o, 0.0, 0.55)
	P.wheel = pivot(r, o + Vector3(0, 1.0, 0) * kr)
	torus(P.wheel, 0.42 * kr, 0.46 * kr, Vector3.ZERO, _mat(WOOD), Vector3(PI / 2, 0, 0))
	for i in 4:
		box(P.wheel, Vector3(0.86 * kr, 0.025 * kr, 0.025 * kr), Vector3.ZERO, _mat(WOOD), Vector3(0, 0, i * PI / 4))
	cyl(P.wheel, 0.06 * kr, 0.06 * kr, 0.34 * kr, Vector3.ZERO, _mat(DARK), Vector3(PI / 2, 0, 0))
	box(P.wheel, Vector3(0.025, 0.25, 0.025) * kr, Vector3(0, -0.125, 0.19) * kr, _mat(IRON))
	cyl(P.wheel, 0.02 * kr, 0.02 * kr, 0.12 * kr, Vector3(0, -0.25, 0.26) * kr, _mat(WOOD), Vector3(PI / 2, 0, 0))
	var rope_m := _mat(Color(0.82, 0.72, 0.48))
	P.strands = []
	P.sz = []
	for i in 3:
		var z := (-0.09 + i * 0.09) * kr
		var st := cyl(r, 0.012 * kr, 0.012 * kr, 2.7 * kr, o + Vector3(1.95, 0.97 + i * 0.03, 0) * kr + Vector3(0, 0, z), rope_m, Vector3(0, 0, PI / 2))
		P.strands.append(st)
		P.sz.append(o.z + z)
	P.rope = cyl(r, 0.024 * kr, 0.024 * kr, 2.7 * kr, o + Vector3(1.95, 1.0, 0) * kr, _mat(Color(0.75, 0.66, 0.42)), Vector3(0, 0, PI / 2))
	var kh := 0.8 / hs
	var hb := Vector3(2.4, 0.0, 1.15)
	tool(r, "hechelbank_w", hb, 0.0, 0.8)
	P.flax = pivot(r, hb + Vector3(0.25, 0.83, 0) * kh)
	for i in 8:
		cyl(P.flax, 0.006, 0.006, 0.4 * kh, Vector3(0, randf_range(-0.01, 0.01), (-0.04 + i * 0.012) * kh), _mat(Color(0.88, 0.78, 0.5)), Vector3(0, 0, PI / 2 + randf_range(-0.06, 0.06)))
	P.hb = hb
	P.kh = kh
	P.straw = fx(r, "straw", hb + Vector3(-0.15, 0.9, 0) * kh)
	P.coils = []
	for i in 3:
		P.coils.append(torus(r, 0.05, 0.12, Vector3(1.8, 0.03 + i * 0.05, 1.35), _mat(Color(0.75, 0.66, 0.42))))
	P.n_coils = 1

func _a_seilerei(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var hb: Vector3 = P.hb
	var kh: float = P.kh
	var twist := 0.0
	var rope := 0.0
	var strands := false
	P.straw.emitting = false
	match s:
		"comb":
			P.flax.visible = true
			P.flax.position.x = hb.x + (0.05 + sin(t * 4.0) * 0.2) * kh
			P.straw.emitting = true
			strands = f > 0.8
		"twist":
			P.flax.visible = false
			twist = 4.0
			rope = ss(f)
			strands = true
		"coil":
			rope = 1.0 - ss(f)
			if f > 0.8 and not P.get("coiled", false):
				P.coiled = true
				P.n_coils = mini(3, int(P.n_coils) + 1)
		"fetch":
			P.coiled = false
			P.flax.visible = f > 0.5
			if int(P.n_coils) >= 3:
				P.n_coils = 1
	P.wheel.rotation.z += dt * twist
	var c: float = P.sz[1]
	for i in 3:
		var st: MeshInstance3D = P.strands[i]
		st.visible = strands and rope < 0.7
		st.position.z = lerpf(float(P.sz[i]), c, rope)
	P.rope.visible = rope >= 0.7 or (s == "coil" and rope > 0.05)
	P.rope.scale.y = maxf(0.05, rope if s == "coil" else 1.0)
	for i in 3:
		P.coils[i].visible = i < int(P.n_coils)

# =====================================================================
# BOGENBAUER: Stab an der Schnitzbank ziehen, Pfeile befiedern, Bogen am Tillerbrett prüfen
# =====================================================================
func _schnitzbank(r: Node3D, P: Dictionary, thick: float) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var kb := 0.75 / hs
	var o := Vector3(1.9, 0.0, 0.8)
	tool(r, "schnitzbank_w", o, 0.0, 0.75)
	P.shaft = cyl(r, thick * kb, thick * kb, 0.77 * kb, o + Vector3(0.375, 0.92, 0) * kb, _mat(Color(0.8, 0.62, 0.38)), Vector3(0, 0, PI / 2 + 0.18))
	P.knife = pivot(r, o + Vector3(0.3, 1.0, 0) * kb)
	box(P.knife, Vector3(0.24, 0.006, 0.03) * kb, Vector3.ZERO, _mat(IRON, 0.0, 0.8, 0.3))
	for x in [-0.12, 0.12]:
		box(P.knife, Vector3(0.022, 0.022, 0.1) * kb, Vector3(x, 0, 0.06) * kb, _mat(WOOD.darkened(0.2)))
	P.chips = fx(r, "chips", o + Vector3(0.3, 0.98, 0) * kb)
	P.o = o
	P.kb = kb

func _knife_at(P: Dictionary, xl: float) -> void:
	var o: Vector3 = P.o
	var kb: float = P.kb
	P.knife.position = o + Vector3(xl, 0.88 + xl * 0.187 + 0.06, 0) * kb

func _b_bogenbauer(r: Node3D, P: Dictionary) -> void:
	_schnitzbank(r, P, 0.022)
	var o: Vector3 = P.o
	var kb: float = P.kb
	P.feathers = []
	for i in 3:
		P.feathers.append(box(r, Vector3(0.1, 0.035, 0.004) * kb, o + Vector3(0.68, 1.0, 0) * kb, _mat(Color(0.95, 0.95, 0.95) if i else Color(0.85, 0.2, 0.15)), Vector3(i * TAU / 3.0, 0, 0.18)))
	tool(r, "tillerbrett", Vector3(2.75, 0, -0.1), -PI / 2, 0.8)

func _a_bogenbauer(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	P.chips.emitting = false
	P.shaft.visible = s in ["plane", "fletch"]
	P.knife.visible = s == "plane"
	for i in 3:
		P.feathers[i].visible = s == "fletch" and f > i * 0.3
	if s == "plane":
		_knife_at(P, 0.1 + fmod(t * 1.3, 1.0) * 0.55)
		P.chips.emitting = true
		var th := 1.0 + (1.0 - f) * 0.8
		P.shaft.scale = Vector3(th, 1, th)
	elif s == "fetch" or s == "":
		_knife_at(P, 0.2)

# =====================================================================
# WAFFENSCHNITZER: Brett am Hackklotz spalten, an der Schnitzbank zum Stock ziehen, glätten
# =====================================================================
func _b_waffenschnitzer(r: Node3D, P: Dictionary) -> void:
	# Hackklotz
	cyl(r, 0.22, 0.24, 0.4, Vector3(2.6, 0.2, 1.15), _mat(Color(0.5, 0.33, 0.2)))
	P.log = cyl(r, 0.09, 0.09, 0.45, Vector3(2.6, 0.62, 1.15), _mat(WOOD))
	P.half_a = cyl(r, 0.045, 0.06, 0.45, Vector3(2.55, 0.62, 1.15), _mat(WOOD.lightened(0.1)))
	P.half_b = cyl(r, 0.045, 0.06, 0.45, Vector3(2.65, 0.62, 1.15), _mat(WOOD.lightened(0.1)))
	_schnitzbank(r, P, 0.035)
	# Ständer mit fertigen Stöcken
	box(r, Vector3(0.5, 0.06, 0.12), Vector3(2.75, 0.9, 0.0), _mat(DARK))
	box(r, Vector3(0.5, 0.06, 0.12), Vector3(2.75, 0.1, 0.0), _mat(DARK))
	P.staffs = []
	for i in 4:
		P.staffs.append(cyl(r, 0.025, 0.03, 1.1, Vector3(2.58 + i * 0.11, 0.6, 0.06), _mat(Color(0.7, 0.5, 0.3)), Vector3(-0.12, 0, 0)))
	P.n_staffs = 1

func _a_waffenschnitzer(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	P.chips.emitting = false
	var split := 0.0
	P.shaft.visible = s in ["shave", "sand"]
	P.knife.visible = s in ["shave", "sand"]
	match s:
		"split":
			P.log.visible = f < 0.55
			split = ss(seg(f, 0.55, 0.9))
		"shave":
			P.log.visible = false
			split = 1.0
			_knife_at(P, 0.1 + fmod(t * 1.4, 1.0) * 0.55)
			P.chips.emitting = true
			var th := 1.0 + (1.0 - f) * 0.8
			P.shaft.scale = Vector3(th, 1, th)
		"sand":
			split = 1.0
			_knife_at(P, 0.375 + sin(t * 8.0) * 0.2)
			if f > 0.85 and not P.get("done", false):
				P.done = true
				P.n_staffs = mini(4, int(P.n_staffs) + 1)
		"fetch", "":
			P.log.visible = s == "fetch" and f > 0.5
			P.done = false
			if int(P.n_staffs) >= 4:
				P.n_staffs = 1
	P.half_a.visible = split > 0.0 and s != "fetch"
	P.half_b.visible = P.half_a.visible
	P.half_a.position = Vector3(2.6 - 0.05 - split * 0.1, 0.62 - split * 0.2, 1.15)
	P.half_b.position = Vector3(2.6 + 0.05 + split * 0.1, 0.62 - split * 0.2, 1.15)
	P.half_a.rotation.z = split * 1.45
	P.half_b.rotation.z = -split * 1.45
	for i in 4:
		P.staffs[i].visible = i < int(P.n_staffs)

# =====================================================================
# WAGNER: am Radbock Speichen einsetzen, Reifeneisen in der Esse glühen, Felge + Reifen aufziehen
# =====================================================================
func _b_wagner(r: Node3D, P: Dictionary) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var kr := 0.8 / hs
	var rb := Vector3(1.85, 0.0, 0.75)
	tool(r, "radbock_w", rb, PI / 2, 0.8)
	P.wheel = pivot(r, rb + Vector3(0, 0.5 * kr, 0))
	cyl(P.wheel, 0.09 * kr, 0.11 * kr, 0.22 * kr, Vector3.ZERO, _mat(WOOD.darkened(0.2)))
	P.spokes = []
	for i in 12:
		var a := i * TAU / 12.0
		P.spokes.append(box(P.wheel, Vector3(0.39 * kr, 0.036 * kr, 0.036 * kr), Vector3(cos(a), 0, sin(a)) * 0.285 * kr, _mat(WOOD), Vector3(0, -a, 0)))
	P.rim = torus(P.wheel, 0.46 * kr, 0.53 * kr, Vector3(0, 0.02 * kr, 0), _mat(WOOD.darkened(0.1)))
	P.tyre = torus(P.wheel, 0.525 * kr, 0.55 * kr, Vector3(0, 0.02 * kr, 0), _mat(IRON, 0.01))
	var ke := 0.8 / hs
	var es := Vector3(2.45, 0.0, -0.45)
	tool(r, "esse", es, 0.0, 0.8)
	P.coal = cyl(r, 0.15 * ke, 0.15 * ke, 0.03, es + Vector3(0.05 * ke, 0.83 * ke, 0.05 * ke), _mat(Color(0.9, 0.3, 0.05), 0.6))
	P.bar = box(r, Vector3(0.35, 0.03, 0.06), es + Vector3(0, 0.86 * ke, 0.08 * ke), _mat(IRON, 0.01))
	P.sparks = fx(r, "sparks", rb + Vector3(0, 0.55 * kr, 0))

func _a_wagner(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var fire := 0.35 + 0.08 * sin(t * 7.0)
	var spokes := 12.0
	var rim := 1.0
	var tyre := 1.0
	var hot := 0.0
	P.bar.visible = false
	P.sparks.emitting = false
	match s:
		"spokes":
			spokes = f * 12.0
			rim = 0.0
			tyre = 0.0
			P.sparks.emitting = false
		"heat":
			rim = 0.0
			tyre = 0.0
			P.bar.visible = true
			fire = 0.8 + 0.2 * sin(t * 6.0)
			glow(P.bar, ss(seg(f, 0.1, 1.0)))
		"rim":
			rim = ss(seg(f, 0.0, 0.4))
			tyre = ss(seg(f, 0.4, 0.75))
			hot = 1.0 - ss(seg(f, 0.6, 1.0))
			P.sparks.emitting = f > 0.4 and f < 0.75 and fmod(t * 1.8, 1.0) > 0.7
		"fetch", "":
			spokes = 0.0
			rim = 0.0
			tyre = 0.0
	for i in 12:
		P.spokes[i].visible = i < int(spokes)
	P.rim.visible = rim > 0.02
	P.rim.scale = Vector3.ONE * lerpf(1.3, 1.0, rim)
	P.tyre.visible = tyre > 0.02
	P.tyre.position.y = lerpf(0.3, 0.0, tyre)
	glow(P.tyre, hot)
	glow(P.coal, clampf(fire, 0.2, 1.2) / 1.2, Color(1.0, 0.35, 0.05), Color(0.12, 0.1, 0.1))

# =====================================================================
# BERGWERKE (Eisen, Kohle, Gold): Bergmann fährt ein, Hunt rollt voll heraus, Erz an der Scheidebank zerschlagen
# =====================================================================
const ORE_COL := {"eisenmine": Color(0.45, 0.28, 0.2), "kohlemine": Color(0.12, 0.11, 0.11), "goldmine": Color(0.62, 0.5, 0.22)}

func _mine_build(r: Node3D, P: Dictionary, cx: float, zin: float, zout: float, sb: Vector3, sb_ry: float) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var oc: Color = ORE_COL.get(String(P.get("type", "eisenmine")), ORE_COL.eisenmine)
	var om := _mat(oc)
	var om2 := _mat(oc.darkened(0.25))
	P.cart = tool(r, "huntwagen_w", Vector3(cx, 0, zout), PI / 2, 1.5)
	P.ore = pivot(P.cart, Vector3.ZERO)
	box(P.ore, Vector3(0.82, 0.2, 0.5), Vector3(0, 0.62, 0), om)
	for i in 12:
		box(P.ore, Vector3(0.12, 0.08, 0.1), Vector3(randf_range(-0.35, 0.35), 0.74 + randf() * 0.05, randf_range(-0.2, 0.2)), om if i % 2 else om2, Vector3(randf(), randf() * 3, randf()))
	P.zin = zin
	P.zout = zout
	tool(r, "scheidebank_w", sb, sb_ry, 1.0)
	var piv := pivot(r, sb, Vector3(0, sb_ry, 0))
	piv.scale = Vector3.ONE / hs
	P.chunks = pivot(piv, Vector3.ZERO)
	for i in 6:
		box(P.chunks, Vector3(0.09, 0.06, 0.08), Vector3(-0.3 + randf_range(-0.12, 0.12), 0.95, randf_range(-0.15, 0.15)), om if i % 2 else om2, Vector3(0, randf() * 3, 0))
	P.hammer = pivot(piv, Vector3(-0.1, 0.95, 0.1))
	cyl(P.hammer, 0.018, 0.018, 0.32, Vector3(0.16, 0, 0), _mat(WOOD), Vector3(0, 0, PI / 2))
	box(P.hammer, Vector3(0.06, 0.07, 0.12), Vector3.ZERO, _mat(IRON, 0.0, 0.6, 0.4))
	P.dust = fx(r, "chips", sb + Vector3(0, 0.6, 0))

func _b_eisenmine(r: Node3D, P: Dictionary) -> void:
	_mine_build(r, P, 0.49, 0.55, 1.6, Vector3(-0.45, 0, 1.6), PI / 2)

func _b_goldmine(r: Node3D, P: Dictionary) -> void:
	_mine_build(r, P, -0.27, 0.6, 1.3, Vector3(1.0, 0, 1.9), 0.0)

func _a_eisenmine(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var zin: float = P.zin
	var zout: float = P.zout
	var z := zout
	var full := false
	var shown := true
	var chunks := false
	var hit := 0.0
	P.dust.emitting = false
	match s:
		"fetch":
			z = lerpf(zout, zin, ss(f))   # leerer Hunt rollt zurück zum Schacht
			shown = f < 0.95
		"dig":
			shown = f > 0.8
			full = true
			z = lerpf(zin, zout, ss(seg(f, 0.8, 1.0)))
		"unload":
			full = f < 0.6
			chunks = f > 0.4
		"sort":
			chunks = f < 0.9
			hit = absf(sin(t * 5.5))
			P.dust.emitting = hit > 0.85
	P.cart.visible = shown
	P.cart.position.z = z
	P.ore.visible = full
	P.chunks.visible = chunks
	P.chunks.scale = Vector3.ONE * (1.0 - (ss(f) * 0.5 if s == "sort" else 0.0))
	P.hammer.rotation.z = hit * 0.9

func _a_goldmine(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	_a_eisenmine(b, P, s, f, dt, t, working)

# =====================================================================
# STEINBRUCH: Keile in die Felswand treiben, Block mit dem Dreibock heben
# =====================================================================
func _b_steinmine(r: Node3D, P: Dictionary) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.85 / hs
	var c := Vector3(1.35, 0, -0.35)
	tool(r, "dreibock_w", c, 0.0, 0.85)
	var stone := _mat(Color(0.6, 0.56, 0.5))
	P.block = box(r, Vector3(0.6, 0.42, 0.4) * k, c + Vector3(0, 0.21 * k, 0), stone)
	P.tong = pivot(r, c + Vector3(0, 0.63 * k, 0))
	for sx in [-1, 1]:
		box(P.tong, Vector3(0.02, 0.4, 0.02) * k, Vector3(sx * 0.16, -0.2, 0) * k, _mat(IRON), Vector3(0, 0, sx * 0.7))
	P.c = c
	P.k = k
	P.wedges = []
	for i in 3:
		P.wedges.append(box(r, Vector3(0.04, 0.12, 0.04), Vector3(0.45 + i * 0.15, 0.32, -0.86), _mat(IRON, 0.0, 0.6, 0.4)))
	P.crack = box(r, Vector3(0.5, 0.015, 0.02), Vector3(0.6, 0.27, -0.85), _mat(Color(0.15, 0.14, 0.13)))
	P.dust = fx(r, "chips", Vector3(0.6, 0.3, -0.8))

func _a_steinmine(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var c: Vector3 = P.c
	var k: float = P.k
	var drive := 0.0
	var lift := 0.0
	var block := false
	P.dust.emitting = false
	match s:
		"wedge":
			drive = ss(f)
			P.dust.emitting = fmod(t * 1.8, 1.0) > 0.75
			block = f > 0.75
		"lift":
			block = f < 0.92
			lift = ss(seg(f, 0.1, 0.8))
	for i in 3:
		P.wedges[i].visible = s == "wedge"
		P.wedges[i].position.y = 0.34 - drive * 0.06
	P.crack.visible = s == "wedge" and f > 0.4
	P.block.visible = block
	P.block.position.y = c.y + (0.21 + lift * 0.6) * k
	P.tong.visible = s == "lift"
	P.tong.position.y = P.block.position.y + 0.42 * k

# =====================================================================
# STEINMETZ: nur Geräte am Haus (Steinmetzbank, Quaderstapel) – behauen wird in settlers.gd
# =====================================================================
func _b_steinmetz(r: Node3D, P: Dictionary) -> void:
	var hs: float = maxf(0.001, r.get_parent().scale.x)
	var k := 0.8 / hs
	tool(r, "steinbank_w", Vector3(2.1, 0, 0.8), 0.0, 0.8)
	P.block = box(r, Vector3(0.7, 0.4, 0.45) * k, Vector3(2.1, 0.84 * k, 0.8), _mat(Color(0.6, 0.56, 0.5)))
	P.block.visible = false
	P.dust = fx(r, "chips", Vector3(2.1, 1.0 * k, 0.8))
	tool(r, "quaderstapel", Vector3(2.55, 0, -0.25), 0.0, 0.55)

func _a_steinmetz(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	pass

# =====================================================================
# ROHSTOFFBETRIEBE: nur Hof-Geräte – der kurze Arbeitsschritt dort steht in settlers._yard_steps (YARD)
# =====================================================================
func _b_holzfaeller(r: Node3D, P: Dictionary) -> void:
	tool(r, "saegebock", Vector3(2.2, 0, 0.75), 0.0, 0.8)
	tool(r, "hackklotz", Vector3(2.6, 0, -0.2), 0.0, 0.8)

func _b_foerster(r: Node3D, P: Dictionary) -> void:
	pass   # Pflanzgarten entfernt (Kingman, 03.12.) – der Förster holt die Setzlinge an der Haustür

func _b_fischer(r: Node3D, P: Dictionary) -> void:
	tool(r, "netzgestell", Vector3(2.2, 0, 0.2), 0.0, 0.8)

func _b_bauernhof(r: Node3D, P: Dictionary) -> void:
	tool(r, "garbenhocke", Vector3(2.3, 0, 0.6), 0.0, 0.8)

func _b_rutengaenger(r: Node3D, P: Dictionary) -> void:
	tool(r, "kartentisch", Vector3(2.2, 0, 0.6), 0.0, 0.8)

# =====================================================================
# IMKER: Beute öffnen, Waben schleudern, Honig abfüllen, Kerzen ziehen
# =====================================================================
func _b_imker(r: Node3D, P: Dictionary) -> void:
	# drei bunte Magazin-Beuten auf Füßen (gelb, hellblau, rot) mit Satteldach, Zargen und Flugbrett;
	# die mittlere wird geöffnet, die Wabe herausgehoben und in der Honigschleuder geschleudert
	var cols := [Color(0.93, 0.8, 0.25), Color(0.55, 0.72, 0.8), Color(0.82, 0.25, 0.2)]
	var roofs := [Color(0.95, 0.85, 0.35), Color(0.25, 0.5, 0.75), Color(0.75, 0.2, 0.18)]
	_bee_emblem(r, Vector3(0.66, 1.98, 0.92))
	P.hives = []
	for i in 3:
		var hv := pivot(r, Vector3(0.15 + i * 0.85, 0.0, 2.8), Vector3(0, (i - 1) * 0.12, 0))
		var m := _mat(cols[i])
		var dk := _mat(Color(cols[i]).darkened(0.25))
		for q in [[-0.2, -0.17], [0.2, -0.17], [-0.2, 0.17], [0.2, 0.17]]:
			box(hv, Vector3(0.05, 0.3, 0.05), Vector3(q[0], 0.15, q[1]), dk)
		box(hv, Vector3(0.5, 0.04, 0.44), Vector3(0, 0.31, 0), dk)                   # Boden
		box(hv, Vector3(0.36, 0.025, 0.14), Vector3(0, 0.3, -0.29), dk, Vector3(-0.35, 0, 0))   # Flugbrett
		box(hv, Vector3(0.46, 0.24, 0.4), Vector3(0, 0.45, 0), m)                    # Brutraum
		box(hv, Vector3(0.2, 0.025, 0.01), Vector3(0, 0.35, -0.205), _mat(Color(0.08, 0.06, 0.05)))   # Flugloch
		box(hv, Vector3(0.48, 0.02, 0.42), Vector3(0, 0.575, 0), dk)                 # Zargenkante
		box(hv, Vector3(0.46, 0.22, 0.4), Vector3(0, 0.695, 0), m)                   # Honigraum
		var lid := pivot(hv, Vector3(0, 0.81, 0.2))
		var rm := _mat(roofs[i])
		box(lid, Vector3(0.52, 0.03, 0.46), Vector3(0, 0.0, -0.2), dk)
		for sx in [-1, 1]:
			box(lid, Vector3(0.3, 0.025, 0.5), Vector3(sx * 0.12, 0.07, -0.2), rm, Vector3(0, 0, -sx * 0.5))
		box(lid, Vector3(0.03, 0.08, 0.44), Vector3(0, 0.1, -0.2), rm)
		P.hives.append({"lid": lid})
	P.lid = P.hives[1].lid
	P.bees = fx(r, "bees", Vector3(1.0, 0.6, 2.4))
	P.bees.visible = false
	# kleine Bienen: gestreifter Hinterleib, Brust, Kopf, durchsichtige Flügel – fliegen Schleifen über den Beuten
	var yel := _mat(Color(0.95, 0.72, 0.12))
	var blk := _mat(Color(0.1, 0.08, 0.06))
	var fur := _mat(Color(0.55, 0.4, 0.2))
	var wing := StandardMaterial3D.new()
	wing.albedo_color = Color(0.9, 0.95, 1.0, 0.45)
	wing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing.cull_mode = BaseMaterial3D.CULL_DISABLED
	P.beelist = []
	for i in 16:
		var bee := pivot(r, Vector3(0.15 + (i % 3) * 0.85, 1.2, 2.8))
		bee.scale = Vector3.ONE * 1.4
		ball(bee, 0.016, Vector3(0, 0, -0.018), yel, Vector3(0.9, 0.9, 1.3))
		ball(bee, 0.0165, Vector3(0, 0, -0.022), blk, Vector3(0.95, 0.95, 0.35))
		ball(bee, 0.0165, Vector3(0, 0, -0.034), blk, Vector3(0.9, 0.9, 0.3))
		ball(bee, 0.008, Vector3(0, 0, -0.046), blk)   # Stachelende
		ball(bee, 0.012, Vector3(0, 0.002, 0.004), fur)   # Brust
		ball(bee, 0.009, Vector3(0, 0, 0.02), blk)   # Kopf
		var ws: Array = []
		for sx in [-1, 1]:
			var w := pivot(bee, Vector3(sx * 0.008, 0.01, 0.002))
			var wm := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.014; sm.height = 0.028; sm.radial_segments = 6; sm.rings = 3
			wm.mesh = sm
			wm.material_override = wing
			wm.position = Vector3(sx * 0.014, 0, -0.004)
			wm.scale = Vector3(1.0, 0.1, 0.55)
			w.add_child(wm)
			ws.append(w)
		P.beelist.append({"n": bee, "w": ws, "h": i % 3, "ph": i * 1.7, "r": 0.25 + (i % 4) * 0.08, "sp": 1.3 + (i % 5) * 0.25})
	P.frame = pivot(r, Vector3(1.0, 0.7, 2.8))
	box(P.frame, Vector3(0.38, 0.22, 0.02), Vector3(0, 0, 0), _mat(Color(0.95, 0.72, 0.2), 0.3, 0.1, 0.3))
	box(P.frame, Vector3(0.44, 0.03, 0.03), Vector3(0, 0.12, 0), _mat(WOOD))
	# Rauchgerät (Smoker) auf dem Fass neben den Beuten
	cyl(r, 0.12, 0.12, 0.3, Vector3(-0.55, 0.15, 2.4), _mat(Color(0.5, 0.36, 0.2)))
	P.smoker = pivot(r, Vector3(-0.55, 0.3, 2.4))
	cyl(P.smoker, 0.05, 0.05, 0.16, Vector3(0, 0.08, 0), _mat(Color(0.62, 0.62, 0.64), 0.0, 0.7, 0.4))
	cyl(P.smoker, 0.015, 0.04, 0.06, Vector3(0, 0.19, 0), _mat(Color(0.62, 0.62, 0.64), 0.0, 0.7, 0.4))
	# Honigschleuder
	cyl(r, 0.22, 0.22, 0.55, Vector3(2.4, 0.42, 1.0), _mat(Color(0.75, 0.75, 0.78), 0.0, 0.7, 0.35), Vector3.ZERO, 16)
	for a in [0.0, 2.1, 4.2]:
		box(r, Vector3(0.04, 0.2, 0.04), Vector3(2.4 + cos(a) * 0.16, 0.1, 1.0 + sin(a) * 0.16), _mat(DARK))
	P.crank = pivot(r, Vector3(2.4, 0.74, 1.0))
	box(P.crank, Vector3(0.36, 0.03, 0.03), Vector3(0.12, 0, 0), _mat(IRON))
	cyl(P.crank, 0.02, 0.02, 0.12, Vector3(0.3, 0.06, 0), _mat(WOOD))
	P.tap = cyl(r, 0.012, 0.012, 0.18, Vector3(2.4, 0.18, 1.25), _mat(Color(0.95, 0.65, 0.1), 0.5))
	P.jar = pivot(r, Vector3(2.4, 0.0, 1.32))
	cyl(P.jar, 0.08, 0.08, 0.16, Vector3(0, 0.08, 0), _mat(Color(0.85, 0.85, 0.8)))
	P.honey = cyl(P.jar, 0.075, 0.075, 0.14, Vector3(0, 0.07, 0), _mat(Color(0.95, 0.65, 0.1), 0.2, 0.0, 0.2))

func _a_imker(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	P.bees.emitting = false
	var busy := 1.6 if s in ["open", "smoke"] else 1.0
	for e in P.get("beelist", []):
		var hx: float = 0.15 + int(e.h) * 0.85
		var a: float = t * float(e.sp) * busy + float(e.ph)
		var pos := Vector3(hx + cos(a) * float(e.r), 0.75 + 0.25 * sin(a * 1.7 + float(e.ph)) + 0.1 * float(e.h), 2.8 + sin(a) * float(e.r) * 0.8)
		var nd: Node3D = e.n
		var d := pos - nd.position
		nd.position = pos
		if d.length() > 0.0001:
			nd.rotation.y = atan2(d.x, d.z)
		var fl := sin(t * 60.0 + float(e.ph)) * 0.9
		e.w[0].rotation.z = fl
		e.w[1].rotation.z = -fl
	var lid := 0.0
	var frame := 0.0
	var spin := 0.0
	var jar := float(P.get("jarv", 0.0))
	P.tap.visible = false
	P.smoker.rotation.x = 0.0
	match s:
		"smoke":
			P.smoker.rotation.x = sin(t * 8.0) * 0.25
		"open":
			lid = ss(seg(f, 0.0, 0.25)) * (1.0 - ss(seg(f, 0.85, 1.0)))
			frame = ss(seg(f, 0.25, 0.6)) * (1.0 - ss(seg(f, 0.7, 0.85)))
			jar = 0.0
		"extract":
			spin = 8.0
		"jar":
			P.tap.visible = f < 0.85
			jar = ss(f)
		"out":
			jar = 1.0 - ss(f)
	P.jarv = jar
	var hc := int(b.get("hive_cur", 1))
	for k in P.hives.size():
		P.hives[k].lid.rotation.x = lid * 1.3 if k == hc else 0.0
	P.frame.position.x = 0.15 + hc * 0.85
	P.frame.position.y = 0.7 + frame * 0.55
	P.frame.visible = frame > 0.02
	P.crank.rotation.y += dt * spin
	P.honey.scale = Vector3(1, maxf(0.02, jar), 1)
	P.honey.position.y = 0.07 * maxf(0.02, jar)

# =====================================================================
# WINZER: Rebzeilen pflegen, Trauben reifen sichtbar, Lese in die Kiepe
# =====================================================================
const VINE_ROWS := [Vector3(2.6, -0.25, -0.5), Vector3(3.4, 0.2, -1.5), Vector3(2.2, -0.1, -1.9), Vector3(3.0, 0.15, -2.9)]   # x, Drehung, z
func _b_winzer(r: Node3D, P: Dictionary) -> void:
	# 4 kurze Rebzeilen rechts hinten im Hang: jede Zeile mit schrägen Endpfählen, Draht und 3 knorrigen
	# Rebstöcken; jeder Stock steht auf seiner eigenen Geländehöhe. Trauben reifen von grün zu dunkelblau.
	var post_m := _mat(Color(0.52, 0.42, 0.3))
	var wire_m := _mat(Color(0.55, 0.55, 0.55), 0.0, 0.6, 0.4)
	var bark := _mat(Color(0.33, 0.24, 0.17))
	var leaf_ms := [_mat(Color(0.28, 0.5, 0.18)), _mat(Color(0.36, 0.58, 0.2)), _mat(Color(0.45, 0.62, 0.22)), _mat(Color(0.72, 0.66, 0.25))]
	_wine_emblem(r)
	P.grape_m = _mat(Color(0.5, 0.68, 0.3), 0.0, 0.0, 0.45)
	P.rows = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for ri in 4:
		var rw: Vector3 = VINE_ROWS[ri]
		var row := pivot(r, Vector3(rw.x, 0, rw.z), Vector3(0, rw.y, 0))
		var clusters: Array = []
		var gm: StandardMaterial3D = P.grape_m.duplicate()   # jede Zeile reift für sich
		P.grape_ms = P.get("grape_ms", [])
		P.grape_ms.append(gm)
		for k in 5:   # Endpfähle (2) + 3 Rebstöcke, jedes Teil einzeln auf die Hanghöhe
			var x := -0.62 + k * 0.31
			var part := pivot(row, Vector3(x, 0, 0))
			part.set_meta("snap", true)
			if k == 0 or k == 4:
				cyl(part, 0.03, 0.04, 1.15, Vector3(0, 0.55, 0), post_m, Vector3(0, 0, -0.2 * (1 if k == 0 else -1)), 6)
				continue
			cyl(part, 0.018, 0.022, 0.95, Vector3(0.07, 0.47, -0.04), post_m, Vector3.ZERO, 5)   # Stützpfahl
			cyl(part, 0.03, 0.042, 0.32, Vector3(0, 0.16, 0), bark, Vector3(0, 0, rng.randf_range(-0.15, 0.15)), 7)
			cyl(part, 0.025, 0.03, 0.24, Vector3(0.01, 0.42, 0), bark, Vector3(0, 0, rng.randf_range(-0.15, 0.15)), 7)
			for y in [0.52, 0.82]:
				cyl(part, 0.005, 0.005, 0.31, Vector3(0, y, 0), wire_m, Vector3(0, 0, PI / 2), 4)   # Drahtstück bis zum Nachbarn
			for sx in [-1, 1]:
				cyl(part, 0.01, 0.016, 0.16, Vector3(sx * 0.08, 0.53, 0), bark, Vector3(0, 0, sx * 1.4), 5)
			for j in 9:
				var lp := Vector3(rng.randf_range(-0.17, 0.17), rng.randf_range(0.5, 0.95), rng.randf_range(-0.1, 0.1))
				var lm: Material = leaf_ms[3] if rng.randf() < 0.12 else leaf_ms[rng.randi() % 3]
				ball(part, rng.randf_range(0.07, 0.095), lp, lm, Vector3(1.0, 0.85, 0.28)).rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5))
			for c in 2:
				var cl := pivot(part, Vector3((c - 0.5) * 0.16, 0.48, 0.09))
				for row2 in 5:
					var w := 3 - row2 / 2
					for jj in w:
						var a := jj * TAU / w + row2 * 0.6
						ball(cl, 0.022, Vector3(cos(a) * 0.02 * (w - 1), -0.04 - row2 * 0.031, sin(a) * 0.02 * (w - 1)), gm)
				clusters.append(cl)
		P.rows.append(clusters)
	# Bütte zum Sammeln an der Hausecke
	P.basket = pivot(r, Vector3(2.9, 0.0, 0.75))
	P.basket.set_meta("snap", true)
	cyl(P.basket, 0.2, 0.16, 0.36, Vector3(0, 0.18, 0), _mat(Color(0.55, 0.38, 0.22)))
	torus(P.basket, 0.19, 0.215, Vector3(0, 0.3, 0), _mat(Color(0.3, 0.3, 0.32)))
	torus(P.basket, 0.17, 0.19, Vector3(0, 0.08, 0), _mat(Color(0.3, 0.3, 0.32)))
	P.fill = ball(P.basket, 0.17, Vector3(0, 0.33, 0), _mat(Color(0.24, 0.22, 0.42), 0.0, 0.0, 0.45), Vector3(1, 0.4, 1))

func _a_winzer(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	# alle 4 Zeilen wachsen gemeinsam (klein und grün → groß und dunkelblau, VINE_RIPEN Sekunden); sind alle reif,
	# liest der Winzer Zeile für Zeile (Reife prüfen, Rebe für Rebe lesen, Bütte zum Abholplatz); gelesene Zeilen bleiben leer
	var u := int(b.get("unit_cur", 0))
	var done: Array = b.get("units_done", [])
	var ripe := crop_growth(b)
	var fill := 0.0
	var pick_u := -1
	if s.begins_with("pick"):
		pick_u = int(f * 6.0)
		fill = f * 0.5
	elif s == "put":
		pick_u = 6
		fill = 0.5 * (1.0 - ss(f))
	for ri in 4:
		P.grape_ms[ri].albedo_color = Color(0.5, 0.68, 0.3).lerp(Color(0.22, 0.2, 0.4), clampf((ripe - 0.45) / 0.5, 0.0, 1.0))
		var cls: Array = P.rows[ri]
		for i in cls.size():
			var cl: Node3D = cls[i]
			cl.visible = ripe > 0.04 and not (ri in done) and not (ri == u and pick_u >= 0 and i < pick_u)
			cl.scale = Vector3.ONE * lerpf(0.3, 1.0, ripe)
			cl.rotation.z = sin(t * 1.2 + i + ri) * 0.04
	P.fill.visible = fill > 0.02
	P.fill.scale = Vector3(1, 0.4, 1) * maxf(0.05, fill)

# =====================================================================
# HOPFENBAUER: Ranken klettern an den Stangen hoch, Dolden werden geerntet
# =====================================================================
# Hopfengarten wie in der Hallertau, nur klein: 2 Gerüste aus je 2 Masten mit Querseil oben;
# von jeder Pflanze führt ein Steigdraht schräg hinauf zum Seil, die Rebe windet sich daran hoch
const HOP_TRELLIS := [[Vector3(-2.40, 0, -1.30), Vector3(-2.40, 0, 0.90)], [Vector3(-3.40, 0, -1.00), Vector3(-3.40, 0, 1.20)], [Vector3(2.60, 0, -0.70), Vector3(2.60, 0, 1.50)], [Vector3(3.60, 0, -0.90), Vector3(3.60, 0, 1.30)]]
const HOP_PLANTS := [[0, Vector3(-2.10, 0, -0.57)], [0, Vector3(-2.10, 0, 0.17)], [1, Vector3(-3.10, 0, -0.27)], [1, Vector3(-3.10, 0, 0.47)], [2, Vector3(2.90, 0, 0.03)], [2, Vector3(2.90, 0, 0.77)], [3, Vector3(3.90, 0, -0.17)], [3, Vector3(3.90, 0, 0.57)]]
const HOP_H := 2.5
static func hop_cone(par: Node3D, pos: Vector3, m: Material, m2: Material, sc := 1.0) -> Node3D:
	# Hopfendolde: zapfenförmig aus überlappenden, hellgrünen Deckblättern
	var c := Node3D.new()
	c.position = pos
	c.scale = Vector3.ONE * sc
	par.add_child(c)
	for k in 5:
		var y := -k * 0.022
		var r := 0.03 - k * 0.004
		for j in 4:
			var a := j * TAU / 4.0 + k * 0.8
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 6; sm.rings = 3
			mi.mesh = sm
			mi.material_override = m if (j + k) % 2 else m2
			mi.position = Vector3(cos(a) * r * 0.45, y, sin(a) * r * 0.45)
			mi.scale = Vector3(1.0, 0.75, 0.55)
			mi.rotation = Vector3(0.5, -a, 0)
			c.add_child(mi)
	return c

func _b_hopfenbauer(r: Node3D, P: Dictionary) -> void:
	var pole_m := _mat(Color(0.42, 0.3, 0.18))
	var rope_m := _mat(Color(0.62, 0.55, 0.4))
	var wire_m := _mat(Color(0.7, 0.68, 0.6))
	var leaf_m := _mat(Color(0.2, 0.42, 0.14))
	var leaf2_m := _mat(Color(0.27, 0.5, 0.18))
	var stem_m := _mat(Color(0.3, 0.42, 0.18))
	var cone_m := _mat(Color(0.62, 0.78, 0.36))
	var cone2_m := _mat(Color(0.52, 0.7, 0.3))
	var trellis: Array = []
	for t in HOP_TRELLIS.size():
		var a: Vector3 = HOP_TRELLIS[t][0]
		var b: Vector3 = HOP_TRELLIS[t][1]
		var tr := pivot(r, (a + b) * 0.5)
		tr.set_meta("snap", true)
		var half := (b - a) * 0.5
		for e in [-1, 1]:
			var pp: Vector3 = half * float(e)
			cyl(tr, 0.035, 0.05, HOP_H + 0.15, pp + Vector3(0, (HOP_H + 0.15) * 0.5, 0), pole_m, Vector3(-e * 0.04, 0, 0), 7)   # Mast, leicht nach außen
			# Abspannseil schräg zum Boden mit Pflock
			var anc: Vector3 = pp * 1.45
			var mid: Vector3 = (pp + Vector3(0, HOP_H, 0) + anc) * 0.5
			var v: Vector3 = pp + Vector3(0, HOP_H, 0) - anc
			cyl(tr, 0.006, 0.006, v.length(), mid, rope_m, Vector3(atan2(v.z, v.y), 0, -atan2(v.x, v.y)), 4)
			cyl(tr, 0.02, 0.025, 0.12, anc + Vector3(0, 0.03, 0), pole_m, Vector3.ZERO, 5)
		cyl(tr, 0.008, 0.008, (b - a).length(), Vector3(0, HOP_H - 0.05, 0), rope_m, Vector3(PI / 2, 0, 0), 4)   # Querseil
		trellis.append(tr)
	_hop_emblem(r, Vector3(0.56, 2.0, 1.02), cone_m, cone2_m, leaf_m, leaf2_m)
	P.bines = []
	for i in HOP_PLANTS.size():
		var t: int = HOP_PLANTS[i][0]
		var tr: Node3D = trellis[t]
		var base: Vector3 = HOP_PLANTS[i][1] - tr.position
		base.y = 0.0
		var top := Vector3(float(HOP_TRELLIS[t][0].x) - tr.position.x, HOP_H - 0.05, base.z)
		var v: Vector3 = top - base
		cyl(tr, 0.004, 0.004, v.length(), (base + top) * 0.5, wire_m, Vector3(atan2(v.z, v.y), 0, -atan2(v.x, v.y)), 3)   # Steigdraht
		ball(tr, 0.12, base, _mat(Color(0.38, 0.27, 0.17)), Vector3(1.2, 0.35, 1.0))   # Erdhügel (Bifang)
		# Rebe: Abschnitte entlang des Drahts, im Uhrzeigersinn gewunden, mit Blättern und Dolden
		var parts: Array = []
		var n := 18
		for k in n:
			var u := (k + 0.5) / n
			var a := -u * TAU * 4.0
			var off := Vector3(cos(a), 0, sin(a)) * 0.025
			var q := base + v * u + off
			var seg := pivot(tr, q)
			cyl(seg, 0.011, 0.011, v.length() / n * 1.15, Vector3.ZERO, stem_m, Vector3(atan2(v.z, v.y) + sin(a) * 0.3, 0, -atan2(v.x, v.y) + cos(a) * 0.3), 4)
			for side in [0.0, PI]:   # gegenständige, dreilappige Blätter
				var la: float = a + 1.5 + side
				var lp := Vector3(cos(la), 0, sin(la)) * 0.1
				for lj in 3:
					ball(seg, 0.06, lp + Vector3(0, 0.01 * lj, 0) + Vector3(cos(la + lj - 1.0), 0.0, sin(la + lj - 1.0)) * 0.04, leaf_m if lj != 1 else leaf2_m, Vector3(1.0, 0.25, 0.75)).rotation = Vector3(0.4, -la, 0.25)
			if k > 3:
				for cj in (2 if k % 2 else 1):   # Dolden hängen in Büscheln an Seitentrieben
					hop_cone(seg, Vector3(cos(a - 1.2 + cj * 2.0), -0.03 - cj * 0.03, sin(a - 1.2 + cj * 2.0)) * 0.09, cone_m, cone2_m, 1.25)
			parts.append(seg)
		P.bines.append(parts)

# Berufsschild-Grundform: runde Holzscheibe mit dunklem Rahmen und heller Fläche (Motiv davor ab z ≈ 0.03)
func _sign_disc(r: Node3D, pos: Vector3) -> Node3D:
	var em := pivot(r, pos)
	em.scale = Vector3.ONE * 0.8
	cyl(em, 0.26, 0.26, 0.04, Vector3.ZERO, _mat(Color(0.36, 0.22, 0.12)), Vector3(PI / 2, 0, 0), 20)   # Rahmen
	cyl(em, 0.22, 0.22, 0.02, Vector3(0, 0, 0.022), _mat(Color(0.86, 0.78, 0.58)), Vector3(PI / 2, 0, 0), 20)   # helle Fläche
	return em

# Flachs-Schild: goldenes Flachsbündel mit Schnur, davor eine große blaue Flachsblüte
func _flax_emblem(r: Node3D, pos: Vector3) -> void:
	var em := _sign_disc(r, pos)
	var gold := _mat(Color(0.88, 0.72, 0.32))
	var gold2 := _mat(Color(0.74, 0.57, 0.22))
	var tie := Vector3(0, -0.1, 0.035)
	for k in 11:   # Stängel: unten gebündelt, nach oben weit aufgefächert, unten kurz gespreizt
		var u := (k - 5) / 5.0
		var m: Material = gold if k % 2 else gold2
		var up := Vector3(u * 0.15, 0.27, 0.0)
		var top := tie + up
		var v := up
		cyl(em, 0.011, 0.011, v.length(), tie + v * 0.5 + Vector3(0, 0, abs(u) * 0.003), m, Vector3(0, 0, -atan2(v.x, v.y)), 5).scale = Vector3(1, 1, 0.6)
		ball(em, 0.022, top, gold2 if k % 2 else gold, Vector3(1, 1.2, 0.6))   # Samenkapsel
		var dn := Vector3(u * 0.05, -0.09, 0.0)
		cyl(em, 0.011, 0.011, dn.length(), tie + dn * 0.5, m, Vector3(0, 0, -atan2(dn.x, dn.y)), 5).scale = Vector3(1, 1, 0.6)
	cyl(em, 0.045, 0.045, 0.035, tie + Vector3(0, 0, 0.008), _mat(Color(0.48, 0.28, 0.13)), Vector3.ZERO, 12).scale = Vector3(1.15, 1, 0.5)   # Schnur
	var blue := _mat(Color(0.28, 0.45, 0.95))
	var blue2 := _mat(Color(0.4, 0.58, 1.0))
	var fc := Vector3(0, 0.04, 0.075)
	for j in 5:   # fünf Blütenblätter
		var a := j * TAU / 5.0 + PI / 2
		ball(em, 0.065, fc + Vector3(cos(a), sin(a), 0) * 0.062, blue if j % 2 else blue2, Vector3(0.75, 1.0, 0.22)).rotation = Vector3(0, 0, a - PI / 2)
	ball(em, 0.028, fc + Vector3(0, 0, 0.012), _mat(Color(0.98, 0.84, 0.3)), Vector3(1, 1, 0.5))   # gelbe Mitte

# Winzer-Schild: schmiedeeiserner Ausleger an der vorderen Hausecke (Obergeschoss), daran hängt die Holzscheibe
# mit einer dunkelblauen Traube, Weinblatt und Ranke – von vorn gut zu sehen
func _wine_emblem(r: Node3D) -> void:
	var iron := _mat(Color(0.13, 0.12, 0.12), 0.0, 0.6, 0.5)
	var y := 1.78
	var z := 1.04
	cyl(r, 0.014, 0.014, 0.5, Vector3(1.42, y, z), iron, Vector3(0, 0, PI / 2), 6)   # Ausleger
	var br := Vector3(1.5, y, z) - Vector3(1.19, y - 0.3, z)
	cyl(r, 0.01, 0.01, br.length(), Vector3(1.19, y - 0.3, z) + br * 0.5, iron, Vector3(0, 0, -atan2(br.x, br.y)), 5)   # Strebe
	box(r, Vector3(0.03, 0.12, 0.05), Vector3(1.18, y - 0.02, z), iron)   # Wandhalter
	box(r, Vector3(0.03, 0.08, 0.05), Vector3(1.18, y - 0.3, z), iron)
	ball(r, 0.025, Vector3(1.68, y, z), iron)   # Zierkugel am Ende
	for cx in [1.34, 1.56]:
		cyl(r, 0.005, 0.005, 0.08, Vector3(cx, y - 0.045, z), iron, Vector3.ZERO, 4)   # Kettchen
	var em := _sign_disc(r, Vector3(1.45, y - 0.29, z - 0.025))
	var leaf := _mat(Color(0.25, 0.5, 0.18))
	var leaf2 := _mat(Color(0.33, 0.58, 0.2))
	var stem := _mat(Color(0.42, 0.28, 0.14))
	cyl(em, 0.012, 0.012, 0.1, Vector3(0.0, 0.15, 0.035), stem, Vector3(0, 0, -0.3), 5)   # Stiel
	for lj in 5:   # Weinblatt oben links, fünflappig
		var la := -0.3 + (lj - 2) * 0.55
		ball(em, 0.05, Vector3(-0.07, 0.12, 0.034) + Vector3(sin(la), cos(la), 0) * 0.04, leaf if lj % 2 else leaf2, Vector3(0.6, 1.0, 0.2)).rotation = Vector3(0, 0, -la)
	for k in 4:   # Ranke oben rechts
		var a := k * 1.3
		ball(em, 0.009, Vector3(0.07 + cos(a) * 0.025 * (1.0 - k * 0.15), 0.14 + sin(a) * 0.025 * (1.0 - k * 0.15), 0.035), leaf2)
	var g1 := _mat(Color(0.3, 0.13, 0.38))
	var g2 := _mat(Color(0.4, 0.2, 0.5))
	var rows := [4, 3, 4, 3, 2, 1]
	for ri in rows.size():
		var n: int = rows[ri]
		for j in n:
			var x := (j - (n - 1) * 0.5) * 0.052
			ball(em, 0.03, Vector3(x, 0.08 - ri * 0.047, 0.05 + (ri % 2) * 0.004), g1 if (j + ri) % 2 else g2, Vector3(1, 1, 0.7))   # Beeren

# Imker-Schild: geflochtener Bienenkorb (Strohringe) mit Flugloch auf einem Brettchen, zwei Bienen fliegen herum
func _bee_emblem(r: Node3D, pos: Vector3) -> void:
	var em := _sign_disc(r, pos)
	var straw := _mat(Color(0.86, 0.66, 0.28))
	var straw2 := _mat(Color(0.74, 0.54, 0.2))
	box(em, Vector3(0.3, 0.025, 0.04), Vector3(0, -0.13, 0.04), _mat(Color(0.42, 0.26, 0.13)))   # Brettchen
	var rings := 6
	for k in rings:   # Strohwülste, nach oben enger – ergibt die Kuppel
		var u := float(k) / (rings - 1)
		var rad := 0.13 * sqrt(1.0 - u * u * 0.82)
		var y := -0.1 + u * 0.17
		var t := torus(em, rad - 0.022, rad + 0.006, Vector3(0, y, 0.05), straw if k % 2 else straw2)
		t.scale = Vector3(1, 1.4, 0.35)
	ball(em, 0.04, Vector3(0, 0.085, 0.05), straw, Vector3(1, 0.7, 0.35))   # Kappe oben
	ball(em, 0.028, Vector3(0, -0.085, 0.07), _mat(Color(0.12, 0.08, 0.05)), Vector3(1.2, 0.8, 0.3))   # Flugloch
	var yel := _mat(Color(0.98, 0.78, 0.15))
	var blk := _mat(Color(0.1, 0.08, 0.06))
	var wing := _mat(Color(0.92, 0.96, 1.0))
	for bp in [[Vector3(0.12, 0.12, 0.08), 0.5], [Vector3(-0.14, 0.04, 0.08), -0.4]]:   # zwei Bienen
		var bee := pivot(em, bp[0], Vector3(0, 0, bp[1]))
		ball(bee, 0.022, Vector3.ZERO, yel, Vector3(1.5, 1, 0.6))
		for sx in [-0.012, 0.012]:
			box(bee, Vector3(0.007, 0.042, 0.03), Vector3(sx, 0, 0.002), blk)   # Streifen
		ball(bee, 0.013, Vector3(0.035, 0, 0), blk)   # Kopf
		ball(bee, 0.018, Vector3(-0.004, 0.024, 0.012), wing, Vector3(1.3, 0.8, 0.3))   # Flügel

# Hausschild am Obergeschoss: runde Holzscheibe mit großer Hopfendolde und zwei Blättern
func _hop_emblem(r: Node3D, pos: Vector3, cm: Material, cm2: Material, lm: Material, lm2: Material) -> void:
	var em := _sign_disc(r, pos)
	var dark := _mat(Color(0.16, 0.36, 0.12))
	cyl(em, 0.012, 0.012, 0.1, Vector3(0, 0.17, 0.035), _mat(Color(0.3, 0.42, 0.18)), Vector3.ZERO, 5)   # Stiel
	for e in [-1, 1]:   # zwei große dreilappige Blätter hinter der Dolde
		var lc := Vector3(e * 0.1, 0.1, 0.034)
		for lj in 3:
			var la: float = e * (0.75 + (lj - 1) * 0.7)
			ball(em, 0.065, lc + Vector3(sin(la), cos(la), 0) * 0.045, dark if lj == 1 else lm, Vector3(0.5, 1.0, 0.18)).rotation = Vector3(0, 0, -la)
	# Dolde: länglicher Zapfen aus spitzen, dachziegelartig überlappenden Deckblättern (Spitzen nach unten)
	ball(em, 0.1, Vector3(0, -0.02, 0.04), cm2, Vector3(0.7, 1.3, 0.25))   # Kern
	var rows := 6
	for k in rows:
		var u := float(k) / (rows - 1)
		var y := 0.1 - u * 0.24
		var w := 0.066 * sin(PI * (0.24 + u * 0.68))
		var cnt := 3 if k % 2 == 0 else 2
		if k == rows - 1: cnt = 1
		for j in cnt:
			var x := 0.0 if cnt == 1 else lerpf(-w, w, float(j) / (cnt - 1)) * (0.62 if cnt == 2 else 1.0)
			var sz := 0.042 - u * 0.01
			var br := cyl(em, sz, 0.0, sz * 1.9, Vector3(x, y, 0.075 - k * 0.003), cm if (j + k) % 2 else cm2, Vector3(0, 0, -x * 2.5), 8)   # spitzes Deckblatt
			br.scale = Vector3(1.0, 1.0, 0.3)
			ball(em, sz * 0.75, Vector3(x, y + sz * 0.75, 0.074 - k * 0.003), cm if (j + k) % 2 else cm2, Vector3(1.0, 0.45, 0.3))   # runde Oberkante

func _a_hopfenbauer(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	# Pflanzrunde (alle 8 setzen) → alles wächst gemeinsam die Stangen hoch → Gerüst für Gerüst ernten
	# (Rebe für Rebe herunterreißen, Stummel bleibt, Dolden bündeln, zum Abholplatz) → neu pflanzen
	var np: int = HOP_PLANTS.size()
	var st: Array = []   # 0 leer · 1 gepflanzt · 2 gewachsen · 3 geerntet (Stummel)
	st.resize(np)
	var g := crop_growth(b)
	var ph := String(b.get("crop", "plant"))
	var done: Array = b.get("units_done", [])
	var u := int(b.get("unit_cur", 0))
	var cutting := -1
	for i in np:
		if ph == "plant":
			st[i] = 0   # vor dem Pflanzen nur der Erdhaufen
			if s.begins_with("sow"):
				var k := int(s.substr(3))
				st[i] = 1 if i < k or (i == k and f > 0.4) else 0
		elif ph == "grow":
			st[i] = 2 if g > 0.03 else 1
		else:
			st[i] = 2
			if s.begins_with("pull"):
				var k := int(s.substr(4))
				st[i] = 3 if i < k else 2
				if i == k:
					cutting = k
			elif s == "bundle":
				st[i] = 3
	var gr: Array = [g, g, g, g] if ph == "grow" else [1.0, 1.0, 1.0, 1.0]
	for i in np:
		var parts: Array = P.bines[i]
		var n := parts.size()
		var show := 0
		match int(st[i]):
			1: show = 2
			2: show = maxi(2, int(ceil(float(gr[i / 2]) * n)))
			3: show = 0   # geerntet: ganze Rebe weg, nur der Erdhaufen bleibt (Kingman)
		if i == cutting:
			show = int(lerpf(n, 0, ss(f)))
		for k in n:
			parts[k].visible = k < show
			parts[k].rotation.y = sin(t * 0.8 + i + k * 0.2) * 0.03

# =====================================================================
# FLACHSBAUER: Beet einsäen, Flachs wächst und blüht blau, raufen, bündeln
# =====================================================================
const FLAX_BEDS := [Vector3(-2.90, 0.30, 0.30), Vector3(2.30, -0.20, 3.05), Vector3(3.05, 0.20, 0.85), Vector3(3.05, -0.15, -1.25)]   # x, Drehung, z – locker ums Haus verteilt
func _b_flachsbauer(r: Node3D, P: Dictionary) -> void:
	# 4 kleine Flachsbeete: werden nacheinander eingesät, wachsen grün, blühen blau, reifen goldgelb
	# mit Samenkapseln und werden Beet für Beet gerauft. Das Bündel trägt der Bauer vor die Tür.
	P.stem_m = _mat(Color(0.3, 0.55, 0.18))
	P.flower_m = _mat(Color(0.25, 0.38, 0.95))
	P.caps_m = _mat(Color(0.5, 0.68, 0.3))
	P.seed_m = _mat(Color(0.26, 0.42, 0.14))
	_flax_emblem(r, Vector3(0.56, 1.66, 1.02))
	P.beds = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for bi in 4:
		var fb: Vector3 = FLAX_BEDS[bi]
		var c := Vector3(fb.x, 0, fb.z)
		var bp := pivot(r, c, Vector3(0, fb.y, 0))   # Beet leicht schräg, unregelmäßig
		bp.set_meta("snap", true)
		var sw := rng.randf_range(1.3, 1.55)
		var sd := rng.randf_range(1.0, 1.2)
		# kleiner Acker: Erdkörper etwas über dem Rasen, Ackerfurchen (Dämme) quer, Erdklumpen am Rand
		box(bp, Vector3(sw, 0.24, sd), Vector3(0, -0.02, 0), _mat(Color(0.3, 0.21, 0.13), 0.0, 0.0, 1.0))
		var nr := 5
		for k in nr:
			var z := -sd * 0.4 + k * sd * 0.8 / (nr - 1)
			cyl(bp, 0.07, 0.07, sw * 0.9, Vector3(0, 0.1, z), _mat(Color(0.35, 0.25, 0.15), 0.0, 0.0, 1.0), Vector3(0, 0, PI / 2), 8).scale = Vector3(0.5, 1, 1.4)
		for k in 12:
			var e := Vector3(rng.randf_range(-sw, sw) * 0.5, 0.11, (1 if k % 2 else -1) * sd * 0.5)
			if k % 3 == 0:
				e = Vector3((1 if k % 2 else -1) * sw * 0.5, 0.11, rng.randf_range(-sd, sd) * 0.5)
			ball(bp, rng.randf_range(0.03, 0.05), e, _mat(Color(0.27, 0.19, 0.12), 0.0, 0.0, 1.0), Vector3(1.2, 0.6, 1.0))
		var bed := {"stalks": [], "flowers": [], "caps": [], "seeds": [], "stem_m": P.stem_m.duplicate(), "caps_m": P.caps_m.duplicate()}
		for i in 38:
			# auf den Dämmen, aber nicht schnurgerade
			var lp := Vector3(rng.randf_range(-sw * 0.44, sw * 0.44), 0.14, -sd * 0.4 + (i % 5) * sd * 0.2 + rng.randf_range(-0.05, 0.05))
			var sp := pivot(bp, lp, Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)))
			var h := rng.randf_range(0.5, 0.78)
			cyl(sp, 0.008, 0.011, h, Vector3(0, h * 0.5, 0), bed.stem_m, Vector3.ZERO, 5)
			cyl(sp, 0.005, 0.006, 0.16, Vector3(0.03, h * 0.78, 0), bed.stem_m, Vector3(0, 0, -0.5), 4)
			bed.flowers.append(ball(sp, 0.045, Vector3(0, h + 0.01, 0), P.flower_m, Vector3(1, 0.3, 1)))
			bed.caps.append([ball(sp, 0.022, Vector3(0.05, h * 0.78 + 0.07, 0), bed.caps_m), ball(sp, 0.02, Vector3(0, h + 0.015, 0), bed.caps_m)])
			bed.stalks.append(sp)
			bed.seeds.append(ball(bp, 0.018, lp + Vector3(0, 0.01, 0), P.seed_m, Vector3(1, 0.6, 1)))   # Keimling
		P.beds.append(bed)

func _a_flachsbauer(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	# Säen (alle 4 Beete) → alles wächst gemeinsam, blüht blau, reift goldgelb → Beet für Beet raufen und bündeln → neu säen
	var st: Array = [0, 0, 0, 0]   # 0 leer · 1 eingesät · 2 wächst/reif · 3 gerauft
	var gs: Array = [0.0, 0.0, 0.0, 0.0]
	var sts: Array = [0.0, 0.0, 0.0, 0.0]
	var cg := crop_growth(b)
	var ph := String(b.get("crop", "plant"))
	var done: Array = b.get("units_done", [])
	var u := int(b.get("unit_cur", 0))
	var pulling := -1
	for bi in 4:
		if ph == "plant":
			if s.begins_with("sow"):
				var k := int(s.substr(3))
				st[bi] = 1 if bi < k or (bi == k and f > 0.4) else 0
		elif ph == "grow":
			st[bi] = 2 if cg > 0.04 else 1
			gs[bi] = lerpf(0.04, 1.0, ss(minf(1.0, cg / 0.55)))
			sts[bi] = clampf((cg - 0.45) / 0.25, 0.0, 1.0) + clampf((cg - 0.75) / 0.25, 0.0, 1.0)
		else:
			st[bi] = 3 if bi in done else 2
			gs[bi] = 1.0
			sts[bi] = 2.0
			if bi == u:
				if s.begins_with("pull"):
					pulling = bi
				elif s == "bundle":
					st[bi] = 3
	for bi in 4:
		var g: float = gs[bi]
		var stage: float = sts[bi]
		var k2 := clampf(stage - 1.0, 0.0, 1.0)
		var bed: Dictionary = P.beds[bi]
		bed.stem_m.albedo_color = Color(0.3, 0.55, 0.18).lerp(Color(0.78, 0.64, 0.32), k2)
		bed.caps_m.albedo_color = Color(0.5, 0.68, 0.3).lerp(Color(0.72, 0.6, 0.4), k2)
		var bloom := clampf(stage, 0.0, 1.0) * (1.0 - k2)
		var n: int = bed.stalks.size()
		var gone := int(f * n) if bi == pulling else (n if st[bi] == 3 else 0)
		for i in n:
			var sp: Node3D = bed.stalks[i]
			sp.visible = st[bi] == 2 and i >= gone and g > 0.03
			sp.scale = Vector3(1, maxf(0.03, g), 1)
			sp.rotation.z = sin(t * 1.5 + i * 0.7 + bi) * 0.06 * g
			bed.seeds[i].visible = st[bi] == 1 or (st[bi] == 2 and g <= 0.03)
			bed.flowers[i].visible = bloom > 0.1 and (i % 3 != 0 or bloom > 0.6)
			bed.flowers[i].scale = Vector3(1, 0.3, 1) * maxf(0.01, bloom) / Vector3(1, maxf(0.03, g), 1)
			for c in bed.caps[i]:
				c.visible = stage > 0.8
				c.scale = Vector3.ONE / Vector3(1, maxf(0.03, g), 1)

# =====================================================================
# LEHMGRUBE: graben, Lehm treten, Ziegelrohlinge streichen
# =====================================================================
func _b_lehmgrube(r: Node3D, P: Dictionary) -> void:
	# Lehmgrube: ausgehobene Grube mit Abbruchkanten, nassem Grund und Pfütze, Leiterbrett hinein;
	# daneben der Aushubhaufen mit Steinen und Spaten, eine Schubkarre aus Holz und ein Knettrog unter dem Dach
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var clay := _mat(Color(0.66, 0.4, 0.25), 0.0, 0.0, 0.95)
	var clay_d := _mat(Color(0.5, 0.29, 0.18), 0.0, 0.0, 0.95)
	var wet := _mat(Color(0.36, 0.22, 0.14), 0.0, 0.0, 0.35)
	var earth := _mat(Color(0.42, 0.3, 0.19), 0.0, 0.0, 1.0)
	var stone := _mat(STONE)
	var pit := pivot(r, Vector3(1.45, 0, 1.6))
	pit.set_meta("snap", true)
	cyl(pit, 0.68, 0.7, 0.02, Vector3(0, 0.005, 0), wet, Vector3.ZERO, 20)   # Grubenboden (dunkel, nass)
	ball(pit, 0.22, Vector3(-0.15, 0.012, 0.1), _mat(Color(0.42, 0.36, 0.28), 0.0, 0.0, 0.05), Vector3(1.4, 0.02, 1.0))   # Pfütze
	for k in 22:   # Abbruchkante rundum: unregelmäßige Erdbrocken, innen helle Lehmschichten
		var a := k * TAU / 22.0 + rng.randf_range(-0.08, 0.08)
		var rr := rng.randf_range(0.68, 0.8)
		ball(pit, rng.randf_range(0.16, 0.24), Vector3(cos(a) * rr, 0.06, sin(a) * rr), earth if k % 3 else clay_d, Vector3(1.2, rng.randf_range(0.5, 0.8), 0.9)).rotation.y = -a
		box(pit, Vector3(0.22, 0.05, 0.03), Vector3(cos(a) * 0.62, 0.04 + (k % 2) * 0.05, sin(a) * 0.62), clay, Vector3(0, -a + PI / 2, 0))
	P.dug = []
	for k in 5:   # frisch abgestochene Lehmstücke im Grund
		P.dug.append(box(pit, Vector3(0.14, 0.08, 0.1), Vector3(rng.randf_range(-0.35, 0.35), 0.04, rng.randf_range(-0.35, 0.3)), clay, Vector3(0, rng.randf() * PI, 0.1)))
	box(pit, Vector3(0.26, 0.03, 0.75), Vector3(0.45, 0.12, -0.35), _mat(WOOD), Vector3(-0.3, -0.6, 0))   # Laufbrett in die Grube
	# Aushubhaufen
	P.heap = pivot(r, Vector3(-0.95, 0, 1.55))
	P.heap.set_meta("snap", true)
	for k in 26:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 0.5
		var h := (0.5 - rr) * 0.75
		ball(P.heap, rng.randf_range(0.13, 0.2), Vector3(cos(a) * rr, h, sin(a) * rr), earth if k % 4 else clay_d, Vector3(1.2, 0.7, 1.0))
	for k in 6:
		var a := rng.randf() * TAU
		ball(P.heap, rng.randf_range(0.04, 0.07), Vector3(cos(a) * 0.45, 0.06, sin(a) * 0.45), stone, Vector3(1.2, 0.8, 1))
	var spade := pivot(P.heap, Vector3(0.1, 0.3, 0.0), Vector3(0.2, 0, -0.3))
	cyl(spade, 0.018, 0.02, 0.8, Vector3(0, 0.35, 0), _mat(WOOD), Vector3.ZERO, 6)
	box(spade, Vector3(0.16, 0.2, 0.015), Vector3(0, -0.12, 0), _mat(IRON, 0.0, 0.6, 0.4))
	box(spade, Vector3(0.14, 0.03, 0.03), Vector3(0, 0.76, 0), _mat(WOOD))
	# Schubkarre: Kasten aus Brettern mit Eisenbeschlägen, Speichenrad, Holmen und Stützbeinen
	var wb := pivot(r, Vector3(2.55, 0, 0.55), Vector3(0, -0.4, 0))
	wb.set_meta("snap", true)
	var bw := _mat(Color(0.55, 0.38, 0.22))
	var bw2 := _mat(Color(0.46, 0.31, 0.18))
	box(wb, Vector3(0.5, 0.03, 0.44), Vector3(0, 0.32, 0), bw2)   # Boden
	for sx in [-1, 1]:
		box(wb, Vector3(0.6, 0.2, 0.03), Vector3(0.0, 0.42, sx * 0.24), bw, Vector3(sx * 0.25, 0, 0))   # Seitenwände, ausgestellt
		box(wb, Vector3(0.6, 0.02, 0.035), Vector3(0.0, 0.52, sx * 0.265), _mat(IRON, 0.0, 0.6, 0.4), Vector3(sx * 0.25, 0, 0))   # Beschlag
		cyl(wb, 0.02, 0.025, 1.15, Vector3(-0.2, 0.32, sx * 0.17), bw2, Vector3(0, 0, PI / 2 - 0.12), 6)   # Holm
		box(wb, Vector3(0.04, 0.3, 0.04), Vector3(-0.2, 0.15, sx * 0.17), bw2)   # Stützbein
	box(wb, Vector3(0.03, 0.22, 0.48), Vector3(-0.27, 0.43, 0), bw, Vector3(0, 0, -0.3))   # Rückwand
	box(wb, Vector3(0.03, 0.18, 0.4), Vector3(0.28, 0.41, 0), bw, Vector3(0, 0, 0.4))   # Vorderwand
	var wheel := pivot(wb, Vector3(0.42, 0.17, 0))
	torus(wheel, 0.14, 0.17, Vector3.ZERO, _mat(DARK), Vector3(PI / 2, 0, 0))
	torus(wheel, 0.165, 0.178, Vector3.ZERO, _mat(IRON, 0.0, 0.6, 0.4), Vector3(PI / 2, 0, 0))
	cyl(wheel, 0.035, 0.035, 0.08, Vector3.ZERO, _mat(DARK), Vector3(PI / 2, 0, 0))
	for k in 6:
		box(wheel, Vector3(0.02, 0.28, 0.02), Vector3.ZERO, bw2, Vector3(0, 0, k * PI / 6))
	P.barrow_fill = ball(wb, 0.24, Vector3(0, 0.42, 0), clay, Vector3(1.1, 0.35, 0.85))
	# Knettrog unter dem Vordach, mit Lehmballen-Ablage
	box(r, Vector3(0.8, 0.24, 0.5), Vector3(1.25, 0.12, -0.6), _mat(WOOD))
	box(r, Vector3(0.7, 0.03, 0.4), Vector3(1.25, 0.2, -0.6), _mat(DARK))
	P.mud = box(r, Vector3(0.66, 0.04, 0.36), Vector3(1.25, 0.24, -0.6), clay_d)
	P.block = box(r, Vector3(0.2, 0.14, 0.16), Vector3(1.05, 0.3, -0.6), clay)
	P.water = cyl(r, 0.12, 0.1, 0.24, Vector3(1.85, 0.12, -0.6), _mat(Color(0.4, 0.28, 0.16)))   # Wassereimer
	cyl(r, 0.11, 0.11, 0.01, Vector3(1.85, 0.235, -0.6), _mat(Color(0.3, 0.5, 0.65), 0.0, 0.0, 0.1))

func _a_lehmgrube(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	var fill := float(P.get("fill", 0.0))
	var mud := float(P.get("mudv", 0.2))
	P.block.visible = false
	match s:
		"dig", "dig2":
			fill = 0.0
			for i in P.dug.size():
				P.dug[i].visible = i < int((f + (1.0 if s == "dig2" else 0.0)) * 2.5) + 1
		"load":
			fill = ss(f)
			for d in P.dug:
				d.visible = false
		"knead":
			fill = 1.0 - ss(seg(f, 0.0, 0.25))
			mud = lerpf(0.3, 1.0, ss(f))
			P.mud.position.y = 0.24 + absf(sin(t * 5.0)) * 0.015
		"form":
			fill = 0.0
			mud = 1.0 - ss(f) * 0.7
			P.block.visible = f < 0.75
	P.fill = fill
	P.mudv = mud
	P.barrow_fill.visible = fill > 0.03
	P.barrow_fill.scale = Vector3(1.1, 0.35, 0.85) * maxf(0.1, fill)
	P.mud.scale = Vector3(1, maxf(0.2, mud * 2.0), 1)

# =====================================================================
# SÄGEWERK (Kingmans Vorlage): Windrad treibt über den Riemen die Kreissäge,
# Stamm vom Gestell → auf den Tisch → durchs Blatt → zwei Bretter → auf den Stapel
# Das Modell selbst baut scripts/sawmill.gd, hier werden nur die Teile bewegt.
# =====================================================================
func _b_saegewerk(r: Node3D, P: Dictionary) -> void:
	var m: Node3D = r.get_parent()
	for k in ["Saege/Blatt", "Saege/Scheibe2", "Saege/Stamm", "Saege/Bretter", "Saege/Wagen", "Windrad/Rotor", "Windrad/Scheibe", "Riemen", "Gestell/Staemme", "Stapel", "Mehl"]:
		P[k] = m.get_node_or_null(k)
	P.ok = P["Saege/Blatt"] != null
	if not P.ok:
		return
	P.chips = fx(r, "chips", Vector3(-1.75, 0.85, 0.25))
	P.chips.amount = 26
	P.dust = fx(r, "flour", Vector3(-1.75, 0.65, 0.5))
	P.dust.amount = 10
	P.spd = 0.0
	P.stack_n = 4
	P.heap = 0.6

func _a_saegewerk(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	if not P.get("ok", false):
		return
	# Windrad und Antrieb: beim Arbeiten schnell, sonst langsam austrudelnd
	var want := 1.0 if working else 0.15
	P.spd = lerpf(float(P.spd), want, minf(1.0, dt * 0.8))
	var w: float = float(P.spd) * (1.0 + 0.15 * sin(t * 0.7))
	P["Windrad/Rotor"].rotation.z -= dt * w * 3.2
	P["Windrad/Scheibe"].rotation.z -= dt * w * 6.0
	P["Saege/Scheibe2"].rotation.x -= dt * w * 6.0
	P["Saege/Blatt"].rotation.x -= dt * w * 22.0
	# Riemen-Markierungen wandern umlaufend
	var belt: Node3D = P["Riemen"]
	var a := Vector3(-1.05, 0.62, -1.23)
	var bb := Vector3(-1.17, 0.62, 0.1)
	var ph: float = fmod(t * w * 0.9, 1.0)
	for i in 6:
		var mk: Node3D = belt.get_node_or_null("Mark%d" % i)
		if mk == null:
			continue
		var u := fmod(ph + i / 6.0, 1.0)
		if u < 0.5:
			mk.position = a.lerp(bb, u * 2.0) + Vector3(0, 0.16, 0)
		else:
			mk.position = bb.lerp(a, (u - 0.5) * 2.0) + Vector3(0, -0.16, 0)
	var log: Node3D = P["Saege/Stamm"]
	var pl: Node3D = P["Saege/Bretter"]
	P.chips.emitting = false
	P.dust.emitting = false
	var on_table := 0.0   # 0 = kein Stamm, 1 = ganzer Stamm vorn
	var cut := 0.0        # wie weit der Stamm durchs Blatt ist
	match s:
		"load":
			on_table = ss(seg(f, 0.4, 1.0))
		"saw":
			on_table = 1.0
			cut = ss(f)
			P.chips.emitting = cut > 0.05 and cut < 0.97
			P.dust.emitting = P.chips.emitting
			P.heap = minf(1.15, float(P.heap) + dt * 0.012)
		"unload":
			cut = 1.0
			on_table = 1.0 - ss(seg(f, 0.5, 1.0))
		"stack":
			if f > 0.85 and not P.get("stacked", false):
				P.stacked = true
				P.stack_n = 4 if int(P.stack_n) >= 10 else int(P.stack_n) + 2
		"sweep":
			P.heap = lerpf(float(P.heap), 0.55, minf(1.0, dt * 1.5))
		"take", "", "out":
			P.stacked = false
	# Stamm vorn wird kürzer, hinter dem Blatt entstehen die Bretter
	var zc := lerpf(1.05, -0.5, cut)
	var lf := clampf(zc + 0.5, 0.0, 1.0)
	log.visible = on_table > 0.02 and lf > 0.02
	log.scale = Vector3(1, 1, maxf(0.02, lf))
	log.position = Vector3(0, 0.88, lf / 2.0 + maxf(0.0, zc - 0.5) * 1.0 + (1.0 - on_table) * 0.6)
	var wg = P.get("Saege/Wagen")
	if wg:
		# Wagen fährt mit dem Stamm zum Blatt und danach langsam wieder zurück
		var wz: float = log.position.z if log.visible else lerpf((wg as Node3D).position.z, 1.0, minf(1.0, dt * 1.2))
		(wg as Node3D).position.z = clampf(wz, -0.6, 1.0)
	var lp := 1.0 - lf
	pl.visible = lp > 0.02 and s == "saw"   # beim Abladen nimmt der Säger beide Bretter auf die Schulter
	pl.scale = Vector3(1, 1, maxf(0.02, lp))
	pl.position = Vector3(0, 0.79 + (1.0 - on_table) * 0.3, -lp / 2.0)
	# Stammgestell zeigt den Vorrat (Eingang des Sägewerks)
	var have: int = int(b["in"].get("stamm", 0)) + (1 if s == "take" and f < 0.5 else 0)
	var logs: Node3D = P["Gestell/Staemme"]
	for i in logs.get_child_count():
		logs.get_child(i).visible = i < have
	var st: Node3D = P["Stapel"]
	for i in 10:
		var n: Node3D = st.get_node_or_null("B%d" % i)
		if n:
			n.visible = i < mini(10, int(b.get("out", {}).get("bretter", 0)))
	var nb: int = mini(10, int(b.get("out", {}).get("bretter", 0)))
	for l in range(1, 5):
		for x in 2:
			var ln: Node3D = st.get_node_or_null("L%d_%d" % [l, x])
			if ln:
				ln.visible = nb > l * 2
	(P["Mehl"] as Node3D).scale = Vector3.ONE * float(P.heap)

# =====================================================================
# MÜHLE (Kingmans Vorlage): Garben → Trichter → Mühlsteine (Zahnrad, Flügel) → Rutsche → Säcke-Stapel
# Modell: scripts/mill.gd
# =====================================================================
func _b_muehle(r: Node3D, P: Dictionary) -> void:
	var m: Node3D = r.get_parent()
	for k in ["Fluegel", "Zahnrad", "Ritzel", "Mahlwerk/Laeufer", "Mahlwerk/Laeufer2", "Mahlwerk/MehlFleck", "Trichter/Korn", "Garben", "Sack", "Saecke"]:
		P[k] = m.get_node_or_null(k)
	P.ok = P["Fluegel"] != null
	if not P.ok:
		return
	P.dust = fx(r, "flour", Vector3(0.6, 0.95, 0.75))
	P.dust.amount = 24
	P.dust2 = fx(r, "flour", Vector3(2.75, 0.4, 1.75))
	P.dust2.amount = 8
	P.spd = 0.0
	P.n = 3
	P.grain = 0.2

func _a_muehle(b: Dictionary, P: Dictionary, s: String, f: float, dt: float, t: float, working: bool) -> void:
	if not P.get("ok", false):
		return
	var want := 1.0 if working else 0.12
	P.spd = lerpf(float(P.spd), want, minf(1.0, dt * 0.7))
	var w: float = float(P.spd)
	P["Fluegel"].rotation.x -= dt * w * 1.7
	P["Zahnrad"].rotation.z -= dt * w * 1.1
	P["Ritzel"].rotation.z += dt * w * 2.0
	var grind := 1.0 if s == "grind" else 0.35
	P["Mahlwerk/Laeufer"].rotation.y += dt * w * 3.0 * grind
	P["Mahlwerk/Laeufer2"].rotation.y -= dt * w * 4.0 * grind
	P.dust.emitting = s == "grind" and f > 0.1
	P.dust2.emitting = false
	var sack: Node3D = P["Sack"]
	var a := Vector3(1.45, 1.13, 0.45)
	var bb := Vector3(2.75, 0.4, 1.75)
	sack.visible = false
	match s:
		"pour":
			P.grain = lerpf(0.2, 1.0, ss(seg(f, 0.3, 0.9)))
		"grind":
			P.grain = lerpf(1.0, 0.2, ss(f))
			(P["Mahlwerk/MehlFleck"] as Node3D).scale = Vector3.ONE * lerpf(0.7, 1.0, f)
		"chute":
			# fertiger Sack rutscht die Rutsche herunter (erst langsam, dann schneller)
			sack.visible = f < 0.92
			var u := f * f
			sack.position = a.lerp(bb, clampf(u * 1.05, 0.0, 1.0))
			sack.rotation = Vector3(0.5, -0.78, 0)
			P.dust2.emitting = f > 0.75 and f < 0.92
		"stack":
			if f > 0.8 and not P.get("stacked", false):
				P.stacked = true
				P.n = 3 if int(P.n) >= 9 else int(P.n) + 1
		"take", "", "out":
			P.stacked = false
	var korn: Node3D = P["Trichter/Korn"]
	korn.scale = Vector3(1, maxf(0.05, float(P.grain)), 1)
	korn.position.y = 0.88 + float(P.grain) * 0.12
	# Garben zeigen den Vorrat (Getreide im Eingang)
	var have: int = int(b["in"].get("getreide", 0)) + (1 if s == "take" and f < 0.5 else 0)
	var gb: Node3D = P["Garben"]
	for i in gb.get_child_count():
		gb.get_child(i).visible = i < maxi(2, have)   # ein paar Garben liegen immer da
	var st: Node3D = P["Saecke"]
	for i in 9:
		var n: Node3D = st.get_node_or_null("S%d" % i)
		if n:
			n.visible = i < mini(9, int(b.get("out", {}).get("mehl", 0)))
