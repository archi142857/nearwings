class_name SafeFile
extends RefCounted
## 잃으면 안 되는 파일을 적고 읽는다 (도감 기록, 설정, 사진).
## 저장 공간이 꽉 차면 파일은 만들어지고 글만 안 적힌다. 확인하지 않고 이름을 바꾸면 빈 파일이 멀쩡한 기록을 덮는다(0.2.1까지 그랬다).
## 그래서 곁의 .tmp에 적은 것을 다시 읽어 보고, 그대로 적혔을 때만 바꾼다.
## 기록과 설정(JSON)은 바로 앞 파일도 .bak으로 둔다. 읽을 때는 새것부터 보고, 읽지 못한 파일은 지우지 않고 .broken으로 옮겨 둔다.

const TMP := ".tmp"
const BAK := ".bak"
const BROKEN := ".broken"


## path에 적는다. 적지 못했으면 false이고, 앞에 있던 파일은 그대로다.
static func write(path: String, bytes: PackedByteArray, backup := false) -> bool:
	var f := FileAccess.open(path + TMP, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return take(path, bytes, backup)


## 곁의 .tmp가 bytes 그대로이면 path로 바꾼다. backup이면 앞에 있던 파일을 .bak으로 남긴다.
static func take(path: String, bytes: PackedByteArray, backup: bool) -> bool:
	var tmp := path + TMP
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		return false
	if backup and FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + BAK)
	return DirAccess.rename_absolute(tmp, path) == OK


static func write_json(path: String, data: Dictionary) -> bool:
	return write(path, JSON.stringify(data, " ", true).to_utf8_buffer(), true)


## 읽을 수 있는 것 가운데 가장 새것. 하나도 없으면 빈 Dictionary.
## .tmp는 다 적고 이름을 바꾸던 사이에 꺼졌을 때만 남아 있다. good(내용)이 거짓인 파일도 못 읽은 것으로 친다.
static func read_json(path: String, good: Callable) -> Dictionary:
	for p: String in [path, path + TMP, path + BAK]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()   # 깨진 파일이어도 오류를 띄우지 않는다
		if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary and good.call(json.data):
			return json.data
		DirAccess.rename_absolute(p, p + BROKEN)
	return {}
