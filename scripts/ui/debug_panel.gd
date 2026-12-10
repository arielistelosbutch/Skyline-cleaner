class_name DebugPanel
extends CanvasLayer
## Ladicí režim [F3]: přepínání počasí, ročního období, denní doby, peníze, úroveň,
## pověst a cestování po oblastech – pro rychlé testování. Hra se při otevření pozastaví
## jen pro ovládání hráče (svět dál běží, ať jsou změny hned vidět).

## Během ladicí cesty se nehlídá úroveň potřebná pro oblast.
static var bypass := false

var player: Player
var world: Countryside
var ui: UIRoot
var _panel: PanelContainer
var _status: Label
## Oddíl „Ruka": posuvníky pro nástroj v ruce a pro paži při mytí.
var _hand_panel: PanelContainer
var _hand_title: Label
var _tool_sliders: Array[HSlider] = []
var _arm_sliders := {}
var _hand_id := ""
var _syncing := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.08, 0.1, 0.13, 0.94), 12, 16, 12))
	_panel.position = Vector2(20, 120)
	_panel.custom_minimum_size = Vector2(460, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	v.add_child(UITheme.label("LADICÍ REŽIM  [F3] zavřít", 20, Color(1.0, 0.8, 0.35), true))
	_status = UITheme.label("", 14, Color(0.85, 0.88, 0.92))
	v.add_child(_status)

	_row(v, "Počasí", [
		["Bouřka / vánice", func() -> void: world.weather.start_storm()],
		["Konec bouřky", func() -> void:
			if world.weather.storm_left > 0.0:
				world.weather.storm_left = 0.01],
	])
	_row(v, "Roční období", [
		["Jaro", func() -> void: _season(0)],
		["Léto", func() -> void: _season(1)],
		["Podzim", func() -> void: _season(2)],
		["Zima", func() -> void: _season(3)],
	])
	_row(v, "Denní doba", [
		["Ráno 7:00", func() -> void: GameState.clock = 7.0],
		["Poledne", func() -> void: GameState.clock = 12.0],
		["Večer 19:00", func() -> void: GameState.clock = 19.0],
		["Noc 22:00", func() -> void: GameState.clock = 22.0],
		["+1 h", func() -> void: GameState.clock = fposmod(GameState.clock + 1.0, 24.0)],
	])
	_row(v, "Hráč", [
		["+10 000 Kč", func() -> void: GameState.add_money(10000)],
		["+1 úroveň", func() -> void: GameState.add_xp(GameState.xp_to_next() - GameState.xp)],
		["+1 hvězda pověsti", func() -> void: _star()],
	])
	_row(v, "Firma", [
		["+1 den", func() -> void: GameState.day += 1],
		["Odemknout stálé klienty", func() -> void:
			Company.regulars_unlocked = true
			Events.toast("Stálí klienti odemčeni (tablet → Firma a dodávka).", "info")],
	])
	_row(v, "Okno", [
		["Dočistit okno před sebou", func() -> void: _finish_window()],
		["Ptáček na okno", func() -> void: _bird()],
	])
	_row(v, "Cestovat", [
		["Základna", func() -> void: _go("zakladna")],
		["Ves", func() -> void: _go("venkov")],
		["Předměstí", func() -> void: _go(Suburb.AREA_ID)],
		["Město", func() -> void: _go(City.AREA_ID)],
		["Horizont", func() -> void: _go("velkomesto")],
		["Cesmínová", func() -> void: _go(XmasStreet.AREA_ID)],
		["Vřesná", func() -> void: _go(SpaTown.AREA_ID)],
	])
	_build_hand_panel()


## Posuvníky na držení nástroje (každý nástroj zvlášť) a na paži při mytí (společná).
func _build_hand_panel() -> void:
	_hand_panel = PanelContainer.new()
	_hand_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.08, 0.1, 0.13, 0.94), 12, 16, 12))
	_hand_panel.position = Vector2(500, 120)
	_hand_panel.custom_minimum_size = Vector2(430, 0)
	add_child(_hand_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_hand_panel.add_child(v)
	v.add_child(UITheme.label("RUKA", 20, Color(1.0, 0.8, 0.35), true))
	_hand_title = UITheme.label("", 14, Color(0.85, 0.88, 0.92))
	_hand_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_hand_title)
	var names := ["Natočení X (kývnutí) °", "Natočení Y (stočení) °", "Natočení Z (náklon) °", "Posun X (doprava) m", "Posun Y (nahoru) m", "Posun Z (k sobě) m"]
	for i in 6:
		var sl := _slider(v, names[i], -90.0 if i < 3 else -0.15, 90.0 if i < 3 else 0.15, 0.5 if i < 3 else 0.001)
		sl.value_changed.connect(func(_x: float) -> void: _tool_changed())
		_tool_sliders.append(sl)
	v.add_child(UITheme.label("Paže při mytí (všechny nástroje)", 15, Color(0.7, 0.78, 0.86), true))
	for k: Array in [["upper", "Nadloktí m", 0.3, 0.9, 0.01], ["forearm", "Předloktí m", 0.2, 0.7, 0.01], ["elbow_down", "Loket dolů", -0.5, 1.0, 0.01], ["sx", "Rameno X m", 0.0, 0.6, 0.01], ["sy", "Rameno Y m", -0.8, 0.0, 0.01], ["sz", "Rameno Z m", -0.3, 0.3, 0.01]]:
		var sl := _slider(v, k[1], k[2], k[3], k[4])
		var key: String = k[0]
		sl.value_changed.connect(func(x: float) -> void: _arm_changed(key, x))
		_arm_sliders[key] = sl
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	v.add_child(h)
	for b: Array in [
		["Vynulovat nástroj", func() -> void:
			HandTune.set_tool(_hand_id, Vector3.ZERO, Vector3.ZERO)
			_sync_hand(true)],
		["Výchozí paže", func() -> void:
			HandTune.reset_arm()
			_sync_hand(true)],
		["Kopírovat hodnoty", func() -> void:
			DisplayServer.clipboard_set(HandTune.to_json())
			Events.toast("Hodnoty ruky jsou ve schránce – vlož je do zprávy (Ctrl+V).", "info")],
		["Uložit do projektu", func() -> void:
			if HandTune.save_project():
				Events.toast("Uloženo do " + HandTune.PATH + ".", "success")
			else:
				Events.toast("Ukládat jde jen ve hře spuštěné z editoru Godotu. Použij Kopírovat hodnoty.", "warn")],
	]:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(b[1])
		h.add_child(btn)
	v.add_child(UITheme.label("Natočení i posun platí jen pro nástroj, který držíš. Paži uvidíš při mytí: F3 jde otevřít i u okna. Změny se ukládají samy.", 12, Color(0.6, 0.66, 0.72)))


