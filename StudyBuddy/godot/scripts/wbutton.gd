class_name WButton extends PanelContainer
## Buttons in the Stitch style. Three kinds:
##   make()       full-width row button: optional round icon on one side, round arrow on the other
##   make_small() compact pill or round button for the top bar (text never wraps)
##   make_nav()   icon above a short label, for the bottom bar

signal pressed

var variant := "normal"
var title: Label
var sub: Label
var icon_lbl: Label
var lead: PanelContainer
var trail_box: PanelContainer
var trail_lbl: Label
var enabled := true
var kind := "row"
var _hover := false
var _down := false
var _focus := false
var _press_pos := Vector2.ZERO


static func make(text: String, icon := "", v := "normal", subtext := "", trail := "") -> WButton:
    var b := WButton.new()
    b.variant = v
    b.kind = "row"
    b._build_row(text, icon, subtext, trail)
    return b


static func make_small(text: String, icon := "", v := "normal", min_w := 0.0) -> WButton:
    var b := WButton.new()
    b.variant = v
    b.kind = "small"
    b._build_small(text, icon, min_w)
    return b


static func make_nav(text: String, icon: String) -> WButton:
    var b := WButton.new()
    b.variant = "ghost"
    b.kind = "nav"
    b._build_nav(text, icon)
    return b


func _common() -> void:
    focus_mode = Control.FOCUS_ALL
    mouse_filter = Control.MOUSE_FILTER_PASS   # PASS so dragging over a button still scrolls the page
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    mouse_entered.connect(_on_hover.bind(true))
    mouse_exited.connect(_on_hover.bind(false))
    focus_entered.connect(_on_focus.bind(true))
    focus_exited.connect(_on_focus.bind(false))


func _mk_label(text: String, variation: String, centered: bool, wrap: bool) -> Label:
    var l := Label.new()
    l.text = text
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wrap else Control.SIZE_SHRINK_CENTER
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else Style.start_align()
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.theme_type_variation = variation
    l.language = "ur" if Store.is_urdu() else "en"
    l.text_direction = Control.TEXT_DIRECTION_AUTO
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l


func _circle(sz: float, content: Label) -> PanelContainer:
    var p := PanelContainer.new()
    p.custom_minimum_size = Vector2(sz, sz)
    p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    p.add_child(content)
    return p


func _build_row(text: String, icon: String, subtext: String, trail: String) -> void:
    _common()
    var compact := Store.text_scale >= 2.0
    custom_minimum_size = Vector2(0, 64)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_theme_constant_override("separation", 14)
    add_child(row)
    icon_lbl = _mk_label(icon, "ButtonLabel", true, false)
    icon_lbl.add_theme_font_size_override("font_size", 28)
    if icon != "":
        lead = _circle(52.0, icon_lbl)
        lead.visible = not compact
        row.add_child(lead)
    else:
        icon_lbl.free()
        icon_lbl = null
    var col := VBoxContainer.new()
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_child(col)
    var centered := icon == "" and trail == "" and subtext == ""
    title = _mk_label(text, "ButtonLabel", centered, true)
    col.add_child(title)
    if subtext != "":
        sub = _mk_label(subtext, "SmallLabel", false, true)
        col.add_child(sub)
    trail_lbl = _mk_label(trail, "ButtonLabel", true, false)
    if trail != "":
        trail_box = _circle(48.0, trail_lbl)
        trail_box.visible = not compact
        row.add_child(trail_box)
    else:
        trail_lbl.free()
        trail_lbl = null
    _restyle()


func _build_small(text: String, icon: String, min_w: float) -> void:
    _common()
    custom_minimum_size = Vector2(min_w, 56)
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_theme_constant_override("separation", 8)
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    add_child(row)
    icon_lbl = _mk_label(icon, "ButtonLabel", true, false)
    icon_lbl.add_theme_font_size_override("font_size", 28)
    icon_lbl.visible = icon != ""
    row.add_child(icon_lbl)
    title = _mk_label(text, "ButtonLabel", true, false)
    title.visible = text != ""
    row.add_child(title)
    _restyle()


func _build_nav(text: String, icon: String) -> void:
    _common()
    custom_minimum_size = Vector2(0, 68)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var col := VBoxContainer.new()
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_theme_constant_override("separation", 0)
    add_child(col)
    icon_lbl = _mk_label(icon, "ButtonLabel", true, false)
    icon_lbl.add_theme_font_size_override("font_size", 28)
    icon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_child(icon_lbl)
    title = _mk_label(text, "SmallLabel", true, false)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_child(title)
    _restyle()


func set_compact(on: bool) -> void:
    if kind == "nav" or kind == "small":
        if icon_lbl.text != "":
            title.visible = (not on) and title.text != ""


func set_hidden_keep_space(on: bool) -> void:
    modulate = Color(1, 1, 1, 0.0 if on else 1.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_PASS
    focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL


func set_enabled(on: bool) -> void:
    enabled = on
    modulate = Color(1, 1, 1, 1.0 if on else 0.5)


func _on_hover(on: bool) -> void:
    _hover = on
    _restyle()


func _on_focus(on: bool) -> void:
    _focus = on
    _restyle()


func _restyle() -> void:
    var st := "normal"
    if _down:
        st = "pressed"
    elif _focus:
        st = "focus"
    elif _hover:
        st = "hover"
    var sbox := Style.btn_box(variant, st)
    if kind == "nav":
        sbox.set_content_margin_all(6)
    elif kind == "small":
        sbox.set_content_margin_all(8)
        sbox.content_margin_left = 16
        sbox.content_margin_right = 16
    add_theme_stylebox_override("panel", sbox)
    var col := Style.on_color(variant)
    if title != null:
        title.add_theme_color_override("font_color", col)
    if icon_lbl != null:
        icon_lbl.add_theme_color_override("font_color", col)
    if sub != null:
        sub.add_theme_color_override("font_color", col if variant == "primary" else Style.c["muted"])
    if lead != null:
        lead.add_theme_stylebox_override("panel", Style.box(Style.lead_bg(variant), Color(0, 0, 0, 0), 0, 26, 0))
    if trail_box != null:
        var tc := Style.trail_colors(variant)
        trail_box.add_theme_stylebox_override("panel", Style.box(tc[0], Color(0, 0, 0, 0), 0, 24, 0))
        trail_lbl.add_theme_color_override("font_color", tc[1])


func _gui_input(e: InputEvent) -> void:
    if not enabled:
        return
    var m := e as InputEventMouseButton
    if m != null and m.button_index == MOUSE_BUTTON_LEFT:
        if m.pressed:
            _down = true
            _press_pos = m.global_position
            _restyle()
        else:
            var moved: float = m.global_position.distance_to(_press_pos)
            var fire := _down and moved < 16.0
            _down = false
            _restyle()
            if fire:
                pressed.emit()
    elif e.is_action_pressed("ui_accept"):
        pressed.emit()
