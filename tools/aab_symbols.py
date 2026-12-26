"""서명하기 전의 AAB에 엔진의 함수 이름(네이티브 디버그 심볼)을 넣는다. 사용법: python3 -I tools/aab_symbols.py <aab> <심볼 폴더>

앱이 폰에서 멈추면 Play Console이 이 이름으로 오류 보고를 풀어 준다. 폰에 받는 앱에는 들어가지 않는다.
Godot 템플릿의 엔진은 이름을 이미 뺀 것이라 Gradle(debugSymbolLevel)이 뽑지 못해서, Gradle이 넣는 자리에 같은 이름으로 직접 넣는다.
심볼은 tools/setup_gradle.sh가 받아 둔다. 라이브러리와 같은 빌드인지는 tools/aab_check.py가 본다.
"""
import sys
import zipfile
from pathlib import Path

aab, symbols = Path(sys.argv[1]), Path(sys.argv[2])
with zipfile.ZipFile(aab, "a", zipfile.ZIP_DEFLATED) as z:
    for lib in [n for n in z.namelist() if n.startswith("base/lib/") and n.endswith(".so")]:
        abi, name = lib.split("/")[2:]
        z.write(symbols / abi / f"{name}.sym", f"BUNDLE-METADATA/com.android.tools.build.debugsymbols/{abi}/{name}.sym")
        print(f"함수 이름 넣음: {abi}/{name}")
