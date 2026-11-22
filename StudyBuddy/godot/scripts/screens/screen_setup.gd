extends Screen

var input: LineEdit
var link_input: LineEdit
var book_lbl: Label


func setup() -> void:
    title_key = "setup"


func intro() -> String:
    return I18n.t("setup_intro")


func build() -> void:
    add_back()
    Ui.chip(self, I18n.t("getting_started"))
    add_child(Ui.label(I18n.t("course_q"), "TitleLabel"))
    var mf := Ui.mic_field(I18n.t("course_hint"), Store.course)
    add_child(mf[0])
    input = mf[1]
    add_child(Ui.label(I18n.t("course_voice"), "MutedLabel"))
    var c := Ui.add_card(self)
    c.add_child(Ui.label(I18n.t("add_book"), "HeadingLabel"))
    var pick := Ui.button(I18n.t("pick_pdf"), "↑", "lav", I18n.t("book_note"), "+")
    pick.pressed.connect(_pick)
    c.add_child(pick)
    link_input = Ui.line_edit(I18n.t("book_link"))
    c.add_child(link_input)
    var add := Ui.button(I18n.t("add_link"), "", "normal", "", "↗")
    add.pressed.connect(_add_link)
    c.add_child(add)
    book_lbl = Ui.label(Store.book_status if Store.book_status != "" else I18n.t("no_book"), "MutedLabel")
    c.add_child(book_lbl)
    if Store.book_title != "":
        var rm := Ui.button(I18n.t("remove_pdf"), "✕", "peach")
        rm.pressed.connect(_remove_book)
        c.add_child(rm)
    var go_btn := Ui.button(I18n.t("continue"), "→", "primary")
    go_btn.custom_minimum_size = Vector2(0, 76)
    go_btn.pressed.connect(_continue)
    add_child(go_btn)


func on_voice_text(t: String) -> void:
    input.text = t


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
        book_lbl.text = r["error"]
        return
    book_lbl.text = Store.apply_book(r)
    main.update_book_chip()


func _continue() -> void:
    Store.course = input.text.strip_edges()
    Store.onboarded = true
    Store.save()
    main.go_home()


func _remove_book() -> void:
    book_lbl.text = I18n.t("working")
    var err: String = await main.remove_book()
    if not is_inside_tree():
        return
    if err != "":
        book_lbl.text = err
    else:
        rebuild()
