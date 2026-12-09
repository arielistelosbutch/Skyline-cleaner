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
## kolik obrázků už děti nakreslily (každý další je jiný motiv)
var drawn := 0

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
		# každý další obrázek je jiný motiv (domek, dodávka, pejsek, ptáčci, duha, rodina)
		var img := drawing_image(counter * 7919 + GameState.day, drawn)
		drawn += 1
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


const DRAWING_THEMES := 6

## Dětská kresba pastelkami. Každé dítě kreslí něco jiného: domek s čističem,
## naši dodávku, pejska Flíčka, ptáčky v hnízdě, duhu nad mrakodrapem, rodinu u okna.
static func drawing_image(seed_value: int, theme: int = -1) -> Image:
	var W := 320
	var H := 240
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var papers := [Color(0.98, 0.97, 0.92), Color(0.96, 0.97, 1.0), Color(1.0, 0.95, 0.88), Color(0.95, 0.99, 0.94)]
	img.fill(papers[rng.randi() % papers.size()])
	if theme < 0:
		theme = rng.randi() % DRAWING_THEMES
	match theme % DRAWING_THEMES:
		0:
			_draw_house(img, rng)
		1:
			_draw_van(img, rng)
		2:
			_draw_dog(img, rng)
		3:
			_draw_birds(img, rng)
		4:
			_draw_rainbow(img, rng)
		_:
			_draw_family(img, rng)
	# podpis pastelkou v rohu (čárky jako písmenka)
	var sc := Color.from_hsv(rng.randf(), 0.7, 0.6)
	var x0 := W - 70.0
	for k in rng.randi_range(4, 6):
		var x := x0 + k * 10.0
		_stroke(img, Vector2(x, H - 8), Vector2(x + 4, H - 16 - rng.randf() * 4), sc, 0)
		_stroke(img, Vector2(x + 4, H - 16), Vector2(x + 8, H - 8), sc, 0)
	return img


static func _grass(img: Image, rng: RandomNumberGenerator, y: float) -> void:
	var W := img.get_width()
	var g := Color(0.25, 0.65, 0.2).lerp(Color(0.45, 0.75, 0.2), rng.randf())
	for x in range(0, W, 3):
		_stroke(img, Vector2(x, y), Vector2(x + rng.randf_range(-3, 3), y - rng.randf_range(6, 16)), g, 1)
	_stroke(img, Vector2(4, y), Vector2(W - 4, y - 2), g.darkened(0.1), 2)


static func _sun(img: Image, c: Vector2, r: float) -> void:
	for a in 10:
		var d := Vector2.from_angle(a * TAU / 10.0)
		_stroke(img, c + d * (r + 4), c + d * (r + 16), Color(1.0, 0.75, 0.1), 2)
	_disc(img, c, r, Color(1.0, 0.85, 0.15))


static func _heart(img: Image, hc: Vector2, s: float, col: Color) -> void:
	_disc(img, hc + Vector2(-6, 0) * s, 7 * s, col)
	_disc(img, hc + Vector2(6, 0) * s, 7 * s, col)
	for k in 9:
		_stroke(img, hc + Vector2(-12 + k * 0.5, 2 + k * 0.4) * s, hc + Vector2(12 - k * 0.5, 2 + k * 0.4) * s, col, 1)
	_stroke(img, hc + Vector2(-12, 3) * s, hc + Vector2(0, 16) * s, col, 2)
	_stroke(img, hc + Vector2(12, 3) * s, hc + Vector2(0, 16) * s, col, 2)


## Panáček z čárek; arm_to = kam míří ruka (třeba k oknu s hadrem).
static func _person(img: Image, p: Vector2, shirt: Color, size: float = 1.0, arm_to: Vector2 = Vector2.INF) -> void:
	var skin := Color(1.0, 0.8, 0.65)
	_disc(img, p + Vector2(0, -14) * size, 8 * size, skin)
	_stroke(img, p + Vector2(-3, -15) * size, p + Vector2(-3, -15) * size, Color(0.1, 0.1, 0.1), 0)
	_stroke(img, p + Vector2(3, -15) * size, p + Vector2(3, -15) * size, Color(0.1, 0.1, 0.1), 0)
	_stroke(img, p + Vector2(0, -6) * size, p + Vector2(0, 22) * size, shirt, int(3 * size))
	_stroke(img, p + Vector2(0, 22) * size, p + Vector2(-6, 38) * size, Color(0.2, 0.2, 0.3), 2)
	_stroke(img, p + Vector2(0, 22) * size, p + Vector2(7, 38) * size, Color(0.2, 0.2, 0.3), 2)
	_stroke(img, p + Vector2(0, 2) * size, p + Vector2(-12, 12) * size, skin, 2)
	if arm_to == Vector2.INF:
		_stroke(img, p + Vector2(0, 2) * size, p + Vector2(12, 12) * size, skin, 2)
	else:
		_stroke(img, p + Vector2(0, 2) * size, arm_to, skin, 2)


