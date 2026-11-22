extends Node
## Saved settings and app state (autoload "Store").

const PATH := "user://settings.cfg"
const SCALES := [1.0, 1.25, 1.5, 2.0, 2.5, 3.0]
const KEYS := ["server", "password", "lang", "speak_lang", "course", "voice_on", "text_scale", "theme_idx", "bold", "onboarded", "book_status", "book_title", "last_quiz"]

var server := ""
var password := ""
var lang := "English"          # answer language: "Urdu" or "English"
var speak_lang := ""           # "" = same as answers, otherwise "ur" or "en"
var course := ""
var voice_on := true
var text_scale := 1.0
var theme_idx := 0
var bold := false
var onboarded := false
var book_status := ""
var book_title := ""          # name of the PDF the server is using
var last_quiz := ""


func _ready() -> void:
    var cf := ConfigFile.new()
    if cf.load(PATH) != OK:
        return
    for k in KEYS:
        if cf.has_section_key("s", k):
            set(k, cf.get_value("s", k))


func save() -> void:
    var cf := ConfigFile.new()
    for k in KEYS:
        cf.set_value("s", k, get(k))
    cf.save(PATH)


func is_urdu() -> bool:
    return lang == "Urdu"


func speak_code() -> String:
    if speak_lang != "":
        return speak_lang
    return "ur" if is_urdu() else "en"


## Called with the server's answer after a PDF/link was added. Returns the text to show.
func apply_book(r: Dictionary) -> String:
    if not r.get("ok", false):
        return str(r.get("text", ""))
    book_title = str(r.get("title", "")).strip_edges()
    book_status = "✓ " + I18n.t("book_ready") + (": " + book_title if book_title != "" else "")
    save()
    return book_status
