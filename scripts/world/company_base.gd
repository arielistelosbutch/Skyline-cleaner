class_name CompanyBase
extends Node3D
## Firemní základna a dodávka (Etapa 5 – kam s penězi):
## * Dílna (base_workshop) – vybavení garáže, rychlonabíječka ve stojanu (2×).
## * Firemní hala (base_hall) – nová budova vedle garáže s nástěnkou zakázek,
##   stojanem s rychlonabíjením (3×) a bonusem +5 % ke všem odměnám.
## * Firemní dodávka (company_van) – parkuje u základny; cestovat se s ní dá
##   odkudkoli přes tablet (Firma) nebo u auta [E]. Roboti u hráče se cestou dobíjí.
## Vylepšení se kupují v obchodě (kategorie Firma); svět se po koupi sám přestaví.

const HALL_POS := Vector3(-47.0, 0.0, -15.5)
## Etapa 10: kancelář vedle garáže (průčelím k silnici) a zahrada za garáží.
const OFFICE_POS := Vector3(-22.3, 0.0, -19.0)
const OFFICE_SIZE := Vector2(7.0, 5.5)
const GARDEN_RECT := Rect2(-42.0, -30.0, 13.0, 10.0)
const VAN_POS := Vector3(-44.0, 0.0, -7.0)
const OLD_VAN_POS := Vector3(-44.0, 0.0, -8.6)  # do verze 7 (kvůli žebříkům na střeše ze starého uložení)
## Kam dodávka hráče odveze, když jede „na základnu".
const BASE_SPOT := Vector3(-34.0, 0.05, -7.6)
## Kde dodávka zaparkuje v cíli cesty: [poloha ve světě, natočení].
const VAN_SPOTS := {
	"zakladna": [VAN_POS, 0.05],
	"venkov": [VAN_POS, 0.05],
	"predmesti": [Suburb.ORIGIN + Vector3(-58.5, 0.0, -3.3), PI * 0.5],
	"mesto": [City.ORIGIN + Vector3(-10.0, 0.0, -4.8), PI * 0.5],
	"velkomesto": [Metropolis.ORIGIN + Metropolis.VAN_SPOT, PI * 0.5],
	"cesminova": [XmasStreet.ORIGIN + XmasStreet.VAN_SPOT, PI * 0.5],
	"vresna": [SpaTown.ORIGIN + SpaTown.VAN_SPOT, PI * 0.5],
}
const VAN_ROOF := 2.38
## Žebříky na střeše: x posun od osy dodávky.
const ROOF_X := [-0.45, 0.45]

var persist_id := "company_base"
var van_spot := "zakladna"

var garage: Node3D
var _workshop: Node3D
var _mixkit: Node3D
var _hall: Node3D
var _garden: Node3D
var _office: Node3D
var _trophies: Node3D
var _van: Node3D
var _van_labels: Array[Label3D] = []
var _van_charger: RobotCharger
const VAN_CHARGER_ID := "dodavka"
const VAN_CHARGER_Z := -2.76


static func create(parent: Node3D, g: Node3D) -> CompanyBase:
	var cb := CompanyBase.new()
	cb.name = "CompanyBase"
	cb.garage = g
	parent.add_child(cb)
	return cb


func _ready() -> void:
	add_to_group("company_base")
	add_to_group("persist")
	Events.inventory_changed.connect(refresh)
	Events.game_loaded.connect(refresh)
	Events.cosmetics_changed.connect(_repaint_van)
	Company.badge_earned.connect(func(_id): _rebuild_trophies())
	Events.game_loaded.connect(_rebuild_trophies)
	refresh()


## Přestaví základnu podle toho, co hráč vlastní.
func refresh() -> void:
	var ws := GameState.has_item("base_workshop")
	if ws and _workshop == null:
		_build_workshop()
	elif not ws and _workshop:
		_workshop.queue_free()
		_workshop = null
	var mk := GameState.has_item("mix_kit")
	if mk and _mixkit == null:
		_build_mixkit()
	elif not mk and _mixkit:
		_mixkit.queue_free()
		_mixkit = null
	var hall := GameState.has_item("base_hall")
	if hall and _hall == null:
		_build_hall()
	elif not hall and _hall:
		_hall.queue_free()
		_hall = null
	var gar := GameState.has_item("base_garden")
	if gar and _garden == null:
		_build_garden()
	elif not gar and _garden:
		_garden.queue_free()
		_garden = null
	var off := GameState.has_item("base_office")
	if off and _office == null:
		_build_office()
	elif not off and _office:
		_office.queue_free()
		_office = null
		_trophies = null
	if _office and GameState.has_item("base_trophies") != (_trophies != null):
		_rebuild_trophies()
	var van := GameState.has_item("company_van")
	if van and _van == null:
		_build_van()
	elif not van and _van:
		_van.queue_free()
		_van = null
		_van_charger = null
	for c in get_tree().get_nodes_in_group("robot_charger"):
		if c.has_method("refresh_title"):
			c.refresh_title()


# ------------------------------------------------------------------ dílna

