class_name Mixing
extends RefCounted
## Vlastní přípravky z dílny: hráč na pracovním stole v garáži (s Míchací sadou)
## smíchá složky do základního saponátu, vybere vůni a pojmenuje si ho.
## Recept = slovník {id, name, doses: {složka: dávky}, scent, pot}; z něj se staví
## ToolData "mix_1".."mix_3", který se používá jako každý jiný přípravek.
## Síla receptu (pot) se pamatuje z doby míchání (talent Domácí chemik).

const SLOTS := 3
const BASE_DOSES := 4
const MAX_PER_INGREDIENT := 4
## Lahev + základ (saponát) – platí se při každém namíchání.
const BASE_PRICE := 120
## Vůně: zákazníkům se líbí, jak u nich voní – zakázky platí o 3 % víc.
const SCENT_BONUS := 1.03
## Ultra přípravek: aspoň tolik dávek nanokrystalů.
const ULTRA_NANO := 2

const INGREDIENTS := [
	{"id": "konc", "name": "Saponátový koncentrát", "short": "síla", "price": 40, "color": Color(0.3, 0.6, 0.95),
		"desc": "Rychleji rozpouští běžnou špínu, bláto i prach."},
	{"id": "pena", "name": "Pěnidlo", "short": "pěna", "price": 30, "color": Color(0.94, 0.96, 1.0),
		"desc": "Bohatá pěna: nástřik pokryje větší plochu a sklo krásně pění."},
	{"id": "glycerin", "name": "Glycerin", "short": "déle mokré", "price": 35, "color": Color(0.96, 0.86, 0.55),
		"desc": "Sklo zůstane déle mokré – víc času na drhnutí a stěrku."},
	{"id": "citrus", "name": "Citrusový odmašťovač", "short": "mastnota", "price": 45, "color": Color(1.0, 0.72, 0.18),
		"desc": "Rozpouští mastnotu a otisky prstů."},
	{"id": "nano", "name": "Nanokrystaly", "short": "ULTRA", "price": 220, "color": Color(0.72, 0.45, 1.0), "talent": "ultra_receptura",
		"desc": "Ultra složka: rozpustí i tvrdou krustu a sklo dlouho drží mokré. Se dvěma dávkami je z přípravku ULTRA."},
]

## [id, název, barva nádechu]
const SCENTS := [
	["", "Bez vůně", Color(1, 1, 1)],
	["levandule", "Levandule", Color(0.7, 0.55, 0.95)],
	["citron", "Citron", Color(1.0, 0.92, 0.35)],
	["mata", "Máta", Color(0.45, 0.9, 0.65)],
	["jehlici", "Jehličí", Color(0.25, 0.6, 0.35)],
	["vanilka", "Vanilka", Color(1.0, 0.88, 0.7)],
]


static func ingredient(id: String) -> Dictionary:
	for g in INGREDIENTS:
		if g["id"] == id:
			return g
	return {}


static func scent(id: String) -> Array:
	for s in SCENTS:
		if s[0] == id:
			return s
	return SCENTS[0]


## Má hráč Míchací sadu (stůl v garáži pak umí míchat)?
static func available() -> bool:
	return GameState.has_item("mix_kit")


## Kolik dávek se vejde do lahve (talenty Domácí chemik a Ultra receptura).
static func capacity() -> int:
	var cap := BASE_DOSES + Talents.rank("domaci_chemik")
	if Talents.rank("ultra_receptura") > 0:
		cap += 2
	return cap


## Síla dávek: Domácí chemik zesílí každou složku.
static func potency() -> float:
	return Talents.mult("mix_power")


static func unlocked(ing_id: String) -> bool:
	var g := ingredient(ing_id)
	var tal := str(g.get("talent", ""))
	return tal == "" or Talents.rank(tal) > 0


static func total(doses: Dictionary) -> int:
	var n := 0
	for k in doses:
		n += int(doses[k])
	return n


static func price(doses: Dictionary) -> int:
	var p := BASE_PRICE
	for k in doses:
		p += int(doses[k]) * int(ingredient(str(k)).get("price", 0))
	return p


static func is_ultra(doses: Dictionary) -> bool:
	return int(doses.get("nano", 0)) >= ULTRA_NANO


