extends RefCounted
## 进程外的数值修改器服务（**仅测试期**）。
##
## 客户端是 `tools/Tuning-Window.ps1`（一个原生的 WinForms 窗口，不是网页），
## 窗口里的 77 行就是原来"设置 → 开发测试 → 数值编辑器"那一张表；改动走这里落到
## `Tuning.set_value`，也就是同一条路，所以夹范围、记覆盖表、写 `user://tuning.json`
## 的口径只有一份。
##
## 为什么搬到进程外：
## 1. **正式版零删除**。`scripts/dev/` 和 `tools/` 都不进导出包，没人带 `--tune`
##    启动就不会创建这个对象；设置页也不再需要那一段"正式版要删掉"的界面。
## 2. 调参不必再把表单塞进设置页，也不必为了改一个数去看游戏窗口。
##
## 三条硬边界，别越过去：
## - **只监听 127.0.0.1**。不做鉴权：它是本机开发工具，一旦放开到 0.0.0.0，
##   同网段任何人都能改游戏数值。
## - **拒掉一切浏览器**。服务虽然只监听回环，但**任何网页**都能向 127.0.0.1 发请求；
##   客户端是原生窗口（不发 `Origin`），所以只要请求带了 `Origin` 就一律 403。
##   这条比"挑几个来源放行"严，而且不用维护白名单。
## - **只做数值**。这里没有"执行"口，也没有任意文件读写；POST 只认
##   `Tuning.set_value` / `reset_one` 两个动作。
##
## 协议刻意做成"一条请求一条连接"（`Connection: close`）：没有 keep-alive 的状态机，
## 也就不存在半截请求卡住整台服务器。窗口 2 秒轮询一次，这点开销可以不管。

const Tuning = preload("res://scripts/models/tuning.gd")
const DEFAULT_PORT := 8765
const PORT_ATTEMPTS := 24
## 一连接最多活这么久。浏览器提前关了标签页时，靠它收尸。
const CONNECTION_TIMEOUT_MS := 8000
## 请求体上限。这里只收几十个数字，1 MB 已经宽到不可能误伤，又能挡住灌爆内存。
const MAX_BODY := 1 << 20

var _server := TCPServer.new()
var _port := 0
## 每条连接一份：{peer, buffer, deadline, answered}
var _clients: Array = []
## 覆盖值落盘的位置。用例会把它指到临时文件，免得踩到开发自己那份 tuning.json。
var save_path := Tuning.PATH


## 在 127.0.0.1 上找一个可用端口。默认端口被占（比如上一次没退干净）就往后顺延。
func listen(port := DEFAULT_PORT) -> bool:
	for offset in PORT_ATTEMPTS:
		var candidate := port + offset
		if _server.listen(candidate, "127.0.0.1") == OK:
			_port = candidate
			return true
	return false


func port() -> int:
	return _port


func is_listening() -> bool:
	return _server.is_listening()


func url() -> String:
	return "http://127.0.0.1:%d/" % _port


func stop() -> void:
	for conn in _clients:
		(conn.peer as StreamPeerTCP).disconnect_from_host()
	_clients.clear()
	if _server.is_listening():
		_server.stop()


## 每帧调一次：收新连接 + 推进已有连接。
## 用轮询而不是线程，是因为它只服务一个人、一次一个数字，线程带来的竞态不值得。
func poll() -> void:
	if not _server.is_listening():
		return
	while _server.is_connection_available():
		var peer := _server.take_connection()
		if peer != null:
			_clients.append({"peer": peer, "buffer": PackedByteArray(),
				"deadline": Time.get_ticks_msec() + CONNECTION_TIMEOUT_MS, "answered": false})
	for index in range(_clients.size() - 1, -1, -1):
		if not _pump(_clients[index]):
			(_clients[index].peer as StreamPeerTCP).disconnect_from_host()
			_clients.remove_at(index)


## 推进一条连接。返回 false 表示可以扔掉了。
##
## 读完 → 写回 → 等对端先关（或超时）。**不主动 disconnect**：写完立刻断，
## 排在内核缓冲区里那几百字节有概率还没发出去，浏览器那头就是"请求失败"。
func _pump(conn: Dictionary) -> bool:
	var peer: StreamPeerTCP = conn.peer
	peer.poll()
	var status := peer.get_status()
	if status != StreamPeerTCP.STATUS_CONNECTED:
		return false
	if bool(conn.answered):
		# 应答已经写完了，等对端收尾；它不关就靠 deadline 收尸。
		return Time.get_ticks_msec() < int(conn.deadline)
	var available := peer.get_available_bytes()
	if available > 0:
		var chunk: Array = peer.get_data(available)
		if int(chunk[0]) == OK:
			# PackedByteArray 是**值类型**：拿在手里的是副本，改完必须写回字典，
			# 否则每条请求都"读到了但缓冲区永远是空的"，表现为服务端一声不吭。
			var buffer: PackedByteArray = conn.get("buffer", PackedByteArray())
			buffer.append_array(chunk[1])
			conn["buffer"] = buffer
	var request := _read_request(conn.buffer)
	if request.is_empty():
		return Time.get_ticks_msec() < int(conn.deadline)
	var origin := String(request.get("origin", ""))
	# 带 Origin 的请求只可能来自浏览器。客户端是原生窗口，永远不发这个头 ——
	# 所以"有 Origin 就拒"既够用又不必维护白名单。
	var response := _json(403, {"error": "网页不许改数值：%s。请用 tools/Tuning-Window.cmd 打开窗口。" % origin}) \
		if not origin.is_empty() \
		else _respond(String(request.get("method", "GET")), String(request.get("path", "/")),
			String(request.get("body", "")))
	var bytes := String(response.get("body", "")).to_utf8_buffer()
	var head := "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\n" % [
		_code_text(int(response.get("code", 200))), String(response.get("type", "text/plain")),
		bytes.size()]
	head += "Cache-Control: no-store\r\nConnection: close\r\n\r\n"
	peer.put_data(head.to_utf8_buffer() + bytes)
	conn.answered = true
	return true


