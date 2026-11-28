# 글꼴

- `Galmuri11-ksx1001.ttf`: 갈무리11 2.40.3 (이민서, SIL OFL 1.1, 예약 글꼴 이름 없음)에서 영문·기호와 KS X 1001 한글 2,350자 등만 남긴 부분 글꼴. 라이선스 전문은 `Galmuri-OFL.txt`.
- 임시 UI 글꼴이다. 디자인 세션이 글꼴을 정하면 바꾼다.
- `Galmuri11-Bold-ksx1001.ttf`, `Galmuri9-ksx1001.ttf`, `Galmuri7-ksx1001.ttf`: 같은 갈무리 2.40.3의 굵게·9·7을 같은 글자로 줄인 것. 이름표·도장·도감 쪽 글자다(디자인 원본 `1104 쌍안경·도장`이 쓰는 글꼴, 2026-11-28 0.1.8). 글자를 1배 화소로 찍어 UI 칸만큼 키워 그린다(`scripts/ui/pixel_art.gd`).
- 다시 만들기: `python3 -I tools/font_subset.py <갈무리 dist 폴더>`(굵게·9·7). `Galmuri11-ksx1001.ttf`는 처음에 fonttools로 한 번 만든 파일이고, 나머지 셋이 이 글자 범위를 따른다.
