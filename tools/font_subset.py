"""갈무리 글꼴을 게임에 넣을 부분 글꼴로 줄인다 (영문·기호와 KS X 1001 한글 2,350자 등, 지금 UI 글꼴과 같은 글자).

사용법: python3 -I tools/font_subset.py <갈무리 dist 폴더>
  갈무리 2.40.3: npm 꾸러미 galmuri@2.40.3 의 package/dist (SIL OFL 1.1, 이민서)
  받는 법: curl -sSL -o galmuri.tgz https://registry.npmjs.org/galmuri/-/galmuri-2.40.3.tgz && tar -xzf galmuri.tgz
만드는 것: game/assets/fonts/Galmuri11-Bold-ksx1001.ttf, Galmuri9-ksx1001.ttf, Galmuri7-ksx1001.ttf
  (이름표·도장·도감 쪽 글자. 1104 쌍안경·도장 디자인 원본이 이 세 글꼴을 쓴다)
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
FONTS = ROOT / "game/assets/fonts"
dist = Path(sys.argv[1])
chars = sorted(TTFont(FONTS / "Galmuri11-ksx1001.ttf").getBestCmap())   # 지금 UI 글꼴과 같은 글자
for src, out in [("Galmuri11-Bold.ttf", "Galmuri11-Bold-ksx1001.ttf"), ("Galmuri9.ttf", "Galmuri9-ksx1001.ttf"),
                 ("Galmuri7.ttf", "Galmuri7-ksx1001.ttf")]:
    font = TTFont(dist / src)
    have = font.getBestCmap()
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=[c for c in chars if c in have])
    sub.subset(font)
    font.save(FONTS / out)
    print(out, len(font.getBestCmap()), "글자", (FONTS / out).stat().st_size, "bytes")
