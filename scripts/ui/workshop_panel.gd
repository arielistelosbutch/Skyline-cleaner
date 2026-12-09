class_name WorkshopPanel
extends Control
## Dílna u pracovního stolu v garáži: údržba nástrojů (výměna gumy stěrky, hadru,
## houbičky…) a s Míchací sadou míchání vlastních přípravků.
## Údržbu (bez míchání) nabízí i obchod v kategorii Servis.

var _content: VBoxContainer
var _tabs: HBoxContainer
var _money: Label
var _tab := "udrzba"
## Rozpracovaný recept v míchání.
var _doses := {}
var _scent := ""
var _name := ""
var _slot := 0
var _name_edit: LineEdit
var _preview: Label
var _price_btn: Button
var _dose_labels := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.1, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.96, 0.94, 0.9), 20, 26, 22))
	panel.custom_minimum_size = Vector2(1080, 720)
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var titles := VBoxContainer.new()
	head.add_child(titles)
	titles.add_child(UITheme.label("Dílna – pracovní stůl", 28, UITheme.TEXT, true))
	titles.add_child(UITheme.label("Údržba nástrojů a míchání vlastních přípravků.", 15, UITheme.TEXT_SOFT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_money = UITheme.label("", 24, Color(0.75, 0.55, 0.1), true)
	head.add_child(_money)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	root.add_child(_tabs)
	for t: Array in [["udrzba", "Údržba nástrojů"], ["michani", "Míchání přípravků"]]:
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(220, 40)
		b.set_meta("tab", t[0])
		var id: String = t[0]
		b.pressed.connect(func() -> void:
			_tab = id
			refresh())
		_tabs.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	root.add_child(UITheme.label("[E] / [Esc] odejít od stolu", 14, UITheme.TEXT_SOFT))


func open(tab: String = "") -> void:
	if tab != "":
		_tab = tab
	visible = true
	_load_slot(_slot)
	refresh()


func refresh() -> void:
	_money.text = UITheme.money(GameState.money) if not Settings.zen else ""
	for b in _tabs.get_children():
		var active: bool = b.get_meta("tab", "") == _tab
		b.add_theme_stylebox_override("normal", UITheme.box(UITheme.ACCENT_DARK if active else Color(0.62, 0.7, 0.72), 10, 12, 14))
	for ch in _content.get_children():
		_content.remove_child(ch)
		ch.queue_free()
	_dose_labels.clear()
	if _tab == "michani":
		_mixing()
	else:
		build_service(_content, true, refresh)


# ------------------------------------------------------------------ údržba

## Seznam ručních nástrojů se stavem a výměnou. can_fix = false → jen přehled (tablet).
static func build_service(parent: VBoxContainer, can_fix: bool, on_change: Callable) -> void:
	var intro := UITheme.label("Ruční nástroje se pomalu opotřebují – guma stěrky ztvrdne, hadr se vytahá, štětiny se ohnou. Opotřebovaný nástroj čistí jen o trochu hůř, nikdy nepřestane fungovat. Výměna je levná." if not Settings.zen else "Zenový režim: nástroje se neopotřebí.", 15, UITheme.TEXT_SOFT)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(intro)
	for t in GameState.owned_tools("rag"):
		if not GameState.wears(t):
			continue
		var cond := GameState.condition(t.id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.box(Color.WHITE, 12, 18, 12, Color(0.85, 0.88, 0.88), 1))
		parent.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		card.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UITheme.label(t.display_name, 19, UITheme.TEXT, true))
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = cond
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		var fill := UITheme.box(UITheme.SUCCESS if cond > 60 else (UITheme.GOLD if cond > 30 else UITheme.WARN), 5, 0, 0)
		bar.add_theme_stylebox_override("fill", fill)
		v.add_child(bar)
		var state := "jako nový" if cond >= 95 else ("v pořádku" if cond > 60 else ("opotřebovaný – čistí o něco hůř" if cond > 25 else "hodně opotřebovaný – výměna se vyplatí"))
		v.add_child(UITheme.label("Stav %d %%  ·  %s  ·  vyměňuje se: %s" % [cond, state, GameState.wear_part(t)], 14, UITheme.TEXT_SOFT))
		var right := VBoxContainer.new()
		right.custom_minimum_size = Vector2(220, 0)
		right.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(right)
		if can_fix:
			var b := Button.new()
			b.custom_minimum_size = Vector2(210, 40)
			if cond >= 100:
				b.text = "Není co měnit"
				b.disabled = true
			else:
				b.text = "Vyměnit za %s" % UITheme.money(GameState.service_cost(t.id))
				b.disabled = GameState.money < GameState.service_cost(t.id)
			b.pressed.connect(func() -> void:
				GameState.service_tool(t.id)
				if on_change.is_valid():
					on_change.call())
			right.add_child(b)
		else:
			right.add_child(UITheme.label("výměna %s" % UITheme.money(GameState.service_cost(t.id)), 15, Color(0.7, 0.5, 0.1), true))
	if can_fix:
		var worn := GameState.worn_tools()
		if worn.size() > 1:
			var total := 0
			for t in worn:
				total += GameState.service_cost(t.id)
			var all := Button.new()
			all.text = "Vyměnit vše opotřebované (%d) za %s" % [worn.size(), UITheme.money(total)]
			all.custom_minimum_size = Vector2(0, 44)
			all.disabled = GameState.money < total
			all.pressed.connect(func() -> void:
				for t in GameState.worn_tools():
					GameState.service_tool(t.id)
				if on_change.is_valid():
					on_change.call())
			parent.add_child(all)


# ------------------------------------------------------------------ míchání

func _load_slot(i: int) -> void:
	_slot = i
	var id := "mix_%d" % (i + 1)
	_doses = {}
	_scent = ""
	_name = ""
	for r in GameState.mixes:
		if str(r.get("id", "")) == id:
			_doses = (r.get("doses", {}) as Dictionary).duplicate()
			_scent = str(r.get("scent", ""))
			_name = str(r.get("name", ""))


func _mixing() -> void:
	if not Mixing.available():
		var l := UITheme.label("Na míchání potřebuješ Míchací sadu (obchod, kategorie Chemie, od úrovně 4). Pak si tady u stolu namícháš vlastní přípravek: víc pěny, déle mokré sklo, citrus na mastnotu, vůni – a pojmenuješ si ho.", 16, UITheme.TEXT_SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(l)
		return
	var intro := UITheme.label("Do základního saponátu přidáš dávky složek (do lahve se vejde %d dávek, síla složek ×%.2f). Hotový přípravek najdeš mezi přípravky [Q]. Talenty ve větvi Zručnost přidají místo v lahvi, sílu i ULTRA složku." % [Mixing.capacity(), Mixing.potency()], 15, UITheme.TEXT_SOFT)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(intro)
	# lahve (sloty receptů)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	_content.add_child(slots)
	for i in Mixing.SLOTS:
		var b := Button.new()
		var existing := ""
		for r in GameState.mixes:
			if str(r.get("id", "")) == "mix_%d" % (i + 1):
				existing = GameState.get_tool("mix_%d" % (i + 1)).display_name
		b.text = "Lahev %d: %s" % [i + 1, existing if existing != "" else "prázdná"]
		b.toggle_mode = true
		b.button_pressed = _slot == i
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func() -> void:
			_load_slot(idx)
			refresh())
		slots.add_child(b)
	for g in Mixing.INGREDIENTS:
		var id: String = g["id"]
		var unlocked := Mixing.unlocked(id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.box(Color.WHITE if unlocked else Color(0.93, 0.93, 0.94), 12, 16, 10, Color(0.85, 0.88, 0.88), 1))
		_content.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		card.add_child(h)
		var sw := PanelContainer.new()
		sw.custom_minimum_size = Vector2(26, 26)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.add_theme_stylebox_override("panel", UITheme.box(g["color"], 13, 0, 0, (g["color"] as Color).darkened(0.3), 2))
		h.add_child(sw)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UITheme.label("%s  ·  %s / dávka" % [g["name"], UITheme.money(int(g["price"]))], 17, UITheme.TEXT if unlocked else UITheme.TEXT_SOFT, true))
		var dl := UITheme.label(str(g["desc"]) if unlocked else "Odemkne talent Ultra receptura (větev Zručnost).", 14, UITheme.TEXT_SOFT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(dl)
		var minus := Button.new()
		minus.text = "−"
		minus.custom_minimum_size = Vector2(44, 40)
		minus.disabled = not unlocked
		h.add_child(minus)
		var n := UITheme.label(str(int(_doses.get(id, 0))), 22, UITheme.TEXT, true)
		n.custom_minimum_size = Vector2(36, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(n)
		_dose_labels[id] = n
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(44, 40)
		plus.disabled = not unlocked
		h.add_child(plus)
		minus.pressed.connect(func() -> void: _change(id, -1))
		plus.pressed.connect(func() -> void: _change(id, 1))
	# vůně a jméno
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_content.add_child(row)
	row.add_child(UITheme.label("Vůně", 16, UITheme.TEXT_SOFT))
	var ob := OptionButton.new()
	for i in Mixing.SCENTS.size():
		ob.add_item(str(Mixing.SCENTS[i][1]))
		if Mixing.SCENTS[i][0] == _scent:
			ob.selected = i
	ob.item_selected.connect(func(i: int) -> void:
		_scent = str(Mixing.SCENTS[i][0])
		_update_preview())
	row.add_child(ob)
	row.add_child(UITheme.label("Název", 16, UITheme.TEXT_SOFT))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 28
	_name_edit.custom_minimum_size = Vector2(320, 40)
	_name_edit.placeholder_text = Mixing.suggest_name(_doses, _scent)
	_name_edit.text = _name
	_name_edit.text_changed.connect(func(t: String) -> void: _name = t)
	row.add_child(_name_edit)
	_preview = UITheme.label("", 15, UITheme.ACCENT_DARK, true)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_preview)
	_price_btn = Button.new()
	_price_btn.custom_minimum_size = Vector2(0, 48)
	_price_btn.pressed.connect(_brew)
	_content.add_child(_price_btn)
	_update_preview()


func _change(id: String, d: int) -> void:
	if not Mixing.unlocked(id):
		return
	var n := clampi(int(_doses.get(id, 0)) + d, 0, Mixing.MAX_PER_INGREDIENT)
	if d > 0 and Mixing.total(_doses) >= Mixing.capacity():
		Events.toast("Lahev je plná (%d dávek). Víc místa dají talenty Domácí chemik a Ultra receptura." % Mixing.capacity(), "info")
		return
	_doses[id] = n
	if n == 0:
		_doses.erase(id)
	if _dose_labels.has(id):
		_dose_labels[id].text = str(n)
	Audio.play("click", -10.0, 1.4)
	_update_preview()


func _update_preview() -> void:
	if _preview == null:
		return
	var pot := Mixing.potency()
	var ultra := Mixing.is_ultra(_doses)
	_preview.text = "%sDávek %d / %d  ·  %s" % ["✦ ULTRA přípravek  ·  " if ultra else "", Mixing.total(_doses), Mixing.capacity(), Mixing.describe(_doses, pot)]
	_preview.add_theme_color_override("font_color", Color(0.5, 0.3, 0.8) if ultra else UITheme.ACCENT_DARK)
	if _name_edit:
		_name_edit.placeholder_text = Mixing.suggest_name(_doses, _scent)
	var cost := Mixing.price(_doses)
	_price_btn.text = "Namíchat do lahve %d za %s" % [_slot + 1, UITheme.money(cost)]
	_price_btn.disabled = GameState.money < cost or Mixing.total(_doses) == 0


func _brew() -> void:
	var cost := Mixing.price(_doses)
	if GameState.money < cost or Mixing.total(_doses) == 0:
		return
	GameState.add_money(-cost)
	var r := {"id": "mix_%d" % (_slot + 1), "name": _name.strip_edges(), "doses": _doses.duplicate(), "scent": _scent, "pot": Mixing.potency()}
	var t := GameState.register_mix(r)
	GameState.set_active(t.id)
	GameState.stats["mixes_made"] = int(GameState.stats.get("mixes_made", 0)) + 1
	Audio.play("spray", -4.0, 0.8)
	Events.toast("Namícháno: %s. Je v rozprašovači – přepínáš klávesou [Q]." % t.display_name, "success")
	if Mixing.is_ultra(_doses) and not GameState.stats.has("ultra_made"):
		GameState.stats["ultra_made"] = 1
		Events.toast("Tvůj první ULTRA přípravek! Takový v obchodě nekoupíš.", "money")
	refresh()
