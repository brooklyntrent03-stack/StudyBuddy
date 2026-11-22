extends Screen

const PER_Q := 2.0
const TONES := ["Lav", "Peach", "Mint"]

var stage := "ask"        # ask, loading, notes, watch, quiz, grading, feedback, result
var topic := ""
var data: Dictionary = {}
var qi := 0
var results: Array = []
var fb: Dictionary = {}
var note := ""
var input: LineEdit
var ans_input: LineEdit


func setup() -> void:
    title_key = "study_quiz"


func intro() -> String:
    return I18n.t("study_ask")


func build() -> void:
    add_back()
    match stage:
        "ask":
            _build_ask()
        "notes":
            _build_notes()
        "watch":
            _build_watch()
        "quiz":
            _build_quiz()
        "feedback":
            _build_feedback()
        "result":
            _build_result()
        _:
            add_child(Ui.label(I18n.t("working"), "HeadingLabel", true))


func _go_stage(s: String) -> void:
    stage = s
    rebuild()


func _m(x) -> String:
    var f := float(x)
    if is_equal_approx(f, round(f)):
        return str(int(f))
    return str(f)


func _join_notes() -> String:
    var parts: Array = []
    for n in data.get("notes", []):
        parts.append(str(n))
    return ". ".join(parts)


func on_voice_text(t: String) -> void:
    if stage == "ask":
        input.text = t
        _start(t)
    elif stage == "quiz":
        _submit(t)


func on_command(id: String) -> bool:
    if id == "next" and stage == "feedback":
        _next()
        return true
    if id == "skip" and stage == "quiz":
        _submit("skip")
        return true
    return false


func read_again() -> void:
    if stage == "notes":
        Voice.say(_join_notes(), true)
    elif stage == "quiz":
        Voice.say(str(data["quiz"][qi].get("q", "")), true)
    elif stage == "feedback":
        Voice.say(str(fb.get("feedback", "")), true)


# ---------- ask ----------
func _build_ask() -> void:
    add_child(Ui.label(I18n.t("study_quiz"), "TitleLabel"))
    add_child(Ui.label(I18n.t("study_ask"), "MutedLabel"))
    if note != "":
        var ec := Ui.add_card(self, "Peach")
        ec.add_child(Ui.label(note, "BodyLabel"))
    var mf := Ui.mic_field(I18n.t("topic_hint"), topic)
    add_child(mf[0])
    input = mf[1]
    input.text_submitted.connect(_start)
    var b := Ui.button(I18n.t("make_notes"), "→", "primary")
    b.custom_minimum_size = Vector2(0, 76)
    b.pressed.connect(_start_from_input)
    add_child(b)


func _start_from_input() -> void:
    _start(input.text)


func _start(t: String) -> void:
    t = t.strip_edges()
    if t == "":
        return
    topic = t
    note = ""
    _go_stage("loading")
    var r: Dictionary = await Api.post_json("/study", {"question": topic, "lang": Store.lang, "course": Store.course})
    if not is_inside_tree():
        return
    if not r["net"]:
        note = r["error"]
        _go_stage("ask")
    elif r.get("status", "") != "ok":
        note = str(r.get("message", I18n.t("err_server")))
        _go_stage("ask")
    else:
        data = r
        qi = 0
        results = []
        _go_stage("notes")
    if note != "":
        Voice.say(note)
    else:
        Voice.say(_join_notes())


# ---------- 1. read ----------
func _build_notes() -> void:
    Ui.steps(self, 1)
    add_child(Ui.label(I18n.t("notes"), "TitleLabel"))
    var c := Ui.add_card(self)
    Ui.chip(c, I18n.t("core_concepts"))
    c.add_child(Ui.label(topic, "HeadingLabel"))
    var i := 1
    for n in data.get("notes", []):
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 14)
        row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(Ui.num_square(i, TONES[(i - 1) % 3]))
        row.add_child(Ui.label(str(n), "BodyLabel"))
        c.add_child(row)
        i += 1
    var lb := Ui.button(I18n.t("listen_notes"), "▶", "primary")
    lb.custom_minimum_size = Vector2(0, 76)
    lb.pressed.connect(read_again)
    add_child(lb)
    var pb := Ui.button(I18n.t("save_pdf"), "↓", "normal")
    pb.pressed.connect(_save_pdf)
    add_child(pb)
    if note != "":
        add_child(Ui.label(note, "MutedLabel"))
    Ui.controls(self, main, read_again)
    var nb := Ui.button(I18n.t("next_watch"), "→", "accent")
    nb.custom_minimum_size = Vector2(0, 76)
    nb.pressed.connect(_go_stage.bind("watch"))
    add_child(nb)


