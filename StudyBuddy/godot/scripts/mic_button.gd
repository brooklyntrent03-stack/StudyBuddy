class_name MicButton extends Control
## The round microphone button (drawn, so it needs no icon font). Tap to start, tap again to stop.

signal pressed

var recording := false
var working := false
var _down := false
var _focus := false
var _press_pos := Vector2.ZERO


func _init() -> void:
    custom_minimum_size = Vector2(84, 84)
    size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    size_flags_vertical = Control.SIZE_SHRINK_CENTER
    focus_mode = Control.FOCUS_ALL
    mouse_filter = Control.MOUSE_FILTER_PASS
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
    Voice.state_changed.connect(set_state)
    set_state(Voice.state)
    focus_entered.connect(_on_focus.bind(true))
    focus_exited.connect(_on_focus.bind(false))


func set_state(s: String) -> void:
    recording = (s == "recording")
    working = (s == "working")
    queue_redraw()


func _on_focus(on: bool) -> void:
    _focus = on
    queue_redraw()


func _draw() -> void:
    var ctr := size / 2.0
    var r := minf(size.x, size.y) / 2.0 - 3.0
    var ring: Color = Style.c["ring"] if _focus else Style.c["accent"]
    draw_circle(ctr, r, ring)
    var fill: Color = Style.c["bad"] if recording else Style.c["mic_bg"]
    if _down:
        fill = fill.lerp(Color(0, 0, 0), 0.2)
    draw_circle(ctr, r - 7.0, fill)
    var fg: Color = Style.c["mic_fg"]
    if recording:
        draw_rect(Rect2(ctr - Vector2(12, 12), Vector2(24, 24)), Color.WHITE)
    elif working:
        for i in 3:
            draw_circle(ctr + Vector2(-16.0 + 16.0 * i, 0.0), 5.0, fg)
    else:
        draw_rect(Rect2(ctr.x - 7.0, ctr.y - 20.0, 14.0, 22.0), fg)
        draw_circle(Vector2(ctr.x, ctr.y - 20.0), 7.0, fg)
        draw_circle(Vector2(ctr.x, ctr.y + 2.0), 7.0, fg)
        draw_arc(Vector2(ctr.x, ctr.y - 3.0), 16.0, 0.0, PI, 24, fg, 3.5)
        draw_line(Vector2(ctr.x, ctr.y + 13.0), Vector2(ctr.x, ctr.y + 22.0), fg, 3.5)
        draw_line(Vector2(ctr.x - 9.0, ctr.y + 22.0), Vector2(ctr.x + 9.0, ctr.y + 22.0), fg, 3.5)


func _gui_input(e: InputEvent) -> void:
    var m := e as InputEventMouseButton
    if m != null and m.button_index == MOUSE_BUTTON_LEFT:
        if m.pressed:
            _down = true
            _press_pos = m.global_position
            queue_redraw()
        else:
            var moved: float = m.global_position.distance_to(_press_pos)
            var fire := _down and moved < 16.0
            _down = false
            queue_redraw()
            if fire:
                pressed.emit()
                Voice.toggle()
    elif e.is_action_pressed("ui_accept"):
        pressed.emit()
        Voice.toggle()
