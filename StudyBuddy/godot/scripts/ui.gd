class_name Ui extends RefCounted
## Small helpers so every screen has the same spacing and look.


static func label(text := "", variant := "", centered := false) -> Label:
    var l := Label.new()
    l.text = text
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else Style.start_align()
    if variant != "":
        l.theme_type_variation = variant
    l.language = "ur" if Store.is_urdu() else "en"
    l.text_direction = Control.TEXT_DIRECTION_AUTO
    return l


static func eyebrow(text: String) -> Label:
    return label(text if Store.is_urdu() else text.to_upper(), "EyebrowLabel")


## A one-line note showing which textbook (PDF) is being used. Nothing if none was added.
static func book_tag(parent: Node) -> void:
    if Store.book_title == "":
        return
    parent.add_child(label("▤ " + I18n.f("book_using", {"a": Store.book_title}), "MutedLabel"))


static func vbox(sep := 12) -> VBoxContainer:
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", sep)
    v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return v


static func flow(sep := 10) -> HFlowContainer:
    var f := HFlowContainer.new()
    f.add_theme_constant_override("h_separation", sep)
    f.add_theme_constant_override("v_separation", sep)
    f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return f


## A card (rounded panel). variation: Card, Lav, Mint, Peach, Good, Quote. Returns the inner column.
static func add_card(parent: Node, variation := "Card") -> VBoxContainer:
    var p := PanelContainer.new()
    p.theme_type_variation = variation
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(p)
    var v := vbox(12)
    p.add_child(v)
    return v


## A small rounded label such as "CORE CONCEPTS" or "2 marks".
static func chip(parent: Node, text: String) -> void:
    var p := PanelContainer.new()
    p.theme_type_variation = "Chip"
    p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    var l := Label.new()
    l.text = text if Store.is_urdu() else text.to_upper()
    l.theme_type_variation = "ChipLabel"
    l.autowrap_mode = TextServer.AUTOWRAP_OFF
    l.language = "ur" if Store.is_urdu() else "en"
    l.text_direction = Control.TEXT_DIRECTION_AUTO
    p.add_child(l)
    parent.add_child(p)


static func line_edit(placeholder := "", text := "", secret := false) -> LineEdit:
    var l := LineEdit.new()
    l.placeholder_text = placeholder
    l.text = text
    l.secret = secret
    l.custom_minimum_size = Vector2(0, 64)
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.alignment = Style.start_align()
    l.language = "ur" if Store.is_urdu() else "en"
    l.text_direction = Control.TEXT_DIRECTION_AUTO
    return l


## A text box with a round microphone button beside it. Returns [row, line_edit].
static func mic_field(placeholder := "", text := "") -> Array:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var e := line_edit(placeholder, text)
    row.add_child(e)
    var m := MicButton.new()
    m.custom_minimum_size = Vector2(68, 68)
    row.add_child(m)
    return [row, e]


## Use "→" as the icon on a button to get the round arrow on the far side.
static func button(text: String, icon := "", variant := "normal", sub := "", trail := "") -> WButton:
    if icon == "→":
        icon = ""
        trail = "→"
    return WButton.make(text, icon, variant, sub, trail)


static func clear(node: Node) -> void:
    for ch in node.get_children():
        node.remove_child(ch)
        ch.queue_free()


static func _width() -> float:
    return maxf(80.0, minf(150.0, 380.0 / Store.text_scale - 24.0))


static func _cbtn(text: String, cb: Callable) -> WButton:
    var b := WButton.make(text, "", "normal")
    b.size_flags_horizontal = Control.SIZE_FILL
    b.custom_minimum_size = Vector2(_width(), 64)
    b.pressed.connect(cb)
    return b


## The row shown after every answer: voice/text, Urdu/English, read again, bigger, smaller.
static func controls(parent: Node, main: Node, read_cb: Callable) -> void:
    var f := flow(10)
    parent.add_child(f)
    var vtxt := I18n.t("voice_label") + ": " + (I18n.t("on") if Store.voice_on else I18n.t("off"))
    f.add_child(_cbtn(vtxt, Callable(main, "toggle_voice")))
    f.add_child(_cbtn(I18n.t("answers_label") + ": " + ("اردو" if Store.is_urdu() else "English"), Callable(main, "toggle_lang")))
    f.add_child(_cbtn(I18n.t("read_again"), read_cb))
    f.add_child(_cbtn(I18n.t("bigger"), Callable(main, "step_scale").bind(1)))
    f.add_child(_cbtn(I18n.t("smaller"), Callable(main, "step_scale").bind(-1)))


