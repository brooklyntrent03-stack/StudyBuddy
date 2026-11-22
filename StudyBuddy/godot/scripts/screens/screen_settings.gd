extends Screen

var server_input: LineEdit
var pass_input: LineEdit
var link_input: LineEdit
var test_lbl: Label
var book_lbl: Label


func setup() -> void:
    title_key = "settings"


func build() -> void:
    add_back()
    add_child(Ui.label(I18n.t("preferences"), "TitleLabel"))

    var c1 := Ui.add_card(self)
    c1.add_child(Ui.label(I18n.t("voice_mode"), "HeadingLabel"))
    Ui.choices(c1, [I18n.t("on"), I18n.t("off")], 0 if Store.voice_on else 1, _set_voice)

    var c2 := Ui.add_card(self)
    c2.add_child(Ui.label(I18n.t("answer_lang"), "HeadingLabel"))
    Ui.choices(c2, ["English", "اردو"], 1 if Store.is_urdu() else 0, _set_lang)
    c2.add_child(Ui.label(I18n.t("speak_lang"), "HeadingLabel"))
    var sidx := ["", "ur", "en"].find(Store.speak_lang)
    Ui.choices(c2, [I18n.t("same_lang"), "اردو", "English"], maxi(sidx, 0), _set_speak)

    var c3 := Ui.add_card(self, "Lav")
    c3.add_child(Ui.label(I18n.t("text_size"), "HeadingLabel"))
    var labels: Array = []
    for s in Store.SCALES:
        labels.append("%d%%" % int(round(s * 100.0)))
    Ui.choices(c3, labels, maxi(Store.SCALES.find(Store.text_scale), 0), _set_scale)
    c3.add_child(Ui.label(I18n.t("colours"), "HeadingLabel"))
    var tnames: Array = []
    for k in Style.THEME_KEYS:
        tnames.append(I18n.t(k))
    Ui.choices(c3, tnames, Store.theme_idx, _set_theme)
    c3.add_child(Ui.label(I18n.t("bold_text"), "HeadingLabel"))
    Ui.choices(c3, [I18n.t("off"), I18n.t("on")], 1 if Store.bold else 0, _set_bold)

    var c4 := Ui.add_card(self)
    c4.add_child(Ui.label(I18n.t("textbook"), "HeadingLabel"))
    book_lbl = Ui.label(Store.book_status if Store.book_status != "" else I18n.t("no_book"), "MutedLabel")
    c4.add_child(book_lbl)
    if Store.book_title != "":
        var rm := Ui.button(I18n.t("remove_pdf"), "✕", "peach")
        rm.pressed.connect(_remove_book)
        c4.add_child(rm)
    var pick := Ui.button(I18n.t("pick_pdf"), "↑", "lav", "", "+")
    pick.pressed.connect(_pick)
    c4.add_child(pick)
    link_input = Ui.line_edit(I18n.t("book_link"))
    c4.add_child(link_input)
    var add := Ui.button(I18n.t("add_link"), "", "normal", "", "↗")
    add.pressed.connect(_add_link)
    c4.add_child(add)

    var c5 := Ui.add_card(self, "Mint")
    c5.add_child(Ui.label(I18n.t("connection"), "HeadingLabel"))
    c5.add_child(Ui.label(I18n.t("server_addr"), "SmallLabel"))
    server_input = Ui.line_edit("https://...", Store.server)
    server_input.text_changed.connect(_on_server)
    c5.add_child(server_input)
    c5.add_child(Ui.label(I18n.t("password"), "SmallLabel"))
    pass_input = Ui.line_edit("", Store.password, true)
    pass_input.text_changed.connect(_on_pass)
    c5.add_child(pass_input)
    var tb := Ui.button(I18n.t("test_conn"), "→", "primary")
    tb.pressed.connect(_test)
    c5.add_child(tb)
    test_lbl = Ui.label("", "BodyLabel")
    c5.add_child(test_lbl)

    var c6 := Ui.add_card(self)
    c6.add_child(Ui.label(I18n.t("help"), "HeadingLabel"))
    c6.add_child(Ui.label(I18n.t("help_text"), "BodyLabel"))
    var hb := Ui.button(I18n.t("read_aloud"), "▶", "primary")
    hb.pressed.connect(_read_help)
    c6.add_child(hb)


func read_again() -> void:
    _read_help()


func _read_help() -> void:
    Voice.say(I18n.t("help_text"), true)


func _set_voice(i: int) -> void:
    Store.voice_on = (i == 0)
    Store.save()
    rebuild()


func _set_lang(i: int) -> void:
    Store.lang = "Urdu" if i == 1 else "English"
    Store.save()
    main.restyle()


func _set_speak(i: int) -> void:
    Store.speak_lang = ["", "ur", "en"][i]
    Store.save()
    rebuild()


func _set_scale(i: int) -> void:
    Store.text_scale = Store.SCALES[i]
    Store.save()
    main.restyle()


func _set_theme(i: int) -> void:
    Store.theme_idx = i
    Store.save()
    main.restyle()


func _set_bold(i: int) -> void:
    Store.bold = (i == 1)
    Store.save()
    main.restyle()


func _on_server(t: String) -> void:
    Store.server = t.strip_edges()
    Store.save()


func _on_pass(t: String) -> void:
    Store.password = t
    Store.save()


func _test() -> void:
    test_lbl.text = I18n.t("working")
    var r: Dictionary = await Api.get_json("/")
    if not is_instance_valid(test_lbl):
        return
    if r["net"]:
        test_lbl.text = "✓ " + I18n.t("connected")
        main.check_book()
    else:
        test_lbl.text = "✗ " + str(r["error"])


func _pick() -> void:
    Files.pick_pdf(main, _upload)


func _upload(path: String) -> void:
    book_lbl.text = I18n.t("working")
    var r: Dictionary = await Api.upload_book(path)
    _show_book(r)


func _add_link() -> void:
    var u := link_input.text.strip_edges()
    if u == "":
        return
    book_lbl.text = I18n.t("working")
    var r: Dictionary = await Api.post_json("/book/url", {"url": u})
    _show_book(r)


func _show_book(r: Dictionary) -> void:
    if not is_instance_valid(book_lbl):
        return
    if not r["net"]:
        book_lbl.text = str(r["error"])
        return
    book_lbl.text = Store.apply_book(r)
    main.update_book_chip()


func _remove_book() -> void:
    book_lbl.text = I18n.t("working")
    var err: String = await main.remove_book()
    if not is_inside_tree():
        return
    if err != "":
        book_lbl.text = err
    else:
        rebuild()