static func _draw_house(img: Image, rng: RandomNumberGenerator) -> void:
	var W := img.get_width()
	var H := img.get_height()
	var house := Color.from_hsv(rng.randf(), 0.6, 0.85)
	var roof := Color(0.8, 0.2, 0.15) if rng.randf() < 0.6 else Color(0.35, 0.3, 0.8)
	_grass(img, rng, H - 18)
	var hx := rng.randi_range(30, 80)
	var hw := rng.randi_range(110, 140)
	var hy := H - 18
	var top := hy - rng.randi_range(85, 110)
	_rect(img, Vector2(hx, top), Vector2(hx + hw, hy), house)
	_stroke(img, Vector2(hx - 12, top), Vector2(hx + hw * 0.5, top - 55), roof, 3)
	_stroke(img, Vector2(hx + hw * 0.5, top - 55), Vector2(hx + hw + 12, top), roof, 3)
	_stroke(img, Vector2(hx - 12, top), Vector2(hx + hw + 12, top), roof, 3)
	for k in 2:
		var wx := hx + 14 + k * (hw - 52)
		_rect(img, Vector2(wx, top + 18), Vector2(wx + 38, top + 52), Color(0.35, 0.65, 0.95))
		_stroke(img, Vector2(wx + 19, top + 18), Vector2(wx + 19, top + 52), Color(0.95, 0.95, 0.95), 1)
		_star(img, Vector2(wx + 31, top + 24), Color(1.0, 0.85, 0.1))
	_rect(img, Vector2(hx + hw * 0.5 - 13, hy - 42), Vector2(hx + hw * 0.5 + 13, hy), Color(0.5, 0.3, 0.15))
	_sun(img, Vector2(W - 42, 40), 18)
	var lx := hx + hw + 30
	_stroke(img, Vector2(lx, hy), Vector2(lx - 18, top + 10), Color(0.6, 0.6, 0.65), 2)
	_stroke(img, Vector2(lx + 14, hy), Vector2(lx - 4, top + 10), Color(0.6, 0.6, 0.65), 2)
	for k in 6:
		var t := (k + 0.5) / 6.0
		var a := Vector2(lx, hy).lerp(Vector2(lx - 18, top + 10), t)
		_stroke(img, a, a + Vector2(14, 0), Color(0.6, 0.6, 0.65), 1)
	var p := Vector2(lx - 2, top + 40)
	_person(img, p, Color(0.15, 0.45, 0.75), 1.0, p + Vector2(-20, -10))
	_rect(img, p + Vector2(-30, -18), p + Vector2(-18, -8), Color(0.95, 0.85, 0.2))
	_heart(img, Vector2(30, 34), 1.0, Color(0.9, 0.2, 0.35))


