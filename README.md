# 새바라기 (NearWings)

공원과 숲, 논밭, 갯벌, 바다에 날아온 새를 쌍안경으로 알아보고 카메라로 찍어 도감을 채우는 안드로이드 탐조 게임이다. 실제로 볼 수 있는 새만 나온다. 한 번에 오는 새는 두 마리까지고, 아무도 없을 때도 있다.

혼자 만들고 있고 아직 출시 전이다.

| 쌍안경 | 카메라 | 내 사진 | 해 질 녘 |
|---|---|---|---|
| <img src="docs/images/binoculars.png" width="200" alt="쌍안경으로 왜가리를 알아본 화면"> | <img src="docs/images/camera.png" width="200" alt="풀밭의 까치를 찍어 사진이 나온 화면"> | <img src="docs/images/photos.png" width="200" alt="까치의 네 모습을 모으는 도감 쪽"> | <img src="docs/images/dusk.png" width="200" alt="해 질 녘의 강가 공원"> |

## 어떤 게임인가

- 장소는 도시의 강가 공원과 산속 숲, 논밭, 갯벌, 바다까지 다섯 곳이다. 새는 까치와 참새부터 올빼미와 두루미까지 모두 105종이다.
- 쌍안경 가운데에 새를 1초쯤 두면 이름이 뜨고 '관찰' 도장이 찍힌다. 카메라로 찍으면 '사진' 도장이 찍힌다. 둘 다 모으면 도감 한 쪽이 완성된다.
- 새를 처음 알아보면 어디를 보고 구별하는지 화살표로 짚어 준다. 도감에서 다시 볼 수 있다.
- 새마다 앉은 모습, 나는 모습과 두 가지 행동을 사진으로 모은다. 카메라를 급하게 움직이거나 셔터를 연달아 누르면 새가 놀라 달아난다.
- 알아보거나 찍은 새는 도감의 '일지'에 날짜와 시간대별로 적힌다. 장소는 적지 않는다.
- 게임 속 시간과 계절은 기기의 시계와 달력을 따른다. 장소와 달, 시간대에 따라 오는 새도 달라진다.
- 화면은 한국어와 영어로 나온다. 로그인이 없고, 게임이 도감 기록과 사진을 서버로 보내지 않는다.

## 실행 방법

아직 Google Play에 없고 설치 파일도 올려 두지 않았다. 지금은 컴퓨터에서 소스로 실행할 수 있다.

1. 이 저장소를 내려받는다.
2. [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) 표준판에서 `game/project.godot`를 연다.
3. F5를 누른다. 창을 세로로 길게 하면 폰 화면처럼 보인다.

화면을 위로 밀면 가방이 열린다. 거기서 쌍안경이나 카메라를 고르면 가방이 닫히고 그 도구를 쓸 수 있다.

폴더 설명, 테스트와 빌드 명령, 자세한 규칙은 [개발 문서](docs/development.md)에 있다.

## 라이선스

- 코드(`game/`의 스크립트, 셰이더, 씬, 테스트 파일과 `tools/`, `.github/`)는 [MIT 라이선스](LICENSE)를 따른다.
- 그림, 글, 소리, 도감 자료와 '새바라기', 'NearWings'라는 이름은 MIT 라이선스에 포함되지 않는다. `art/`, `game/assets/`, `game/data/`, `docs/legal/`, `docs/images/`, 그리고 `web/`의 글과 그림이 여기에 해당한다. 권리는 개발자에게 있고, 허락 없이 쓸 수 없다([이용약관](https://archi142857.github.io/nearwings/terms/) 제8조).
- 외부에서 가져온 것(갈무리 글꼴 OFL-1.1, 소리의 CC0 악기 샘플 등)은 각자의 라이선스를 따른다. 도감의 수채 도판(`game/assets/plates/`)은 'Aves (Korea) 조류 도감'의 그림을 허락받아 쓴 것이고, 생성형 AI로 그렸다. 다시 쓰려면 그 도감 주인의 허락이 필요하다.

[개인정보 처리방침](https://archi142857.github.io/nearwings/privacy/), [이용약관](https://archi142857.github.io/nearwings/terms/), [문의](https://archi142857.github.io/nearwings/support/)

## In English

NearWings is a birdwatching game for Android. The birds are all species found in Korea, and they visit a riverside park, wooded hills, rice fields, mudflats and the coast, no more than two at a time. Identify them with binoculars, photograph them and fill in your field guide. Arrows show you what to look for on each new bird, and a diary lists the birds you identify or photograph each day. The game has 105 species so far and can be played in Korean or English.

It is not on Google Play yet. To try it on a computer, open `game/project.godot` in Godot 4.7.2 and press F5. The code is under the MIT License. The art, text, sounds, field guide data and names are not.
