extends Control
## The shell: top bar, scrolling screen area, status line, bottom bar with the big Speak button.

const SCREENS := {
    "language": preload("res://scripts/screens/screen_language.gd"),
    "setup": preload("res://scripts/screens/screen_setup.gd"),
    "home": preload("res://scripts/screens/screen_home.gd"),
    "tutor": preload("res://scripts/screens/screen_tutor.gd"),
    "study": preload("res://scripts/screens/screen_study.gd"),
    "assignment": preload("res://scripts/screens/screen_assignment.gd"),
    "settings": preload("res://scripts/screens/screen_settings.gd"),
}

var stack: Array = []
var current: Screen = null
var current_name := ""
var current_args: Dictionary = {}
var shell: Control = null
var holder: MarginContainer
var scroll: ScrollContainer
var back_btn: WButton
var lang_btn: WButton
var book_btn: WButton
var nav_btns: Array = []
var mic_lbl: Label
var status_panel: PanelContainer
var status_label: Label
var toast_timer: Timer


func _ready() -> void:
    get_tree().node_added.connect(_on_node_added)
    toast_timer = Timer.new()
    toast_timer.one_shot = true
    add_child(toast_timer)
    toast_timer.timeout.connect(hide_status)
    Voice.state_changed.connect(_on_voice_state)
    Voice.heard.connect(_on_heard)
    Voice.failed.connect(_on_failed)
    get_window().content_scale_factor = Store.text_scale
    _build_shell()
    go("home" if Store.onboarded else "language", {}, true)
    check_book()


