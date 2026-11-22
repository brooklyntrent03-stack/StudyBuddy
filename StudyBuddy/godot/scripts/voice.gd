extends Node
## Microphone recording, speech-to-text, and playing the server voice (autoload "Voice").

signal state_changed(state: String)    # "idle", "recording", "working"
signal heard(text: String)
signal failed(message: String)

var state := "idle"
var recording := false
var auto_detect := false               # true on the language screen
var _mic: AudioStreamPlayer
var _rec: AudioEffectRecord
var _out: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _timer: Timer
var _ticket := 0
var _beep_hi: AudioStreamWAV
var _beep_lo: AudioStreamWAV


func _ready() -> void:
    var idx := AudioServer.get_bus_index("Rec")
    if idx == -1:
        AudioServer.add_bus()
        idx = AudioServer.bus_count - 1
        AudioServer.set_bus_name(idx, "Rec")
        AudioServer.add_bus_effect(idx, AudioEffectRecord.new())
        AudioServer.set_bus_mute(idx, true)
    _rec = AudioServer.get_bus_effect(idx, 0) as AudioEffectRecord
    _mic = AudioStreamPlayer.new()
    _mic.stream = AudioStreamMicrophone.new()
    _mic.bus = "Rec"
    add_child(_mic)
    _out = AudioStreamPlayer.new()
    add_child(_out)
    _sfx = AudioStreamPlayer.new()
    add_child(_sfx)
    _timer = Timer.new()
    _timer.one_shot = true
    add_child(_timer)
    _timer.timeout.connect(_on_timeout)
    _beep_hi = _make_beep(880.0, 140)
    _beep_lo = _make_beep(440.0, 180)


func _make_beep(freq: float, ms: int) -> AudioStreamWAV:
    var rate := 22050
    var n := int(rate * ms / 1000.0)
    var data := PackedByteArray()
    data.resize(n * 2)
    for i in n:
        var env := 1.0 - float(i) / float(n)
        data.encode_s16(i * 2, int(sin(TAU * freq * float(i) / float(rate)) * 12000.0 * env))
    var s := AudioStreamWAV.new()
    s.format = AudioStreamWAV.FORMAT_16_BITS
    s.mix_rate = rate
    s.stereo = false
    s.data = data
    return s


func _beep(s: AudioStreamWAV) -> void:
    _sfx.stream = s
    _sfx.play()


func _set_state(s: String) -> void:
    state = s
    state_changed.emit(s)


func _on_timeout() -> void:
    if recording:
        toggle()


## Tap once to start recording, tap again to stop and send it for transcription.
func toggle() -> void:
    if state == "working":
        return
    stop_audio()
    if recording:
        await _finish()
    else:
        _begin()


func _begin() -> void:
    if OS.get_name() == "Android" and not ("android.permission.RECORD_AUDIO" in OS.get_granted_permissions()):
        OS.request_permission("RECORD_AUDIO")
        failed.emit(I18n.t("allow_mic"))
        return
    _rec.set_recording_active(true)
    _mic.play()
    recording = true
    _beep(_beep_hi)
    _timer.start(60.0)
    _set_state("recording")


func _finish() -> void:
    recording = false
    _timer.stop()
    _rec.set_recording_active(false)
    _mic.stop()
    _beep(_beep_lo)
    var wav: AudioStreamWAV = _rec.get_recording()
    if wav == null or wav.data.size() < 20000:
        _set_state("idle")
        failed.emit(I18n.t("nothing_heard"))
        return
    wav.save_to_wav("user://rec.wav")
    var bytes := FileAccess.get_file_as_bytes("user://rec.wav")
    _set_state("working")
    var code := "" if auto_detect else Store.speak_code()
    var r: Dictionary = await Api.post_file("/transcribe", "file", "voice.wav", "audio/wav", bytes, {"lang_code": code})
    _set_state("idle")
    if not r["net"]:
        failed.emit(r["error"])
        return
    var text := str(r.get("text", "")).strip_edges()
    if text == "":
        failed.emit(I18n.t("nothing_heard"))
    else:
        heard.emit(text)


func stop_audio() -> void:
    _ticket += 1
    if _out != null:
        _out.stop()
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        DisplayServer.tts_stop()


## Speak text with the server voice. Only when voice mode is on, unless force is true.
func say(text: String, force := false) -> void:
    if text.strip_edges() == "":
        return
    if not force and not Store.voice_on:
        return
    stop_audio()
    var my := _ticket
    var r: Dictionary = await Api.post_raw("/speak", {"text": text})
    if my != _ticket or not r["net"]:
        return
    var s := AudioStreamMP3.new()
    s.data = r["body"]
    _out.stream = s
    _out.play()


## A short spoken hint using the phone's own voice, if it has one for the language.
func announce(text: String) -> void:
    if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        return
    var voices := DisplayServer.tts_get_voices_for_language("ur" if Store.is_urdu() else "en")
    if voices.is_empty():
        return
    DisplayServer.tts_stop()
    DisplayServer.tts_speak(text, voices[0])
