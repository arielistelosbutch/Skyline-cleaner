class_name Notifications
extends Control
## Jemná oznámení nahoře uprostřed (bez blikání) a slavnostní banner
## při dokončení zakázky nebo nové úrovni.

const MAX_VISIBLE := 4

var _box: VBoxContainer
var _banner: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _level_card: PanelContainer
var _level_title: Label
var _level_sub: Label
var _last_text := ""
var hud: HUD
## Karta „Zakázka splněna" (razítko, fotka před/po, odměna, mince do peněženky).
var _card: PanelContainer
var _card_photo: BeforeAfter
var _card_id := ""
var _card_tw: Tween
const CARD_W := 560.0
var _last_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(600, 0)
	UITheme.place(_box, Vector2(0.5, 0.0), Vector2(-300, 74), Vector2(600, 0))
	_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.add_theme_constant_override("separation", 8)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)

	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", UITheme.box(Color(0.98, 0.98, 0.96, 0.95), 22, 40, 34))
	_banner.custom_minimum_size = Vector2(520, 0)
	UITheme.place(_banner, Vector2(0.5, 0.5), Vector2(-260, -200), Vector2(520, 0))
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_child(v)
	_banner_title = UITheme.label("", 34, UITheme.ACCENT_DARK, true)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_banner_title)
	_banner_sub = UITheme.label("", 22, UITheme.TEXT)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_banner_sub)

	_build_level_card()

	Events.notify.connect(show_toast)
	Events.contract_completed.connect(_on_contract_completed)
	Events.level_up.connect(_on_level_up)
	Events.window_completed.connect(func(_id: String) -> void: _check_pop())


