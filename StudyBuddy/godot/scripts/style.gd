extends Node
## Colours, fonts and the Theme (autoload "Style"). Look follows the Stitch screens:
## warm off-white page, dark aubergine buttons, pastel cards, serif headings.

var THEMES := [
    {"bg": Color("FBF7F2"), "surface": Color("FFFFFF"), "text": Color("231520"), "muted": Color("4F4759"),
     "primary": Color("2A1B26"), "on_primary": Color("FFFFFF"), "accent": Color("FFB445"), "on_accent": Color("2A1B26"),
     "ring": Color("5B4BDB"), "outline": Color("231520"), "line": Color("D8D0C6"),
     "good": Color("0B6B3A"), "good_bg": Color("D6F2E3"), "warn": Color("8A4B00"), "bad": Color("A31515"),
     "violet": Color("4A3CC4"), "lav": Color("E6E0FB"), "mint": Color("D3F0E2"), "peach": Color("FADFCF"),
     "mic_bg": Color("5B4BDB"), "mic_fg": Color("FFFFFF")},
    {"bg": Color("FFFFFF"), "surface": Color("FFFFFF"), "text": Color("000000"), "muted": Color("333333"),
     "primary": Color("000000"), "on_primary": Color("FFFFFF"), "accent": Color("FFD400"), "on_accent": Color("000000"),
     "ring": Color("0033CC"), "outline": Color("000000"), "line": Color("000000"),
     "good": Color("005A1E"), "good_bg": Color("FFFFFF"), "warn": Color("7A3E00"), "bad": Color("A00000"),
     "violet": Color("000000"), "lav": Color("FFFFFF"), "mint": Color("FFFFFF"), "peach": Color("FFFFFF"),
     "mic_bg": Color("000000"), "mic_fg": Color("FFFFFF")},
    {"bg": Color("000000"), "surface": Color("101010"), "text": Color("FFFFFF"), "muted": Color("D8D8D8"),
     "primary": Color("FFFFFF"), "on_primary": Color("000000"), "accent": Color("FFD400"), "on_accent": Color("000000"),
     "ring": Color("00E5FF"), "outline": Color("FFFFFF"), "line": Color("FFFFFF"),
     "good": Color("7CFC9A"), "good_bg": Color("101010"), "warn": Color("FFB347"), "bad": Color("FF8A8A"),
     "violet": Color("FFFFFF"), "lav": Color("101010"), "mint": Color("101010"), "peach": Color("101010"),
     "mic_bg": Color("FFFFFF"), "mic_fg": Color("000000")},
    {"bg": Color("000000"), "surface": Color("101010"), "text": Color("FFE600"), "muted": Color("E6D200"),
     "primary": Color("FFE600"), "on_primary": Color("000000"), "accent": Color("FFFFFF"), "on_accent": Color("000000"),
     "ring": Color("00E5FF"), "outline": Color("FFE600"), "line": Color("FFE600"),
     "good": Color("7CFC9A"), "good_bg": Color("101010"), "warn": Color("FFB347"), "bad": Color("FF8A8A"),
     "violet": Color("FFE600"), "lav": Color("101010"), "mint": Color("101010"), "peach": Color("101010"),
     "mic_bg": Color("FFE600"), "mic_fg": Color("000000")},
]
const THEME_KEYS := ["theme_calm", "theme_bw", "theme_wb", "theme_yb"]

var c: Dictionary = {}
var fonts := {}


func _ready() -> void:
    var latin: FontFile = load("res://fonts/DejaVuSans.ttf")
    var latin_b: FontFile = load("res://fonts/DejaVuSans-Bold.ttf")
    var serif_b: FontFile = load("res://fonts/DejaVuSerif-Bold.ttf")
    var urdu: FontFile = load("res://fonts/urdu_font.ttf")
    fonts["en"] = _fv(latin, urdu, 0.0)
    fonts["en_b"] = _fv(latin_b, urdu, 0.0)
    fonts["en_h"] = _fv(serif_b, urdu, 0.0)
    fonts["ur"] = _fv(urdu, latin, 0.0)
    fonts["ur_b"] = _fv(urdu, latin_b, 0.6)
    fonts["ur_h"] = _fv(urdu, serif_b, 0.7)
    c = THEMES[0]


func _fv(base: Font, fallback: Font, embolden: float) -> FontVariation:
    var v := FontVariation.new()
    v.base_font = base
    var arr: Array[Font] = [fallback]
    v.fallbacks = arr
    v.variation_embolden = embolden
    return v


func start_align() -> HorizontalAlignment:
    # If Urdu text shows on the wrong side, swap RIGHT for LEFT here.
    return HORIZONTAL_ALIGNMENT_RIGHT if Store.is_urdu() else HORIZONTAL_ALIGNMENT_LEFT


func pad() -> int:
    return 20 if Store.text_scale < 2.0 else 10


