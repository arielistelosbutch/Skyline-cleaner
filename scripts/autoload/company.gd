extends Node
## Etapa 10 – Firma a cíle:
## * Odznaky – klidné milníky (žádné časovky ani tresty), v tabletu Album a odznaky,
##   se zahradou/kanceláří je jde vystavit ve vitríně trofejí.
## * Firemní album – pamětní list s fotkou budovy za každou poprvé dokončenou stálou
##   zakázku a fotky z fotorežimu [P].
## * Pověst po čtvrtích – každá oblast si firmu pamatuje zvlášť, oblíbená firma bere víc.
## * Stálí klienti (po dokončení finále v Horizontu) – smlouva na pravidelný úklid jednou
##   týdně: v daný den se okna sama zašpiní a zakázka čeká v tabletu s příplatkem.

signal badge_earned(id: String)
signal changed()
## Fotky před a po zakázkou jsou hotové (karta Zakázka splněna je ukáže).
signal photo_pair_ready(id: String, before_path: String, after_path: String)
## Nový vzkaz nebo dárek od souseda.
signal note_added()

const AREA_NAMES := {"venkov": "Lipová Lhota", "predmesti": "Javorov", "mesto": "Brodec", "velkomesto": "Horizont", "cesminova": "Cesmínová ulice", "vresna": "Lázně Vřesná"}
const AREA_ORDER := ["venkov", "predmesti", "mesto", "velkomesto", "cesminova", "vresna"]
## Body pověsti v oblasti pro jednotlivé stupně, jejich názvy a příplatek k odměnám.
const AREA_LEVELS := [0, 40, 120, 260]
const AREA_TITLES := ["Nová firma", "Známá firma", "Oblíbená firma", "Firma č. 1"]
const AREA_PAY := [1.0, 1.03, 1.06, 1.10]

const WEEKDAYS := ["pondělí", "úterý", "středa", "čtvrtek", "pátek", "sobota", "neděle"]
const WEEKDAYS_SHORT := ["po", "út", "st", "čt", "pá", "so", "ne"]
## Stálý klient přidá k odměně pravidelného úklidu.
const REGULAR_BONUS := 1.25
const REGULAR_SLOTS := 3
const FINALE := "vm_horizont_finale"
const ALBUM_DIR := "user://album"
const PHOTO_SIZE := Vector2i(640, 360)
## Vrstva, kterou fotky do alba nevidí (značky nad okny apod.).
const HIDE_IN_PHOTO := 1 << 19