func show_toast(text: String, kind: String = "info") -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if text == _last_text and now - _last_time < 2.0:
		return
	_last_text = text
	_last_time = now
	while _box.get_child_count() >= MAX_VISIBLE:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	var accent := UITheme.ACCENT
	match kind:
		"success":
			accent = UITheme.SUCCESS
		"warn":
			accent = UITheme.WARN
		"money":
			accent = UITheme.GOLD
	var p := PanelContainer.new()
	var sb := UITheme.box(Color(0.98, 0.98, 0.97, 0.94), 12, 16, 14)
	sb.border_color = accent
	sb.border_width_left = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UITheme.label(text, 18)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.modulate.a = 0.0
	_box.add_child(p)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func show_banner(title: String, sub: String, hold: float = 3.0) -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	_banner.visible = true
	_banner.pivot_offset = _banner.size * 0.5
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(0.85, 0.85)
	var tw := _banner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_banner, "modulate:a", 1.0, 0.35)
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(_banner, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(func() -> void: _banner.visible = false)


func _on_contract_completed(id: String, money: int, xp: int) -> void:
	show_contract_card(id, money, xp)


## Karta po dokončení zakázky: razítko „Zakázka splněna", fotka před a po, která se
## sama „umyje", odměna, která se načte, a mince, které doletí k penězům vpravo nahoře.
## Klidné tempo, nic neblokuje – hráč může dál chodit a mýt.
func show_contract_card(id: String, money: int, xp: int) -> void:
	if _card:
		_card.queue_free()
	if _card_tw and _card_tw.is_valid():
		_card_tw.kill()
	var c := ContractManager.get_contract(id)
	var zen := Settings.zen
	_card_id = id
	_card = PanelContainer.new()
	var sb := UITheme.box(Color(0.99, 0.99, 0.97, 0.97), 22, 26, 20, UITheme.SUCCESS, 3)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 16
	_card.add_theme_stylebox_override("panel", sb)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(CARD_W, 0)
	UITheme.place(_card, Vector2(0.0, 0.5), Vector2(36, -250), Vector2(CARD_W, 0))
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	# razítko
	var stamp_box := Control.new()
	stamp_box.custom_minimum_size = Vector2(0, 52)
	stamp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stamp_box)
	var stamp := PanelContainer.new()
	stamp.add_theme_stylebox_override("panel", UITheme.box(Color(0, 0, 0, 0), 10, 16, 4, UITheme.SUCCESS, 4))
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sl := UITheme.label("ZAKÁZKA SPLNĚNA", 30, UITheme.SUCCESS.darkened(0.1), true)
	stamp.add_child(sl)
	stamp_box.add_child(stamp)
	stamp.position = Vector2(4, 2)
	var title := UITheme.label(c.title if c else "", 20, UITheme.TEXT, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	if c:
		var sub := UITheme.label("%s  ·  %d %s" % [c.location, c.window_ids.size(), "okno" if c.window_ids.size() == 1 else ("okna" if c.window_ids.size() < 5 else "oken")], 15, UITheme.TEXT_SOFT)
		v.add_child(sub)
	# fotka před a po (když ji hra umí vyfotit)
	_card_photo = null
	var bpath := str(Company.last_pair.get("before", "")) if str(Company.last_pair.get("id", "")) == id else ""
	if Company.photos_enabled and DisplayServer.get_name() != "headless" and bpath != "":
		_card_photo = BeforeAfter.new()
		_card_photo.custom_minimum_size = Vector2(CARD_W - 52, (CARD_W - 52) * 9.0 / 16.0)
		_card_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_photo.set_photos(Company.load_photo(bpath), null)
		v.add_child(_card_photo)
		if not Company.photo_pair_ready.is_connected(_on_pair):
			Company.photo_pair_ready.connect(_on_pair)
	# odměna, která se „načte"
	var reward := HBoxContainer.new()
	reward.add_theme_constant_override("separation", 24)
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(reward)
	var ml := UITheme.label("", 28, Color(0.75, 0.53, 0.08), true)
	var xl := UITheme.label("", 22, UITheme.ACCENT_DARK, true)
	if zen:
		ml.text = "Hotovo. Okna se lesknou."
		ml.add_theme_color_override("font_color", UITheme.ACCENT_DARK)
		reward.add_child(ml)
	else:
		reward.add_child(ml)
		reward.add_child(xl)
	# animace
	_card.modulate.a = 0.0
	_card.position.x -= 40.0
	stamp.pivot_offset = Vector2(150, 24)
	stamp.scale = Vector2(1.9, 1.9)
	stamp.rotation = -0.18
	stamp.modulate.a = 0.0
	var hold := 6.5 if _card_photo else 4.2
	if hud and not zen:
		hud.hold_money(1.2 + 1.5)
	var tw := create_tween()
	_card_tw = tw
	tw.set_parallel(true)
	tw.tween_property(_card, "modulate:a", 1.0, 0.35)
	tw.tween_property(_card, "position:x", _card.position.x + 40.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp, "modulate:a", 1.0, 0.25).set_delay(0.3)
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.35).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp, "rotation", -0.05, 0.35).set_delay(0.3)
	if not zen:
		tw.tween_method(func(f: float) -> void: ml.text = "+" + UITheme.money(int(round(money * f))), 0.0, 1.0, 1.1).set_delay(0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(f: float) -> void: xl.text = "+%d XP" % int(round(xp * f)), 0.0, 1.0, 1.1).set_delay(0.6)
		tw.tween_callback(func() -> void: _fly_coins(ml, money)).set_delay(1.8)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(_card, "modulate:a", 0.0, 0.8)
	var card := _card
	tw.chain().tween_callback(func() -> void:
		card.queue_free()
		if _card == card:
			_card = null)


func _on_pair(id: String, before_path: String, after_path: String) -> void:
	if id != _card_id or _card_photo == null or not is_instance_valid(_card_photo):
		return
	_card_photo.set_photos(Company.load_photo(before_path), Company.load_photo(after_path))
	_card_photo.play_wipe(1.8, 0.2)