func box(bg: Color, border: Color, bw: int, radius: int, padding: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(bw)
    s.set_corner_radius_all(radius)
    s.set_content_margin_all(padding)
    return s


func on_color(variant: String) -> Color:
    if variant == "primary":
        return c["on_primary"]
    if variant == "accent":
        return c["on_accent"]
    return c["text"]


func lead_bg(variant: String) -> Color:
    if variant == "primary":
        return Color(1, 1, 1, 0.16) if c["primary"].get_luminance() < 0.5 else Color(0, 0, 0, 0.14)
    if variant == "accent":
        return Color(0, 0, 0, 0.12)
    if variant in ["lav", "mint", "peach"]:
        return c["surface"]
    return c["lav"]


func trail_colors(variant: String) -> Array:
    if variant == "primary":
        return [c["accent"], c["on_accent"]]
    return [c["primary"], c["on_primary"]]


func btn_box(variant: String, state: String) -> StyleBoxFlat:
    var bg: Color = c["surface"]
    var border: Color = c["line"]
    var bw := 2
    if variant == "primary":
        bg = c["primary"]
        border = c["primary"]
    elif variant == "accent":
        bg = c["accent"]
        border = c["accent"]
    elif variant in ["lav", "mint", "peach"]:
        bg = c[variant]
    elif variant == "ghost":
        bg = Color(0, 0, 0, 0)
        border = Color(0, 0, 0, 0)
    if state == "hover":
        bg = c["lav"] if variant == "ghost" else bg.lerp(c["text"], 0.08)
    elif state == "pressed":
        bg = c["lav"].lerp(c["text"], 0.10) if variant == "ghost" else bg.lerp(c["text"], 0.18)
    elif state == "focus":
        border = c["ring"]
        bw = 5
    return box(bg, border, bw, 28, 14)


func _label_var(th: Theme, vname: String, size: int, font_key: String, color: Color) -> void:
    th.set_type_variation(vname, "Label")
    th.set_font_size("font_size", vname, size)
    th.set_color("font_color", vname, color)
    if font_key != "":
        th.set_font("font", vname, fonts[font_key])


func build_theme() -> Theme:
    c = THEMES[clampi(Store.theme_idx, 0, THEMES.size() - 1)]
    var urdu := Store.is_urdu()
    var base_key := ("ur" if urdu else "en") + ("_b" if Store.bold else "")
    var bold_key := "ur_b" if urdu else "en_b"
    var head_key := "ur_h" if urdu else "en_h"
    var th := Theme.new()
    th.default_font = fonts[base_key]
    th.default_font_size = 22
    th.set_color("font_color", "Label", c["text"])
    th.set_font_size("font_size", "Label", 22)
    th.set_constant("line_spacing", "Label", 12 if urdu else 6)
    _label_var(th, "BrandLabel", 28, head_key, c["text"])
    _label_var(th, "TitleLabel", 34, head_key, c["text"])
    _label_var(th, "HeadingLabel", 26, head_key, c["text"])
    _label_var(th, "BodyLabel", 22, "", c["text"])
    _label_var(th, "MutedLabel", 19, "", c["muted"])
    _label_var(th, "SmallLabel", 18, "", c["muted"])
    _label_var(th, "EyebrowLabel", 17, bold_key, c["violet"])
    _label_var(th, "ChipLabel", 17, bold_key, c["text"])
    _label_var(th, "ButtonLabel", 22, bold_key, c["text"])
    _label_var(th, "StatusLabel", 22, bold_key, c["on_primary"])
    _label_var(th, "ScoreLabel", 56, head_key, c["text"])
    th.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
    for v in ["Card", "Lav", "Mint", "Peach", "Good", "Quote", "Chip", "Nav", "StepOn", "StepOff", "Status"]:
        th.set_type_variation(v, "PanelContainer")
    var p := pad()
    th.set_stylebox("panel", "Card", box(c["surface"], c["line"], 2, 24, p))
    th.set_stylebox("panel", "Lav", box(c["lav"], c["line"], 2, 24, p))
    th.set_stylebox("panel", "Mint", box(c["mint"], c["line"], 2, 24, p))
    th.set_stylebox("panel", "Peach", box(c["peach"], c["line"], 2, 24, p))
    th.set_stylebox("panel", "Good", box(c["good_bg"], c["good"], 3, 24, p))
    th.set_stylebox("panel", "Quote", box(c["bg"].lerp(c["muted"], 0.08), c["line"], 2, 18, 16))
    var chip := box(c["lav"], c["line"], 1, 20, 6)
    chip.content_margin_left = 14
    chip.content_margin_right = 14
    th.set_stylebox("panel", "Chip", chip)
    th.set_stylebox("panel", "Nav", box(c["surface"], c["line"], 2, 36, 8))
    th.set_stylebox("panel", "StepOn", box(c["primary"], c["primary"], 2, 28, 10))
    th.set_stylebox("panel", "StepOff", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 28, 10))
    th.set_stylebox("panel", "Status", box(c["primary"], c["primary"], 2, 20, 12))
    th.set_stylebox("normal", "LineEdit", box(c["surface"], c["line"], 2, 20, 16))
    th.set_stylebox("focus", "LineEdit", box(c["surface"], c["ring"], 5, 20, 16))
    th.set_stylebox("read_only", "LineEdit", box(c["surface"], c["muted"], 2, 20, 16))
    th.set_color("font_color", "LineEdit", c["text"])
    th.set_color("font_placeholder_color", "LineEdit", c["muted"])
    th.set_color("caret_color", "LineEdit", c["text"])
    th.set_font_size("font_size", "LineEdit", 24)
    th.set_stylebox("background", "ProgressBar", box(c["lav"], c["line"], 1, 8, 0))
    th.set_stylebox("fill", "ProgressBar", box(c["violet"], c["violet"], 0, 8, 0))
    return th