func _slider(parent: Control, title: String, lo: float, hi: float, step: float) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := UITheme.label(title, 13, Color(0.8, 0.84, 0.9))
	l.custom_minimum_size = Vector2(170, 0)
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.custom_minimum_size = Vector2(170, 20)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.focus_mode = Control.FOCUS_NONE
	row.add_child(sl)
	var val := UITheme.label("", 13, Color(1, 1, 1))
	val.custom_minimum_size = Vector2(56, 0)
	row.add_child(val)
	sl.value_changed.connect(func(x: float) -> void: val.text = ("%.0f" % x) if step >= 0.5 else ("%.3f" % x))
	return sl


func _current_tool() -> String:
	if player == null:
		return ""
	if player.mode == Player.Mode.CLEANING and player.cleaning.tool:
		return player.cleaning.tool.id
	return player.held.current_id() if player.held else ""


## Načte hodnoty do posuvníků (při otevření a po přepnutí nástroje).
func _sync_hand(force: bool = false) -> void:
	var id := _current_tool()
	if id == _hand_id and not force:
		return
	_hand_id = id
	var t := GameState.get_tool(id)
	_hand_title.text = "V ruce: %s" % (t.display_name if t else id)
	_syncing = true
	var r := HandTune.rot_deg(id)
	var p := HandTune.pos(id)
	var vals := [r.x, r.y, r.z, p.x, p.y, p.z]
	for i in 6:
		_tool_sliders[i].value = vals[i]
		_tool_sliders[i].value_changed.emit(_tool_sliders[i].value)
	var sh := HandTune.shoulder()
	var av := {"upper": HandTune.arm_f("upper"), "forearm": HandTune.arm_f("forearm"), "elbow_down": HandTune.arm_f("elbow_down"), "sx": sh.x, "sy": sh.y, "sz": sh.z}
	for k: String in _arm_sliders:
		_arm_sliders[k].value = av[k]
		_arm_sliders[k].value_changed.emit(_arm_sliders[k].value)
	_syncing = false