## Vlastnosti přípravku z dávek (stejné klíče jako ToolData).
static func stats(doses: Dictionary, pot: float) -> Dictionary:
	var konc := float(doses.get("konc", 0))
	var pena := float(doses.get("pena", 0))
	var gly := float(doses.get("glycerin", 0))
	var cit := float(doses.get("citrus", 0))
	var nano := float(doses.get("nano", 0))
	return {
		"dissolve": 1.0 + (0.3 * konc + 0.1 * pena + 0.65 * nano) * pot,
		"grease_power": minf(1.2, 0.3 + (0.2 * cit + 0.08 * nano) * pot),
		"evaporation": maxf(0.3, pow(0.82, gly * pot) * pow(0.9, nano)),
		"spray_radius": 0.17 * (1.0 + 0.07 * pena * pot + 0.02 * nano),
		"foam": 1.0 + 0.45 * pena,
	}


## Barva směsi: průměr složek, nádech vůně; ultra je fialovo-zlatý.
static func color(doses: Dictionary, scent_id: String) -> Color:
	var c := Color(0.55, 0.8, 0.95)
	var wsum := 1.0
	for g in INGREDIENTS:
		var n := float(doses.get(g["id"], 0))
		if n > 0.0:
			c += (g["color"] as Color) * n
			wsum += n
	c /= wsum
	c = c.lerp(scent(scent_id)[2], 0.3 if scent_id != "" else 0.0)
	if is_ultra(doses):
		c = c.lerp(Color(0.62, 0.38, 0.95), 0.5)
	c.a = 1.0
	return c


## Návrh jména podle převažující složky.
static func suggest_name(doses: Dictionary, scent_id: String) -> String:
	if is_ultra(doses):
		return "Ultra lesk"
	var best := ""
	var bn := 0
	for g in INGREDIENTS:
		var n := int(doses.get(g["id"], 0))
		if n > bn:
			bn = n
			best = g["id"]
	var base: String = {"konc": "Silná směs", "pena": "Pěnová lázeň", "glycerin": "Dlouhá vláha", "citrus": "Citrusová síla"}.get(best, "Moje směs")
	if scent_id != "":
		base += " – " + str(scent(scent_id)[1]).to_lower()
	return base


static func describe(doses: Dictionary, pot: float) -> String:
	var st := stats(doses, pot)
	return "Rozpouštění ×%.1f  ·  mastnota %d %%  ·  schnutí ×%.2f  ·  nástřik %d cm  ·  pěna ×%.1f" % [
		st["dissolve"], int(st["grease_power"] * 100.0), st["evaporation"], int(round(st["spray_radius"] * 200.0)), st["foam"]]


static func build_tool(r: Dictionary) -> ToolData:
	var id := str(r.get("id", ""))
	if not id.begins_with("mix_"):
		return null
	var doses: Dictionary = r.get("doses", {})
	var pot := float(r.get("pot", 1.0))
	var st := stats(doses, pot)
	var t := ToolData.new()
	t.id = id
	var ultra := is_ultra(doses)
	var nm := str(r.get("name", "")).strip_edges()
	if nm == "":
		nm = suggest_name(doses, str(r.get("scent", "")))
	t.display_name = nm + ("  ✦ ULTRA" if ultra else "")
	t.kind = "spray"
	t.visual = "bottle"
	t.color = color(doses, str(r.get("scent", "")))
	t.price = 0
	t.spray_radius = st["spray_radius"]
	t.grease_power = st["grease_power"]
	t.dissolve = st["dissolve"]
	t.evaporation = st["evaporation"]
	var parts: Array[String] = []
	for g in INGREDIENTS:
		var n := int(doses.get(g["id"], 0))
		if n > 0:
			parts.append("%s %d×" % [str(g["name"]).to_lower(), n])
	var sc := scent(str(r.get("scent", "")))
	t.description = "Vlastní přípravek z dílny%s: %s.%s" % [" (ULTRA)" if ultra else "", ", ".join(parts) if not parts.is_empty() else "čistý saponát", (" Voní: %s – zákazníci si toho všimnou (+3 %% k odměnám)." % str(sc[1]).to_lower()) if sc[0] != "" else ""]
	t.set_meta("custom", true)
	t.set_meta("foam", st["foam"])
	t.set_meta("ultra", ultra)
	t.set_meta("scent", str(sc[0]))
	return t