static func _draw_van(img: Image, rng: RandomNumberGenerator) -> void:
	var W := img.get_width()
	var H := img.get_height()
	# silnice
	_rect(img, Vector2(0, H - 46), Vector2(W, H - 10), Color(0.45, 0.45, 0.48))
	for x in range(10, W, 50):
		_stroke(img, Vector2(x, H - 28), Vector2(x + 24, H - 28), Color(0.97, 0.97, 0.9), 2)
	# stromky v dálce
	for k in 3:
		var tx := 30 + k * 110 + rng.randi_range(-10, 10)
		_stroke(img, Vector2(tx, H - 46), Vector2(tx, H - 80), Color(0.45, 0.3, 0.15), 3)
		_disc(img, Vector2(tx, H - 96), rng.randf_range(16, 22), Color(0.3, 0.62, 0.25))
	# dodávka
	var vx := rng.randi_range(70, 100)
	var vy := H - 40
	var body := Color(0.97, 0.97, 0.97) if rng.randf() < 0.5 else Color(0.3, 0.6, 0.9)
	_rect(img, Vector2(vx, vy - 70), Vector2(vx + 120, vy - 12), body)
	_rect(img, Vector2(vx + 120, vy - 50), Vector2(vx + 158, vy - 12), body)
	_rect(img, Vector2(vx + 124, vy - 46), Vector2(vx + 150, vy - 30), Color(0.55, 0.8, 1.0))
	# nápis firmy (čmáranice) a kapka
	_stroke(img, Vector2(vx + 14, vy - 46), Vector2(vx + 90, vy - 46), Color(0.15, 0.4, 0.75), 2)
	_stroke(img, Vector2(vx + 14, vy - 36), Vector2(vx + 70, vy - 36), Color(0.15, 0.4, 0.75), 1)
	_disc(img, Vector2(vx + 104, vy - 34), 7, Color(0.3, 0.7, 1.0))
	# žebřík na střeše
	_stroke(img, Vector2(vx + 6, vy - 76), Vector2(vx + 110, vy - 76), Color(0.6, 0.6, 0.65), 2)
	_stroke(img, Vector2(vx + 6, vy - 84), Vector2(vx + 110, vy - 84), Color(0.6, 0.6, 0.65), 2)
	for k in 8:
		var x := vx + 10 + k * 13
		_stroke(img, Vector2(x, vy - 84), Vector2(x, vy - 76), Color(0.6, 0.6, 0.65), 1)
	# kola
	for wx in [vx + 28, vx + 130]:
		_disc(img, Vector2(wx, vy - 10), 14, Color(0.15, 0.15, 0.17))
		_disc(img, Vector2(wx, vy - 10), 5, Color(0.75, 0.75, 0.78))
	# obláček a pták
	_disc(img, Vector2(60, 40), 16, Color(0.85, 0.9, 0.97))
	_disc(img, Vector2(80, 34), 20, Color(0.85, 0.9, 0.97))
	_disc(img, Vector2(102, 42), 14, Color(0.85, 0.9, 0.97))
	_sun(img, Vector2(W - 46, 44), 16)


static func _draw_dog(img: Image, rng: RandomNumberGenerator) -> void:
	var W := img.get_width()
	var H := img.get_height()
	_grass(img, rng, H - 22)
	# kytičky
	for k in 6:
		var fx := 20 + k * 52 + rng.randi_range(-8, 8)
		var fy := H - 26 - rng.randi_range(0, 10)
		_stroke(img, Vector2(fx, H - 22), Vector2(fx, fy), Color(0.2, 0.55, 0.2), 1)
		var fc := Color.from_hsv(rng.randf(), 0.7, 0.95)
		for a in 5:
			_disc(img, Vector2(fx, fy) + Vector2.from_angle(a * TAU / 5.0) * 5, 3, fc)
		_disc(img, Vector2(fx, fy), 2, Color(1.0, 0.85, 0.2))
	# Flíček – bílý pes s hnědými flíčky
	var c := Vector2(rng.randi_range(120, 150), H - 70)
	var fur := Color(0.97, 0.95, 0.9)
	var spot := Color(0.55, 0.35, 0.2)
	for lx in [-30, -16, 18, 30]:
		_stroke(img, c + Vector2(lx, 10), c + Vector2(lx, 34), fur.darkened(0.15), 3)
	_disc(img, c, 26, fur)
	_disc(img, c + Vector2(-14, -10), 8, spot)
	_disc(img, c + Vector2(10, 6), 6, spot)
	_disc(img, c + Vector2(-18, 0), 22, fur)
	_disc(img, c + Vector2(18, 0), 22, fur)
	var head := c + Vector2(48, -26)
	_disc(img, head, 20, fur)
	_disc(img, head + Vector2(-14, -10), 9, spot)
	_stroke(img, head + Vector2(-12, -12), head + Vector2(-20, 10), spot, 4)
	_disc(img, head + Vector2(6, -4), 3, Color(0.1, 0.1, 0.1))
	_disc(img, head + Vector2(18, 4), 4, Color(0.1, 0.1, 0.1))
	_stroke(img, head + Vector2(8, 10), head + Vector2(16, 12), Color(0.9, 0.3, 0.35), 2)
	# ocásek vrtí
	_stroke(img, c + Vector2(-40, -6), c + Vector2(-58, -30), fur.darkened(0.15), 3)
	_stroke(img, c + Vector2(-60, -26), c + Vector2(-66, -36), Color(0.4, 0.4, 0.4), 0)
	_stroke(img, c + Vector2(-54, -36), c + Vector2(-60, -44), Color(0.4, 0.4, 0.4), 0)
	# míček
	_disc(img, c + Vector2(100, 20), 11, Color(0.95, 0.3, 0.2))
	_stroke(img, c + Vector2(90, 20), c + Vector2(110, 20), Color(1, 1, 1), 1)
	# bouda
	_rect(img, Vector2(W - 82, H - 92), Vector2(W - 22, H - 24), Color(0.75, 0.45, 0.25))
	_stroke(img, Vector2(W - 90, H - 90), Vector2(W - 52, H - 122), Color(0.8, 0.2, 0.15), 3)
	_stroke(img, Vector2(W - 52, H - 122), Vector2(W - 14, H - 90), Color(0.8, 0.2, 0.15), 3)
	_disc(img, Vector2(W - 52, H - 44), 14, Color(0.25, 0.15, 0.1))
	_heart(img, Vector2(36, 36), 0.9, Color(0.9, 0.2, 0.35))
	_heart(img, Vector2(70, 26), 0.6, Color(0.95, 0.45, 0.6))