## Mince vyletí od odměny na kartě a doletí k počítadlu peněz vpravo nahoře.
func _fly_coins(from: Control, money: int) -> void:
	if hud == null or not is_instance_valid(from):
		if hud:
			hud.hold_money(0.0)
			hud.gain_effect(money)
		return
	var start := from.global_position + Vector2(40, from.size.y * 0.5)
	var target := hud.money_anchor()
	var n := clampi(4 + money / 400, 5, 12)
	for k in n:
		var coin := Panel.new()
		var cs := UITheme.box(Color(1.0, 0.82, 0.3), 9, 0, 0, Color(0.8, 0.55, 0.1), 2)
		coin.add_theme_stylebox_override("panel", cs)
		coin.size = Vector2(18, 18)
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.pivot_offset = Vector2(9, 9)
		add_child(coin)
		coin.global_position = start + Vector2(randf_range(-20, 20), randf_range(-12, 12))
		coin.modulate.a = 0.0
		var p0 := coin.global_position
		var ctrl := (p0 + target) * 0.5 + Vector2(randf_range(-60, 60), -160.0 - randf() * 80.0)
		var last := k == n - 1
		var tw := coin.create_tween()
		tw.tween_interval(k * 0.07)
		tw.tween_property(coin, "modulate:a", 1.0, 0.1)
		tw.tween_method(func(t: float) -> void:
			var a := p0.lerp(ctrl, t)
			var b := ctrl.lerp(target, t)
			coin.global_position = a.lerp(b, t)
			coin.scale = Vector2.ONE * lerpf(1.0, 0.6, t), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			coin.queue_free()
			if hud:
				hud.pulse_money(0.5)
			if last and hud:
				hud.hold_money(0.0)
				hud.gain_effect(money))


## Výrazná zlatá karta při nové úrovni (talentový bod) – drží déle než běžný banner
## a nabízí rovnou otevřít talenty v tabletu klávesou [T].
func _build_level_card() -> void:
	_level_card = PanelContainer.new()
	var sb := UITheme.box(Color(1.0, 0.97, 0.86, 0.97), 24, 44, 30, UITheme.GOLD, 5)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 18
	_level_card.add_theme_stylebox_override("panel", sb)
	_level_card.custom_minimum_size = Vector2(600, 0)
	UITheme.place(_level_card, Vector2(0.5, 0.5), Vector2(-300, 20), Vector2(600, 0))
	_level_card.visible = false
	_level_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_level_card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	_level_card.add_child(v)
	var star := UITheme.label("★", 54, UITheme.GOLD, true)
	star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(star)
	_level_title = UITheme.label("", 38, Color(0.55, 0.38, 0.05), true)
	_level_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_level_title)
	_level_sub = UITheme.label("", 21, UITheme.TEXT)
	_level_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_level_sub)
	var key := UITheme.label("Stiskni  [T]  a vyber si talent", 24, UITheme.ACCENT_DARK, true)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(key)


func show_level_card(level: int) -> void:
	_level_title.text = "Nová úroveň %d!" % level
	var pts := GameState.talent_points
	_level_sub.text = "Získáváš talentový bod (k utracení: %d)." % pts if pts > 1 else "Získáváš talentový bod."
	_level_card.visible = true
	_level_card.pivot_offset = Vector2(300, 120)
	_level_card.modulate.a = 0.0
	_level_card.scale = Vector2(0.6, 0.6)
	var tw := _level_card.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_level_card, "modulate:a", 1.0, 0.3)
	tw.tween_property(_level_card, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(6.0)
	tw.chain().tween_property(_level_card, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(func() -> void: _level_card.visible = false)


func hide_level_card() -> void:
	_level_card.visible = false


func _on_level_up(level: int) -> void:
	await get_tree().create_timer(0.8).timeout
	show_level_card(level)


## Umyté okno: uprostřed obrazovky jemně „pukne" zelená fajfka.
func _check_pop() -> void:
	if hud == null or not hud.visible:
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.3, 0.7, 0.42, 0.92), 30, 0, 0, Color(1, 1, 1, 0.9), 3))
	p.custom_minimum_size = Vector2(60, 60)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UITheme.label("✓", 34, Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	UITheme.place(p, Vector2(0.5, 0.5), Vector2(-30, -130), Vector2(60, 60))
	add_child(p)
	p.pivot_offset = Vector2(30, 30)
	p.scale = Vector2(0.3, 0.3)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_property(p, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.5)
	tw.chain().set_parallel(true)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_property(p, "position:y", p.position.y - 30.0, 0.5)
	tw.chain().tween_callback(p.queue_free)
