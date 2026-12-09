class_name NeighbourGifts
extends Node3D
## Dárky od sousedů: spokojení zákazníci občas nechají před garáží na rohožce
## koláč, košík jablek nebo obrázek od dětí – a k tomu krátký vzkaz do tabletu
## (Album a odznaky → Vzkazy od sousedů). Žádné postavy ani animace navíc:
## dárek prostě leží u garáže a [E] si ho vezmeš. Obrázky od dětí se připíchnou
## na zeď v garáži (nejvýš 6).

const SPOT := Vector3(-36.35, 0.0, -10.05)   # na rohožce vlevo od vrat garáže
## Po kolika dokončených zakázkách přijde další dárek (náhodně v rozsahu).
const EVERY_MIN := 4
const EVERY_MAX := 6
const MAX_DRAWINGS := 6

const KINDS := ["kolac", "jablka", "obrazek"]
const TEXTS := {
	"kolac": [
		"Upekla jsem bábovku, ať máte sílu na další okna. Děkujeme, je u nás zase světlo!",
		"Koláč s tvarohem a rozinkami – za ta krásně čistá okna. Dobrou chuť!",
		"Švestkový koláč z naší zahrady. Okna se blýskají, sousedi se ptají, kdo nám je myl!",
	],
	"jablka": [
		"Košík jablek ze zahrady. Letos se urodilo – a okna máme jako nová.",
		"Trocha ovoce na cestu. Ať se daří a ať vás ruce nebolí!",
	],
	"obrazek": [
		"Naše Anička vám nakreslila obrázek. Prý jak myjete okna a svítí sluníčko.",
		"Od Kubíka (6 let): „To jsi ty na žebříku a naše okno.“",
		"Děti vám malovaly poděkování. Visí u nás na lednici taky jedno!",
	],
}

var persist_id := "neighbour_gifts"
var garage: Node3D
## Čekající dárek: {} nebo {kind, from, text, photo}.
var waiting := {}
var meter := 0
var next_at := 5
var drawings: Array = []
var counter := 0

var _gift_node: Node3D
var _wall: Node3D


static func icon(kind: String) -> String:
	match kind:
		"kolac":
			return "Koláč"
		"jablka":
			return "Jablka"
		"obrazek":
			return "Obrázek"
	return "Vzkaz"


static func create(parent: Node3D, g: Node3D) -> NeighbourGifts:
	var n := NeighbourGifts.new()
	n.name = "NeighbourGifts"
	n.garage = g
	parent.add_child(n)
	return n


func _ready() -> void:
	add_to_group("persist")
	add_to_group("neighbour_gifts")
	Events.contract_completed.connect(_on_contract)
	_rebuild_wall()


func _on_contract(id: String, _money: int, _xp: int) -> void:
	if not waiting.is_empty():
		return
	meter += 1
	if meter < next_at:
		return
	meter = 0
	next_at = randi_range(EVERY_MIN, EVERY_MAX)
	spawn(_pick_kind(), _sender(id))


## Od koho dárek je: soused z poptávky, jinak klient zakázky.
func _sender(id: String) -> String:
	if ContractManager.is_offer(id):
		var cid := str(ContractManager.offers.get(id, {}).get("client", ""))
		var cl: Dictionary = ContractManager.clients.get(cid, {})
		if cl.has("who"):
			return str(cl["who"])
	var c := ContractManager.get_contract(id)
	return ("Zákazník – " + c.title) if c else "Sousedé"


func _pick_kind() -> String:
	counter += 1
	# střídání: koláč, obrázek, jablka… ať se neopakuje pořád to samé
	return ["kolac", "obrazek", "jablka", "obrazek", "kolac"][counter % 5]


func spawn(kind: String, from: String) -> void:
	var texts: Array = TEXTS.get(kind, TEXTS["kolac"])
	waiting = {"kind": kind, "from": from, "text": str(texts[counter % texts.size()]), "photo": ""}
	if kind == "obrazek":
		var img := drawing_image(counter * 7919 + GameState.day)
		waiting["photo"] = Company._save_album_image(img) if img else ""
	_build_gift()
	Events.gift_arrived.emit(kind)
	Events.toast("Dárek od sousedů (%s) – čeká na tebe na rohožce u garáže na základně.%s" % [from, " Je to obrázek od dětí!" if kind == "obrazek" else ""], "info")


