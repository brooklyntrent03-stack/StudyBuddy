class_name ScoreRing extends Control
## A round progress ring with the score written in the middle.

var value := 0.0          # 0.0 to 1.0
var text := ""


func _init() -> void:
    custom_minimum_size = Vector2(220, 220)
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(v: float, t: String) -> void:
    value = clampf(v, 0.0, 1.0)
    text = t
    queue_redraw()


func _draw() -> void:
    var ctr := size / 2.0
    var r := minf(size.x, size.y) / 2.0 - 14.0
    draw_arc(ctr, r, 0.0, TAU, 64, Style.c["lav"].lerp(Style.c["line"], 0.5), 18.0, true)
    if value > 0.0:
        draw_arc(ctr, r, -PI / 2.0, -PI / 2.0 + TAU * value, 64, Style.c["primary"], 18.0, true)
    var font: Font = ThemeDB.fallback_font
    var fs := 44
    if Style.fonts.has("en_h"):
        font = Style.fonts["ur_h" if Store.is_urdu() else "en_h"]
    var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
    draw_string(font, Vector2(ctr.x - w / 2.0, ctr.y + 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Style.c["text"])
