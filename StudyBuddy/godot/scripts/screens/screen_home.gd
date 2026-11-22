extends Screen


func setup() -> void:
    title_key = "home"


func intro() -> String:
    return I18n.t("home_intro")


func build() -> void:
    add_back()
    add_child(Ui.label(I18n.t("home_title"), "TitleLabel"))
    if Store.course != "":
        add_child(Ui.label(I18n.f("course_is", {"a": Store.course}), "MutedLabel"))
    Ui.book_tag(self)
    if Store.server.strip_edges() == "":
        var w := Ui.add_card(self, "Peach")
        w.add_child(Ui.label(I18n.t("need_server"), "BodyLabel"))
        var wb := Ui.button(I18n.t("settings"), "⚙", "primary")
        wb.pressed.connect(Callable(main, "go").bind("settings"))
        w.add_child(wb)
    _card("tutor_help", "tutor_desc", "?", "tutor", "lav")
    _card("study_quiz", "study_desc", "✓", "study", "mint")
    _card("assignment", "assignment_desc", "✎", "assignment", "peach")
    if Store.last_quiz != "":
        var c := Ui.add_card(self)
        c.add_child(Ui.eyebrow(I18n.t("last_quiz_tag")))
        c.add_child(Ui.label(Store.last_quiz, "HeadingLabel"))


func _card(title: String, desc: String, icon: String, target: String, tone: String) -> void:
    var b := Ui.button(I18n.t(title), icon, tone, I18n.t(desc), "→")
    b.custom_minimum_size = Vector2(0, 124)
    b.pressed.connect(Callable(main, "go").bind(target))
    add_child(b)