## 从缓冲区里切出一条完整请求。**没读全就返回空**，让调用方继续等。
##
## 分界线在**字节**上找，不在字符串上找：JSON 里的中文（比如 `我方_tank_hp`）
## 是多字节 UTF-8，分块读到的半截字符解出来是替换符，据此判长度会算错。
func _read_request(buffer: PackedByteArray) -> Dictionary:
	var split := -1
	for index in range(buffer.size() - 3):
		if buffer[index] == 13 and buffer[index + 1] == 10 \
			and buffer[index + 2] == 13 and buffer[index + 3] == 10:
			split = index
			break
	if split < 0:
		return {}
	var head := buffer.slice(0, split).get_string_from_utf8()
	var lines := head.split("\r\n")
	var request_line := lines[0].split(" ")
	if request_line.size() < 2:
		return {"method": "GET", "path": "/", "body": "", "origin": ""}
	var method := request_line[0]
	var target := String(request_line[1])
	var path := target.split("?")[0]
	var origin := _header(lines.slice(1), "origin")
	var length := int(_header(lines.slice(1), "content-length"))
	if length > MAX_BODY:
		return {"method": method, "path": "/__too_large__", "body": "", "origin": origin}
	var body_bytes := buffer.slice(split + 4)
	if body_bytes.size() < length:
		return {}
	return {"method": method, "path": path, "origin": origin,
		"body": body_bytes.slice(0, length).get_string_from_utf8()}


## 取一个请求头的值（小写比较）。缺省返回空串。
func _header(headers: Array, name: String) -> String:
	for line in headers:
		var parts := String(line).split(":", true, 1)
		if parts.size() == 2 and String(parts[0]).strip_edges().to_lower() == name:
			return String(parts[1]).strip_edges()
	return ""


func _respond(method: String, path: String, body: String) -> Dictionary:
	if path == "/__too_large__":
		return _json(400, {"error": "请求体超过 %d 字节，不收。" % MAX_BODY})
	if method == "GET" and path == "/api/schema":
		return _json(200, _schema())
	if method == "POST" and path == "/api/values":
		return _apply(body)
	if method == "POST" and path == "/api/reset":
		Tuning.reset_all()
		_persist()
		return _json(200, {"rejected": [], "schema": _schema()})
	return _json(404, {"error": "没有这个接口：%s %s" % [method, path]})


## 写入一批值。`{"values": {"level_cap_base": 6, "camp_cap_base": null}}` ——
## null 表示"这一项退回默认"，只清它自己的覆盖项，别的行不动。
func _apply(body: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(body)
	if not parsed is Dictionary or not (parsed as Dictionary).get("values", null) is Dictionary:
		return _json(400, {"error": "请求体必须是 {\"values\": {key: 数字或 null}}"})
	var values: Variant = (parsed as Dictionary).get("values")
	if not values is Dictionary:
		return _json(400, {"error": "请求体必须是 {\"values\": {key: 数字或 null}}"})
	var applied_values: Dictionary = values
	var rejected: Array = []
	for key in applied_values.keys():
		if applied_values[key] == null:
			Tuning.reset_one(String(key))
			continue
		# set_value 自己会夹范围；夹完还是 null 就说明 key 不认识或输入不是数字，
		# 这两种都得回话 —— 前端要能把那一格标红，而不是以为写进去了。
		if Tuning.set_value(String(key), applied_values[key]) == null:
			rejected.append(String(key))
	_persist()
	return _json(200 if rejected.is_empty() else 400, {"rejected": rejected, "schema": _schema()})


func _persist() -> void:
	Tuning.save_to(save_path)


func _schema() -> Dictionary:
	var result := Tuning.schema()
	result["save_path"] = ProjectSettings.globalize_path(save_path)
	return result


func _json(code: int, payload: Dictionary) -> Dictionary:
	return {"code": code, "type": "application/json; charset=utf-8", "body": JSON.stringify(payload)}


func _code_text(code: int) -> String:
	match code:
		200: return "200 OK"
		400: return "400 Bad Request"
		403: return "403 Forbidden"
		404: return "404 Not Found"
	return "%d Error" % code
