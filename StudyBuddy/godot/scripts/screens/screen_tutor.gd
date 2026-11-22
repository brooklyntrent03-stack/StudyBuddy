extends Screen

var last: Dictionary = {}
var input: LineEdit
var out: VBoxContainer
var busy := false


func setup() -> void:
    title_key = "tutor_help"


func intro() -> String:
    return I18n.t("tutor_intro")


func build() -> void:
    add_back()
    Ui.chip(self, I18n.t("audio_tutor"))
    Ui.book_tag(self)
    add_child(Ui.label(I18n.t("tutor_help"), "TitleLabel"))
    add_child(Ui.label(I18n.t("ask_prompt"), "MutedLabel"))
    var mf := Ui.mic_field(I18n.t("ask_hint"))
    add_child(mf[0])
    input = mf[1]
    input.text_submitted.connect(ask)
    var send := Ui.button(I18n.t("send"), "→", "primary")
    send.pressed.connect(_send)
    add_child(send)
    out = Ui.vbox(16)
    add_child(out)
    _render()


func _send() -> void:
    ask(input.text)


func on_voice_text(t: String) -> void:
    input.text = t
    ask(t)


func ask(q: String) -> void:
    q = q.strip_edges()
    if q == "" or busy:
        return
    busy = true
    last = {"q": q, "working": true}
    _render()
    var r: Dictionary = await Api.post_json("/tutor", {"question": q, "lang": Store.lang, "course": Store.course})
    busy = false
    if not is_inside_tree():
        return
    if not r["net"]:
        last = {"q": q, "message": r["error"]}
    elif r.get("status", "") == "ok":
        last = {"q": q, "answer": str(r.get("answer", "")), "videos": r.get("videos", []), "sources": r.get("sources", [])}
    else:
        last = {"q": q, "message": str(r.get("message", I18n.t("err_server")))}
    _render()
    if last.has("answer"):
        Voice.say(last["answer"])
    elif last.has("message"):
        Voice.say(last["message"])


func read_again() -> void:
    if last.has("answer"):
        Voice.say(last["answer"], true)
    elif last.has("message"):
        Voice.say(last["message"], true)


func _play() -> void:
    read_again()


func _render() -> void:
    Ui.clear(out)
    if last.is_empty():
        return
    var qc := Ui.add_card(out, "Lav")
    qc.add_child(Ui.eyebrow(I18n.t("you_asked")))
    qc.add_child(Ui.label(str(last["q"]), "HeadingLabel"))
    if last.has("working"):
        out.add_child(Ui.label(I18n.t("working"), "HeadingLabel", true))
        return
    if last.has("message"):
        var ec := Ui.add_card(out, "Peach")
        ec.add_child(Ui.label(str(last["message"]), "BodyLabel"))
        Ui.controls(out, main, read_again)
        return
    var ac := Ui.add_card(out)
    ac.add_child(Ui.eyebrow(I18n.t("explanation")))
    ac.add_child(Ui.label(str(last["answer"]), "BodyLabel"))
    var pv := Ui.button(I18n.t("play_voice"), "▶", "primary")
    pv.custom_minimum_size = Vector2(0, 76)
    pv.pressed.connect(_play)
    ac.add_child(pv)
    Ui.controls(out, main, read_again)
    Ui.videos(out, last["videos"])
    Ui.sources(out, last["sources"])
