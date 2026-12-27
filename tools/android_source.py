"""안드로이드 빌드 템플릿(android_source.zip)을 고친 사본을 만든다. tools/build_aab.sh가 쓴다.

앱 클래스: 시스템 스플래시에서 로딩 화면으로 그림이 끊기지 않고 이어지게 한다(로딩 화면의 첫 장면은 시스템 스플래시와 같은 그림이다,
ui/splash.gd).
- 원본은 엔진이 다 켜지면 스플래시를 걷는데, 그때는 첫 프레임이 아직 화면에 없어서 빈 종이가 보인다.
  렌더 스레드에 맡긴 일은 첫 프레임을 화면에 올린 다음에 돌므로, 그때 걷게 한다.
- 안드로이드 12 이상은 걷으면서 아이콘부터 흐리게 지운다. 흐리지 않고 바로 걷는다.
- 켤 때와 돌아올 때 다른 앱의 음악이 나오고 있는지 자바 속성 OTHER_MUSIC에 적는다(audio/sound.gd가 읽고 게임 음악을 쉰다).
  엔진이 소리를 내기 시작하면 우리 소리와 가릴 수 없으므로 그 앞에서 묻는다.
- 첫 장면을 그리는 동안 나갔다 오면 화면이 까맣게 남는다. 엔진의 그리는 스레드가, 그림판(surface)이 없어졌다가 새로 생긴 것을
  모르고 없어진 것에 그려서다. 첫 장면이 나오기 전에 나가면 그리는 뷰를 감추고, 그리던 것이 끝난 뒤에 다시 내놓는다.
- 안드로이드 15까지는 뒤로 단추를 누르고 있으면 뒤로 가기가 되풀이해서 온다. 엔진이 그것을 다 따로 누른 것으로 쳐서 화면이 한꺼번에
  닫히거나 앱이 꺼진다. 되풀이된 것은 버린다.

매니페스트:
- 켜 둔 채 폰의 글자 크기나 굵기, 배경화면에 맞춘 색과 테마(assetsPaths)가 바뀌면 화면을 새로 만들다가 앱이 꺼진다.
  우리 화면은 그것을 따르지 않으니 그대로 둔다. 다른 화면에 옮겨 갈 때 바뀌는 것(colorMode, touchscreen)도 같다.
- 폰 설정의 '앱별 언어'(안드로이드 13 이상)에 우리 언어들을 올린다.
- 화면에 들어올 때 폰의 글자판이 스스로 올라오지 않게 한다. 광고를 눌렀다 온 뒤에는 입력 자리가 엔진의 숨은 글 칸에 남는데,
  그대로 두면 앱에 돌아올 때마다 글자판이 게임을 가린다. 게임에는 글을 치는 곳이 없다.

광고(플러그인 폴더를 적었을 때만):
- Poing Studios의 AdMob 플러그인(core/ads.gd가 부른다)과 구글의 광고 SDK를 넣는다. 플러그인에서 안 쓰는 부분은 등록하지 않는다.
- 맞춤 광고를 쓰지 않으니 광고 ID 권한을 뺀다. 이동통신망 종류를 읽는 권한도 뺀다(안드로이드 12까지는 없던 권한이라 없어도 돈다).

사용법: python3 -I tools/android_source.py <원본 zip> <사본 zip> [광고 플러그인 폴더]
"""
import shutil
import sys
import zipfile
from pathlib import Path