## Odznaky: stat = co se počítá (viz value()), goal = kolik je potřeba, tier 1–3 = bronz/stříbro/zlato.
const BADGES := [
	{"id": "prvni_okno", "name": "První čisté okno", "desc": "Umyj své úplně první okno.", "stat": "windows", "goal": 1, "tier": 1},
	{"id": "okna_100", "name": "Sto oken", "desc": "Umyj 100 oken.", "stat": "windows", "goal": 100, "tier": 1},
	{"id": "okna_500", "name": "Pět set oken", "desc": "Umyj 500 oken.", "stat": "windows", "goal": 500, "tier": 2},
	{"id": "okna_1000", "name": "Tisíc oken", "desc": "Umyj 1000 oken.", "stat": "windows", "goal": 1000, "tier": 3},
	{"id": "zakazka_1", "name": "První zakázka", "desc": "Dokonči první zakázku.", "stat": "contracts", "goal": 1, "tier": 1},
	{"id": "zakazka_10", "name": "Rozjetá firma", "desc": "Dokonči 10 zakázek.", "stat": "contracts", "goal": 10, "tier": 1},
	{"id": "zakazka_50", "name": "Zavedená firma", "desc": "Dokonči 50 zakázek.", "stat": "contracts", "goal": 50, "tier": 2},
	{"id": "zakazka_150", "name": "Legenda kraje", "desc": "Dokonči 150 zakázek.", "stat": "contracts", "goal": 150, "tier": 3},
	{"id": "pravidelny", "name": "Pravidelný úklid", "desc": "Vrať se na stejnou zakázku podruhé.", "stat": "repeats", "goal": 1, "tier": 1},
	{"id": "stamgast", "name": "Stálý zákazník", "desc": "Udělej práci pro stejného souseda třikrát.", "stat": "client_max", "goal": 3, "tier": 1},
	{"id": "hvezdy_3", "name": "Dobrá pověst", "desc": "Dosáhni pověsti ★★★.", "stat": "stars", "goal": 3, "tier": 1},
	{"id": "hvezdy_5", "name": "Nejlepší firma v kraji", "desc": "Dosáhni pověsti ★★★★★.", "stat": "stars", "goal": 5, "tier": 3},
	{"id": "predmesti", "name": "Za humny", "desc": "Odemkni Předměstí Javorov.", "stat": "area:predmesti", "goal": 1, "tier": 1},
	{"id": "mesto", "name": "Do města", "desc": "Odemkni Město Brodec.", "stat": "area:mesto", "goal": 1, "tier": 2},
	{"id": "velkomesto", "name": "Mezi mrakodrapy", "desc": "Odemkni Velkoměsto Horizont.", "stat": "area:velkomesto", "goal": 1, "tier": 2},
	{"id": "vila", "name": "Vánoce v Cesmínové", "desc": "Umyj všechna okna vánoční vily.", "stat": "done:vd_vila", "goal": 1, "tier": 2},
	{"id": "horizont", "name": "Horizont září", "desc": "Dokonči finále na věži Horizont.", "stat": "done:vm_horizont_finale", "goal": 1, "tier": 3},
	{"id": "patro", "name": "Kolem dokola", "desc": "Umyj celé patro mrakodrapu dokola.", "stat": "floors_round", "goal": 1, "tier": 2},
	{"id": "robot", "name": "Pomocník na baterky", "desc": "Nech robota umýt okno.", "stat": "robot_windows", "goal": 1, "tier": 1},
	{"id": "dron", "name": "Pilot dronů", "desc": "Nech dron umýt okno.", "stat": "drone_windows", "goal": 1, "tier": 2},
	{"id": "noc", "name": "Noční směna", "desc": "Umyj 5 oken v noci.", "stat": "night_windows", "goal": 5, "tier": 1},
	{"id": "dest", "name": "Mytí v dešti", "desc": "Umyj 5 oken, zatímco prší.", "stat": "rain_windows", "goal": 5, "tier": 1},
	{"id": "rok", "name": "Celý rok s hadrem", "desc": "Umyj okno v každém ročním období.", "stat": "seasons", "goal": 4, "tier": 2},
	{"id": "rychle", "name": "Rychlé ruce", "desc": "Získej 5× bonus za rychlou práci.", "stat": "speed_bonuses", "goal": 5, "tier": 1},
	{"id": "perfekt", "name": "Perfekcionista", "desc": "Dokonči zakázku v režimu Perfekcionista.", "stat": "perfect_contracts", "goal": 1, "tier": 2},
	{"id": "fotograf", "name": "Kronikář", "desc": "Ulož 3 fotky z fotorežimu [P] do alba.", "stat": "photos", "goal": 3, "tier": 1},
	{"id": "flicek", "name": "Nejlepší kamarád", "desc": "Pohlaď Flíčka dvacetkrát.", "stat": "pet_pats", "goal": 20, "tier": 1},
	{"id": "zahrada", "name": "Zahrádkář", "desc": "Pořiď firmě zahradu.", "stat": "item:base_garden", "goal": 1, "tier": 1},
	{"id": "kancelar", "name": "Vlastní kancelář", "desc": "Postav firemní kancelář.", "stat": "item:base_office", "goal": 1, "tier": 2},
	{"id": "ctvrt", "name": "Oblíbená firma", "desc": "Dosáhni v některé oblasti stupně Oblíbená firma.", "stat": "area_fav", "goal": 1, "tier": 2},
	{"id": "ctvrt_vse", "name": "Firma č. 1 všude", "desc": "Buď Firma č. 1 ve všech pěti oblastech.", "stat": "area_top", "goal": 5, "tier": 3},
	{"id": "stali", "name": "Stálí klienti", "desc": "Udělej týdenní úklid pro stálého klienta.", "stat": "regulars_done", "goal": 1, "tier": 2},
]