func _build_gift() -> void:
	if _gift_node:
		_gift_node.queue_free()
		_gift_node = null
	if waiting.is_empty():
		return
	_gift_node = Node3D.new()
	_gift_node.name = "Gift"
	add_child(_gift_node)
	_gift_node.global_position = SPOT
	var b := MeshBuilder.new(77)
	# rohožka
	b.add_box(Vector3(0.9, 0.02, 0.55), Vector3(0, 0.01, 0), Color(0.45, 0.32, 0.22))
	b.add_box(Vector3(0.8, 0.005, 0.45), Vector3(0, 0.022, 0), Color(0.55, 0.4, 0.26), Basis.IDENTITY, 0.0)
	var kind := str(waiting["kind"])
	match kind:
		"kolac":
			# talíř, bábovka s cukrem a ubrousek se vzkazem
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.34, 0.015, 0.34)), Vector3(0, 0.035, 0)), Color(0.97, 0.97, 0.95), 0.0)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.24, 0.1, 0.24)), Vector3(0, 0.095, 0)), Color(0.78, 0.55, 0.3))
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.17, 0.06, 0.17)), Vector3(0, 0.17, 0)), Color(0.74, 0.5, 0.27))
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.07, 0.205, 0.07)), Vector3(0, 0.1, 0)), Color(0.55, 0.36, 0.2), 0.0)
			b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.2, 0.03, 0.2)), Vector3(0, 0.2, 0)), Color(0.98, 0.97, 0.94), 0.0)
			b.add_box(Vector3(0.16, 0.004, 0.11), Vector3(0.22, 0.03, 0.12), Color(0.98, 0.95, 0.85), Basis(Vector3.UP, 0.4), 0.0)
		"jablka":
			# proutěný košík s jablky
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.36, 0.16, 0.28)), Vector3(0, 0.1, 0)), Color(0.66, 0.48, 0.28))
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.38, 0.03, 0.3)), Vector3(0, 0.18, 0)), Color(0.58, 0.4, 0.22))
			b.add_box(Vector3(0.025, 0.2, 0.025), Vector3(-0.17, 0.28, 0), Color(0.58, 0.4, 0.22), Basis(Vector3.BACK, 0.15))
			b.add_box(Vector3(0.025, 0.2, 0.025), Vector3(0.17, 0.28, 0), Color(0.58, 0.4, 0.22), Basis(Vector3.BACK, -0.15))
			b.add_box(Vector3(0.36, 0.025, 0.025), Vector3(0, 0.37, 0), Color(0.58, 0.4, 0.22))
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			for k in 7:
				var a := k * 0.9
				var r := 0.04 + (k % 3) * 0.04
				var col := Color(0.82, 0.15, 0.12) if k % 3 != 1 else Color(0.55, 0.75, 0.2)
				b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.085), Vector3(cos(a) * r, 0.21 + (k % 2) * 0.03, sin(a) * r * 0.8)), col)
		_:
			# srolovaný obrázek převázaný mašlí, opřený o zeď
			b.add("cyl10", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.06, 0.38, 0.06)), Vector3(0, 0.06, 0)), Color(0.98, 0.97, 0.92))
			b.add("cyl10", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.068, 0.03, 0.068)), Vector3(0, 0.06, 0)), Color(0.9, 0.2, 0.3), 0.0)
			b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.05, 0.04, 0.03)), Vector3(0.02, 0.1, 0.02)), Color(0.9, 0.2, 0.3), 0.0)
	b.to_instance(_gift_node, "GiftMesh")
	var it := SimpleInteractable.create("", _take, Vector3(0.8, 0.5, 0.6), Vector3(0, 0.25, 0))
	it.collision_layer = 1
	it.prompt = "[E] Vzít si dárek od souseda (%s)" % str(waiting["from"])
	_gift_node.add_child(it)


func _take(_p) -> void:
	if waiting.is_empty():
		return
	var kind := str(waiting["kind"])
	Company.add_note(kind, str(waiting["from"]), str(waiting["text"]), str(waiting.get("photo", "")))
	match kind:
		"kolac":
			Events.toast("„%s“ – %s. Mňam! Vzkaz najdeš v tabletu (Album → Vzkazy)." % [waiting["text"], waiting["from"]], "success")
		"jablka":
			Events.toast("„%s“ – %s. Vzkaz najdeš v tabletu (Album → Vzkazy)." % [waiting["text"], waiting["from"]], "success")
		_:
			drawings.append(str(waiting.get("photo", "")))
			while drawings.size() > MAX_DRAWINGS:
				drawings.pop_front()
			_rebuild_wall()
			Events.toast("„%s“ – %s. Obrázek visí na zdi v garáži." % [waiting["text"], waiting["from"]], "success")
	Audio.play("click", -4.0, 1.3)
	waiting = {}
	_build_gift()