## Cards, chips and bars must not swallow touch drags, or the page cannot be scrolled/panned over them.
func _on_node_added(n: Node) -> void:
    if n is WButton or n is MicButton:
        return
    if n is PanelContainer:
        (n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
    elif n is ProgressBar:
        (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _margin(l: int, t: int, r: int, b: int) -> MarginContainer:
    var m := MarginContainer.new()
    m.add_theme_constant_override("margin_left", l)
    m.add_theme_constant_override("margin_top", t)
    m.add_theme_constant_override("margin_right", r)
    m.add_theme_constant_override("margin_bottom", b)
    return m


func _build_shell() -> void:
    if shell != null:
        shell.queue_free()
    theme = Style.build_theme()
    layout_direction = Control.LAYOUT_DIRECTION_RTL if Store.is_urdu() else Control.LAYOUT_DIRECTION_LTR
    var zoom := Store.text_scale
    # Magnified: the top bar and Home/Settings move INTO the scrolling page, so the whole app can be panned.
    var mag := zoom >= 2.0
    var side := 8 if mag else 16
    shell = Control.new()
    shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shell)
    var bg := ColorRect.new()
    bg.color = Style.c["bg"]
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shell.add_child(bg)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    shell.add_child(root)

    # top bar: back circle, brand title, language pill (wraps when magnified)
    var top := _margin(side, 12, side, 6)
    var tb: Container
    if mag:
        tb = HFlowContainer.new()
        tb.add_theme_constant_override("h_separation", 10)
        tb.add_theme_constant_override("v_separation", 10)
    else:
        tb = HBoxContainer.new()
        tb.add_theme_constant_override("separation", 10)
    top.add_child(tb)
    back_btn = WButton.make_small("", "→" if Store.is_urdu() else "←", "normal", 56.0)
    back_btn.pressed.connect(go_back)
    tb.add_child(back_btn)
    var brand := Ui.label(I18n.t("app_name") + ".", "BrandLabel", true)
    brand.autowrap_mode = TextServer.AUTOWRAP_OFF
    brand.clip_text = true
    brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    brand.visible = not mag
    tb.add_child(brand)
    book_btn = WButton.make_small("", "▤", "lav", 56.0)   # small icon: a textbook PDF is in use
    book_btn.pressed.connect(go.bind("settings"))
    book_btn.visible = Store.book_title != ""
    tb.add_child(book_btn)
    lang_btn = WButton.make_small("EN / اردو", "", "normal", 104.0)
    lang_btn.pressed.connect(toggle_lang)
    tb.add_child(lang_btn)

    # scrolling content (both directions when magnified)
    scroll = ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if mag else ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.scroll_deadzone = 10
    scroll.follow_focus = true
    var page: VBoxContainer = null
    if mag:
        root.add_child(scroll)
        page = VBoxContainer.new()
        page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        page.size_flags_vertical = Control.SIZE_EXPAND_FILL
        page.add_theme_constant_override("separation", 0)
        scroll.add_child(page)
        page.add_child(top)
    else:
        root.add_child(top)
        root.add_child(scroll)
    holder = MarginContainer.new()
    holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if mag:
        holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
    for sd in ["left", "right", "top", "bottom"]:
        holder.add_theme_constant_override("margin_" + sd, side + 4 if sd in ["left", "right"] else 12)
    if mag:
        page.add_child(holder)
    else:
        scroll.add_child(holder)

    # Home / Settings buttons
    var home := WButton.make_nav(I18n.t("home"), "⌂")
    home.pressed.connect(go_home)
    var st := WButton.make_nav(I18n.t("settings"), "⚙")
    st.pressed.connect(go.bind("settings"))
    nav_btns = [home, st]

    # microphone with its small label
    var mic_col := VBoxContainer.new()
    mic_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mic_col.alignment = BoxContainer.ALIGNMENT_CENTER
    mic_col.add_theme_constant_override("separation", 0)
    var mic := MicButton.new()
    mic.custom_minimum_size = Vector2(64, 64) if mag else Vector2(84, 84)
    mic_col.add_child(mic)
    mic_lbl = Label.new()
    mic_lbl.text = I18n.t("speak")
    mic_lbl.theme_type_variation = "SmallLabel"
    mic_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mic_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
    mic_lbl.visible = not mag
    mic_col.add_child(mic_lbl)

    if mag:
        # Home / Settings at the end of the scrolling page
        var navrow := _margin(side, 4, side, 12)
        var fl := HFlowContainer.new()
        fl.add_theme_constant_override("h_separation", 8)
        fl.add_theme_constant_override("v_separation", 8)
        fl.alignment = FlowContainer.ALIGNMENT_CENTER
        navrow.add_child(fl)
        for b in nav_btns:
            fl.add_child(b)
        page.add_child(navrow)

    # one-line status (listening, heard, errors)
    var sm := _margin(side, 4, side, 4)
    root.add_child(sm)
    status_panel = PanelContainer.new()
    status_panel.theme_type_variation = "Status"
    status_panel.visible = false
    sm.add_child(status_panel)
    status_label = Ui.label("", "StatusLabel", true)
    status_panel.add_child(status_label)

    # bottom bar: always visible. Normal: Home, big microphone, Settings. Magnified: just the microphone.
    var bm := _margin(side, 4, side, 12)
    root.add_child(bm)
    var nav := PanelContainer.new()
    nav.theme_type_variation = "Nav"
    bm.add_child(nav)
    var bb := HBoxContainer.new()
    bb.add_theme_constant_override("separation", 4)
    nav.add_child(bb)
    if not mag:
        bb.add_child(nav_btns[0])
    bb.add_child(mic_col)
    if not mag:
        bb.add_child(nav_btns[1])
    for b in nav_btns:
        b.set_compact(false)
        b.visible = true
    _on_voice_state(Voice.state)


## Ask the server to forget the PDF. Returns "" when done, otherwise an error text.
func remove_book() -> String:
    var r: Dictionary = await Api.post_json("/book/remove", {})
    if not r["net"]:
        return str(r["error"])
    Store.book_title = ""
    Store.book_status = ""
    Store.save()
    update_book_chip()
    return ""


func update_book_chip() -> void:
    if book_btn != null:
        book_btn.visible = Store.book_title != ""


## Forget the PDF name if the server no longer has it (for example after it restarted).
func check_book() -> void:
    if Store.book_title == "" or Store.server.strip_edges() == "":
        return
    var r: Dictionary = await Api.get_json("/book/status")
    if not r.get("net", false) or not is_inside_tree():
        return
    if not r.get("has_book", false):
        Store.book_title = ""
        Store.book_status = ""
        Store.save()
        restyle()


func _update_chrome() -> void:
    if current == null:
        return
    var can_back := (not stack.is_empty()) or current_name in ["home", "setup"]
    back_btn.set_hidden_keep_space((not can_back) or not current.show_back)


# ---------- navigation ----------
func go(screen_name: String, a: Dictionary = {}, replace := false) -> void:
    Voice.stop_audio()
    if replace:
        stack.clear()
    elif current != null:
        stack.append({"name": current_name, "args": current_args})
    _open(screen_name, a)


func _open(screen_name: String, a: Dictionary) -> void:
    if current != null:
        if current.get_parent() != null:
            current.get_parent().remove_child(current)
        current.queue_free()
    current_name = screen_name
    current_args = a
    current = SCREENS[screen_name].new()
    current.main = self
    current.args = a
    current.setup()
    holder.add_child(current)
    Voice.auto_detect = (screen_name == "language")
    scroll.scroll_vertical = 0
    _update_chrome()
    var line := current.intro()
    if line != "" and Store.voice_on:
        Voice.announce(line)


func go_back() -> void:
    if stack.is_empty():
        if current_name == "home" or current_name == "setup":
            go("language")   # the language screen; its Back returns here
        return
    var e: Dictionary = stack.pop_back()
    Voice.stop_audio()
    _open(e["name"], e["args"])


func go_home() -> void:
    go("home", {}, true)


## Rebuild everything after the language, colours, size or bold setting changed.
func restyle() -> void:
    get_window().content_scale_factor = Store.text_scale
    var keep := current
    if keep != null and keep.get_parent() != null:
        keep.get_parent().remove_child(keep)
    _build_shell()
    if keep != null:
        holder.add_child(keep)
        keep.rebuild()
        _update_chrome()


func refresh() -> void:
    if current != null:
        current.rebuild()


func toggle_lang() -> void:
    Store.lang = "English" if Store.is_urdu() else "Urdu"
    Store.save()
    restyle()


func toggle_voice() -> void:
    Store.voice_on = not Store.voice_on
    Store.save()
    if not Store.voice_on:
        Voice.stop_audio()
    refresh()


func step_scale(dir: int) -> void:
    var i := Store.SCALES.find(Store.text_scale)
    if i < 0:
        i = 0
    i = clampi(i + dir, 0, Store.SCALES.size() - 1)
    Store.text_scale = Store.SCALES[i]
    Store.save()
    restyle()


# ---------- voice ----------
func mic_pressed() -> void:
    Voice.toggle()


func _on_voice_state(s: String) -> void:
    if mic_lbl == null:
        return
    if s == "recording":
        mic_lbl.text = I18n.t("stop")
        show_status(I18n.t("listening"))
    elif s == "working":
        mic_lbl.text = I18n.t("working_short")
        show_status(I18n.t("working"))
    else:
        mic_lbl.text = I18n.t("speak")
        hide_status()


func _on_failed(message: String) -> void:
    show_status(message, 5.0)


func _on_heard(text: String) -> void:
    show_status(I18n.t("heard") + " " + text, 3.0)
    var id := Commands.match_text(text)
    if id != "":
        if current != null and current.on_command(id):
            return
        if run_command(id):
            return
    if current != null:
        current.on_voice_text(text)


func run_command(id: String) -> bool:
    match id:
        "tutor":
            go("tutor")
        "study":
            go("study")
        "assignment":
            go("assignment")
        "home":
            go_home()
        "settings":
            go("settings")
        "back":
            go_back()
        "urdu":
            Store.lang = "Urdu"
            Store.save()
            restyle()
        "english":
            Store.lang = "English"
            Store.save()
            restyle()
        "voice_on":
            Store.voice_on = true
            Store.save()
            refresh()
        "text_mode":
            Store.voice_on = false
            Voice.stop_audio()
            Store.save()
            refresh()
        "zoom_in":
            step_scale(1)
        "zoom_out":
            step_scale(-1)
        "contrast":
            Store.theme_idx = (Store.theme_idx + 1) % 4
            Store.save()
            restyle()
        "read_again":
            if current != null:
                current.read_again()
        "stop":
            Voice.stop_audio()
        _:
            return false
    return true


# ---------- status line ----------
func show_status(text: String, secs := 0.0) -> void:
    if status_label == null:
        return
    status_label.text = text
    status_panel.visible = true
    if secs > 0.0:
        toast_timer.start(secs)
    else:
        toast_timer.stop()


func hide_status() -> void:
    if status_panel != null:
        status_panel.visible = false
