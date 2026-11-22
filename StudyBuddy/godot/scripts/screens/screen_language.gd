extends Screen


func setup() -> void:
    title_key = "app_name"


func intro() -> String:
    return I18n.t("language_intro")


func build() -> void:
    add_back()
    var logo := PanelContainer.new()
    logo.custom_minimum_size = Vector2(120, 120)
    logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    logo.add_theme_stylebox_override("panel", Style.box(Style.c["surface"], Style.c["line"], 2, 60, 0))
    var note := Label.new()
    note.text = "♪"
    note.add_theme_font_size_override("font_size", 56)
    note.add_theme_color_override("font_color", Style.c["violet"])
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    logo.add_child(note)
    add_child(logo)
    add_child(Ui.label("StudyBuddy.", "TitleLabel", true))
    add_child(Ui.label("Study by voice. Learn at your pace.", "BodyLabel", true))
    add_child(Ui.label("آواز سے پڑھیں، اپنی رفتار سے سیکھیں۔", "BodyLabel", true))
    var ey := Ui.eyebrow("Select language  /  زبان منتخب کریں")
    ey.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    add_child(ey)
    var ub := Ui.button("اردو", "", "primary", "URDU", "→")
    ub.custom_minimum_size = Vector2(0, 96)
    ub.pressed.connect(_choose.bind("Urdu"))
    add_child(ub)
    var eb := Ui.button("English", "", "normal", "انگریزی", "→")
    eb.custom_minimum_size = Vector2(0, 96)
    eb.pressed.connect(_choose.bind("English"))
    add_child(eb)
    var vc := Ui.add_card(self)
    vc.add_child(Ui.label(I18n.t("voice_guidance"), "HeadingLabel"))
    vc.add_child(Ui.label(I18n.t("say_lang_hint"), "MutedLabel"))
    var sb := Ui.button("Server settings  /  سرور کی ترتیبات", "⚙", "ghost")
    sb.pressed.connect(_server)
    add_child(sb)


func _choose(l: String) -> void:
    Store.lang = l
    Store.speak_lang = ""
    Store.save()
    main.restyle()
    main.go("home" if Store.onboarded else "setup", {}, true)


func _server() -> void:
    main.go("settings")


func on_command(id: String) -> bool:
    if id == "urdu":
        _choose("Urdu")
        return true
    if id == "english":
        _choose("English")
        return true
    return false