func _build_workshop() -> void:
	_workshop = Node3D.new()
	_workshop.name = "Workshop"
	garage.add_child(_workshop)
	var b := MeshBuilder.new(80)
	var red := Color(0.75, 0.2, 0.18)
	var steel := Color(0.6, 0.62, 0.65)
	# nářaďová skříň v levém předním rohu
	b.add_box(Vector3(0.6, 1.8, 1.1), Vector3(-2.5, 0.9, 2.3), red)
	for k in 5:
		b.add_box(Vector3(0.02, 0.22, 0.95), Vector3(-2.19, 0.35 + k * 0.3, 2.3), red.darkened(0.25))
		b.add_box(Vector3(0.03, 0.03, 0.3), Vector3(-2.17, 0.4 + k * 0.3, 2.3), steel)
	# děrovaná deska s nářadím nad pracovním stolem
	b.add_box(Vector3(2.2, 0.9, 0.03), Vector3(-1.0, 1.65, -3.27), Color(0.78, 0.66, 0.5))
	for k in 7:
		var x := -1.95 + k * 0.32
		b.add_box(Vector3(0.05, 0.28 + (k % 3) * 0.08, 0.04), Vector3(x, 1.65, -3.23), [Color(0.95, 0.75, 0.15), Color(0.2, 0.5, 0.85), steel][k % 3])
	# zářivka pod stropem
	b.add_box(Vector3(1.6, 0.06, 0.18), Vector3(0, 2.75, 0), Color(0.95, 0.96, 0.98))
	# regál s krabicemi u pravé stěny vpředu
	b.add_box(Vector3(0.5, 1.6, 1.2), Vector3(2.55, 0.8, 2.2), steel)
	for k in 3:
		b.add_box(Vector3(0.4, 0.3, 0.5), Vector3(2.55, 0.35 + k * 0.5, 2.0), Color(0.72, 0.56, 0.36))
		b.add_box(Vector3(0.4, 0.25, 0.45), Vector3(2.55, 0.33 + k * 0.5, 2.55), Color(0.72, 0.56, 0.36).darkened(0.1))
	b.to_instance(_workshop, "WorkshopMesh")
	var body := StaticBody3D.new()
	_workshop.add_child(body)
	for pair in [[Vector3(0.6, 1.8, 1.1), Vector3(-2.5, 0.9, 2.3)], [Vector3(0.5, 1.6, 1.2), Vector3(2.55, 0.8, 2.2)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = pair[0]
		cs.shape = bs
		cs.position = pair[1]
		body.add_child(cs)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, 0)
	lamp.light_energy = 0.8
	lamp.omni_range = 6.0
	lamp.light_color = Color(0.95, 0.97, 1.0)
	_workshop.add_child(lamp)
	var sign := Label3D.new()
	sign.text = "DÍLNA"
	sign.font_size = 40
	sign.pixel_size = 0.005
	sign.outline_size = 8
	sign.outline_modulate = Color(0.3, 0.12, 0.1)
	sign.position = Vector3(-1.0, 2.3, -3.24)
	_workshop.add_child(sign)
	Props.board_behind(sign, Color(0.3, 0.12, 0.1))


## Míchací sada na pracovním stole: stojánek s lahvičkami složek, odměrka, nálevka a váha.
func _build_mixkit() -> void:
	_mixkit = Node3D.new()
	_mixkit.name = "MixKit"
	garage.add_child(_mixkit)
	var b := MeshBuilder.new(83)
	var top := 0.99
	var wood := Color(0.55, 0.38, 0.24)
	# stojánek
	b.add_box(Vector3(0.5, 0.02, 0.16), Vector3(-1.85, top + 0.01, -3.05), wood)
	b.add_box(Vector3(0.5, 0.12, 0.02), Vector3(-1.85, top + 0.07, -3.13), wood.darkened(0.15))
	var cols := [Color(0.3, 0.6, 0.95), Color(0.94, 0.96, 1.0), Color(0.96, 0.86, 0.55), Color(1.0, 0.72, 0.18), Color(0.72, 0.45, 1.0)]
	for k in 5:
		var x := -2.05 + k * 0.1
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.06, 0.12, 0.06)), Vector3(x, top + 0.08, -3.05)), cols[k], 0.0)
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.03, 0.03, 0.03)), Vector3(x, top + 0.155, -3.05)), Color(0.2, 0.2, 0.22), 0.0)
		b.add_box(Vector3(0.045, 0.035, 0.003), Vector3(x, top + 0.08, -3.019), Color(0.98, 0.97, 0.92), Basis.IDENTITY, 0.0)
	# odměrka s tekutinou
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.09, 0.14, 0.09)), Vector3(-1.5, top + 0.07, -2.85)), Color(0.85, 0.92, 0.95), 0.0)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.082, 0.07, 0.082)), Vector3(-1.5, top + 0.035, -2.85)), Color(0.45, 0.75, 0.9), 0.0)
	for k in 4:
		b.add_box(Vector3(0.02, 0.003, 0.003), Vector3(-1.5, top + 0.03 + k * 0.025, -2.804), Color(0.2, 0.3, 0.4), Basis.IDENTITY, 0.0)
	# nálevka a kuchyňská váha
	b.add("cone7", Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(0.09, 0.08, 0.09)), Vector3(-1.62, top + 0.06, -2.72)), Color(0.95, 0.5, 0.2))
	b.add_box(Vector3(0.18, 0.03, 0.16), Vector3(-2.05, top + 0.015, -2.75), Color(0.92, 0.92, 0.9))
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.15, 0.008, 0.15)), Vector3(-2.05, top + 0.034, -2.75)), Color(0.75, 0.78, 0.8), 0.0)
	b.add_box(Vector3(0.07, 0.02, 0.004), Vector3(-2.05, top + 0.018, -2.668), Color(0.3, 0.7, 0.4), Basis.IDENTITY, 0.0)
	# prázdné lahve s rozprašovačem na vlastní směsi
	for k in 3:
		var x := -1.32 + k * 0.08
		b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.06, 0.13, 0.045)), Vector3(x, top + 0.065, -3.08)), Color(0.9, 0.93, 0.95), 0.0)
		b.add_box(Vector3(0.03, 0.03, 0.06), Vector3(x, top + 0.145, -3.095), Color(0.25, 0.25, 0.28), Basis.IDENTITY, 0.0)
	b.to_instance(_mixkit, "MixKitMesh")
	var sign := Label3D.new()
	sign.text = "LABORATOŘ"
	sign.font_size = 28
	sign.pixel_size = 0.004
	sign.outline_size = 6
	sign.modulate = Color(0.95, 0.9, 1.0)
	sign.outline_modulate = Color(0.25, 0.15, 0.35)
	sign.position = Vector3(-1.85, top + 0.24, -3.12)
	_mixkit.add_child(sign)


# ------------------------------------------------------------------ hala