func _tool_changed() -> void:
	if _syncing or _hand_id == "":
		return
	var s := _tool_sliders
	HandTune.set_tool(_hand_id, Vector3(s[0].value, s[1].value, s[2].value), Vector3(s[3].value, s[4].value, s[5].value))


func _arm_changed(key: String, x: float) -> void:
	if _syncing:
		return
	if key.begins_with("s") and key.length() == 2:
		var sh := HandTune.shoulder()
		match key:
			"sx": sh.x = x
			"sy": sh.y = x
			"sz": sh.z = x
		HandTune.arm["shoulder"] = [snappedf(sh.x, 0.001), snappedf(sh.y, 0.001), snappedf(sh.z, 0.001)]
	else:
		HandTune.arm[key] = snappedf(x, 0.001)
	HandTune.dirty = true


func _row(parent: Control, title: String, buttons: Array) -> void:
	parent.add_child(UITheme.label(title, 15, Color(0.7, 0.78, 0.86), true))
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 6)
	parent.add_child(h)
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = Control.FOCUS_NONE
		var cb: Callable = b[1]
		btn.pressed.connect(func() -> void:
			cb.call()
			_refresh())
		h.add_child(btn)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		if player == null or ui == null or ui._in_menu:
			return
		if not visible and (ui.any_open() or not (player.mode == Player.Mode.WALK or player.mode == Player.Mode.CLEANING)):
			return
		get_viewport().set_input_as_handled()
		toggle()


func toggle() -> void:
	visible = not visible
	if visible:
		_sync_hand(true)
	player.ui_open = visible
	if not visible:
		HandTune.save_user()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	_refresh()


var _save_t := 0.0


func _process(_delta: float) -> void:
	if visible:
		_refresh()
		_sync_hand()
		# doladění ruky se ukládá samo (nejvýš jednou za sekundu, aby posuvník nepsal pořád)
		_save_t += _delta
		if HandTune.dirty and _save_t > 1.0:
			_save_t = 0.0
			HandTune.save_user()


func _refresh() -> void:
	if _status == null or world == null:
		return
	var w := world.weather
	_status.text = "%s · %s · den %d · %s\nPeníze %s · úroveň %d · pověst %d★%s" % [
		Atmosphere.clock_text(GameState.clock), world.atmosphere.season_name(), GameState.day,
		"bouřka" if w and w.is_storm() else "jasno",
		UITheme.money(GameState.money), GameState.level, GameState.stars(),
		" · Perfekcionista" if Settings.perfectionist else ""]


## Posune den na začátek daného ročního období (čas zůstane).
func _season(idx: int) -> void:
	if not Settings.seasons:
		Settings.seasons = true
	var cur := int(floorf(GameState.day / float(Atmosphere.SEASON_DAYS))) % 4
	var add := posmod(idx - cur, 4)
	GameState.day = (int(GameState.day / Atmosphere.SEASON_DAYS) + add) * Atmosphere.SEASON_DAYS


func _star() -> void:
	for step: int in GameState.REP_STEPS:
		if step > GameState.reputation:
			GameState.reputation = step
			Events.toast("Pověst: %d★" % GameState.stars(), "info")
			return


func _finish_window() -> void:
	var cam := player.camera
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 8.0)
	q.collision_mask = CleanableWindow.WINDOW_LAYER
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit["collider"] as Node).has_meta("window"):
		Events.toast("Podívej se na okno (do 8 m).", "info")
		return
	var w: CleanableWindow = (hit["collider"] as Node).get_meta("window")
	if w.completed:
		return
	w.activate()
	w.touched = true
	w.mask.clear_all()
	w.mask.flush()
	w._check_progress()


func _bird() -> void:
	var cam := player.camera
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 8.0)
	q.collision_mask = CleanableWindow.WINDOW_LAYER
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit["collider"] as Node).has_meta("window"):
		Events.toast("Podívej se na okno (do 8 m).", "info")
		return
	var w: CleanableWindow = (hit["collider"] as Node).get_meta("window")
	w.activate()
	w.add_bird_dropping(w.to_plane(hit["position"]), randi())


func _go(area: String) -> void:
	toggle()
	bypass = true
	world.travel("venkov" if area == "zakladna" else area, player)
	bypass = false
	if area == "zakladna":
		player.global_position = CompanyBase.BASE_SPOT
		player.reset_physics_interpolation()
		player._safe_hist.clear()
		player._air_top = CompanyBase.BASE_SPOT.y