## Získané odznaky: id -> {"day": herní den, "date": datum}.
var badges := {}
## Firemní album: pamětní listy (kind "zakazka") a fotky z fotorežimu (kind "foto").
var album: Array = []
## Pověst po oblastech (body).
var area_rep := {}
## Stálí klienti: id zakázky -> den v týdnu (0 = pondělí).
var regulars := {}
## Zakázky stálých klientů, které tento týden čekají na úklid (se smluvním příplatkem).
var due := {}
var regulars_unlocked := false
var photo_counter := 0
## Fotky „před" (pořízené při přijetí zakázky): id zakázky -> cesta k obrázku.
var before := {}
## Poslední dvojice před/po (pro kartu „Zakázka splněna"): {id, before, after}.
var last_pair := {}
## Vzkazy a dárky od sousedů (nejnovější na konci): {kind, from, text, day}.
var notes: Array = []
var _last_day := -1
## V testech se fotky budov nefotí.
static var photos_enabled := true


func _ready() -> void:
	Events.window_completed.connect(_on_window)
	Events.contract_completed.connect(_on_contract)
	Events.level_up.connect(func(_l): check())
	Events.area_unlocked.connect(func(_a): check())
	Events.inventory_changed.connect(func(): check())
	Events.game_loaded.connect(func(): _last_day = GameState.day)


func reset() -> void:
	badges.clear()
	album.clear()
	area_rep.clear()
	regulars.clear()
	due.clear()
	regulars_unlocked = false
	photo_counter = 0
	before.clear()
	last_pair = {}
	notes.clear()
	_last_day = GameState.day


func _process(_delta: float) -> void:
	if GameState.day != _last_day:
		var first := _last_day < 0
		_last_day = GameState.day
		if not first:
			_new_day()


# ------------------------------------------------------------------ dny v týdnu

static func weekday(day: int = -1) -> int:
	if day < 0:
		day = GameState.day
	return posmod(day, 7)


static func weekday_name(wd: int) -> String:
	return WEEKDAYS[posmod(wd, 7)]


func _new_day() -> void:
	if not regulars_unlocked:
		return
	var wd := weekday()
	var called: Array[String] = []
	for id in regulars:
		if int(regulars[id]) != wd or due.has(id):
			continue
		if _make_due(id):
			called.append(ContractManager.get_contract(id).title)
	if not called.is_empty():
		Events.toast("Je %s – stálí klienti čekají na pravidelný úklid: %s." % [weekday_name(wd), ", ".join(called)], "info")
		Events.contract_changed.emit()


## Stálý klient se ozval: hotová zakázka se znovu zašpiní a čeká v tabletu.
func _make_due(id: String) -> bool:
	var st: String = ContractManager.state.get(id, "available")
	if st != "completed" or ContractManager.active_id == id:
		return false
	ContractManager._restart(id)
	due[id] = true
	changed.emit()
	return true


# ------------------------------------------------------------------ pověst po oblastech

func area_of(id: String) -> String:
	var c := ContractManager.get_contract(id)
	if c == null:
		return WorldMap.DEFAULT_AREA
	if id.begins_with("vd_"):
		return "cesminova"
	return WorldMap.area_at(c.map_position)


func area_level(area: String) -> int:
	var pts := int(area_rep.get(area, 0))
	var lv := 0
	for k in AREA_LEVELS.size():
		if pts >= AREA_LEVELS[k]:
			lv = k
	return lv


## Body do dalšího stupně v oblasti: Vector2i(máš, potřebuješ); na vrcholu (0, 0).
func area_progress(area: String) -> Vector2i:
	var lv := area_level(area)
	if lv >= AREA_LEVELS.size() - 1:
		return Vector2i.ZERO
	var pts := int(area_rep.get(area, 0))
	return Vector2i(pts - AREA_LEVELS[lv], AREA_LEVELS[lv + 1] - AREA_LEVELS[lv])


