extends Screen

var stage := "topic"       # topic, ideas, loading, draft
var topic := ""
var ideas: Array = []
var pending := ""
var draft := ""
var sources: Array = []
var note := ""
var input: LineEdit
var idea_input: LineEdit
var change_input: LineEdit


func setup() -> void:
    title_key = "assignment"


func intro() -> String:
    return I18n.t("topic_q")


func build() -> void:
    add_back()
    match stage:
        "topic":
            _build_topic()
        "ideas":
            _build_ideas()
        "draft":
            _build_draft()
        _:
            add_child(Ui.label(I18n.t("working"), "HeadingLabel", true))


func _go_stage(s: String) -> void:
    stage = s
    rebuild()


func on_voice_text(t: String) -> void:
    if stage == "topic":
        input.text = t
        _set_topic(t)
    elif stage == "ideas":
        pending = t
        note = ""
        rebuild()
        Voice.say(I18n.t("heard") + " " + t)
    elif stage == "draft":
        change_input.text = t
        _apply_change(t)


func on_command(id: String) -> bool:
    if stage != "ideas":
        return false
    if id == "keep" and pending != "":
        _keep()
        return true
    if id == "redo":
        pending = ""
        rebuild()
        main.mic_pressed()
        return true
    if id == "done":
        _make_draft()
        return true
    return false


func read_again() -> void:
    if stage == "draft":
        Voice.say(draft, true)
    elif stage == "ideas" and pending != "":
        Voice.say(pending, true)


# ---------- topic ----------
func _build_topic() -> void:
    Ui.chip(self, I18n.t("assignment"))
    add_child(Ui.label(I18n.t("topic_q"), "TitleLabel"))
    var mf := Ui.mic_field(I18n.t("topic_hint"), topic)
    add_child(mf[0])
    input = mf[1]
    input.text_submitted.connect(_set_topic)
    var b := Ui.button(I18n.t("continue"), "→", "primary")
    b.custom_minimum_size = Vector2(0, 76)
    b.pressed.connect(_topic_from_input)
    add_child(b)


func _topic_from_input() -> void:
    _set_topic(input.text)


func _set_topic(t: String) -> void:
    t = t.strip_edges()
    if t == "":
        return
    topic = t
    _go_stage("ideas")


# ---------- ideas ----------
func _build_ideas() -> void:
    add_child(Ui.eyebrow(I18n.t("step_dictation")))
    add_child(Ui.label(I18n.t("ideas_title"), "TitleLabel"))
    var tc := Ui.add_card(self)
    Ui.chip(tc, I18n.f("part_n", {"a": ideas.size() + 1}))
    tc.add_child(Ui.label(I18n.t("topic_label"), "SmallLabel"))
    tc.add_child(Ui.label(topic, "HeadingLabel"))
    var rb := Ui.button(I18n.t("record_next"), "●", "peach", "", "")
    rb.custom_minimum_size = Vector2(0, 92)
    rb.pressed.connect(Callable(main, "mic_pressed"))
    add_child(rb)
    if pending != "":
        var pc := Ui.add_card(self, "Lav")
        pc.add_child(Ui.eyebrow(I18n.t("heard")))
        pc.add_child(Ui.label(pending, "BodyLabel"))
        var row := Ui.flow(10)
        pc.add_child(row)
        var kb := Ui.button(I18n.t("keep"), "", "primary")
        kb.size_flags_horizontal = Control.SIZE_FILL
        kb.custom_minimum_size = Vector2(Ui._width(), 64)
        kb.pressed.connect(_keep)
        row.add_child(kb)
        var db := Ui.button(I18n.t("redo"), "", "normal")
        db.size_flags_horizontal = Control.SIZE_FILL
        db.custom_minimum_size = Vector2(Ui._width(), 64)
        db.pressed.connect(_redo)
        row.add_child(db)
    if not ideas.is_empty():
        var ic := Ui.add_card(self)
        ic.add_child(Ui.label(I18n.t("my_ideas"), "HeadingLabel"))
        var i := 1
        for idea in ideas:
            var r := HBoxContainer.new()
            r.add_theme_constant_override("separation", 14)
            r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            r.add_child(Ui.num_square(i, "Mint"))
            r.add_child(Ui.label(str(idea), "BodyLabel"))
            ic.add_child(r)
            i += 1
    idea_input = Ui.line_edit(I18n.t("idea_hint"))
    idea_input.text_submitted.connect(_add_typed)
    add_child(idea_input)
    var ab := Ui.button(I18n.t("add_idea"), "+", "normal")
    ab.pressed.connect(_add_typed_from_input)
    add_child(ab)
    if note != "":
        add_child(Ui.label(note, "HeadingLabel"))
    var mb := Ui.button(I18n.t("make_draft"), "→", "primary")
    mb.custom_minimum_size = Vector2(0, 76)
    mb.pressed.connect(_make_draft)
    add_child(mb)


