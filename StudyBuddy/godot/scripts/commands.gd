class_name Commands extends RefCounted
## Spoken commands in English and Urdu. Only a whole short phrase counts as a command.

const LIST := {
    "tutor": ["tutor", "tutor help", "ٹیوٹر", "ٹیوٹر مدد"],
    "study": ["quiz", "study", "study and quiz", "quiz prep", "کوئز", "مطالعہ"],
    "assignment": ["assignment", "assignment writing", "اسائنمنٹ", "اسائنمنٹ لکھنا"],
    "home": ["home", "ہوم"],
    "settings": ["settings", "ترتیبات"],
    "back": ["back", "go back", "واپس"],
    "urdu": ["urdu", "switch to urdu", "اردو", "اردو میں بدلیں"],
    "english": ["english", "switch to english", "انگریزی", "انگریزی میں بدلیں"],
    "voice_on": ["voice mode", "voice on", "آواز موڈ"],
    "text_mode": ["text mode", "voice off", "تحریری موڈ"],
    "zoom_in": ["zoom in", "bigger", "بڑا کریں", "زوم ان"],
    "zoom_out": ["zoom out", "smaller", "چھوٹا کریں", "زوم آؤٹ"],
    "contrast": ["high contrast", "contrast", "ہائی کنٹراسٹ"],
    "read_again": ["read again", "repeat", "دوبارہ سنیں", "دوبارہ سنائیں"],
    "stop": ["stop", "روکیں", "رکیں", "بند کریں"],
    "next": ["next", "اگلا"],
    "skip": ["skip", "چھوڑ دیں"],
    "keep": ["keep", "keep it", "رکھیں"],
    "redo": ["record again", "redo", "دوبارہ ریکارڈ کریں"],
    "done": ["done", "finished", "مکمل", "ہو گیا"],
}


static func normalize(t: String) -> String:
    var s := t.strip_edges().to_lower()
    for ch in [".", ",", "!", "?", "۔", "،", "؟", "\""]:
        s = s.replace(ch, "")
    return s.strip_edges()


static func match_text(t: String) -> String:
    var s := normalize(t)
    if s == "":
        return ""
    for id in LIST:
        for p in LIST[id]:
            if s == p:
                return id
    return ""