func _build_hall() -> void:
	var spec := {
		"name": "CompanyHall", "position": HALL_POS, "width": 8.0, "depth": 7.0,
		"found_h": 0.12, "wall_h": 3.6, "roof_h": 0.9, "seed": 81,
		"wall_color": Color(0.9, 0.92, 0.94), "roof_color": Color(0.25, 0.45, 0.6),
		"trim_color": Color(0.25, 0.55, 0.75), "interior": true, "interior_color": Color(0.92, 0.93, 0.92),
		"floor_color": Color(0.6, 0.62, 0.63), "chimney": false,
		"openings": [
			{"side": "front", "type": "opening", "u": -0.8, "width": 3.8, "height": 3.1, "sill": 0.0},
			{"side": "front", "u": 2.7, "width": 1.3, "height": 1.2, "sill": 1.2},
			{"side": "left", "u": 0.0, "width": 2.4, "height": 1.2, "sill": 1.4},
			{"side": "right", "u": 0.0, "width": 2.4, "height": 1.2, "sill": 1.4},
		],
		"door_step": false,
		"interior_light": Vector3(0, 3.2, 0),
	}
	_hall = HouseBuilder.build(get_parent(), spec)
	var b := MeshBuilder.new(82)
	# nástěnka zakázek a pracovní pult
	b.add_box(Vector3(1.5, 1.0, 0.04), Vector3(2.4, 1.6, -3.26), Color(0.7, 0.55, 0.4))
	for k in 6:
		b.add_box(Vector3(0.3, 0.36, 0.01), Vector3(1.85 + (k % 3) * 0.48, 1.4 + (k / 3) * 0.42, -3.23), Color(0.98, 0.96, 0.85) if k % 2 == 0 else Color(0.85, 0.95, 0.98), Basis(Vector3.FORWARD, (k - 2) * 0.05), 0.0)
	b.add_box(Vector3(2.4, 0.08, 0.8), Vector3(-2.6, 0.95, 1.8), Color(0.55, 0.4, 0.26))
	b.add_box(Vector3(2.3, 0.9, 0.7), Vector3(-2.6, 0.45, 1.8), Color(0.25, 0.45, 0.6))
	# barevné pruhy na podlaze (místo pro dodávku)
	for sx: float in [-2.6, 1.0]:
		b.add_box(Vector3(0.12, 0.01, 5.0), Vector3(sx, 0.125, 0.5), Color(0.95, 0.8, 0.2), Basis.IDENTITY, 0.0)
	b.to_instance(_hall, "HallMesh")
	var body := StaticBody3D.new()
	_hall.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 1.0, 0.8)
	cs.shape = bs
	cs.position = Vector3(-2.6, 0.5, 1.8)
	body.add_child(cs)
	RobotCharger.build(_hall, Vector3(-0.9, 0.12, -3.28), 0.0, "hala")
	var board := SimpleInteractable.create("[E] Nástěnka zakázek – všechny oblasti", func(_p): get_tree().call_group("ui_root", "open_tablet_section", "zakazky_vse"), Vector3(1.5, 1.0, 0.2), Vector3(2.4, 1.6, -3.2))
	_hall.add_child(board)
	var lbl := Label3D.new()
	lbl.text = "ZAKÁZKY"
	lbl.font_size = 30
	lbl.pixel_size = 0.004
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.25, 0.2, 0.15)
	lbl.position = Vector3(2.4, 2.2, -3.22)
	_hall.add_child(lbl)
	var sign := Label3D.new()
	sign.text = "CLEAR VIEW s.r.o."
	sign.font_size = 72
	sign.pixel_size = 0.007
	sign.outline_size = 12
	sign.outline_modulate = Color(0.15, 0.35, 0.5)
	sign.position = Vector3(0, 4.2, 3.62)
	_hall.add_child(sign)
	Props.board_behind(sign, Color(0.15, 0.35, 0.5), Vector2(0.2, 0.1), 0.05, Color(0.9, 0.92, 0.94))
	WorldMap.add_rect(Rect2(HALL_POS.x - 4.0, HALL_POS.z - 3.5, 8.0, 7.0), Color(0.25, 0.45, 0.6), "Hala")


# ------------------------------------------------------------------ zahrada (Etapa 10)

