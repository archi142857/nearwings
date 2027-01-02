# 소리

사운드 세션이 만든 소리 한 벌이다(2027-01-02). 215가지, 파일 515개(0.2.0 에서 카메라, 새의 행동, 놀라 날아가는 소리, 계절, 빙고를 더했고, 그 뒤에 산과 숲 22가지, 겨울 새 일곱 종의 7가지, 둘째 일곱 종의 4가지, 봄 새 일곱 종의 4가지, 겨울 새 셋째 일곱 종의 7가지, 논밭 16가지, 논밭 새 일곱 종의 7가지, 산과 숲 겨울 새 일곱 종의 9가지, 갯벌 13가지, 갯벌 새 일곱 종의 14가지, 바다 15가지, 바다 새 일곱 종의 5가지, 봄 새 둘째 일곱 종과 알락할미새의 9가지를 더했다. `sounds.json`의 `added`와 `places`). 원본(무손실)과 들어 보는 파일은 사용자 컴퓨터 `멀티 세션용 공유 폴더\0.2.0 발전\소리\`에 있다.

| 위치 | 내용 |
|---|---|
| `music/` | 공원 곡 다섯 줄기(바탕, 새벽, 낮, 해 질 녘, 밤. 133초 루프)와 도감 곡(53초 루프) |
| `ambience/` | 강물과 먼 도시, 바람, 풀벌레, 겨울 바닥, 여름 매미 루프와 가끔 나는 먼 소리(자전거, 발소리, 물고기, 갈대, 구르는 마른 잎). 산과 숲은 솔바람, 잎사귀 바람, 마른 잎, 매미, 풀벌레 루프와 등산객 발소리, 잔가지, 솔방울, 도토리. 논밭은 들판 바람, 논물, 벼 잎, 겨울 바람, 개구리, 귀뚜라미, 매미 루프와 전깃줄, 억새, 볏짚, 논으로 뛰어드는 개구리, 먼 경운기. 갯벌은 펄을 건너는 바람과 먼 파도, 갯골, 푸른 갈대, 마른 갈대, 게 구멍 루프와 부서지는 먼 파도, 한 줄기 바람, 크게 휘는 갈대, 무너지는 펄, 게 구멍 하나, 물을 튀며 가는 말뚝망둥어. 바다는 물가의 파도, 모래밭에 퍼지는 물, 갯바위와 테트라포드 사이의 물, 해당화 잎에 부는 바람, 겨울 바닷바람 루프와 크게 무너지는 물결, 먼 방파제, 바위 틈과 테트라포드 깊은 데의 물, 모래를 날리는 바람, 쓸리는 해당화 |
| `jingle/` | 로딩, '새로 찾았다!', '한 쪽 완성!', 사진 네 칸, 빙고 한 판 |
| `sfx/` | 가방, 도구, 셔터, 초점과 렌즈, 인화지와 별, 도장과 스티커, 도감, 수채 도판, 날갯짓, 내려앉는 소리, 놀라 날아가거나 잠수하는 소리, 새의 행동(부리, 물, 낙엽, 펄, 바위, 자갈, 가지, 깃털이 내는 소리), 다른 장소로 가는 발소리 |
| `sounds.json` | 소리마다의 값(버스, 음량, 무작위 음높이, 루프와 박자, 언제 트는지, 출처)과 섞는 규칙, 달마다의 풀벌레·매미·바람 세기 |

- 게임은 `sounds.json`을 읽어서 소리를 튼다(`scripts/core/sound_bank.gd`). 음량이나 섞는 규칙은 코드를 고치지 않고 이 파일로 바꾼다.
- 새로 받으면 `tools/sound_import.py "<넘겨받은 폴더>"`를 돌린다. 파일과 `sounds.json`을 옮기고 가져오기 설정(루프, 박자)을 맞춘다. 이어서 `tools/check.sh`.
- 새 울음소리는 넣지 않는다(결정 기록 2026-10-23).

## 출처와 라이선스

모두 상업 이용, 수정, 재배포가 되고 출처를 적지 않아도 된다. 남의 녹음과 악기 샘플은 CC0 1.0과 퍼블릭 도메인만 썼고, 나머지는 직접 합성했다. 파일마다 무엇을 썼는지는 `sounds.json`의 `source`에 있다. 받은 날(2026-12-24~2027-01-02)의 안내 쪽 사본은 위 폴더의 `약관 사본\`에 있다.

| 이름 | 만든이 | 쓴 곳 |
|---|---|---|
| [VCSL](https://github.com/sgossner/VCSL) (커밋 c1ea7bc) | Versilian Studios | 피아노, 포크 하프, 비브라폰, 리코더 |
| [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE) (커밋 4403009) | Versilian Studios | 첼로, 비올라, 하프, 플루트, 클라리넷 |
| [50 RPG sound effects](https://opengameart.org/content/50-rpg-sound-effects) | Kenney | 가방, 책, 도구, 논밭으로 가는 발소리 |
| [202 More Sound Effects](https://opengameart.org/content/202-more-sound-effects) | OwlishMedia | 가방, 카메라 |
| [100 CC0 SFX](https://opengameart.org/content/100-cc0-sfx) | rubberduck | 셔터, 도장, 종이, 부리로 씨를 뽑거나 비늘이나 조개를 벌리는 소리, 바위에 떨어져 깨지는 조개, 먹이를 받아 무는 부리 |
| [40 CC0 water / splash / slime SFX](https://opengameart.org/content/40-cc0-water-splash-slime-sfx) | rubberduck | 물, 젖은 펄 |
| [42 Snow and Gravel Footsteps](https://opengameart.org/content/42-snow-and-gravel-footsteps) | Corsica_S | 발소리, 땅에 앉는 소리 |
| [Bicycle Sounds](https://opengameart.org/content/bicycle-sounds) | AntumDeluge | 자전거 |
| [Sea and river wave sounds (VistulaShort)](https://opengameart.org/content/sea-and-river-wave-sounds) | RandomMind | 강물, 갯골 |
| [HyalessaFuscata KR (참매미)](https://commons.wikimedia.org/wiki/File:HyalessaFuscata_KR.flac) | 金旻秀 (kim.min.su) | 여름 매미 |
| [20 Rustles of dry leaves](https://opengameart.org/content/20-rustles-dry-leaves) | qubodup | 마른 잎, 씨앗과 도토리, 볏짚과 마른 논바닥, 마른 갈대 |
| [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx) | rubberduck | 나무 계단, 잔가지, 솔방울, 가시, 볏짚 사이를 짚는 부리, 가지를 딛는 발 |
| [Different steps on wood, stone, leaves, gravel and mud](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) | TinyWorlds | 하천 공원과 논밭, 갯벌로 가는 발소리, 마른 논바닥과 펄에 앉는 소리, 부리가 돌 틈과 흙, 펄, 얕은 물에 닿는 소리, 뛰며 춤추거나 펄을 구르는 발소리, 바위에 떨어진 조개와 내리친 먹이, 땅을 두드리는 발, 날개에 밀리는 자갈 |
| [Waves](https://commons.wikimedia.org/wiki/File:Waves.ogg) | Dsw4 | 바다의 물결 |
| [Water over rocks as tide recedes](https://commons.wikimedia.org/wiki/File:Water_over_rocks_as_tide_recedes.ogg) | earthcalling | 바위와 모래에서 빠지는 물 |