func area_title(area: String) -> String:
	return AREA_TITLES[area_level(area)]


## Násobič odměny zakázky: příplatek oblíbené firmě v oblasti a smluvní příplatek stálého klienta.
func pay_mult(id: String) -> float:
	var m: float = AREA_PAY[area_level(area_of(id))]
	if due.has(id):
		m *= REGULAR_BONUS
	return m


func add_area_rep(area: String, pts: int) -> void:
	if pts <= 0:
		return
	var before := area_level(area)
	area_rep[area] = int(area_rep.get(area, 0)) + pts
	var after := area_level(area)
	if after > before:
		Events.toast("%s tě zná: %s! Zakázky v oblasti platí o %d %% víc." % [AREA_NAMES.get(area, area), AREA_TITLES[after], int(round((AREA_PAY[after] - 1.0) * 100.0))], "money")


# ------------------------------------------------------------------ stálí klienti

func regular_slots() -> int:
	return REGULAR_SLOTS + (2 if GameState.has_item("base_office") else 0)


## Zakázky, se kterými jde uzavřít smlouvu: stálé (ne poptávky a tutoriál), aspoň jednou hotové.
func regular_candidates() -> Array[String]:
	var out: Array[String] = []
	for id in ContractManager.order:
		if ContractManager.is_offer(id) or id == "zakladna_garaz":
			continue
		if int(ContractManager.times_done.get(id, 0)) > 0:
			out.append(id)
	return out


## Uzavře smlouvu – vrací "" nebo důvod, proč to nejde.
func sign_regular(id: String) -> String:
	if not regulars_unlocked:
		return "Stálí klienti se ozvou po dokončení finále v Horizontu."
	if regulars.has(id):
		return ""
	if regulars.size() >= regular_slots():
		return "Víc stálých klientů firma nezvládne (%d). Kancelář přidá další dvě místa." % regular_slots()
	if not regular_candidates().has(id):
		return "Smlouvu jde uzavřít jen s klientem, pro kterého už firma pracovala."
	# volný den v týdnu, ať se klienti rozloží (začíná se zítřkem)
	var used := {}
	for k in regulars:
		used[int(regulars[k])] = true
	var wd := weekday(GameState.day + 1)
	for k in 7:
		var cand := weekday(GameState.day + 1 + k)
		if not used.has(cand):
			wd = cand
			break
	regulars[id] = wd
	# první úklid hned, další vždy v smluvní den
	_make_due(id)
	Events.toast("Smlouva uzavřena: %s – úklid každé %s (+%d %%)." % [ContractManager.get_contract(id).title, weekday_name(wd), int(round((REGULAR_BONUS - 1.0) * 100.0))], "success")
	Events.contract_changed.emit()
	changed.emit()
	return ""


func cancel_regular(id: String) -> void:
	regulars.erase(id)
	if due.has(id) and ContractManager.state.get(id) == "available":
		due.erase(id)
	Events.toast("Smlouva se stálým klientem ukončena. Zakázku jde dál brát jako běžný pravidelný úklid.", "info")
	Events.contract_changed.emit()
	changed.emit()


# ------------------------------------------------------------------ odznaky

func badge(id: String) -> Dictionary:
	for b in BADGES:
		if b["id"] == id:
			return b
	return {}


func has_badge(id: String) -> bool:
	return badges.has(id)


