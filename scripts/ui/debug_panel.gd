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
		if not visible and (ui.any_open() or player.mode != Player.Mode.WALK):
			return
		get_viewport().set_input_as_handled()
		toggle()


func toggle() -> void:
	visible = not visible
	player.ui_open = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	_refresh()


func _process(_delta: float) -> void:
	if visible:
		_refresh()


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