static func _draw_birds(img: Image, rng: RandomNumberGenerator) -> void:
	var W := img.get_width()
	var H := img.get_height()
	_grass(img, rng, H - 14)
	# velký strom
	var tx := rng.randi_range(90, 130)
	_rect(img, Vector2(tx - 14, H - 110), Vector2(tx + 14, H - 14), Color(0.5, 0.32, 0.16))
	_stroke(img, Vector2(tx, H - 100), Vector2(tx + 70, H - 140), Color(0.5, 0.32, 0.16), 4)
	_disc(img, Vector2(tx, H - 150), 58, Color(0.3, 0.62, 0.25))
	_disc(img, Vector2(tx - 48, H - 128), 34, Color(0.34, 0.66, 0.28))
	_disc(img, Vector2(tx + 50, H - 140), 38, Color(0.28, 0.58, 0.24))
	for k in 5:
		_disc(img, Vector2(tx + rng.randi_range(-60, 60), H - 150 + rng.randi_range(-40, 30)), 5, Color(0.9, 0.2, 0.2))
	# hnízdo na větvi s ptáčaty
	var n := Vector2(tx + 76, H - 148)
	_disc(img, n, 18, Color(0.55, 0.4, 0.22))
	for k in 6:
		_stroke(img, n + Vector2(-20, -2 + k * 3), n + Vector2(20, 2 + k * 2), Color(0.42, 0.28, 0.14), 0)
	for k in 3:
		var bp := n + Vector2(-10 + k * 10, -18)
		_disc(img, bp, 7, Color(0.95, 0.8, 0.3))
		_stroke(img, bp + Vector2(0, -6), bp + Vector2(3, -12), Color(1.0, 0.5, 0.1), 1)
		_stroke(img, bp + Vector2(-1, -3), bp + Vector2(-1, -3), Color(0.1, 0.1, 0.1), 0)
	# máma pták přilétá
	var m := Vector2(W - 60, 50)
	_disc(img, m, 12, Color(0.3, 0.45, 0.85))
	_disc(img, m + Vector2(-12, -4), 7, Color(0.3, 0.45, 0.85))
	_stroke(img, m + Vector2(-20, -4), m + Vector2(-28, -2), Color(1.0, 0.5, 0.1), 2)
	_stroke(img, m + Vector2(0, -6), m + Vector2(14, -24), Color(0.25, 0.38, 0.75), 3)
	_stroke(img, m + Vector2(-26, 0), m + Vector2(-34, 2), Color(0.45, 0.3, 0.15), 1)
	# letící „v“ ptáčci
	for k in 3:
		var b := Vector2(30 + k * 40, 30 + (k % 2) * 14)
		_stroke(img, b, b + Vector2(8, 6), Color(0.2, 0.2, 0.25), 1)
		_stroke(img, b + Vector2(8, 6), b + Vector2(16, 0), Color(0.2, 0.2, 0.25), 1)