## Obrázky od dětí na levé stěně garáže (2 řady po 3).
func _rebuild_wall() -> void:
	if _wall:
		_wall.queue_free()
		_wall = null
	if garage == null or drawings.is_empty():
		return
	_wall = Node3D.new()
	_wall.name = "Drawings"
	garage.add_child(_wall)
	for i in drawings.size():
		var tex := Company.load_photo(str(drawings[i]))
		if tex == null:
			continue
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.255)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.roughness = 0.9
		mi.material_override = m
		# levá stěna garáže mezi nabíjecím stojanem a okénkem, 3 řady po 2
		var col := i % 2
		var row := i / 2
		mi.position = Vector3(-2.765, 2.22 - row * 0.32, -0.80 + col * 0.39)
		mi.rotation = Vector3(0, PI * 0.5, (float(i % 2) - 0.5) * 0.08)
		_wall.add_child(mi)
		var pin := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.012
		sm.height = 0.024
		pin.mesh = sm
		var pm := StandardMaterial3D.new()
		pm.albedo_color = [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2)][i % 3]
		pin.material_override = pm
		pin.position = mi.position + Vector3(0.012, 0.12, 0)
		_wall.add_child(pin)


## Dětská kresba pastelkami: domek s blýskajícími se okny, sluníčko, čistič na žebříku.
static func drawing_image(seed_value: int) -> Image:
	var W := 320
	var H := 240
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color(0.98, 0.97, 0.92))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var house := Color.from_hsv(rng.randf(), 0.6, 0.85)
	var roof := Color(0.8, 0.2, 0.15) if rng.randf() < 0.6 else Color(0.35, 0.3, 0.8)
	# tráva
	for x in range(0, W, 3):
		_stroke(img, Vector2(x, H - 18), Vector2(x + rng.randf_range(-3, 3), H - 18 - rng.randf_range(6, 16)), Color(0.25, 0.65, 0.2), 1)
	_stroke(img, Vector2(4, H - 18), Vector2(W - 4, H - 20), Color(0.25, 0.6, 0.2), 2)
	# domek
	var hx := rng.randi_range(40, 90)
	var hw := 130
	var hy := H - 18
	var top := hy - 100
	_rect(img, Vector2(hx, top), Vector2(hx + hw, hy), house)
	_stroke(img, Vector2(hx - 12, top), Vector2(hx + hw * 0.5, top - 55), roof, 3)
	_stroke(img, Vector2(hx + hw * 0.5, top - 55), Vector2(hx + hw + 12, top), roof, 3)
	_stroke(img, Vector2(hx - 12, top), Vector2(hx + hw + 12, top), roof, 3)
	# okna (modrá s jiskřičkami) a dveře
	for k in 2:
		var wx := hx + 18 + k * 64
		_rect(img, Vector2(wx, top + 18), Vector2(wx + 38, top + 52), Color(0.35, 0.65, 0.95))
		_stroke(img, Vector2(wx + 19, top + 18), Vector2(wx + 19, top + 52), Color(0.95, 0.95, 0.95), 1)
		_star(img, Vector2(wx + 31, top + 24), Color(1.0, 0.85, 0.1))
	_rect(img, Vector2(hx + 52, hy - 42), Vector2(hx + 78, hy), Color(0.5, 0.3, 0.15))
	# sluníčko
	var sun := Vector2(W - 42, 40)
	for a in 10:
		var d := Vector2.from_angle(a * TAU / 10.0)
		_stroke(img, sun + d * 22, sun + d * 34, Color(1.0, 0.75, 0.1), 2)
	_disc(img, sun, 18, Color(1.0, 0.85, 0.15))
	# žebřík a postavička s hadrem (čistič oken)
	var lx := hx + hw + 30
	_stroke(img, Vector2(lx, hy), Vector2(lx - 18, top + 10), Color(0.6, 0.6, 0.65), 2)
	_stroke(img, Vector2(lx + 14, hy), Vector2(lx - 4, top + 10), Color(0.6, 0.6, 0.65), 2)
	for k in 6:
		var t := (k + 0.5) / 6.0
		var a := Vector2(lx, hy).lerp(Vector2(lx - 18, top + 10), t)
		_stroke(img, a, a + Vector2(14, 0), Color(0.6, 0.6, 0.65), 1)
	var px := lx - 2
	var py := top + 40
	_disc(img, Vector2(px, py - 14), 8, Color(1.0, 0.8, 0.65))
	_stroke(img, Vector2(px, py - 6), Vector2(px, py + 22), Color(0.15, 0.45, 0.75), 3)
	_stroke(img, Vector2(px, py + 22), Vector2(px - 6, py + 38), Color(0.2, 0.2, 0.3), 2)
	_stroke(img, Vector2(px, py + 22), Vector2(px + 7, py + 38), Color(0.2, 0.2, 0.3), 2)
	_stroke(img, Vector2(px, py + 2), Vector2(px - 20, py - 10), Color(1.0, 0.8, 0.65), 2)
	_rect(img, Vector2(px - 30, py - 18), Vector2(px - 18, py - 8), Color(0.95, 0.85, 0.2))
	# srdíčko
	var hc := Vector2(30, 34)
	_disc(img, hc + Vector2(-6, 0), 7, Color(0.9, 0.2, 0.35))
	_disc(img, hc + Vector2(6, 0), 7, Color(0.9, 0.2, 0.35))
	for k in 9:
		_stroke(img, hc + Vector2(-12 + k * 0.5, 2 + k * 0.4), hc + Vector2(12 - k * 0.5, 2 + k * 0.4), Color(0.9, 0.2, 0.35), 1)
	_stroke(img, hc + Vector2(-12, 3), hc + Vector2(0, 16), Color(0.9, 0.2, 0.35), 2)
	_stroke(img, hc + Vector2(12, 3), hc + Vector2(0, 16), Color(0.9, 0.2, 0.35), 2)
	return img


