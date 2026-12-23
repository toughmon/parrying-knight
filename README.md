# 패링 나이트

적의 공격이 닿는 순간 탭해서 막아 내는 세로화면 원버튼 게임. Godot 4.7.2, GDScript.

현재 단계는 **M0 손맛 프로토타입**이다. 기획은 [docs/GDD.md](docs/GDD.md), 아트 프롬프트는 [docs/DESIGN_PROMPTS.md](docs/DESIGN_PROMPTS.md), 효과음 출처는 [assets/audio/CREDITS.md](assets/audio/CREDITS.md)에 있다.

## 실행

```sh
godot --path .            # PC: 마우스 클릭 또는 스페이스바
godot --path . --editor   # 에디터로 열기
```

## 폰에 설치

```sh
godot --headless --path . --export-debug Android build/parrying-knight.apk
/opt/homebrew/share/android-commandlinetools/platform-tools/adb install -r build/parrying-knight.apk
```

폰에서 개발자 옵션의 USB 디버깅을 켜고 연결해야 한다.

## 테스트

```sh
godot --headless --path . -s res://tests/run_tests.gd
```

## 수치 조절

게임 오른쪽 위 **조절** 버튼을 누르면 판정, 박자, 타격감 수치를 바로 바꿀 수 있다. 바꾼 값은 기기에 저장된다. **값 복사**로 꺼내 `data/*.tres`에 옮기면 기본값이 된다.

| 폴더 | 내용 |
|---|---|
| `combat/` | 판정, 시계, 전투 진행 |
| `feedback/` | 화면 정지, 불꽃, 빛, 흔들림, 진동, 소리 |
| `actors/` | 기사, 적, 배경 (도형) |
| `ui/` | HUD, 조절 패널 |
| `data/` | 수치 리소스 |