## A row of choice buttons. The chosen one is filled and has a tick.
static func choices(parent: Node, labels: Array, selected: int, cb: Callable) -> void:
    var f := flow(10)
    parent.add_child(f)
    for i in labels.size():
        var on := i == selected
        var b := WButton.make(("✓ " if on else "") + str(labels[i]), "", "primary" if on else "normal")
        b.size_flags_horizontal = Control.SIZE_FILL
        b.custom_minimum_size = Vector2(_width(), 64)
        b.pressed.connect(cb.bind(i))
        f.add_child(b)


## The three tabs Read / Watch / Quiz.
static func steps(parent: Node, n: int) -> void:
    var panel := PanelContainer.new()
    panel.theme_type_variation = "Nav"
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(panel)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 6)
    panel.add_child(row)
    var names := ["step_read", "step_watch", "step_quiz"]
    var compact := Store.text_scale >= 2.0
    for i in 3:
        var on := (i + 1) == n
        var p := PanelContainer.new()
        p.theme_type_variation = "StepOn" if on else "StepOff"
        p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var l := Label.new()
        l.text = str(i + 1) if compact else "%d %s" % [i + 1, I18n.t(names[i])]
        l.theme_type_variation = "ChipLabel"
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        l.language = "ur" if Store.is_urdu() else "en"
        l.text_direction = Control.TEXT_DIRECTION_AUTO
        l.add_theme_color_override("font_color", Style.c["on_primary"] if on else Style.c["text"])
        p.add_child(l)
        row.add_child(p)


static func progress(parent: Node, value: float, max_value: float) -> void:
    var p := ProgressBar.new()
    p.max_value = max_value
    p.value = value
    p.show_percentage = false
    p.custom_minimum_size = Vector2(0, 14)
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(p)


## A coloured square holding a number (used for the notes list).
static func num_square(n: int, tone: String) -> PanelContainer:
    var p := PanelContainer.new()
    p.theme_type_variation = tone
    p.custom_minimum_size = Vector2(48, 48)
    p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    var l := Label.new()
    l.text = str(n)
    l.theme_type_variation = "HeadingLabel"
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_OFF
    p.add_child(l)
    return p


## One big number with a small caption, in a pastel tile.
static func stat(parent: Node, value: String, caption: String, tone: String) -> void:
    var p := PanelContainer.new()
    p.theme_type_variation = tone
    p.custom_minimum_size = Vector2(_width(), 0)
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var v := vbox(4)
    p.add_child(v)
    v.add_child(label(value, "HeadingLabel", true))
    v.add_child(label(caption, "SmallLabel", true))
    parent.add_child(p)


static func videos(parent: Node, vids: Array) -> void:
    if vids.is_empty():
        return
    var cv := add_card(parent)
    cv.add_child(label(I18n.t("videos"), "HeadingLabel"))
    for v in vids:
        var url := str(v.get("url", ""))
        var b := WButton.make(str(v.get("title", url)), "▶", "normal", "", "↗")
        b.pressed.connect(_open_url.bind(url))
        cv.add_child(b)


static func sources(parent: Node, srcs: Array) -> void:
    if srcs.is_empty():
        return
    var cs := add_card(parent)
    cs.add_child(label(I18n.t("sources"), "HeadingLabel"))
    var i := 1
    for s in srcs:
        var text := str(s)
        var url := ""
        var p := text.rfind("(http")
        if p >= 0:
            url = text.substr(p + 1).rstrip(")")
            text = text.substr(0, p).strip_edges()
        var b := WButton.make(text, str(i), "normal", "", "↗" if url != "" else "")
        if url != "":
            b.pressed.connect(_open_url.bind(url))
        cs.add_child(b)
        i += 1


static func _open_url(url: String) -> void:
    if url != "":
        OS.shell_open(url)