static func _draw_rainbow(img: Image, rng: RandomNumberGenerator) -> void:
	var W := img.get_width()
	var H := img.get_height()
	var cols := [Color(0.9, 0.2, 0.2), Color(1.0, 0.55, 0.1), Color(1.0, 0.85, 0.1), Color(0.3, 0.7, 0.25), Color(0.25, 0.5, 0.9), Color(0.55, 0.3, 0.8)]
	var c := Vector2(W * 0.5, H + 30)
	for i in cols.size():
		var r := 190.0 - i * 9.0
		for a in 60:
			var t0 := PI + PI * a / 60.0
			var t1 := PI + PI * (a + 1) / 60.0
			_stroke(img, c + Vector2.from_angle(t0) * r, c + Vector2.from_angle(t1) * r, cols[i], 3)
	# mraky na koncích duhy
	for x in [26.0, W - 26.0]:
		_disc(img, Vector2(x - 12, H - 40), 16, Color(0.88, 0.92, 0.98))
		_disc(img, Vector2(x + 10, H - 46), 20, Color(0.88, 0.92, 0.98))
	# mrakodrap s gondolou a čističem
	var bx := rng.randi_range(130, 150)
	_rect(img, Vector2(bx, 40), Vector2(bx + 56, H - 10), Color(0.62, 0.66, 0.72))
	for row in 9:
		for col in 3:
			var wp := Vector2(bx + 6 + col * 17, 50 + row * 20)
			_rect(img, wp, wp + Vector2(11, 12), Color(0.45, 0.72, 0.98) if row < 5 else Color(0.55, 0.55, 0.5))
	_star(img, Vector2(bx + 12, 58), Color(1.0, 0.95, 0.4))
	_star(img, Vector2(bx + 46, 98), Color(1.0, 0.95, 0.4))
	var gy := 150
	_stroke(img, Vector2(bx + 10, 40), Vector2(bx + 10, gy), Color(0.3, 0.3, 0.3), 0)
	_stroke(img, Vector2(bx + 50, 40), Vector2(bx + 50, gy), Color(0.3, 0.3, 0.3), 0)
	_rect(img, Vector2(bx + 4, gy), Vector2(bx + 56, gy + 10), Color(0.95, 0.6, 0.15))
	_person(img, Vector2(bx + 30, gy - 22), Color(0.15, 0.45, 0.75), 0.7, Vector2(bx + 44, gy - 34))


static func _draw_family(img: Image, rng: RandomNumberGenerator) -> void:
	var W := img.get_width()
	var H := img.get_height()
	_grass(img, rng, H - 16)
	# velké okno, které se blýská
	var wx := rng.randi_range(170, 190)
	_rect(img, Vector2(wx, 40), Vector2(wx + 110, 150), Color(0.4, 0.7, 0.97))
	_stroke(img, Vector2(wx + 55, 40), Vector2(wx + 55, 150), Color(1, 1, 1), 2)
	_stroke(img, Vector2(wx, 95), Vector2(wx + 110, 95), Color(1, 1, 1), 2)
	_stroke(img, Vector2(wx - 6, 152), Vector2(wx + 116, 152), Color(0.6, 0.4, 0.25), 3)
	for k in 3:
		_star(img, Vector2(wx + 18 + k * 34, 60 + (k % 2) * 50), Color(1.0, 0.9, 0.2))
	# záclonky
	_stroke(img, Vector2(wx + 4, 42), Vector2(wx + 12, 148), Color(0.95, 0.5, 0.6), 3)
	_stroke(img, Vector2(wx + 106, 42), Vector2(wx + 98, 148), Color(0.95, 0.5, 0.6), 3)
	# rodina za ruce a čistič oken s mávající rukou
	var y := H - 56.0
	var shirts := [Color(0.85, 0.25, 0.3), Color(0.3, 0.7, 0.35), Color(0.95, 0.75, 0.2)]
	var xs := [30.0, 64.0, 92.0]
	var sizes := [1.0, 0.95, 0.7]
	for i in 3:
		_person(img, Vector2(xs[i], y + (1.0 - sizes[i]) * 30.0), shirts[i], sizes[i])
	_stroke(img, Vector2(42, y + 12), Vector2(52, y + 12), Color(1.0, 0.8, 0.65), 2)
	_stroke(img, Vector2(76, y + 12), Vector2(84, y + 16), Color(1.0, 0.8, 0.65), 2)
	var p := Vector2(wx - 22, y)
	_person(img, p, Color(0.15, 0.45, 0.75), 1.0, p + Vector2(22, -30))
	_rect(img, p + Vector2(18, -40), p + Vector2(30, -30), Color(0.95, 0.85, 0.2))
	_sun(img, Vector2(40, 40), 16)
	_heart(img, Vector2(120, 40), 0.8, Color(0.9, 0.2, 0.35))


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
	return {"waiting": waiting.duplicate(), "meter": meter, "next_at": next_at, "drawings": drawings.duplicate(), "counter": counter, "drawn": drawn}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	waiting = (d.get("waiting", {}) as Dictionary).duplicate()
	meter = int(d.get("meter", 0))
	next_at = int(d.get("next_at", 5))
	counter = int(d.get("counter", 0))
	drawn = int(d.get("drawn", drawings.size()))
	drawings = (d.get("drawings", []) as Array).duplicate()
	_build_gift()
	_rebuild_wall()