func _build_garden() -> void:
	_garden = Node3D.new()
	_garden.name = "CompanyGarden"
	get_parent().add_child(_garden)
	var r := GARDEN_RECT
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var b := MeshBuilder.new(91)
	var body := StaticBody3D.new()
	_garden.add_child(body)
	var fence := Color(0.95, 0.94, 0.9)
	var gate_x := -30.5
	# laťkový plot, branka u garáže (z jihu)
	Props.picket_fence(b, body, Vector3(x0, 0, z1), Vector3(x1, 0, z1), fence, gate_x - x0, 1.3)
	Props.picket_fence(b, body, Vector3(x0, 0, z0), Vector3(x1, 0, z0), fence)
	Props.picket_fence(b, body, Vector3(x0, 0, z0), Vector3(x0, 0, z1), fence)
	Props.picket_fence(b, body, Vector3(x1, 0, z0), Vector3(x1, 0, z1), fence)
	# cestička z dlaždic od garáže brankou až k lavičce
	var stone := Color(0.7, 0.68, 0.64)
	var k := 0
	var z := -11.6
	while z > z0 + 2.2:
		var x := gate_x if z > z1 - 1.0 else lerpf(gate_x, -35.5, clampf((z1 - 1.0 - z) / 4.0, 0.0, 1.0))
		b.add_box(Vector3(0.75, 0.05, 0.5), Vector3(x + (0.08 if k % 2 == 0 else -0.08), 0.025, z), stone.darkened(0.05 * (k % 3)), Basis(Vector3.UP, 0.08 * ((k % 3) - 1)), 0.0)
		z -= 0.68
		k += 1
	# vyvýšené záhony se zeleninou
	var wood := Color(0.55, 0.38, 0.22)
	var soil := Color(0.32, 0.22, 0.14)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in 3:
		var c := Vector3(x0 + 2.2, 0, z1 - 2.0 - i * 2.4)
		b.add_box(Vector3(2.6, 0.4, 1.3), c + Vector3(0, 0.2, 0), wood)
		b.add_box(Vector3(2.45, 0.04, 1.15), c + Vector3(0, 0.41, 0), soil, Basis.IDENTITY, 0.0)
		_col(body, Vector3(2.6, 0.4, 1.3), c + Vector3(0, 0.2, 0))
		for j in 5:
			for row in 2:
				var p := c + Vector3(-1.0 + j * 0.5, 0.43, -0.3 + row * 0.6)
				match i:
					0:  # zelí
						b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.3, 0.22, 0.3)), p + Vector3(0, 0.1, 0)), Color(0.45, 0.68, 0.35).lerp(Color(0.6, 0.78, 0.45), rng.randf()))
					1:  # mrkev – nať
						for q in 3:
							b.add("cone7", Transform3D(Basis(Vector3.FORWARD, (q - 1) * 0.35).scaled(Vector3(0.05, 0.25, 0.05)), p + Vector3((q - 1) * 0.04, 0.12, 0)), Color(0.35, 0.62, 0.25))
					2:  # salát a ředkvičky
						if row == 0:
							b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.24, 0.13, 0.24)), p + Vector3(0, 0.06, 0)), Color(0.62, 0.82, 0.4))
						else:
							b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.08, 0.08, 0.08)), p + Vector3(0, 0.03, 0)), Color(0.85, 0.2, 0.3))
							b.add("cone7", Transform3D(Basis.from_scale(Vector3(0.05, 0.14, 0.05)), p + Vector3(0, 0.12, 0)), Color(0.4, 0.66, 0.3))
	# rajčata u plotu
	for i in 4:
		Props.tomato_plant(b, Vector3(x0 + 0.6, 0, z0 + 1.2 + i * 0.9), rng)
	# jabloň
	var tree := Vector3(x1 - 3.0, 0, z0 + 3.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.22, 2.0, 0.22)), tree + Vector3(0, 1.0, 0)), Color(0.42, 0.3, 0.2))
	_col(body, Vector3(0.35, 2.0, 0.35), tree + Vector3(0, 1.0, 0))
	for q in 6:
		var a := q * TAU / 6.0
		var off := Vector3(cos(a) * 0.8, 2.5 + (q % 2) * 0.4, sin(a) * 0.8)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3(1.3, 1.1, 1.3)), tree + off), Color(0.38, 0.6, 0.28).lerp(Color(0.5, 0.7, 0.3), (q % 3) / 3.0))
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(1.6, 1.3, 1.6)), tree + Vector3(0, 3.1, 0)), Color(0.42, 0.64, 0.3))
	for q in 14:
		var a2 := q * 2.399
		var rr := 1.05 + (q % 3) * 0.2
		b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.13, 0.13, 0.13)), tree + Vector3(cos(a2) * rr, 2.2 + (q % 5) * 0.32, sin(a2) * rr)), Color(0.85, 0.15, 0.12))
	# kvetoucí záhon podél plotu u branky
	var flowers := [Color(0.95, 0.4, 0.55), Color(0.98, 0.85, 0.25), Color(0.6, 0.45, 0.9), Color(1, 1, 1), Color(0.95, 0.55, 0.2)]
	b.add_box(Vector3(5.5, 0.06, 0.9), Vector3(x0 + 3.6, 0.03, z1 - 0.6), soil, Basis.IDENTITY, 0.0)
	for q in 26:
		var fp := Vector3(x0 + 1.0 + q * 0.21, 0, z1 - 0.6 + (0.22 if q % 2 == 0 else -0.22))
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.02, 0.35, 0.02)), fp + Vector3(0, 0.18, 0)), Color(0.3, 0.55, 0.25))
		b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.12, 0.08, 0.12)), fp + Vector3(0, 0.38, 0)), flowers[q % flowers.size()])
	# krmítko na sloupku
	var feeder := Vector3(x1 - 1.2, 0, z1 - 1.5)
	b.add_box(Vector3(0.08, 1.5, 0.08), feeder + Vector3(0, 0.75, 0), wood)
	b.add_box(Vector3(0.5, 0.04, 0.5), feeder + Vector3(0, 1.5, 0), wood)
	b.add_box(Vector3(0.4, 0.06, 0.4), feeder + Vector3(0, 1.54, 0), Color(0.85, 0.75, 0.45))
	for sx: float in [-0.22, 0.22]:
		b.add_box(Vector3(0.04, 0.3, 0.04), feeder + Vector3(sx, 1.66, 0.22), wood)
		b.add_box(Vector3(0.04, 0.3, 0.04), feeder + Vector3(sx, 1.66, -0.22), wood)
	b.add("prism", Transform3D(Basis.from_scale(Vector3(0.62, 0.22, 0.62)), feeder + Vector3(0, 1.9, 0)), Color(0.62, 0.25, 0.2))
	# kompost a kolečko
	var comp := Vector3(x0 + 1.0, 0, z0 + 6.2)
	for q in 4:
		b.add_box(Vector3(1.2, 0.12, 0.06), comp + Vector3(0, 0.12 + q * 0.18, 0.6), wood)
		b.add_box(Vector3(1.2, 0.12, 0.06), comp + Vector3(0, 0.12 + q * 0.18, -0.6), wood)
		b.add_box(Vector3(0.06, 0.12, 1.2), comp + Vector3(0.6, 0.12 + q * 0.18, 0), wood)
	b.add_box(Vector3(1.1, 0.5, 1.1), comp + Vector3(0, 0.25, 0), Color(0.36, 0.26, 0.16))
	_col(body, Vector3(1.3, 0.8, 1.3), comp + Vector3(0, 0.4, 0))
	var wb := Transform3D(Basis(Vector3.UP, 0.6), Vector3(x0 + 5.0, 0, z0 + 6.5))
	b.add_box(Vector3(0.6, 0.25, 0.9), wb * Vector3(0, 0.42, 0), Color(0.25, 0.55, 0.45), wb.basis)
	b.add("cyl10", Transform3D(wb.basis * Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.28, 0.06, 0.28)), wb * Vector3(0, 0.15, 0.55)), Color(0.15, 0.15, 0.15))
	for sx: float in [-0.25, 0.25]:
		b.add_box(Vector3(0.04, 0.04, 0.9), wb * Vector3(sx, 0.32, -0.45), wood, wb.basis)
	# konev
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.2, 0.25, 0.2)), Vector3(x0 + 3.6, 0.125, z1 - 3.2)), Color(0.3, 0.6, 0.4))
	b.add("cyl6", Transform3D(Basis(Vector3.FORWARD, -0.9) * Basis.from_scale(Vector3(0.03, 0.3, 0.03)), Vector3(x0 + 3.78, 0.25, z1 - 3.2)), Color(0.3, 0.6, 0.4))
	# lavička s výhledem k rybníku a stolek s termoskou
	var bench := Transform3D(Basis(Vector3.UP, PI), Vector3(-35.5, 0, z0 + 1.3))
	Props.bench(b, bench)
	_col(body, Vector3(1.6, 0.5, 0.5), bench.origin + Vector3(0, 0.25, 0))
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.5, 0.05, 0.5)), bench.origin + Vector3(1.3, 0.55, 0)), wood)
	b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.06, 0.55, 0.06)), bench.origin + Vector3(1.3, 0.27, 0)), wood.darkened(0.2))
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.08, 0.28, 0.08)), bench.origin + Vector3(1.25, 0.72, 0.05)), Color(0.75, 0.2, 0.2))
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.07, 0.08, 0.07)), bench.origin + Vector3(1.42, 0.62, -0.08)), Color(0.95, 0.95, 0.92))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(Mats.vc_snow())
	mi.name = "GardenMesh"
	_garden.add_child(mi)
	var sit := SimpleInteractable.create("[E] Posedět na lavičce a dát si kafe z termosky", _sit_bench, Vector3(1.6, 0.9, 0.7), bench.origin + Vector3(0, 0.5, 0))
	_garden.add_child(sit)
	Props.sign_post(_garden, Vector3(gate_x - 1.6, 0, z1 + 0.4), 0.0, "Zahrada firmy", false)
	WorldMap.add_rect(r, Color(0.45, 0.7, 0.35), "Zahrada")


func _col(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)


## Lavička: chvilka odpočinku. V noci (nebo pozdě večer) se počká do rána.
func _sit_bench(_p) -> void:
	Audio.play("cloth", -10.0, 0.8)
	if not Settings.day_cycle:
		Events.toast("Chvilka klidu na lavičce. Rybník se třpytí a Flíček leží u nohou.", "info")
		return
	var h := GameState.clock
	if h >= 20.0 or h < 6.0:
		if h >= 20.0:
			GameState.day += 1
		GameState.clock = 7.0
		Events.toast("Posedíš pod hvězdami… a najednou je ráno. Dobré ráno, firmo!", "info")
	else:
		GameState.clock = minf(h + 1.0, 23.9)
		Events.toast("Kafe z termosky a chvilka klidu – hodina utekla jako voda.", "info")


