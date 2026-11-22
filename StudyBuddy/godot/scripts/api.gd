extends Node
## Talks to the StudyBuddy backend (autoload "Api").
## Every result is a Dictionary with "net" (true when the server answered) and "error" (when not).


func _send(path: String, method: HTTPClient.Method, headers: Array, body: PackedByteArray) -> Dictionary:
    var base := Store.server.strip_edges().rstrip("/")
    if base == "":
        return {"net": false, "error": I18n.t("err_noserver")}
    var h := PackedStringArray(["x-token: " + Store.password])
    for x in headers:
        h.append(x)
    var http := HTTPRequest.new()
    http.timeout = 180.0
    add_child(http)
    var err := http.request_raw(base + path, h, method, body)
    if err != OK:
        http.queue_free()
        return {"net": false, "error": I18n.t("err_connect")}
    var res: Array = await http.request_completed
    http.queue_free()
    if res[0] != HTTPRequest.RESULT_SUCCESS:
        return {"net": false, "error": I18n.t("err_connect")}
    var code: int = res[1]
    if code == 401:
        return {"net": false, "error": I18n.t("err_password")}
    if code >= 400:
        var detail := ""
        var ej = JSON.parse_string(res[3].get_string_from_utf8())
        if typeof(ej) == TYPE_DICTIONARY and ej.has("detail"):
            detail = " - " + str(ej["detail"]).left(140)
        return {"net": false, "error": I18n.t("err_server") + " (" + str(code) + ")" + detail}
    return {"net": true, "code": code, "body": res[3]}


func _parse(r: Dictionary) -> Dictionary:
    if not r["net"]:
        return r
    var j = JSON.parse_string(r["body"].get_string_from_utf8())
    if typeof(j) != TYPE_DICTIONARY:
        return {"net": false, "error": I18n.t("err_server")}
    j["net"] = true
    return j


func get_json(path: String) -> Dictionary:
    var r: Dictionary = await _send(path, HTTPClient.METHOD_GET, [], PackedByteArray())
    return _parse(r)


func post_json(path: String, data: Dictionary) -> Dictionary:
    var r: Dictionary = await _send(path, HTTPClient.METHOD_POST, ["Content-Type: application/json"], JSON.stringify(data).to_utf8_buffer())
    return _parse(r)


func post_raw(path: String, data: Dictionary) -> Dictionary:
    var r: Dictionary = await _send(path, HTTPClient.METHOD_POST, ["Content-Type: application/json"], JSON.stringify(data).to_utf8_buffer())
    return r


func post_file(path: String, field: String, filename: String, mime: String, data: PackedByteArray, fields: Dictionary = {}) -> Dictionary:
    var boundary := "----StudyBuddy" + str(Time.get_ticks_msec())
    var body := PackedByteArray()
    for k in fields:
        body.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [boundary, k, str(fields[k])]).to_utf8_buffer())
    body.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: %s\r\n\r\n" % [boundary, field, filename, mime]).to_utf8_buffer())
    body.append_array(data)
    body.append_array(("\r\n--%s--\r\n" % boundary).to_utf8_buffer())
    var r: Dictionary = await _send(path, HTTPClient.METHOD_POST, ["Content-Type: multipart/form-data; boundary=" + boundary], body)
    return _parse(r)


func upload_book(path: String) -> Dictionary:
    var bytes := FileAccess.get_file_as_bytes(path)
    if bytes.is_empty():
        return {"net": false, "error": I18n.t("err_file")}
    var r: Dictionary = await post_file("/book", "file", path.get_file(), "application/pdf", bytes)
    return r
