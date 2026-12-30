// 아이폰에서만 쓰는 부품: 사진첩에 저장하기, 공유 창 열기, 다른 앱이 소리를 내고 있는지 묻기, 켜지는 동안 실행 화면 덮어 두기.
// 게임(GDScript)에서는 ClassDB.class_call_static("NearWingsIos", "save", 경로)처럼 부른다 (game/scripts/core/share.gd).
// Godot의 C 인터페이스(GDExtension)만 쓴다: godot-cpp나 엔진 소스가 없어도 지을 수 있다. 짓는 것은 tools/ios_project.py가 한다(맥에서만).
// gdextension_interface.h는 `godot --dump-gdextension-interface`가 적어 준 파일 그대로다. Godot 버전을 올리면 다시 뽑는다.

#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <UIKit/UIKit.h>

#include "gdextension_interface.h"

// 이 판에서 Godot의 String과 StringName은 포인터 하나, Variant는 24바이트다 (arm64, x86_64)
typedef uint64_t Text;
typedef uint64_t Name;

static GDExtensionClassLibraryPtr library;
static GDExtensionTypeFromVariantConstructorFunc variant_to_text;
static GDExtensionVariantFromTypeConstructorFunc variant_from_text;
static GDExtensionVariantFromTypeConstructorFunc variant_from_bool;
static GDExtensionInterfaceStringToUtf8Chars text_to_utf8;
static GDExtensionInterfaceStringNewWithUtf8Chars text_new;
static GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
static GDExtensionPtrDestructor text_free;

static NSString *saved = @"";   // 마지막으로 부른 저장이 어떻게 되었는지: ""(아직), "ok", "denied"(허락하지 않았다), "failed 오류이름 번호"

// ---- 하는 일 (모두 메인 스레드에서 불린다) ----

static void end_saving(NSString *how) {
	dispatch_async(dispatch_get_main_queue(), ^{ saved = how; });
}

/// 사진첩에 PNG 파일을 더한다. 처음에는 iOS가 허락을 묻는다(더하기만 하는 허락이라 앱은 사진첩을 볼 수 없다). 결과는 saved에 적는다.
static void save(NSString *path) {
	saved = @"";
	[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
		if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
			end_saving(@"denied");
			return;
		}
		[PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
			[[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypePhoto fileURL:[NSURL fileURLWithPath:path] options:nil];
		} completionHandler:^(BOOL ok, NSError *error) {
			end_saving(ok ? @"ok" : [NSString stringWithFormat:@"failed %@ %ld", error.domain, (long)error.code]);
		}];
	}];
}

/// 지금 보이는 화면. 게임 화면 위에 다른 창이 떠 있으면 그 창이다.
static UIViewController *top_screen(void) {
	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
		if (![scene isKindOfClass:UIWindowScene.class]) {
			continue;
		}
		for (UIWindow *window in ((UIWindowScene *)scene).windows) {
			if (window.isKeyWindow && window.rootViewController != nil) {
				UIViewController *top = window.rootViewController;
				while (top.presentedViewController != nil) {
					top = top.presentedViewController;
				}
				return top;
			}
		}
	}
	return nil;
}

/// 공유 창을 연다. 아이패드에서는 어디서 나온 창인지 정해 주어야 하므로 화면 아래 가운데에서 나오게 한다.
static BOOL send(NSString *path) {
	UIViewController *from = top_screen();
	if (from == nil || ![NSFileManager.defaultManager fileExistsAtPath:path]) {
		return NO;
	}
	UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[ [NSURL fileURLWithPath:path] ] applicationActivities:nil];
	UIPopoverPresentationController *popover = sheet.popoverPresentationController;
	if (popover != nil) {
		CGRect all = from.view.bounds;
		popover.sourceView = from.view;
		popover.sourceRect = CGRectMake(CGRectGetMidX(all), CGRectGetMaxY(all) - 80.0, 1.0, 1.0);
		popover.permittedArrowDirections = 0;
	}
	[from presentViewController:sheet animated:YES completion:nil];
	return YES;
}

// ---- 켜지는 동안 ----

static UIView *cover;     // 게임이 화면에 오를 때까지 한 겹 더 덮어 두는 실행 화면
static BOOL opened = NO;  // 게임이 걷으라고 했다. 그 뒤에는 덮지 않는다

/// Godot는 첫 프레임을 그리기 바로 전에 실행 화면을 걷어서, 첫 프레임이 늦으면 검은 화면이 보인다. 같은 화면을 위에 한 겹 더 덮어 둔다.
/// 아직 창이 없으면 조금 뒤에 다시 해 본다. --nocover로 켜면 덮지 않는다(tools/ios_look.py가 견준다).
static void put_cover(int tries) {
	if (opened || cover != nil || [NSProcessInfo.processInfo.arguments containsObject:@"--nocover"] || [NSBundle.mainBundle pathForResource:@"Launch Screen" ofType:@"storyboardc"] == nil) {
		return;
	}
	UIView *under = top_screen().view;
	if (under == nil) {
		if (tries > 0) {
			dispatch_async(dispatch_get_main_queue(), ^{ put_cover(tries - 1); });
		}
		return;
	}
	cover = [[UIStoryboard storyboardWithName:@"Launch Screen" bundle:nil] instantiateInitialViewController].view;
	cover.frame = under.bounds;
	cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	cover.userInteractionEnabled = NO;
	[under addSubview:cover];
}

/// 덮어 둔 것을 걷는다. 답: 덮여 있었는지.
static BOOL uncover(void) {
	BOOL was = cover != nil;
	opened = YES;
	[cover removeFromSuperview];
	cover = nil;
	return was;
}

// ---- Godot와 잇기 ----

