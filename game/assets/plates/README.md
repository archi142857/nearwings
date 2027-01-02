# 수채 도판

- 'Aves (Korea) 조류 도감'(github.com/dhsrua555/nature-book)의 수채 도판 `img/aves/<id>.webp`, 커밋 767f24a(2026-11-03)와 a26595e(2026-11-14) 그대로. 파일 이름만 게임 종 ID로 바꿨다(`pica-serica.webp` → `pica_serica.webp`, 솔부엉이는 `ninox-scutulata.webp` → `ninox_japonica.webp`, 찌르레기는 `sturnus-cineraceus.webp` → `spodiopsar_cineraceus.webp`, 큰기러기는 `anser-fabalis.webp` → `anser_serrirostris.webp`, 재두루미는 `grus-vipio.webp` → `antigone_vipio.webp`, 참매는 `accipiter-gentilis.webp` → `astur_gentilis.webp`, 쇠가마우지는 `phalacrocorax-pelagicus.webp` → `urile_pelagicus.webp`).
- 105종 가운데 일흔일곱 장이 있다. 1000×667 이고 해오라기는 1000×638, 붉은머리오목눈이는 1000×651, 노랑턱멧새는 1000×625, 수리부엉이와 흰줄박이오리는 1000×563 이다. 딱새, 괭이갈매기, 큰소쩍새, 꿩, 쇠딱다구리, 쇠오리, 노랑지빠귀, 쇠백로, 상모솔새, 방울새, 검은등할미새, 쇠기러기, 독수리, 떼까마귀, 콩새, 검은머리물떼새, 마도요, 민물도요, 검은머리갈매기, 바다직박구리, 매, 꼬마물떼새, 유리딱새, 왕눈물떼새, 갈매기, 큰재갈매기, 바다쇠오리, 세가락도요는 없다: 무늬나 색이 틀렸거나 사진과 너무 닮아서 넣지 않았다. 도판이 없는 종은 그림판을 눌러도 바뀌지 않는다.
- 생성형 AI 그림이다(그 도감 '출처와 판권'). 게임에 쓰는 것은 도감 주인이 허락했다(`01_결정 기록.md` 확정 2026-11-07). 도감 쪽의 그림판을 누르면 그 자리에 붙고, 그림 아래에 '수채 도판: Aves (Korea) 조류 도감 · 생성형 AI 그림'을 적는다.
- 붙인 모양(종이 둘레, 네 귀의 사진 끼우개, 자리)은 디자인 세션 원본이다. `ui/pixel_art.gd`가 칸 그림으로 그리고, 단위 시험이 `art/plates/`의 원본과 견준다.
- 가져오기는 손실 압축(WebP 품질 0.75)이라 APK에 한 장 100KB 안팎으로 들어간다.
- 동정 도해(`<id>.id.webp`)는 아직 넣지 않았다(`05_도감 글.md` '수채 도판': 옆으로 넘겨 보는 둘째 장).
