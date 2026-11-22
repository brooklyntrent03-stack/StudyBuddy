class_name Files extends RefCounted
## Saving and opening PDFs, and picking a PDF from the device.


static func save_pdf(bytes: PackedByteArray, name: String) -> String:
    var path := "user://" + name
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        return ""
    f.store_buffer(bytes)
    f.close()
    return path


static func open_pdf(path: String) -> String:
    var real := ProjectSettings.globalize_path(path)
    if OS.get_name() == "Android":
        var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
        var dst := dl.path_join(path.get_file())
        if DirAccess.copy_absolute(real, dst) == OK:
            return dst
        return real
    OS.shell_open("file://" + real)
    return real


static func pick_pdf(host: Node, cb: Callable) -> void:
    var dlg := FileDialog.new()
    dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILE
    dlg.access = FileDialog.ACCESS_FILESYSTEM
    dlg.filters = PackedStringArray(["*.pdf ; PDF files"])
    dlg.set("use_native_dialog", true)
    dlg.file_selected.connect(_picked.bind(dlg, cb))
    dlg.canceled.connect(dlg.queue_free)
    host.add_child(dlg)
    dlg.popup_centered_ratio(0.9)


static func _picked(path: String, dlg: FileDialog, cb: Callable) -> void:
    cb.call(path)
    dlg.queue_free()