EDITS = {
    "src/main/java/com/godot/game/GodotApp.java": [
        ("""import android.os.Bundle;
import android.util.Log;
""", """import android.media.AudioManager;
import android.os.Bundle;
import android.util.Log;
import android.view.KeyEvent;
import android.view.View;
"""),
        ("""	private final Runnable updateWindowAppearance = () -> {
""", """	private volatile boolean firstFrameShown = false;
	private boolean resumedBefore = false;

	private void noteOtherMusic() {
		AudioManager audio = (AudioManager) getSystemService(AUDIO_SERVICE);
		System.setProperty("OTHER_MUSIC", audio != null && audio.isMusicActive() ? "1" : "");
	}

	@Override
	public boolean dispatchKeyEvent(KeyEvent event) {
		if (event.getKeyCode() == KeyEvent.KEYCODE_BACK && event.getRepeatCount() > 0) {
			return true;
		}
		return super.dispatchKeyEvent(event);
	}

	@Override
	protected void onStop() {
		super.onStop();
		Godot godot = getGodot();
		if (firstFrameShown || godot == null || godot.getRenderView() == null) {
			return;
		}
		View view = godot.getRenderView().getView();
		view.setVisibility(View.INVISIBLE);
		godot.runOnRenderThread(() -> view.postDelayed(() -> {
			view.setVisibility(View.VISIBLE);
			view.requestFocus();
		}, 100));
	}

	private final Runnable updateWindowAppearance = () -> {
"""),
        ("""		super.onCreate(savedInstanceState);
""", """		noteOtherMusic();
		super.onCreate(savedInstanceState);
"""),
        ("""		super.onResume();
""", """		if (resumedBefore) {
			noteOtherMusic();
		}
		resumedBefore = true;
		super.onResume();
"""),
        ("""			splashScreen.setKeepOnScreenCondition(() -> godot.getRunStatus() != Godot.RunStatus.STARTED);
""", """			splashScreen.setKeepOnScreenCondition(() -> !firstFrameShown);
			splashScreen.setOnExitAnimationListener(splash -> {
				splash.remove();
				updateWindowAppearance.run();
			});
"""),
        ("""		super.onGodotMainLoopStarted();
		runOnUiThread(updateWindowAppearance);
""", """		super.onGodotMainLoopStarted();
		runOnUiThread(updateWindowAppearance);
		Godot godot = getGodot();
		if (godot != null) {
			godot.runOnRenderThread(() -> firstFrameShown = true);
		}
"""),
    ],
    "src/main/AndroidManifest.xml": [
        ('|navigation|screenLayout|uiMode"', '|navigation|screenLayout|uiMode|fontScale|fontWeightAdjustment|assetsPaths|colorMode|touchscreen|grammaticalGender"'),
        ('android:windowSoftInputMode="adjustResize"', 'android:windowSoftInputMode="stateAlwaysHidden|adjustResize"'),
        ("""        android:allowBackup="false"
""", """        android:allowBackup="false"
        android:localeConfig="@xml/languages"
"""),
    ],
}
NEW = {
    "res/xml/languages.xml": """<?xml version="1.0" encoding="utf-8"?>
<locale-config xmlns:android="http://schemas.android.com/apk/res/android">
    <locale android:name="ko" />
    <locale android:name="en" />
</locale-config>
""",
}


ADMOB_APP = "ca-app-pub-3940256099942544~3347511713"   # 구글이 시험하라고 내어 준 앱 번호. 광고 자리마다의 번호는 core/ads.gd에 있다
# 플러그인 5.1.0이 쓰는 판 그대로 (플러그인의 android-template 안 ads/poing_godot_admob_ads.gd)
SDK = ["com.google.android.libraries.ads.mobile.sdk:ads-mobile-sdk:1.4.0", "androidx.constraintlayout:constraintlayout:2.2.0"]
UNUSED = ["InterstitialAd", "RewardedInterstitialAd", "ConsentInformation", "UserMessagingPlatform", "AppOpenAd", "NativeOverlayAd"]
DROP = ["com.google.android.gms.permission.AD_ID", "android.permission.AD_ID", "android.permission.READ_BASIC_PHONE_STATE"]
ADS = {
    "build.gradle": [
        ("    // Godot user plugins remote dependencies\n",
         "".join(f'    implementation "{d}"\n' for d in SDK) + "\n    // Godot user plugins remote dependencies\n"),
    ],
    "src/main/AndroidManifest.xml": [
        ("    <application\n",
         "".join(f'    <uses-permission android:name="{p}" tools:node="remove" />\n' for p in DROP) + "\n    <application\n"),
        ("        <profileable\n",
         f'        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="{ADMOB_APP}" />\n'
         + "".join(f'        <meta-data android:name="org.godotengine.plugin.v2.PoingGodotAdMob{u}" tools:node="remove" />\n' for u in UNUSED)
         + "        <profileable\n"),
    ],
}


def patched(name: str, text: str, edits: list) -> str:
    for old, new in edits:
        if text.count(old) != 1:
            sys.exit(f"빌드 템플릿의 {name}이 달라졌다. tools/android_source.py를 새 템플릿에 맞춘다:\n{old}")
        text = text.replace(old, new)
    return text


def main() -> None:
    edits, plugin = dict(EDITS), []
    if len(sys.argv) > 3:
        plugin = sorted(Path(sys.argv[3]).glob("*.aar"))
        if not plugin:
            sys.exit(f"광고 플러그인이 없다: {sys.argv[3]} (tools/setup_gradle.sh가 받는다)")
        for name, more in ADS.items():
            edits[name] = edits.get(name, []) + more
    # 200MB짜리라 다시 압축하면 2분이 걸린다. 그대로 베끼고 목록에서 고친 파일만 새것으로 바꾼다
    shutil.copyfile(sys.argv[1], sys.argv[2])
    with zipfile.ZipFile(sys.argv[2], "a", zipfile.ZIP_DEFLATED) as z:
        for name in edits:
            old = z.getinfo(name)
            text = patched(name, z.read(old).decode().replace("\r\n", "\n"), edits[name])
            z.filelist.remove(old)
            del z.NameToInfo[name]
            z.writestr(name, text)
        for name, text in NEW.items():
            z.writestr(name, text)
        for aar in plugin:   # 템플릿은 libs/release에 있는 것을 다 넣는다
            z.write(aar, f"libs/release/{aar.name}")


if __name__ == "__main__":
    main()