# ------------------------------------------------------------------ kancelář (Etapa 10)

func _build_office() -> void:
	var w := OFFICE_SIZE.x
	var d := OFFICE_SIZE.y
	var spec := {
		"name": "CompanyOffice", "position": OFFICE_POS, "width": w, "depth": d,
		"found_h": 0.12, "wall_h": 3.0, "roof_h": 0.7, "seed": 95,
		"wall_color": Color(0.95, 0.93, 0.88), "roof_color": Color(0.25, 0.45, 0.6),
		"trim_color": Color(0.25, 0.55, 0.75), "interior": true, "interior_color": Color(0.94, 0.92, 0.86),
		"floor_color": Color(0.62, 0.45, 0.3), "chimney": false,
		"openings": [
			{"side": "front", "type": "opening", "u": -2.3, "width": 1.1, "height": 2.25, "sill": 0.0},
			{"side": "front", "u": 0.9, "width": 3.2, "height": 1.7, "sill": 0.75},
			{"side": "left", "u": 0.0, "width": 1.6, "height": 1.3, "sill": 1.0},
			{"side": "right", "u": 0.6, "width": 1.6, "height": 1.3, "sill": 1.0},
		],
		"door_step": false,
		"interior_light": Vector3(0, 2.7, 0),
	}
	_office = HouseBuilder.build(get_parent(), spec)
	var b := MeshBuilder.new(96)
	var body := StaticBody3D.new()
	_office.add_child(body)
	var fy := 0.12
	var wood := Color(0.55, 0.38, 0.24)
	var dark := Color(0.2, 0.22, 0.25)
	var bz := -d * 0.5 + 0.2
	# koberec
	b.add_box(Vector3(3.2, 0.01, 2.2), Vector3(0.6, fy + 0.005, 0.3), Color(0.3, 0.5, 0.62), Basis.IDENTITY, 0.0)
	# pracovní stůl s počítačem u levé stěny
	var desk := Vector3(-2.4, fy, -0.9)
	b.add_box(Vector3(1.0, 0.05, 1.8), desk + Vector3(0, 0.75, 0), wood)
	for sz: float in [-0.82, 0.82]:
		b.add_box(Vector3(0.9, 0.73, 0.05), desk + Vector3(0, 0.37, sz), wood.darkened(0.15))
	b.add_box(Vector3(0.05, 0.35, 0.55), desk + Vector3(-0.38, 1.0, 0), dark)
	b.add_box(Vector3(0.03, 0.32, 0.5), desk + Vector3(-0.35, 1.0, 0), Color(0.45, 0.75, 0.95), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.08, 0.2, 0.08), desk + Vector3(-0.4, 0.85, 0), dark)
	b.add_box(Vector3(0.18, 0.02, 0.45), desk + Vector3(0.05, 0.785, 0), Color(0.85, 0.86, 0.88))
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.08, 0.1, 0.08)), desk + Vector3(0.1, 0.83, 0.55)), Color(0.95, 0.95, 0.92))
	_col(body, Vector3(1.0, 0.8, 1.8), desk + Vector3(0, 0.4, 0))
	# kancelářská židle
	var ch := desk + Vector3(0.75, 0, 0.1)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.5, 0.08, 0.5)), ch + Vector3(0, 0.48, 0)), Color(0.2, 0.35, 0.5))
	b.add_box(Vector3(0.08, 0.55, 0.45), ch + Vector3(0.25, 0.8, 0), Color(0.2, 0.35, 0.5))
	b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.05, 0.42, 0.05)), ch + Vector3(0, 0.23, 0)), dark)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.5, 0.03, 0.5)), ch + Vector3(0, 0.03, 0)), dark)
	# kartotéka
	b.add_box(Vector3(0.5, 1.3, 0.6), Vector3(-3.05, fy + 0.65, 1.2), Color(0.6, 0.63, 0.66))
	for q in 3:
		b.add_box(Vector3(0.02, 0.3, 0.45), Vector3(-2.79, fy + 0.28 + q * 0.42, 1.2), Color(0.5, 0.53, 0.56))
	_col(body, Vector3(0.5, 1.3, 0.6), Vector3(-3.05, fy + 0.65, 1.2))
	# pult s kávovarem v levém předním rohu
	b.add_box(Vector3(0.6, 0.9, 0.8), Vector3(-3.0, fy + 0.45, 2.1), wood.darkened(0.1))
	b.add_box(Vector3(0.3, 0.4, 0.3), Vector3(-3.0, fy + 1.1, 2.0), Color(0.15, 0.15, 0.17))
	b.add_box(Vector3(0.12, 0.06, 0.05), Vector3(-2.85, fy + 1.0, 2.0), Color(0.75, 0.75, 0.78))
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.08, 0.1, 0.08)), Vector3(-3.0, fy + 0.95, 2.35)), Color(0.85, 0.25, 0.2))
	_col(body, Vector3(0.6, 0.9, 0.8), Vector3(-3.0, fy + 0.45, 2.1))
	# gauč u pravé stěny a stolek
	var so := Vector3(3.0, fy, 0.9)
	b.add_box(Vector3(0.9, 0.42, 2.2), so + Vector3(0, 0.21, 0), Color(0.82, 0.55, 0.3))
	b.add_box(Vector3(0.25, 0.5, 2.2), so + Vector3(0.33, 0.62, 0), Color(0.78, 0.5, 0.27))
	for sz: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.9, 0.3, 0.2), so + Vector3(0, 0.55, sz), Color(0.78, 0.5, 0.27))
	b.add_box(Vector3(0.4, 0.3, 0.4), so + Vector3(-0.1, 0.55, 0.45), Color(0.95, 0.88, 0.5), Basis(Vector3.UP, 0.3))
	_col(body, Vector3(0.9, 0.9, 2.2), so + Vector3(0, 0.45, 0))
	b.add_box(Vector3(0.6, 0.05, 1.0), so + Vector3(-1.0, 0.42, 0), wood)
	for q in 4:
		b.add_box(Vector3(0.05, 0.4, 0.05), so + Vector3(-1.25 + (q % 2) * 0.5, 0.2, -0.45 + (q / 2) * 0.9), wood.darkened(0.2))
	b.add_box(Vector3(0.25, 0.03, 0.32), so + Vector3(-1.0, 0.46, 0.2), Color(0.9, 0.3, 0.3), Basis(Vector3.UP, 0.4))
	# květiny v rozích
	for pp: Vector3 in [Vector3(3.05, fy, -2.25), Vector3(-1.2, fy, 2.35), Vector3(2.9, fy, 2.35)]:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.36, 0.4, 0.36)), pp + Vector3(0, 0.2, 0)), Color(0.85, 0.5, 0.35))
		for q in 5:
			var a := q * TAU / 5.0
			b.add("cone7", Transform3D(Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), 0.45).scaled(Vector3(0.12, 0.7, 0.12)), pp + Vector3(cos(a) * 0.12, 0.65, sin(a) * 0.12)), Color(0.25, 0.55, 0.3))
	# na zdech: hodiny, rámečky s fotkami a logo firmy
	b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.4, 0.04, 0.4)), Vector3(-1.4, fy + 2.3, bz - 0.12)), Color(0.97, 0.97, 0.95))
	b.add_box(Vector3(0.02, 0.14, 0.01), Vector3(-1.4, fy + 2.34, bz - 0.09), dark, Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.1, 0.02, 0.01), Vector3(-1.36, fy + 2.3, bz - 0.09), dark, Basis.IDENTITY, 0.0)
	for q in 3:
		b.add_box(Vector3(0.02, 0.4, 0.55), Vector3(-w * 0.5 + 0.16, fy + 1.6 + (q % 2) * 0.15, -1.7 + q * 0.7), [Color(0.4, 0.6, 0.8), Color(0.85, 0.7, 0.4), Color(0.5, 0.75, 0.5)][q], Basis.IDENTITY, 0.0)
	b.to_instance(_office, "OfficeMesh")
	var logo := Label3D.new()
	logo.text = "CLEAR VIEW"
	logo.font_size = 48
	logo.pixel_size = 0.004
	logo.outline_size = 6
	logo.modulate = Color(0.2, 0.45, 0.62)
	logo.outline_modulate = Color(1, 1, 1)
	logo.position = Vector3(-1.4, fy + 1.75, bz - 0.11)
	_office.add_child(logo)
	var sign := Label3D.new()
	sign.text = "KANCELÁŘ · CLEAR VIEW"
	sign.font_size = 56
	sign.pixel_size = 0.005
	sign.outline_size = 10
	sign.outline_modulate = Color(0.15, 0.35, 0.5)
	sign.position = Vector3(0, 3.35, d * 0.5 + 0.06)
	_office.add_child(sign)
	Props.board_behind(sign, Color(0.15, 0.35, 0.5), Vector2(0.18, 0.08), 0.05, Color(0.95, 0.93, 0.88))
	var pc := SimpleInteractable.create("[E] Počítač – pracovní tablet", func(_p): get_tree().call_group("ui_root", "open_tablet"), Vector3(0.6, 0.5, 0.8), desk + Vector3(-0.2, 1.0, 0))
	_office.add_child(pc)
	# dlážděná cestička ke chodníku
	var pb := MeshBuilder.new(97)
	var zz := d * 0.5 + 0.4
	var k := 0
	while zz < -5.2 - OFFICE_POS.z:
		pb.add_box(Vector3(1.1, 0.04, 0.55), Vector3(-2.3, 0.02, zz), Color(0.72, 0.7, 0.66).darkened(0.04 * (k % 3)), Basis.IDENTITY, 0.0)
		zz += 0.62
		k += 1
	pb.to_instance(_office, "OfficePath")
	WorldMap.add_rect(Rect2(OFFICE_POS.x - w * 0.5, OFFICE_POS.z - d * 0.5, w, d), Color(0.25, 0.45, 0.6), "Kancelář")
	_trophies = null
	_rebuild_trophies()