func _save_pdf() -> void:
    var paras: Array = []
    var i := 1
    for n in data.get("notes", []):
        paras.append("%d. %s" % [i, str(n)])
        i += 1
    var r: Dictionary = await Api.post_raw("/pdf", {"title": topic, "paragraphs": paras, "sources": data.get("sources", []), "lang": Store.lang})
    if not is_inside_tree():
        return
    if not r["net"]:
        note = r["error"]
    else:
        var p := Files.save_pdf(r["body"], "notes.pdf")
        note = I18n.f("saved_to", {"a": Files.open_pdf(p)}) if p != "" else I18n.t("err_pdf")
    rebuild()


# ---------- 2. watch ----------
func _build_watch() -> void:
    Ui.steps(self, 2)
    add_child(Ui.label(I18n.t("video_lectures"), "TitleLabel"))
    Ui.videos(self, data.get("videos", []))
    Ui.sources(self, data.get("sources", []))
    var qs: Array = data.get("quiz", [])
    if qs.is_empty():
        add_child(Ui.label(I18n.t("no_quiz"), "BodyLabel"))
    else:
        var sb := Ui.button(I18n.f("start_quiz", {"a": qs.size()}), "→", "primary")
        sb.custom_minimum_size = Vector2(0, 76)
        sb.pressed.connect(_start_quiz)
        add_child(sb)


func _start_quiz() -> void:
    qi = 0
    results = []
    _go_stage("quiz")
    Voice.say(str(data["quiz"][0].get("q", "")))


# ---------- 3. quiz ----------
func _build_quiz() -> void:
    var qs: Array = data.get("quiz", [])
    Ui.steps(self, 3)
    Ui.progress(self, qi + 1, qs.size())
    add_child(Ui.eyebrow(I18n.f("question_n", {"a": qi + 1, "b": qs.size()})))
    var c := Ui.add_card(self)
    var chips := Ui.flow(8)
    c.add_child(chips)
    Ui.chip(chips, I18n.t("key_concept"))
    Ui.chip(chips, I18n.f("marks_n", {"a": _m(PER_Q)}))
    c.add_child(Ui.label(str(qs[qi].get("q", "")), "HeadingLabel"))
    var lq := Ui.button(I18n.t("listen_q"), "▶", "lav")
    lq.pressed.connect(read_again)
    c.add_child(lq)
    var ac := Ui.add_card(self)
    ac.add_child(Ui.label(I18n.t("tap_speak_answer"), "MutedLabel"))
    var mf := Ui.mic_field(I18n.t("your_answer"))
    ac.add_child(mf[0])
    ans_input = mf[1]
    ans_input.text_submitted.connect(_submit)
    var sb := Ui.button(I18n.t("submit"), "→", "primary")
    sb.custom_minimum_size = Vector2(0, 76)
    sb.pressed.connect(_submit_input)
    add_child(sb)
    var sk := Ui.button(I18n.t("skip"), "", "ghost")
    sk.pressed.connect(_submit.bind("skip"))
    add_child(sk)


func _submit_input() -> void:
    _submit(ans_input.text)


func _submit(a: String) -> void:
    a = a.strip_edges()
    if a == "" or stage != "quiz":
        return
    var q: Dictionary = data["quiz"][qi]
    _go_stage("grading")
    var r: Dictionary = await Api.post_json("/grade", {"question": str(q.get("q", "")), "reference": str(q.get("a", "")), "answer": a, "lang": Store.lang, "course": Store.course})
    if not is_inside_tree():
        return
    if not r["net"]:
        fb = {"verdict": "WRONG", "marks": 0, "feedback": r["error"]}
    else:
        fb = {"verdict": str(r.get("verdict", "WRONG")), "marks": r.get("marks", 0), "feedback": str(r.get("feedback", ""))}
    results.append({"q": str(q.get("q", "")), "verdict": fb["verdict"], "marks": fb["marks"]})
    _go_stage("feedback")
    var word := _verdict_word(fb["verdict"])
    Voice.say(word + ". " + I18n.f("got_marks", {"a": _m(fb["marks"])}) + ". " + str(fb["feedback"]))


