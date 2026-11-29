class_name People
# Siedler mit Namen: alte Odenwälder Vornamen, Nachnamen nach Beruf/Herkunft,
# eine Eigenheit (vorerst nur Flair) und ein Gedanke, der erklärt, was er gerade tut.

const MEN := ["Konrad", "Heinrich", "Gottfried", "Wendelin", "Kaspar", "Lorenz", "Jakob", "Valentin", "Adam", "Philipp",
	"Balthasar", "Johann", "Georg", "Michael", "Peter", "Nikolaus", "Sebastian", "Martin", "Friedrich", "Andreas",
	"Matthias", "Ludwig", "Melchior", "Simon", "Wilhelm", "Christoph", "Bernhard", "Ulrich", "Leonhard", "Veit"]
const WOMEN := ["Margarethe", "Katharina", "Elisabeth", "Barbara", "Anna", "Agnes", "Walburga", "Christina", "Magdalena",
	"Maria", "Ursula", "Dorothea", "Gertrud", "Apollonia", "Kunigunde", "Sophia", "Regina", "Susanna", "Juliana", "Eva",
	"Helena", "Ottilie", "Veronika", "Rosina", "Theresia"]
const PLACES := ["aus Erbach", "aus Michelstadt", "aus Beerfelden", "aus Höchst", "aus Lindenfels", "vom Kirchberg",
	"aus Zell", "aus Breuberg", "vom Bach", "aus Steinbach"]
const SURN := ["Holzer", "Müller", "Becker", "Steiner", "Brauer", "Schmitt", "Fischer", "Bauer", "Weber", "Schneider",
	"Wagner", "Zimmermann", "Köhler", "Hofmann", "Krämer", "Schäfer", "Jäger", "Vogt", "Haas", "Roth", "Lang", "Seitz",
	"Walter", "Weidmann", "Hartmann", "Kern", "Keller", "Winter"]
# Nachnamen, die zum Beruf passen (wird bevorzugt, wenn der Siedler einen festen Beruf hat)
const JOB_SURN := {"holzfaeller": "Holzer", "foerster": "Waldner", "saegewerk": "Brettschneider", "steinmetz": "Steiner",
	"muehle": "Müller", "baeckerei": "Becker", "brauerei": "Brauer", "schmied": "Schmitt", "fischer": "Fischer",
	"bauernhof": "Bauer", "weberei": "Weber", "schneider": "Schneider", "wagner": "Wagner", "koehler": "Köhler",
	"schaefer": "Schäfer", "metzger": "Metzger", "toepfer": "Ziegler", "imker": "Imker", "winzer": "Winzer",
	"brunnen": "Brunner", "schmelze": "Hüttner", "kohlemine": "Bergmann", "eisenmine": "Bergmann", "steinmine": "Bergmann",
	"goldmine": "Bergmann", "rutengaenger": "Sucher", "hopfenbauer": "Hopf", "schweinezucht": "Saubach"}
const TRAITS := ["early", "cozy", "strong", "pipe", "paper", "beer", "home", "cheerful"]

static func random_name(job := "") -> String:
	var first: String = MEN.pick_random() if randf() < 0.55 else WOMEN.pick_random()
	if job != "" and JOB_SURN.has(job) and randf() < 0.6:
		return first + " " + JOB_SURN[job]
	if randf() < 0.18:
		return first + " " + PLACES.pick_random()
	return first + " " + SURN.pick_random()

static func random_trait() -> String:
	return TRAITS.pick_random()

# fester Name pro Arbeitsplatz – bleibt im Spielstand erhalten
static func ensure(b: Dictionary) -> void:
	if String(b.get("wname", "")) == "":
		b.wname = random_name(String(b.type))
	if String(b.get("wtrait", "")) == "":
		b.wtrait = random_trait()

static func name_of(w: Dictionary) -> String:
	var h = w.get("home")
	if h is Dictionary and String(h.get("wname", "")) != "":
		return h.wname
	return String(w.get("pname", "?"))

static func trait_of(w: Dictionary) -> String:
	var h = w.get("home")
	if h is Dictionary and String(h.get("wtrait", "")) != "":
		return h.wtrait
	return String(w.get("ptrait", "cozy"))

# Was denkt der Siedler gerade? Erklärt Engpässe als kleine Geschichte.
static func thought(w: Dictionary, eco) -> String:
	if w.get("sitting", false):
		var tt := trait_of(w)
		if tt == "pipe":
			return tr_("THINK_PIPE")
		if tt == "paper":
			return tr_("THINK_PAPER")
		return tr_("THINK_REST")
	var c := String(w.get("citem", ""))
	if c != "" and c != "rod" and c != "karren":
		return tr_("THINK_CARRY") % TranslationServer.translate("ITEM_" + c.trim_suffix("2").to_upper())
	var b = w.get("home")
	if b is Dictionary:
		var st := String(b.get("status", ""))
		if b.get("paused", false):
			return tr_("THINK_FULL")
		match st:
			"ST_MISSING":
				return tr_("THINK_MISSING") % TranslationServer.translate("ITEM_" + String(b.get("missing", "")).to_upper())
			"ST_WORKING":
				return tr_("THINK_WORK")
			"ST_IDLE":
				return tr_("THINK_IDLE")
			"ST_OUT_FULL", "ST_STOCK_FULL", "ST_ENOUGH", "ST_PAUSED":
				return tr_("THINK_FULL")
		if st != "":
			return "„" + TranslationServer.translate(st) + "“"
		return tr_("THINK_WORK")
	if String(w.get("role", "")) == "traeger":
		return tr_("THINK_CARRIER_IDLE")
	return tr_("THINK_IDLE")

static func role_name(w: Dictionary) -> String:
	var role := String(w.get("role", "traeger"))
	match role:
		"traeger": return tr_("UI_P_CARRIER")
		"soldat": return tr_("UI_P_SOLDIER")
		"baumeister": return tr_("UI_P_BUILDER")
	var k := "BLD_" + role.to_upper()
	return tr_(k) if tr_(k) != k else role.capitalize()

static func tr_(k: String) -> String:
	return TranslationServer.translate(k)

# Zähler: was hat er schon geschafft? (Durchgänge seines Betriebs)
static func deeds(w: Dictionary) -> String:
	var b = w.get("home")
	if b is Dictionary and int(b.get("cyc", 0)) > 0:
		return tr_("UI_P_DEEDS") % int(b.cyc)
	return ""