func value(stat: String) -> int:
	var s := GameState.stats
	if stat.begins_with("area:"):
		return 1 if GameState.unlocked_areas.has(stat.substr(5)) else 0
	if stat.begins_with("done:"):
		return 1 if int(ContractManager.times_done.get(stat.substr(5), 0)) > 0 else 0
	if stat.begins_with("item:"):
		return 1 if GameState.has_item(stat.substr(5)) else 0
	match stat:
		"windows":
			return int(s.get("windows_cleaned", 0))
		"contracts":
			return int(s.get("contracts_done", 0))
		"stars":
			return GameState.stars()
		"client_max":
			var m := 0
			for k in ContractManager.client_done:
				m = maxi(m, int(ContractManager.client_done[k]))
			return m
		"seasons":
			var mask := int(s.get("seasons_mask", 0))
			var n := 0
			for k in 4:
				if mask & (1 << k):
					n += 1
			return n
		"area_fav", "area_top":
			var need := 2 if stat == "area_fav" else 3
			var n := 0
			for a in AREA_ORDER:
				if area_level(a) >= need:
					n += 1
			return n
	return int(s.get(stat, 0))


func check(silent: bool = false) -> void:
	for b in BADGES:
		var id: String = b["id"]
		if badges.has(id):
			continue
		if value(str(b["stat"])) >= int(b["goal"]):
			badges[id] = {"day": GameState.day + 1, "date": Time.get_date_string_from_system()}
			if not silent:
				Audio.play("levelup", -10.0, 1.4)
				Events.toast("Nový odznak: %s – %s" % [b["name"], b["desc"]], "success")
			badge_earned.emit(id)
	changed.emit()


func _stat_add(key: String, n: int = 1) -> void:
	GameState.stats[key] = int(GameState.stats.get(key, 0)) + n


func _on_window(_wid: String) -> void:
	var h := GameState.clock
	if h >= 21.0 or h < 5.5:
		_stat_add("night_windows")
	if Weather.rain_now > 0.15:
		_stat_add("rain_windows")
	if Settings.seasons:
		var season := int(fposmod((GameState.day + GameState.clock / 24.0) / Atmosphere.SEASON_DAYS, 4.0)) % 4
		GameState.stats["seasons_mask"] = int(GameState.stats.get("seasons_mask", 0)) | (1 << season)
	check()


func on_pet() -> void:
	_stat_add("pet_pats")
	check()


func _on_contract(id: String, money: int, _xp: int) -> void:
	var c := ContractManager.get_contract(id)
	if c == null:
		return
	var times := int(ContractManager.times_done.get(id, 0))
	if times > 1:
		_stat_add("repeats")
	if Settings.perfectionist:
		_stat_add("perfect_contracts")
	add_area_rep(area_of(id), ContractManager.reputation_gain(id))
	if due.has(id):
		due.erase(id)
		_stat_add("regulars_done")
	if id == FINALE and not regulars_unlocked:
		regulars_unlocked = true
		Events.toast("Po Horizontu se ozývají stálí klienti! V tabletu (Firma a dodávka → Stálí klienti) s nimi uzavřeš smlouvu na úklid jednou týdně s příplatkem.", "money")
	# pamětní list do alba: poprvé dokončená stálá zakázka (poptávky jsou jen v historii)
	# – s fotkou před a po; u ostatních zakázek se dvojice ukáže jen na kartě „Zakázka splněna"
	var bpath := str(before.get(id, ""))
	before.erase(id)
	var entry := {
		"kind": "zakazka", "id": id, "title": c.title, "location": c.location,
		"day": GameState.day + 1, "season": _season_name(), "clock": GameState.clock,
		"money": money, "windows": c.window_ids.size(), "photo": "", "before": bpath,
	}
	if times == 1 and not ContractManager.is_offer(id):
		album.append(entry)
	_drop_temp_pair()
	last_pair = {"id": id, "before": bpath, "after": ""}
	_photo_building.call_deferred(c, entry, true)
	check()


## Fotka „před": při přijetí nové zakázky (ne při pokračování v rozdělané).
func snap_before(id: String) -> void:
	var c := ContractManager.get_contract(id)
	if c == null or not photos_enabled or DisplayServer.get_name() == "headless":
		return
	var old := str(before.get(id, ""))
	if old != "" and FileAccess.file_exists(old) and not _in_album(old):
		DirAccess.remove_absolute(old)
	before[id] = ""
	var img := await _render_building(c)
	if img == null:
		return
	before[id] = _save_album_image(img)