## Vitrína trofejí v kanceláři: za každý získaný odznak trofej podle stupně.
func _rebuild_trophies() -> void:
	if _trophies:
		_trophies.queue_free()
		_trophies = null
	if _office == null or not is_instance_valid(_office) or not GameState.has_item("base_trophies"):
		return
	_trophies = Node3D.new()
	_trophies.name = "TrophyCase"
	_office.add_child(_trophies)
	var fy := 0.12
	var cz := -OFFICE_SIZE.y * 0.5 + 0.42
	var cx := 1.2
	var W := 2.6
	var H := 2.1
	var D := 0.42
	var b := MeshBuilder.new(98)
	var frame := Color(0.32, 0.22, 0.14)
	# skříň: záda, dno, strop, boky, police
	b.add_box(Vector3(W, H, 0.04), Vector3(cx, fy + H * 0.5, cz - D * 0.5), Color(0.2, 0.32, 0.42))
	b.add_box(Vector3(W, 0.12, D), Vector3(cx, fy + 0.06, cz), frame)
	b.add_box(Vector3(W, 0.08, D), Vector3(cx, fy + H - 0.04, cz), frame)
	for sx: float in [-1, 1]:
		b.add_box(Vector3(0.06, H, D), Vector3(cx + sx * (W * 0.5 - 0.03), fy + H * 0.5, cz), frame)
	var shelves := 4
	var per := 8
	for s in shelves:
		var y := fy + 0.12 + s * 0.48
		b.add_box(Vector3(W - 0.1, 0.03, D - 0.04), Vector3(cx, y, cz), Color(0.85, 0.9, 0.92))
	# trofeje v pořadí odznaků (pozice se nemění, prázdné místo = zatím nezískaný)
	var cols := [Color(0.78, 0.48, 0.24), Color(0.82, 0.84, 0.88), Color(0.98, 0.78, 0.22)]
	var tb := MeshBuilder.new(99)
	for i in Company.BADGES.size():
		var bd: Dictionary = Company.BADGES[i]
		if not Company.has_badge(str(bd["id"])):
			continue
		var s := i / per
		var j := i % per
		if s >= shelves:
			break
		var p := Vector3(cx - W * 0.5 + 0.2 + j * ((W - 0.4) / (per - 1)), fy + 0.135 + s * 0.48, cz + 0.02)
		var tier := int(bd["tier"])
		var c: Color = cols[tier - 1]
		tb.add_box(Vector3(0.14, 0.05, 0.1), p + Vector3(0, 0.025, 0), Color(0.25, 0.2, 0.18))
		if tier == 1:
			# medaile na stojánku se stuhou
			tb.add_box(Vector3(0.02, 0.12, 0.02), p + Vector3(0, 0.1, -0.02), Color(0.25, 0.2, 0.18))
			tb.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.12, 0.02, 0.12)), p + Vector3(0, 0.2, 0.0)), c)
			tb.add_box(Vector3(0.06, 0.1, 0.01), p + Vector3(0, 0.3, -0.005), Color(0.2, 0.4, 0.75), Basis.IDENTITY, 0.0)
		else:
			var sc := 1.0 if tier == 2 else 1.3
			tb.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.025, 0.1, 0.025) * sc), p + Vector3(0, 0.1 * sc, 0)), c)
			tb.add("cone7", Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(0.13, 0.14, 0.13) * sc), p + Vector3(0, 0.21 * sc, 0)), c)
			tb.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.13, 0.02, 0.13) * sc), p + Vector3(0, 0.28 * sc, 0)), c.lightened(0.15))
			if tier == 3:
				for hx: float in [-1, 1]:
					tb.add("cyl10", Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(0.04, 0.02, 0.04)), p + Vector3(hx * 0.1, 0.27, 0)), c)
	b.to_instance(_trophies, "CaseMesh")
	var tmi := MeshInstance3D.new()
	tmi.name = "Trophies"
	tmi.mesh = tb.commit(Mats.vc_glossy())
	_trophies.add_child(tmi)
	# sklo vpředu
	var glass := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(W - 0.12, H - 0.2)
	glass.mesh = qm
	glass.material_override = Mats.glass_static()
	glass.position = Vector3(cx, fy + H * 0.5, cz + D * 0.5 + 0.005)
	_trophies.add_child(glass)
	var light := OmniLight3D.new()
	light.position = Vector3(cx, fy + H - 0.2, cz + 0.1)
	light.light_energy = 0.5
	light.omni_range = 2.2
	light.light_color = Color(1.0, 0.95, 0.85)
	_trophies.add_child(light)
	var plate := Label3D.new()
	plate.text = "Odznaky firmy: %d / %d" % [Company.badges.size(), Company.BADGES.size()]
	plate.font_size = 28
	plate.pixel_size = 0.003
	plate.modulate = Color(0.95, 0.85, 0.55)
	plate.outline_size = 4
	plate.outline_modulate = Color(0.2, 0.15, 0.1)
	plate.position = Vector3(cx, fy + 0.06, cz + D * 0.5 + 0.012)
	_trophies.add_child(plate)
	var body := StaticBody3D.new()
	_trophies.add_child(body)
	_col(body, Vector3(W, H, D), Vector3(cx, fy + H * 0.5, cz))
	var it := SimpleInteractable.create("[E] Vitrína trofejí – album a odznaky", func(_p): get_tree().call_group("ui_root", "open_tablet_section", "album"), Vector3(W, H, 0.2), Vector3(cx, fy + H * 0.5, cz + D * 0.5 + 0.1))
	_trophies.add_child(it)


