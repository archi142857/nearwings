class_name Share
extends RefCounted
## 그림 한 장(PNG)을 폰 사진첩에 남기거나(save) 공유 창으로 다른 앱에 보낸다(send). 새 권한은 쓰지 않는다.
## 안 되는 기기에서는 ""과 false를 돌려준다. 단추를 보일지는 can_save()와 can_send()로 먼저 묻는다.
## 자바 쪽 자료형은 GDScript가 모르므로 var에 형을 적지 않는다.

const IMAGES := "content://media/external/images/media"   # MediaStore.Images.Media.EXTERNAL_CONTENT_URI
const FIRST_SDK := 29         # 안드로이드 10부터 권한 없이 사진첩에 넣을 수 있다

static var dir := "user://share"   # 보내는 그림을 두는 곳. 늘 마지막 한 장만 있다 (자체 시험은 여러 개가 같이 돌아 저마다 다른 곳을 쓴다)


static func _android() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


static func can_save() -> bool:
	if not _android():
		return OS.get_name() != "Android"   # PC에서는 앱 폴더에 남긴다 (개발용)
	return JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT >= FIRST_SDK


static func can_send() -> bool:
	return _android()


## 사진첩(Pictures/앱 이름)에 PNG로 남긴다. 같은 이름이 있으면 폰이 뒤에 번호를 붙인다. 결과: 남긴 자리, 못 하면 "".
static func save(png: PackedByteArray, file_name: String) -> String:
	if not can_save():
		return ""
	if not _android():
		return ProjectSettings.globalize_path(_keep(png, file_name))
	var album := "Pictures/" + ("새바라기" if Texts.ko() else "NearWings")
	var resolver = _activity().getContentResolver()
	var row = JavaClassWrapper.wrap("android.content.ContentValues").ContentValues()
	row.put("_display_name", png_name(file_name))
	row.put("mime_type", "image/png")
	row.put("relative_path", album)
	var uri = resolver.insert(JavaClassWrapper.wrap("android.net.Uri").parse(IMAGES), row)
	if uri == null:
		return ""
	var out = resolver.openOutputStream(uri)
	if out != null:
		out.write(png)
		var failed := JavaClassWrapper.get_exception() != null   # 저장 공간이 모자랄 때 등
		out.close()
		if not failed:
			return album.path_join(png_name(file_name))
	resolver.delete(uri, "", PackedStringArray())   # 빈 사진을 남기지 않는다. 글과 배열 자리에 null을 주면 자바로 넘어가지 않는다
	return ""


## 공유 창을 연다. 받는 앱에는 이 그림 파일 하나만 읽게 해 준다(Godot 안드로이드 라이브러리에 든 FileProvider).
static func send(png: PackedByteArray, file_name: String, title: String) -> bool:
	if not can_send():
		return false
	var path := _keep(png, file_name)
	if path == "":
		return false
	var activity = _activity()
	var file = JavaClassWrapper.wrap("java.io.File").File(ProjectSettings.globalize_path(path))
	var uri = JavaClassWrapper.wrap("androidx.core.content.FileProvider").getUriForFile(activity, activity.getPackageName() + ".fileprovider", file)
	if uri == null:
		return false
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	var intent = Intent.Intent(Intent.ACTION_SEND)
	intent.setType("image/png")
	intent.putExtra(Intent.EXTRA_STREAM, uri)
	intent.setClipData(JavaClassWrapper.wrap("android.content.ClipData").newRawUri("", uri))   # 공유 창이 미리보기를 읽게
	intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
	activity.startActivity(Intent.createChooser(intent, title))
	return JavaClassWrapper.get_exception() == null


static func _activity():
	return Engine.get_singleton("AndroidRuntime").getActivity()


## 파일 이름으로 못 쓰는 글자를 바꾸고 .png로 끝나게 한다.
static func png_name(file_name: String) -> String:
	return file_name.validate_filename().trim_suffix(".png") + ".png"


## 앱 폴더에 이 그림 한 장만 둔다. 결과: 경로, 못 적으면 "".
static func _keep(png: PackedByteArray, file_name: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	var path := dir.path_join(png_name(file_name))
	return path if SafeFile.write(path, png) else ""
