# 패링 나이트

적의 공격이 닿는 순간 탭해서 막아 내는 세로화면 원버튼 게임. Godot 4.7.2, GDScript.

현재 단계는 **M1 깊이**다. 챕터 1의 해골 병사, 고블린 쌍검꾼, 망령 기사, 보스 성문지기 오우거를 이기면 챕터 2의 오크 전사, 리자드맨 창병, 늑대인간, 보스 라미아가 이어서 나온다. 메인 화면에서 도전해 본 적을 골라 바로 싸울 수도 있다. 기획은 [docs/GDD.md](docs/GDD.md), 아트 프롬프트는 [docs/DESIGN_PROMPTS.md](docs/DESIGN_PROMPTS.md), 효과음 출처는 [assets/audio/CREDITS.md](assets/audio/CREDITS.md)에 있다.

## 실행

```sh
godot --path .            # PC: 마우스 클릭 또는 스페이스바
godot --path . --editor   # 에디터로 열기
```

## 폰에 설치

```sh
godot --headless --path . --export-debug Android build/parrying-knight.apk
adb install -r build/parrying-knight.apk
```

폰에서 개발자 옵션의 USB 디버깅을 켜고 연결해야 한다. `adb`는 Android SDK의 `platform-tools`에 있다. 첫 명령 전에 `build` 폴더를 만들어 둔다.

## 테스트

```sh
godot --headless --path . -s res://tests/run_tests.gd
```

뒤에 `-- play`(판정과 화면), `-- stars`(별, 실력 등급, 검 조각, 캐릭터 합류), `-- curve`(적의 난이도), `-- fighters`(캐릭터의 공정함)를 붙이면 그 부분만 돌린다. 넷을 동시에 돌리면 빨리 끝난다.

## 이미지 다시 자르기

`assets/prototype/`의 원본을 바꾸면 아래를 실행해 `assets/sprites/`를 다시 만든다. 원본 폴더는 `.gdignore`로 게임에서 제외된다.

| `assets/prototype/` 아래 | 내용 |
|---|---|
| `chapter1/monsters/` | 챕터 1 적의 자세 시트와 무기 |
| `chapter1/background/` | 챕터 1 배경(무너진 성문) |
| `chapter2/monsters/` | 챕터 2 적의 자세 시트. 라미아는 단계마다 하나씩 |
| `chapter2/background/` | 챕터 2 배경(가라앉은 성당). 봉화가 꺼진 그림만 있다 |
| `chapter3/background/` | 챕터 3에 쓸 배경(잿빛 숲). 아직 게임에 넣지 않았다 |
| `knight/` | 기사의 자세 시트와 검 |
| `characters/` | 나머지 플레이어 캐릭터의 자세 시트 |
| `fx/`, `ui/` | 모든 챕터가 함께 쓰는 효과와 UI 부품 |

챕터를 추가하면 `chapter3/monsters/`처럼 같은 모양으로 폴더를 만들고, `cut_sprites.py`의 `main()`에 새 적을 적는다.

```sh
python tools/cut_sprites.py   # 캐릭터, 그림자, UI. Pillow, numpy, scipy 필요
python tools/build_gate.py    # 챕터 1 성문 배경
python tools/build_cathedral.py  # 챕터 2 성당 배경. 켜진 모습은 장미창과 물빛을 금빛으로 바꿔 만든다
python tools/build_forest.py  # 챕터 3 숲 배경. 켜진 봉화는 챕터 1의 불꽃으로 만든다
```

자세의 위치가 달라졌다면 출력된 영역과 칼날·눈·접점 좌표를 `data/*_sheet.tres`에 옮기고 `cut_sprites.py`를 한 번 더 실행한다. 발밑 그림자를 그 좌표로 만들기 때문이다.

## 적 추가하기

1. `data/`에 공격(`AttackPattern`)과 자세 시트(`PoseSheet`) 리소스를 만든다.
2. 둘을 묶은 `EnemyData` 리소스를 만들어 `combat/battle.tscn`의 `enemies`에 넣는다. `chapter`에는 싸울 무대(`data/chapter_*.tres`)를 고른다. 새 챕터면 이름과 배경 두 장, 봉화 위치를 적은 `ChapterData`를 먼저 만든다.
3. 보스는 `next_phase`에 다음 단계의 `EnemyData`를, `finale`에 막판 난전을 넣는다. `data/ogre.tres`를 참고한다.
4. `tests/run_tests.gd`의 `CHAPTERS`에 적의 이름을 넣고 테스트를 돌린다. 승률이 [난이도 곡선](docs/GDD.md#난이도-곡선)을 벗어나면 실패한다.

## 플레이어 캐릭터 추가하기

1. 뒷모습 6자세가 담긴 시트를 `assets/prototype/characters/`에 넣고 `cut_sprites.py`의 `main()`에 적는다. 막는 자세에 불꽃이 그려져 있으면 `wipe`로 지운다. 불꽃은 게임이 그린다.
2. `data/`에 `PoseSheet`를 만든다. 시트에 그려진 순서와 상관없이 **대기, 막는 순간, 맞음, 반격, 막은 뒤, 무릎** 순서로 영역과 발 위치를 적고, `contact`에는 무기가 부딪힐 점을 적는다.
3. 이름과 싸우는 방식, 균형을 깎는 수치를 담은 `FighterData`를 만들어 `combat/battle.tscn`의 `fighters`에 넣는다. `stars`는 합류하는 데 필요한 별의 수이고, `fighters`는 이 숫자가 작은 순서여야 한다.
4. `tests/run_tests.gd`의 `_test_fighter_balance`에 이름을 넣고 돌린다. 기사와 승률이 12%p 넘게 벌어지면 실패한다.

## 수치 조절

게임 오른쪽 위 **조절** 버튼을 누르면 판정, 박자, 타격감 수치를 바로 바꿀 수 있다. 기본값과 다른 값만 기기에 저장된다. 패널 위쪽의 적 이름을 누르면 그 적과 바로 싸운다. **모든 캐릭터 열기**를 켜면 별이 모자라도 모두 고를 수 있다. **값 복사**로 꺼내 `data/*.tres`에 옮기면 기본값이 된다.

| 폴더 | 내용 |
|---|---|
| `combat/` | 판정, 시계, 승부 규칙(`duel.gd`), 전투 진행, 기록(`record_book.gd`), 실력 등급(`skill_log.gd`) |
| `feedback/` | 화면 정지, 불꽃, 빛, 흔들림, 진동, 소리 |
| `actors/` | 플레이어 캐릭터, 적, 배경과 셰이더 |
| `ui/` | 메인 화면, HUD, 기록 화면, 검 조각과 합류 장면, 조절 패널 |
| `data/` | 플레이어 캐릭터, 적, 공격, 자세 시트, 타격감 수치 |
| `tools/` | 이미지 자르기, 배경 만들기 |