static NSString *read_text(GDExtensionConstVariantPtr from) {
	Text text = 0;
	variant_to_text(&text, (GDExtensionVariantPtr)from);
	GDExtensionInt size = text_to_utf8(&text, NULL, 0);
	NSMutableData *bytes = [NSMutableData dataWithLength:(NSUInteger)size];
	text_to_utf8(&text, bytes.mutableBytes, size);
	text_free(&text);
	return [[NSString alloc] initWithData:bytes encoding:NSUTF8StringEncoding] ?: @"";
}

static void write_text(GDExtensionVariantPtr to, NSString *words) {
	Text text = 0;
	text_new(&text, words.UTF8String);
	variant_from_text(to, &text);
	text_free(&text);
}

static void write_bool(GDExtensionVariantPtr to, BOOL yes) {
	GDExtensionBool value = yes ? 1 : 0;
	variant_from_bool(to, &value);
}

static void call_save(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	save(read_text(args[0]));
	write_bool(result, YES);
}

static void call_saved(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	write_text(result, saved);
}

static void call_send(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	write_bool(result, send(read_text(args[0])));
}

static void call_others_playing(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	write_bool(result, AVAudioSession.sharedInstance.otherAudioPlaying);
}

static void call_uncover(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
	write_bool(result, uncover());
}

/// 하나뿐인 인자(글)를 받거나 인자가 없는 정적 함수를 NearWingsIos에 더한다.
static void add_method(GDExtensionInterfaceClassdbRegisterExtensionClassMethod add, Name *owner, const char *title, GDExtensionClassMethodCall call, BOOL takes_text, GDExtensionVariantType gives) {
	Name name = 0, none = 0, path = 0;
	Text hint = 0;
	name_new(&name, title, 1);
	name_new(&none, "", 1);
	name_new(&path, "path", 1);
	text_new(&hint, "");
	GDExtensionPropertyInfo arg = { GDEXTENSION_VARIANT_TYPE_STRING, &path, &none, 0, &hint, 6 };   // 6 = PROPERTY_USAGE_DEFAULT
	GDExtensionPropertyInfo ret = { gives, &none, &none, 0, &hint, 6 };
	GDExtensionClassMethodArgumentMetadata plain = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
	GDExtensionClassMethodInfo info = {
		.name = &name,
		.call_func = call,
		.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC,
		.has_return_value = 1,
		.return_value_info = &ret,
		.return_value_metadata = plain,
		.argument_count = takes_text ? 1 : 0,
		.arguments_info = &arg,
		.arguments_metadata = &plain,
	};
	add(library, owner, &info);
	text_free(&hint);
}

/// 이 클래스는 정적 함수만 있어서 만들어지지 않는다. 그래도 치우는 함수는 꼭 있어야 한다.
static void free_nothing(void *data, GDExtensionClassInstancePtr instance) {
}

static GDExtensionInterfaceGetProcAddress find;

static void start(void *data, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) {
		return;
	}
	Name name = 0, parent = 0;
	name_new(&name, "NearWingsIos", 1);
	name_new(&parent, "Object", 1);
	GDExtensionClassCreationInfo6 info = { .is_abstract = 1, .is_exposed = 1, .free_instance_func = free_nothing };
	((GDExtensionInterfaceClassdbRegisterExtensionClass6)find("classdb_register_extension_class6"))(library, &name, &parent, &info);
	GDExtensionInterfaceClassdbRegisterExtensionClassMethod add = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)find("classdb_register_extension_class_method");
	add_method(add, &name, "save", call_save, YES, GDEXTENSION_VARIANT_TYPE_BOOL);
	add_method(add, &name, "saved", call_saved, NO, GDEXTENSION_VARIANT_TYPE_STRING);
	add_method(add, &name, "send", call_send, YES, GDEXTENSION_VARIANT_TYPE_BOOL);
	add_method(add, &name, "others_playing", call_others_playing, NO, GDEXTENSION_VARIANT_TYPE_BOOL);
	add_method(add, &name, "uncover", call_uncover, NO, GDEXTENSION_VARIANT_TYPE_BOOL);
	put_cover(20);
}

static void stop(void *data, GDExtensionInitializationLevel level) {
	if (level == GDEXTENSION_INITIALIZATION_SCENE) {
		Name name = 0;
		name_new(&name, "NearWingsIos", 1);
		((GDExtensionInterfaceClassdbUnregisterExtensionClass)find("classdb_unregister_extension_class"))(library, &name);
	}
}

GDExtensionBool nearwings_ios_init(GDExtensionInterfaceGetProcAddress get_proc_address, GDExtensionClassLibraryPtr class_library, GDExtensionInitialization *initialization) {
	find = get_proc_address;
	library = class_library;
	GDExtensionInterfaceGetVariantToTypeConstructor to_type = (GDExtensionInterfaceGetVariantToTypeConstructor)find("get_variant_to_type_constructor");
	GDExtensionInterfaceGetVariantFromTypeConstructor from_type = (GDExtensionInterfaceGetVariantFromTypeConstructor)find("get_variant_from_type_constructor");
	variant_to_text = to_type(GDEXTENSION_VARIANT_TYPE_STRING);
	variant_from_text = from_type(GDEXTENSION_VARIANT_TYPE_STRING);
	variant_from_bool = from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
	text_to_utf8 = (GDExtensionInterfaceStringToUtf8Chars)find("string_to_utf8_chars");
	text_new = (GDExtensionInterfaceStringNewWithUtf8Chars)find("string_new_with_utf8_chars");
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)find("string_name_new_with_latin1_chars");
	text_free = ((GDExtensionInterfaceVariantGetPtrDestructor)find("variant_get_ptr_destructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	initialization->initialize = start;
	initialization->deinitialize = stop;
	return 1;
}
