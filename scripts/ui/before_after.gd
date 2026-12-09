class_name BeforeAfter
extends Control
## Fotka před a po: vlevo od dělicí čáry je budova umytá, vpravo ještě špinavá.
## Čára se dá táhnout myší (album) nebo jednou sama přejede zleva doprava
## (karta Zakázka splněna).

const SHADER := """
shader_type canvas_item;
uniform sampler2D before_tex : filter_linear;
uniform sampler2D after_tex : filter_linear;
uniform float split = 0.0;
uniform float has_before = 1.0;
uniform vec2 px = vec2(0.003, 0.005);
void fragment() {
	vec4 b = texture(before_tex, UV);
	vec4 a = texture(after_tex, UV);
	vec4 c = (UV.x < split || has_before < 0.5) ? a : b;
	// dělicí čára se stínem a rukojetí uprostřed
	float d = abs(UV.x - split);
	float line = (1.0 - smoothstep(px.x * 0.6, px.x * 1.4, d)) * has_before;
	float shadow = (1.0 - smoothstep(px.x, px.x * 5.0, d)) * 0.25 * has_before;
	vec2 hp = (UV - vec2(split, 0.5)) / px;
	float knob = (1.0 - smoothstep(9.0, 11.0, length(hp * vec2(1.0, px.y / px.x)))) * has_before;
	c.rgb = mix(c.rgb, vec3(0.0), shadow);
	c.rgb = mix(c.rgb, vec3(1.0), max(line, knob));
	COLOR = vec4(c.rgb, 1.0);
}
"""

static var _shader: Shader

var split := 0.0:
	set(v):
		split = clampf(v, 0.0, 1.0)
		if _rect:
			_rect.material.set_shader_parameter("split", split)
var interactive := false

var _rect: ColorRect
var _lbl_before: Label
var _lbl_after: Label
var _has_before := true


func _init() -> void:
	clip_contents = true
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _shader
	_rect.material = m
	add_child(_rect)
	_lbl_before = _tag("PŘED", Vector2(1.0, 0.0), Vector2(-74, 8))
	_lbl_after = _tag("PO", Vector2(0.0, 0.0), Vector2(8, 8))
	resized.connect(_on_resized)


func _tag(text: String, anchor: Vector2, off: Vector2) -> Label:
	var l := UITheme.label(text, 14, Color.WHITE, true)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.place(l, anchor, off, Vector2(66, 22))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _on_resized() -> void:
	if size.x > 0.0 and size.y > 0.0:
		_rect.material.set_shader_parameter("px", Vector2(1.5 / size.x, 1.5 / size.y))


func set_photos(before: Texture2D, after: Texture2D) -> void:
	_has_before = before != null
	var m: ShaderMaterial = _rect.material
	m.set_shader_parameter("before_tex", before if before else after)
	m.set_shader_parameter("after_tex", after if after else before)
	m.set_shader_parameter("has_before", 1.0 if _has_before and after != null else 0.0)
	_lbl_before.visible = _has_before and after != null
	_lbl_after.visible = after != null


static func from_paths(before_path: String, after_path: String, sz: Vector2) -> BeforeAfter:
	var ba := BeforeAfter.new()
	ba.custom_minimum_size = sz
	ba.set_photos(Company.load_photo(before_path), Company.load_photo(after_path))
	ba.split = 0.5
	return ba


## Jednou přejede čarou zleva doprava – špinavá budova se „umyje".
func play_wipe(duration: float = 1.8, delay: float = 0.3) -> void:
	split = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "split", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseMotion:
		split = event.position.x / maxf(1.0, size.x)
	elif event is InputEventMouseButton and event.pressed:
		split = event.position.x / maxf(1.0, size.x)