## Dvojice fotek u zakázky, která nejde do alba, se smaže, až přijde další.
func _drop_temp_pair() -> void:
	for k in ["before", "after"]:
		var pth := str(last_pair.get(k, ""))
		if pth != "" and FileAccess.file_exists(pth) and not _in_album(pth) and not before.values().has(pth):
			DirAccess.remove_absolute(pth)
	last_pair = {}


func _in_album(path: String) -> bool:
	for e in album:
		if str(e.get("photo", "")) == path or str(e.get("before", "")) == path:
			return true
	return false


func _season_name() -> String:
	if not Settings.seasons:
		return ""
	return Atmosphere.SEASON_NAMES[int(fposmod((GameState.day + GameState.clock / 24.0) / Atmosphere.SEASON_DAYS, 4.0)) % 4]


# ------------------------------------------------------------------ album

## Fotka budovy pro pamětní list: kamera v SubViewportu (sdílí svět) se postaví
## před okna zakázky tak, aby byla vidět všechna, a jednou vyrenderuje snímek.
## pair = výsledek je zároveň fotka „po" pro kartu Zakázka splněna.
func _photo_building(c: ContractData, entry: Dictionary, pair: bool = false) -> void:
	if not photos_enabled or DisplayServer.get_name() == "headless":
		return
	# okna se po dokončení ještě chvíli dočišťují (prolnutí 0,9 s) – počkáme na lesk
	await get_tree().create_timer(1.1).timeout
	var img := await _render_building(c)
	if img == null:
		return
	entry["photo"] = _save_album_image(img)
	if pair and str(last_pair.get("id", "")) == c.id:
		last_pair["after"] = entry["photo"]
		photo_pair_ready.emit(c.id, str(last_pair.get("before", "")), entry["photo"])
	changed.emit()


## Kam postavit fotoaparát, aby byla vidět všechna okna zakázky: [oko, cíl] nebo [].
static func frame_contract(c: ContractData) -> Array:
	var pts: Array[Vector3] = []
	var nrm := Vector3.ZERO
	for wid in c.window_ids:
		var w := WindowRegistry.find_window(wid)
		if w:
			pts.append(w.global_position)
			nrm += w.normal()
	if pts.is_empty():
		return []
	var center := Vector3.ZERO
	for p in pts:
		center += p
	center /= float(pts.size())
	nrm.y = 0.0
	if nrm.length() < 0.2:
		nrm = Vector3.BACK
	nrm = nrm.normalized()
	var ext := 1.5
	for p in pts:
		ext = maxf(ext, p.distance_to(center))
	# blíž než dřív, ať je na fotce „před" vidět špína na skle
	var dist := clampf(ext * 1.3 + 2.6, 5.0, 90.0)
	var eye := center + nrm * dist + Vector3(0, minf(1.2 + ext * 0.2, 12.0), 0)
	eye.y = maxf(eye.y, 1.7)
	return [eye, center]


func _render_building(c: ContractData) -> Image:
	var fr := frame_contract(c)
	if fr.is_empty():
		return null
	var vp := SubViewport.new()
	vp.size = PHOTO_SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 1500.0
	cam.cull_mask = 0xFFFFF & ~HIDE_IN_PHOTO & ~ViewmodelOverlay.VIEWMODEL
	for n in get_tree().get_nodes_in_group("hide_in_photo"):
		_photo_layer(n)
	# bez interpolace fyziky – jinak by první snímek mohl vzniknout „cestou" z počátku světa
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(cam)
	get_tree().root.add_child(vp)
	var eye: Vector3 = fr[0]
	var center: Vector3 = fr[1]
	cam.global_transform = Transform3D(Basis.looking_at(center - eye, Vector3.UP), eye)
	cam.reset_physics_interpolation()
	cam.current = true
	await RenderingServer.frame_post_draw
	# druhý snímek (první může mít ještě neaktualizovanou kameru)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	return img