func garden_built() -> bool:
	return _garden != null


func office_built() -> bool:
	return _office != null


func trophy_count() -> int:
	var n := 0
	for bd in Company.BADGES:
		if Company.has_badge(str(bd["id"])):
			n += 1
	return n if _trophies != null else 0


# ------------------------------------------------------------------ dodávka

## Nový lak / polep: přebarvit karoserii a nápisy na místě (stojan s roboty zůstává).
func _repaint_van() -> void:
	if _van == null:
		return
	var old := _van.get_node_or_null("VanMesh")
	if old:
		_van.remove_child(old)
		old.queue_free()
	_van_body().to_instance(_van, "VanMesh")
	for l in _van_labels:
		_paint_label(l)


func _van_body() -> MeshBuilder:
	var b := MeshBuilder.new(83)
	var white := Cosmetics.color("van")
	var blue := Cosmetics.color("livery")
	var dark := Color(0.12, 0.12, 0.13)
	var glass := Color(0.2, 0.27, 0.32)
	# nákladový prostor (vzadu, -Z) a kabina (vpředu, +Z)
	b.add_box(Vector3(2.0, 1.95, 3.4), Vector3(0, 1.4, -0.75), white)
	b.add_box(Vector3(1.96, 1.2, 1.5), Vector3(0, 1.0, 1.7), white)
	b.add_box(Vector3(1.9, 0.6, 1.1), Vector3(0, 1.75, 1.5), white.darkened(0.03))
	# šikmé čelo kabiny od kapoty (y 1.6, z 2.44) ke střeše kabiny (y 2.05, z 2.05); sklo leží těsně na něm
	var ws := Basis(Vector3.RIGHT, -0.713)
	b.add_box(Vector3(1.9, 0.596, 0.3), Vector3(0, 1.727, 2.132), white.darkened(0.03), ws, 0.0)
	b.add_box(Vector3(1.8, 0.54, 0.03), Vector3(0, 1.835, 2.257), glass, ws, 0.0)
	for s: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.03, 0.45, 0.8), Vector3(s * 0.97, 1.8, 1.45), glass, Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.03, 0.18, 3.3), Vector3(s * 1.005, 1.15, -0.75), blue, Basis.IDENTITY, 0.0)
		for z: float in [-1.5, 1.6]:
			b.add("cyl10", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.68, 0.26, 0.68)), Vector3(s * 0.9, 0.34, z)), dark, 0.0)
			b.add("cyl10", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.36, 0.015, 0.36)), Vector3(s * 1.04, 0.34, z)), Color(0.75, 0.75, 0.75), 0.0)
	b.add_box(Vector3(2.04, 0.2, 5.0), Vector3(0, 0.45, 0.0), dark)
	b.add_box(Vector3(0.4, 0.12, 0.04), Vector3(-0.7, 0.9, 2.47), Color(0.98, 0.95, 0.75), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.4, 0.12, 0.04), Vector3(0.7, 0.9, 2.47), Color(0.98, 0.95, 0.75), Basis.IDENTITY, 0.0)
	# střešní nosič na žebříky
	var rack := Color(0.55, 0.57, 0.6)
	for z: float in [-2.1, -0.5, 1.1]:
		b.add_box(Vector3(1.9, 0.05, 0.08), Vector3(0, VAN_ROOF - 0.03, z), rack)
	for x: float in [-0.92, 0.92]:
		b.add_box(Vector3(0.05, 0.1, 3.4), Vector3(x, VAN_ROOF + 0.02, -0.5), rack)
		for z: float in [-2.1, 1.1]:
			b.add_box(Vector3(0.05, 0.08, 0.05), Vector3(x, VAN_ROOF - 0.08, z), rack)
	return b


func _paint_label(lbl: Label3D) -> void:
	var paint := Cosmetics.color("van")
	var light := paint.get_luminance() > 0.45
	var c := Cosmetics.color("livery", true)
	# nápis musí být od laku dost odlišný: na světlém ztmavit, na tmavém zesvětlit
	for i in 8:
		if absf(c.get_luminance() - paint.get_luminance()) >= 0.38:
			break
		c = c.darkened(0.2) if light else c.lightened(0.2)
	lbl.modulate = c
	lbl.outline_modulate = paint


