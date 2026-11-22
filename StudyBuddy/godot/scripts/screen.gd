class_name Screen extends VBoxContainer
## Base class for every screen. Screens build their own widgets in build().

var main: Node
var args: Dictionary = {}
var title_key := "app_name"
var show_back := true


func setup() -> void:
    pass


func _ready() -> void:
    add_theme_constant_override("separation", 16)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    build()


func build() -> void:
    pass


## A Back button at the top of the screen (not shown on the very first language screen).
func add_back() -> void:
    if main == null:
        return
    if main.stack.is_empty() and main.current_name not in ["home", "setup"]:
        return
    var b := WButton.make_small(I18n.t("back"), "→" if Store.is_urdu() else "←", "normal")
    b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    b.pressed.connect(Callable(main, "go_back"))
    add_child(b)


func rebuild() -> void:
    Ui.clear(self)
    build()


func intro() -> String:
    return ""


func on_voice_text(_t: String) -> void:
    pass


func on_command(_id: String) -> bool:
    return false


func read_again() -> void:
    pass