## Vizuály hráče (ruka, nástroje, hadr, kapky) jen na vrstvě, kterou kamera fotek nevidí.
## Hlavní kamera vidí všech 20 vrstev, takže ve hře se nic nezmění. Volá se před každou
## fotkou, protože nástroje a hadry v ruce vznikají průběžně.
static func _photo_layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = HIDE_IN_PHOTO
	for ch in n.get_children():
		_photo_layer(ch)


func _save_album_image(img: Image) -> String:
	DirAccess.make_dir_recursive_absolute(ALBUM_DIR)
	photo_counter += 1
	var path := "%s/%d_%d.png" % [ALBUM_DIR, Time.get_unix_time_from_system(), photo_counter]
	if img.get_width() > PHOTO_SIZE.x:
		img = img.duplicate()
		img.resize(PHOTO_SIZE.x, int(PHOTO_SIZE.x * img.get_height() / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
	return path if img.save_png(path) == OK else ""


## Fotka z fotorežimu: zmenšená kopie se vloží do alba.
func add_photo(img: Image, area: String) -> void:
	var path := _save_album_image(img)
	if path == "":
		return
	album.append({"kind": "foto", "title": "Fotka – %s" % AREA_NAMES.get(area, area), "location": AREA_NAMES.get(area, area),
		"day": GameState.day + 1, "season": _season_name(), "clock": GameState.clock, "photo": path})
	_stat_add("photos")
	check()


static func load_photo(path: String) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img else null


# ------------------------------------------------------------------ ukládání

func to_dict() -> Dictionary:
	return {"badges": badges.duplicate(true), "album": album.duplicate(true), "area_rep": area_rep.duplicate(),
		"regulars": regulars.duplicate(), "due": due.keys(), "regulars_unlocked": regulars_unlocked, "photo_counter": photo_counter,
		"before": before.duplicate(), "notes": notes.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	reset()
	if d.is_empty():
		_retro()
		return
	badges = (d.get("badges", {}) as Dictionary).duplicate(true)
	album = (d.get("album", []) as Array).duplicate(true)
	var ar: Dictionary = d.get("area_rep", {})
	for k in ar:
		area_rep[str(k)] = int(ar[k])
	var rg: Dictionary = d.get("regulars", {})
	for k in rg:
		if ContractManager.contracts.has(str(k)):
			regulars[str(k)] = int(rg[k])
	for k in d.get("due", []):
		if regulars.has(str(k)):
			due[str(k)] = true
	regulars_unlocked = bool(d.get("regulars_unlocked", false)) or int(ContractManager.times_done.get(FINALE, 0)) > 0
	photo_counter = int(d.get("photo_counter", 0))
	var bf: Dictionary = d.get("before", {})
	for k in bf:
		before[str(k)] = str(bf[k])
	notes = (d.get("notes", []) as Array).duplicate(true)
	_last_day = GameState.day
	check(true)


## Uložení ze starší verze: pověst po oblastech se dopočítá z historie prací
## a odznaky za to, co už hráč dokázal, se udělí potichu.
func _retro() -> void:
	for h in GameState.history:
		var id := str(h.get("id", ""))
		var loc := str(h.get("location", ""))
		var area := "venkov"
		if loc.begins_with("Předměstí"):
			area = "predmesti"
		elif loc.begins_with("Město"):
			area = "mesto"
		elif loc.begins_with("Velkoměsto"):
			area = "velkomesto"
		elif loc.begins_with("Cesmínová"):
			area = "cesminova"
		elif loc.begins_with("Lázně"):
			area = "vresna"
		var c := ContractManager.get_contract(id)
		var pts := maxi(3, c.reward_xp / 5) if c else 8
		area_rep[area] = int(area_rep.get(area, 0)) + pts
	regulars_unlocked = int(ContractManager.times_done.get(FINALE, 0)) > 0
	_last_day = GameState.day
	check(true)


# ------------------------------------------------------------------ vzkazy od sousedů

func add_note(kind: String, from: String, text: String, photo: String = "") -> void:
	notes.append({"kind": kind, "from": from, "text": text, "day": GameState.day + 1, "photo": photo})
	while notes.size() > 40:
		notes.pop_front()
	note_added.emit()
	changed.emit()