func _build_van() -> void:
	_van = Node3D.new()
	_van.name = "CompanyVan"
	get_parent().add_child(_van)
	_place_van()
	_van_labels.clear()
	_van_body().to_instance(_van, "VanMesh")
	var body := StaticBody3D.new()
	_van.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 2.2, 5.0)
	cs.shape = bs
	cs.position = Vector3(0, 1.1, 0)
	body.add_child(cs)
	for s: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "CLEAR VIEW\nmytí oken"
		lbl.font_size = 56
		lbl.pixel_size = 0.006
		lbl.outline_size = 8
		_paint_label(lbl)
		_van_labels.append(lbl)
		lbl.position = Vector3(s * 1.02, 1.65, -0.8)
		lbl.rotation.y = s * PI * 0.5
		_van.add_child(lbl)
	var door := SimpleInteractable.create("[E] Firemní dodávka – kam pojedeme?", _van_interact, Vector3(2.2, 2.2, 5.2), Vector3(0, 1.1, 0))
	door.prompt_fn = _van_prompt
	door.set_meta("van_rack", self)
	_van.add_child(door)
	# nabíjecí stojan na zadních dveřích (roboti se nabíjejí i během jízdy – jedou s dodávkou)
	var rack := Color(0.55, 0.57, 0.6)
	var bracket := MeshBuilder.new(84)
	for x: float in [-0.7, 0.7]:
		bracket.add_box(Vector3(0.08, 0.08, 0.32), Vector3(x, 1.1, -2.6), rack)
		bracket.add_box(Vector3(0.08, 0.08, 0.32), Vector3(x, 1.45, -2.6), rack)
	bracket.to_instance(_van, "ChargerBracket")
	_van_charger = RobotCharger.build(_van, Vector3(0, -0.05, VAN_CHARGER_Z), PI, VAN_CHARGER_ID, true)
	_place_van()


## Postaví dodávku na místo podle van_spot a posune značku na mapě.
func _place_van() -> void:
	if _van == null:
		return
	var spot: Array = VAN_SPOTS.get(van_spot, VAN_SPOTS["zakladna"])
	_van.position = spot[0]
	_van.rotation = Vector3(0, spot[1], 0)
	_van.reset_physics_interpolation()
	if _van_charger and _van_charger.is_inside_tree():
		var fleet := RobotFleet.get_fleet(self)
		if fleet:
			fleet.follow_charger(_van_charger)
	var p: Vector3 = spot[0]
	WorldMap.move_marker("van", Vector2(p.x, p.z), "Firemní dodávka", Color(0.2, 0.55, 0.78))


## Dodávka přijede s hráčem do cíle (zakladna / venkov / predmesti / mesto).
func park_van(dest: String) -> void:
	van_spot = dest if VAN_SPOTS.has(dest) else "zakladna"
	_place_van()


## Položí žebříky na střešní nosič (nejvýš 2). Vrací, kolik se jich vešlo.
func load_ladders(list: Array) -> int:
	if _van == null:
		return 0
	var n := 0
	for l in list:
		if n >= ROOF_X.size():
			break
		_lay_on_roof(l, n)
		n += 1
	return n


## Žebříky, které právě leží na střeše dodávky.
func roof_ladders() -> Array[Ladder]:
	var out: Array[Ladder] = []
	if _van == null:
		return out
	for n in get_tree().get_nodes_in_group("ladders"):
		var l := n as Ladder
		if l == null or not l.is_owned() or l.is_carried() or not l.lying:
			continue
		var loc := _van.global_transform.affine_inverse() * l.global_position
		if loc.y > VAN_ROOF - 0.3 and absf(loc.x) < 1.2 and absf(loc.z) < 4.5:
			out.append(l)
	return out


func _van_prompt(player) -> String:
	if player.carried == null and not roof_ladders().is_empty():
		return "[E] Sundat žebřík ze střechy dodávky (%d nahoře) · cestovat přes tablet [Tab] → Firma" % roof_ladders().size()
	return ""


func _van_interact(player) -> void:
	var up := roof_ladders()
	if player.carried == null and not up.is_empty() and player.mode == Player.Mode.WALK:
		player.pick_up(up[0])
		return
	get_tree().call_group("ui_root", "open_tablet_section", "firma")


## Hráč naloží nesený žebřík na nosič (2 místa).
func stow_ladder(player, lad: Ladder) -> bool:
	if _van == null:
		return false
	var used := roof_ladders()
	if used.size() >= ROOF_X.size():
		Events.toast("Na střeše dodávky už jsou dva žebříky.", "info")
		return true
	var slot := 0
	for k in ROOF_X.size():
		var taken := false
		for l in used:
			var loc := _van.global_transform.affine_inverse() * l.global_position
			if absf(loc.x - ROOF_X[k]) < 0.2:
				taken = true
		if not taken:
			slot = k
			break
	player.release_carried()
	_lay_on_roof(lad, slot)
	Audio.play("step", -6.0, 0.7)
	Events.toast("Žebřík je na střeše dodávky – při cestě dodávkou jede s tebou.", "info")
	return true


func _lay_on_roof(lad: Ladder, slot: int) -> void:
	# střed žebříku = střed nosiče; nejdřív položit, pak podle skutečného směru posunout patu
	var center := _van.global_transform * Vector3(ROOF_X[slot], VAN_ROOF + 0.06, -0.5)
	lad.lay_down(center, _van.rotation.y)
	var d := lad.global_basis * Ladder.up_local()
	d.y = 0.0
	lad.lay_down(center - d.normalized() * lad.length * 0.5, _van.rotation.y)


func van_node() -> Node3D:
	return _van


func van_position() -> Vector3:
	return _van.global_position if _van else VAN_POS


func save_state() -> Dictionary:
	return {"van": van_spot}


func load_state(d) -> void:
	if d is Dictionary:
		van_spot = str(d.get("van", "zakladna"))
	_place_van()
	_fix_old_roof_ladders.call_deferred()


## Starší verze parkovaly dodávku na základně o 1,6 m blíž k hale. Žebříky, které
## zůstaly ležet na střeše na staré pozici, znovu naložíme na střechu.
func _fix_old_roof_ladders() -> void:
	if _van == null or van_spot != "zakladna":
		return
	var stray: Array = []
	for l in roof_ladders():
		stray.append(l)
	for n in get_tree().get_nodes_in_group("ladders"):
		var l := n as Ladder
		if l and l.is_owned() and l.lying and not l.is_carried() and l.global_position.y > 1.8 \
				and Vector2(l.global_position.x - OLD_VAN_POS.x, l.global_position.z - OLD_VAN_POS.z).length() < 3.5 \
				and not stray.has(l):
			stray.append(l)
	if not stray.is_empty():
		load_ladders(stray)


func has_van() -> bool:
	return _van != null


func hall_built() -> bool:
	return _hall != null


func workshop_built() -> bool:
	return _workshop != null