static func _plot(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


## Tah pastelkou (trochu roztřesený).
static func _stroke(img: Image, a: Vector2, b: Vector2, c: Color, w: int) -> void:
	var n := int(maxf(2.0, a.distance_to(b)))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var j := sin(i * 0.7) * 0.6
		for dx in range(-w, w + 1):
			for dy in range(-w, w + 1):
				if dx * dx + dy * dy <= w * w:
					_plot(img, int(p.x + dx + j), int(p.y + dy), c)


## Vybarvení pastelkou (šrafy, ne úplně plné).
static func _rect(img: Image, a: Vector2, b: Vector2, c: Color) -> void:
	var y := a.y
	while y <= b.y:
		_stroke(img, Vector2(a.x, y), Vector2(b.x, y + 1.5), c, 1)
		y += 3.0
	_stroke(img, a, Vector2(b.x, a.y), c.darkened(0.2), 1)
	_stroke(img, Vector2(b.x, a.y), b, c.darkened(0.2), 1)
	_stroke(img, b, Vector2(a.x, b.y), c.darkened(0.2), 1)
	_stroke(img, Vector2(a.x, b.y), a, c.darkened(0.2), 1)


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for dy in range(int(-r), int(r) + 1):
		var hw := sqrt(maxf(0.0, r * r - dy * dy))
		_stroke(img, c + Vector2(-hw, dy), c + Vector2(hw, dy), col, 0)


static func _star(img: Image, c: Vector2, col: Color) -> void:
	_stroke(img, c + Vector2(-6, 0), c + Vector2(6, 0), col, 1)
	_stroke(img, c + Vector2(0, -6), c + Vector2(0, 6), col, 1)
	_stroke(img, c + Vector2(-4, -4), c + Vector2(4, 4), col, 0)
	_stroke(img, c + Vector2(-4, 4), c + Vector2(4, -4), col, 0)


# ------------------------------------------------------------------ ukládání

func save_state() -> Dictionary:
	return {"waiting": waiting.duplicate(), "meter": meter, "next_at": next_at, "drawings": drawings.duplicate(), "counter": counter}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	waiting = (d.get("waiting", {}) as Dictionary).duplicate()
	meter = int(d.get("meter", 0))
	next_at = int(d.get("next_at", 5))
	counter = int(d.get("counter", 0))
	drawings = (d.get("drawings", []) as Array).duplicate()
	_build_gift()
	_rebuild_wall()