func _verdict_word(v: String) -> String:
    if v == "CORRECT":
        return I18n.t("correct")
    if v == "PARTLY":
        return I18n.t("partly")
    return I18n.t("wrong")


func _build_feedback() -> void:
    var v: String = fb["verdict"]
    var icon := "✓" if v == "CORRECT" else ("◐" if v == "PARTLY" else "✗")
    var col: Color = Style.c["good"] if v == "CORRECT" else (Style.c["warn"] if v == "PARTLY" else Style.c["bad"])
    var n: int = data["quiz"].size()
    Ui.steps(self, 3)
    Ui.progress(self, qi + 1, n)
    add_child(Ui.eyebrow(I18n.f("question_n", {"a": qi + 1, "b": n})))
    var c := Ui.add_card(self, "Good" if v == "CORRECT" else "Peach")
    var head := Ui.label(icon + " " + _verdict_word(v), "TitleLabel")
    head.add_theme_color_override("font_color", col)
    c.add_child(head)
    Ui.chip(c, I18n.f("got_marks", {"a": _m(fb["marks"])}))
    c.add_child(Ui.label(str(fb["feedback"]), "BodyLabel"))
    var last := qi >= n - 1
    var nb := Ui.button(I18n.t("see_result") if last else I18n.t("next"), "→", "primary")
    nb.custom_minimum_size = Vector2(0, 76)
    nb.pressed.connect(_next)
    add_child(nb)


func _next() -> void:
    if stage != "feedback":
        return
    var n: int = data["quiz"].size()
    if qi >= n - 1:
        var total := 0.0
        for r in results:
            total += float(r["marks"])
        var line := I18n.f("score_line", {"a": _m(total), "b": _m(PER_Q * n)})
        Store.last_quiz = line + " - " + topic
        Store.save()
        _go_stage("result")
        Voice.say(I18n.t("result") + ". " + line)
    else:
        qi += 1
        _go_stage("quiz")
        Voice.say(str(data["quiz"][qi].get("q", "")))


func _build_result() -> void:
    var total := 0.0
    for r in results:
        total += float(r["marks"])
    var n: int = results.size()
    var maxm := PER_Q * n
    var pct := 0.0
    if maxm > 0.0:
        pct = total / maxm
    add_child(Ui.label(I18n.t("great_job") if pct >= 0.5 else I18n.t("keep_going"), "TitleLabel", true))
    var c := Ui.add_card(self)
    var ring := ScoreRing.new()
    ring.setup(pct, "%s / %s" % [_m(total), _m(maxm)])
    c.add_child(ring)
    c.add_child(Ui.label(topic, "MutedLabel", true))
    var tiles := Ui.flow(10)
    add_child(tiles)
    Ui.stat(tiles, "%s / %s" % [_m(total), _m(maxm)], I18n.t("total_marks"), "Lav")
    Ui.stat(tiles, "%d%%" % int(round(pct * 100.0)), I18n.t("accuracy"), "Mint")
    var rc := Ui.add_card(self)
    rc.add_child(Ui.label(I18n.t("review"), "HeadingLabel"))
    var i := 1
    for r in results:
        var icon := "✓" if r["verdict"] == "CORRECT" else ("◐" if r["verdict"] == "PARTLY" else "✗")
        var col: Color = Style.c["good"] if r["verdict"] == "CORRECT" else (Style.c["warn"] if r["verdict"] == "PARTLY" else Style.c["bad"])
        rc.add_child(Ui.label("Q%d  %s" % [i, str(r["q"])], "BodyLabel"))
        var vl := Ui.label("%s %s  (+%s)" % [icon, _verdict_word(r["verdict"]), _m(r["marks"])], "SmallLabel")
        vl.add_theme_color_override("font_color", col)
        rc.add_child(vl)
        i += 1
    var hb := Ui.button(I18n.t("home"), "→", "primary")
    hb.custom_minimum_size = Vector2(0, 76)
    hb.pressed.connect(Callable(main, "go_home"))
    add_child(hb)
    var tb := Ui.button(I18n.t("try_again"), "↻", "normal")
    tb.pressed.connect(_start_quiz)
    add_child(tb)