func _keep() -> void:
    if pending == "":
        return
    ideas.append(pending)
    pending = ""
    note = ""
    rebuild()


func _redo() -> void:
    pending = ""
    rebuild()
    main.mic_pressed()


func _add_typed(t: String) -> void:
    t = t.strip_edges()
    if t == "":
        return
    ideas.append(t)
    note = ""
    rebuild()


func _add_typed_from_input() -> void:
    _add_typed(idea_input.text)


func _make_draft() -> void:
    if ideas.is_empty():
        note = I18n.t("need_ideas")
        rebuild()
        Voice.say(note, true)
        return
    _go_stage("loading")
    var r: Dictionary = await Api.post_json("/assignment/draft", {"topic": topic, "ideas": ideas, "lang": Store.lang, "course": Store.course})
    if not is_inside_tree():
        return
    if not r["net"]:
        note = r["error"]
        _go_stage("ideas")
    elif r.get("status", "") != "ok":
        note = str(r.get("message", I18n.t("err_server")))
        _go_stage("ideas")
    else:
        draft = str(r.get("draft", ""))
        sources = r.get("sources", [])
        note = ""
        _go_stage("draft")
        Voice.say(draft)


# ---------- draft ----------
func _build_draft() -> void:
    add_child(Ui.eyebrow(I18n.t("step_review")))
    add_child(Ui.label(I18n.t("draft"), "TitleLabel"))
    var c := Ui.add_card(self)
    c.add_child(Ui.label(topic, "HeadingLabel"))
    var q := Ui.add_card(c, "Quote")
    q.add_child(Ui.label(draft, "BodyLabel"))
    var rb := Ui.button(I18n.t("read_to_me"), "▶", "primary")
    rb.custom_minimum_size = Vector2(0, 76)
    rb.pressed.connect(read_again)
    add_child(rb)
    Ui.controls(self, main, read_again)
    var mf := Ui.mic_field(I18n.t("change_hint"))
    add_child(mf[0])
    change_input = mf[1]
    change_input.text_submitted.connect(_apply_change)
    var ab := Ui.button(I18n.t("apply_change"), "✎", "normal")
    ab.pressed.connect(_apply_from_input)
    add_child(ab)
    var pb := Ui.button(I18n.t("make_pdf"), "→", "primary")
    pb.custom_minimum_size = Vector2(0, 76)
    pb.pressed.connect(_make_pdf)
    add_child(pb)
    if note != "":
        var nc := Ui.add_card(self, "Good")
        nc.add_child(Ui.label(note, "BodyLabel"))
    Ui.sources(self, sources)


func _apply_from_input() -> void:
    _apply_change(change_input.text)


func _apply_change(t: String) -> void:
    t = t.strip_edges()
    if t == "":
        return
    _go_stage("loading")
    var r: Dictionary = await Api.post_json("/assignment/revise", {"draft": draft, "change": t, "lang": Store.lang, "course": Store.course})
    if not is_inside_tree():
        return
    if not r["net"]:
        note = r["error"]
    else:
        draft = str(r.get("draft", draft))
        note = ""
    _go_stage("draft")
    if note == "":
        Voice.say(draft)


func _make_pdf() -> void:
    var lines: Array = []
    for l in draft.split("\n"):
        if l.strip_edges() != "":
            lines.append(l.strip_edges())
    var title := topic
    if lines.size() > 0:
        title = str(lines[0]).trim_prefix("Title:").trim_prefix("عنوان:").strip_edges()
    var paras: Array = lines.slice(1)
    var r: Dictionary = await Api.post_raw("/pdf", {"title": title, "paragraphs": paras, "sources": sources, "lang": Store.lang})
    if not is_inside_tree():
        return
    if not r["net"]:
        note = r["error"]
    else:
        var p := Files.save_pdf(r["body"], "assignment.pdf")
        if p == "":
            note = I18n.t("err_pdf")
        else:
            note = "✓ " + I18n.t("pdf_ready") + ". " + I18n.f("saved_to", {"a": Files.open_pdf(p)})
    rebuild()
    Voice.say(note)
