# 패링 나이트 디자인 프롬프트

이미지 생성 AI에 그대로 복사해 넣는 프롬프트 모음이다. 범위는 [GDD](GDD.md)의 챕터 1이며, 챕터 2~5는 7장의 교체 표로 만든다. 도구를 가리지 않도록 영어 문장으로 썼다.

## 1. 쓰는 순서

1. **키 비주얼(3-1)** 을 여러 장 뽑아 마음에 드는 1장을 고른다. 이것이 스타일 기준이다.
2. 이후 모든 생성에 그 1장을 **스타일 참조 이미지**로 함께 넣는다.
3. 기사와 해골 병사를 만든다. 둘을 나란히 놓아 어울리면 나머지 적으로 넘어간다.
4. 캐릭터마다 완성본을 **캐릭터 참조 이미지**로 넣고 자세 시트(4-6)를 만든다.
5. 배경, 효과, UI 순으로 만든다.

### 콘셉트용과 에셋용은 조명이 다르다

게임에서는 평소에 어둡고 패링 순간에만 세부가 드러난다. 처음부터 검은 실루엣으로 그리면 밝힐 세부가 없다.

- **콘셉트용(3장):** 게임에서 보일 어두운 분위기 그대로
- **에셋용(4~6장):** 세부가 다 보이는 고른 조명으로 생성하고, 어둡게 만드는 일은 Godot 조명과 셰이더가 맡는다

## 2. 공통 규칙

| 용도 | 색 |
|---|---|
| 바탕 | 남색 `#0B1020`, 검정 `#05070D` |
| 패링 불꽃 | 주황 `#FF9A3C`, 금색 `#FFD27A` |
| 환영 공격 | 청록 `#35E0D0` |
| 피격 | 붉은색 `#E0323C` |

주황과 금색은 패링 전용이다. 적의 갑옷이나 배경에 크게 쓰면 불꽃이 묻힌다.

**제외 프롬프트** (제외 입력란이 있으면 거기에, 없으면 끝에 `Avoid:`를 붙여 넣는다)

```
text, letters, watermark, logo, user interface, extra limbs, extra fingers, extra weapons, cropped body, overlapping limbs, busy background, motion blur, depth of field, photorealism, 3D render, gore, chibi proportions
```

## 3. 콘셉트

### 3-1. 키 비주얼 (스타일 기준) · 9:16

```
Vertical dark fantasy 2D game key art. In the lower third, a lone knight seen from behind, wearing a dented round helm and a short torn cape, raises a longsword snapped in half. Above him towers a gigantic ogre gatekeeper facing the viewer, swinging a huge iron hammer downward. The hammer and the broken blade collide slightly below the center of the image, and an explosion of orange and gold sparks is the only light source, revealing the ogre's face and a ruined castle gate behind. Everything away from the sparks falls into near-black navy silhouette with a thin cold rim light. Large simple shapes readable at phone size, hand-painted texture, limited palette of deep navy #0B1020 and black with orange #FF9A3C and gold #FFD27A sparks, strong contrast, epic and tense mood.
```

### 3-2. 평상시 전투 화면 · 9:16

패링 전의 어두운 상태다. 3-1과 나란히 놓고 밝기 차이를 확인한다.

```
Vertical dark fantasy 2D game battle scene, quiet moment before an attack. In the lower third, a knight seen from behind in a dented round helm and short torn cape holds a longsword snapped in half. In the upper half, a skeleton soldier facing the viewer raises a longsword overhead, filling most of the image width. Both figures are near-black navy silhouettes with a thin cold blue rim light; only the skeleton's pale eyes and one sharp white glint on its blade are bright. The space between them, slightly below the center, is empty. Faint ruined castle gate in cold fog behind. Large simple shapes readable at phone size, hand-painted texture, limited palette of deep navy #0B1020 and black, no orange light.
```

### 3-3. 처형과 봉화 점화 · 9:16

```
Vertical dark fantasy 2D game scene, moment of victory. In the lower third, a knight seen from behind in a dented round helm and short torn cape lowers a longsword snapped in half. In front of him a defeated giant ogre kneels with its head bowed, its hammer fallen. High behind them on a ruined castle gate, a great stone beacon has just burst into flame, and warm orange and gold light pours down over the walls, pushing the navy darkness back to the edges of the image. Floating embers, large simple shapes readable at phone size, hand-painted texture, limited palette of deep navy and black against orange #FF9A3C and gold #FFD27A, solemn and triumphant mood.
```

## 4. 캐릭터

부위를 잘라 관절로 움직일 그림이므로 **팔다리가 몸과 겹치지 않아야 한다.** 무기는 5-3에서 따로 만들며, 손은 쥔 모양만 있으면 된다.

### 4-1. 기사 (뒷모습) · 2:3

```
Game character sprite of a lone knight seen directly from behind, full body, standing in a wide stable stance. Dented round steel helm, worn dark plate armor, short torn blue-gray cape ending above the waist so the arms and legs stay visible. Both arms held away from the torso with a clear gap, hands closed as if gripping a sword handle, no weapon. Weary but unbroken posture. Hand-painted 2D game sprite, dark fantasy, large simple shapes with a bold readable silhouette, desaturated steel and navy palette, soft even lighting, full detail visible, no cast shadow, full body in frame, centered on a flat plain light gray #C8C8C8 background.
```

### 4-2. 해골 병사 · 2:3

```
Game enemy sprite of a tall skeleton soldier facing the viewer, full body, slight low camera angle. Aged dark brown bones, rusted open-faced helmet, one broken shoulder plate, torn strips of an old royal tabard, pale cold eyes. Long thin limbs, both arms spread away from the ribcage with a clear gap, hands closed as if gripping a sword handle, no weapon. Hand-painted 2D game sprite, dark fantasy, large simple shapes with a bold readable silhouette, desaturated steel and navy palette, soft even front lighting, full detail visible, no cast shadow, full body in frame, centered on a flat plain light gray #C8C8C8 background.
```

### 4-3. 고블린 쌍검꾼 · 1:1

```
Game enemy sprite of a wiry goblin dual-blade fighter facing the viewer, full body, slight low camera angle. Low crouched stance, very long arms spread wide to both sides, long torn ears, sharp grin, muted gray-green skin, patched leather armor, a ragged hood pushed back. Each hand closed as if gripping a dagger handle, no weapons. The body forms a wide, low triangle clearly different from a human shape. Hand-painted 2D game sprite, dark fantasy, large simple shapes with a bold readable silhouette, desaturated leather and navy palette, soft even front lighting, full detail visible, no cast shadow, full body in frame, centered on a flat plain light gray #C8C8C8 background.
```

### 4-4. 망령 기사 · 2:3

```
Game enemy sprite of a wraith knight facing the viewer, full body, slight low camera angle. An empty suit of tall ornate black armor floating above the ground, nothing inside the helmet but darkness and two thin cold lights, a long tattered veil hanging from a horned helm, no legs, the lower body ending in solid pointed cloth tatters. Both arms held away from the torso with a clear gap, gauntlets closed as if gripping a sword handle, no weapon. Still, patient, menacing posture. Hand-painted 2D game sprite, dark fantasy, large simple shapes with a bold readable silhouette, black steel and navy palette, soft even front lighting, full detail visible, no smoke, no glow effects, no cast shadow, full body in frame, centered on a flat plain light gray #C8C8C8 background.
```

### 4-5. 보스: 성문지기 오우거 · 1:1

```
Game boss sprite of a gigantic ogre gatekeeper facing the viewer, full body, low camera angle to emphasize size. Massive shoulders and forearms, small head sunk between the shoulders, one broken tusk, shoulder armor made from pieces of a ruined iron portcullis, thick chain belt with a ring of giant old keys, muted gray skin with scars. Both arms spread away from the torso with a clear gap, fists closed as if gripping a hammer handle, no weapon. Hand-painted 2D game sprite, dark fantasy, large simple shapes with a bold readable silhouette, desaturated iron and navy palette, soft even front lighting, full detail visible, no cast shadow, full body in frame, centered on a flat plain light gray #C8C8C8 background.
```

2단계 모습은 완성본을 참조 이미지로 넣고 아래를 쓴다.

```
The same ogre gatekeeper, same pose, same framing and same background, now enraged in its second phase: the iron shoulder armor is shattered, the chain belt is broken, the skin is covered with deep dark cracks, eyes wide, mouth open in a roar.
```

### 4-6. 자세 시트 (캐릭터 공용) · 3:2

캐릭터 참조 이미지를 넣고 쓴다. 애니메이션을 만들 때 보는 참고용이다. M1 프로토타입은 이 시트를 잘라 그대로 쓰고, 정식 그림은 부위별로 다시 만든다.

```
Pose reference sheet of the same character, same costume and same proportions, facing the viewer, six full-body poses in a clean grid of three columns and two rows with wide spacing. Pose 1: idle guard. Pose 2: wind-up, weapon raised far back, body coiled. Pose 3: hold, frozen at the peak of the wind-up, leaning in. Pose 4: strike, weapon swung down toward the viewer. Pose 5: recoil, weapon knocked away upward, chest open, off balance. Pose 6: defeated, down on one knee, head bowed. Each silhouette clearly different from the others. Hand-painted 2D game art, dark fantasy, soft even front lighting, flat plain light gray #C8C8C8 background, no labels.
```

## 5. 배경과 무기

### 5-1. 무너진 성문 (봉화 꺼짐) · 9:20

접점이 놓이는 화면 55~62% 높이는 비워 둔다. 바닥은 화면 절반 높이에서 시작해야 한다. 땅바닥 높이에서 올려다본 그림이면 적이 공중에 떠 보인다.

```
Vertical dark fantasy 2D game background, no characters. A colossal ruined castle gate seen straight on from a raised camera looking slightly down, standing in the distance in the upper half of the image, broken portcullis, collapsed towers on both sides framing the image, an unlit stone beacon at the top of the gate, cracked flagstone courtyard filling the entire lower half of the image, starting at the foot of the gate and running toward the viewer in clear perspective. Clear depth separation between sky, gate and foreground ground. The courtyard floor is empty and evenly lit by faint moonlight, kept clear for characters. Moonless night, deep navy #0B1020 and black palette, thin cold rim light on edges, large simple shapes, hand-painted texture, no fire, no warm light.
```

### 5-2. 무너진 성문 (봉화 켜짐) · 9:20

5-1의 결과를 참조 이미지로 넣어 같은 구도를 유지한다.

```
The exact same castle gate, same composition and same framing. The stone beacon at the top of the gate is now burning brightly, warm orange #FF9A3C and gold #FFD27A light spreads down over the walls and the road, details of carved stone and torn royal banners become visible, shadows remain deep navy at the edges, a few floating embers. No characters.
```

### 5-3. 적 무기 시트 · 3:2

```
Game weapon sprite sheet, four separate weapons laid out vertically side by side with wide spacing, each fully visible and pointing up: a rusted straight longsword, a matching pair of short curved goblin daggers, a slim black ornate longsword, and a colossal war hammer made from a castle gate hinge and iron blocks. Each has a clean broad striking surface that could catch a bright glint. Hand-painted 2D game sprites, dark fantasy, bold readable silhouettes, desaturated steel palette, soft even front lighting, no glow, no hands, flat plain light gray #C8C8C8 background, no labels.
```

### 5-4. 기사의 검, 6단계 복원 · 3:2

부러진 상태에서 시작해 보스 다섯을 이길 때마다 한 단계씩 길어진다.

```
Game weapon progression sheet, the same royal longsword shown six times side by side at the same scale, handles aligned at the bottom, blades pointing up. From left to right the blade grows: first snapped off near the guard at one third of its length, then each version longer than the last as shards are rejoined, until the sixth is a complete majestic longsword. Rejoined seams are visible as thin gold lines. Simple steel cross guard, worn dark leather grip, round pommel. Hand-painted 2D game sprites, dark fantasy, soft even front lighting, flat plain light gray #C8C8C8 background, no labels.
```

## 6. 효과, UI, 아이콘

효과는 **검은 배경**으로 만든다. Godot에서 가산 혼합(Add)으로 그리면 검은색이 사라져 배경을 지울 필요가 없다.

### 6-1. Perfect 불꽃 · 1:1

```
Game visual effect sprite, a violent burst of sparks from two metal blades colliding, white-hot small core, long sharp streaks of gold #FFD27A and orange #FF9A3C flying outward in an uneven star shape, a few tiny molten droplets, crisp hand-painted edges, centered, on a pure black #000000 background, no smoke, no weapons.
```

### 6-2. Good 불꽃 · 1:1

```
Game visual effect sprite, a small weak scatter of dull orange sparks from blunt metal contact, short streaks, no bright core, crisp hand-painted edges, centered, on a pure black #000000 background, no smoke, no weapons.
```

### 6-3. 환영 칼날 · 1:1

주황 불꽃과 모양부터 달라야 한다.

```
Game visual effect sprite, a ghostly curved blade made of cold teal #35E0D0 light, wavy and broken outline like torn silk, hollow transparent center, soft trailing wisps, clearly not solid metal, centered, on a pure black #000000 background, no sparks, no orange.
```

### 6-4. UI 부품 · 3:2

```
Game user interface element sheet, dark fantasy, separate items with wide spacing: a long horizontal gauge frame of worn iron with a cracked center ornament, a heart-shaped steel emblem intact, the same heart emblem shattered, a round sword-ring emblem for a combo counter, a four-pointed star medal lit in gold, the same medal unlit in dark iron, a simple round pause button. Flat front view, bold simple shapes readable at very small size, thin engraved lines, dark steel with small gold accents, flat plain light gray #C8C8C8 background, no text, no numbers.
```

### 6-5. 앱 아이콘 · 1:1

```
Mobile game app icon, extreme close-up of a broken longsword blade blocking a huge dark hammer, a brilliant burst of orange #FF9A3C and gold #FFD27A sparks exactly at the center, the edge of a dented knight helm lit by the sparks in the lower left corner, near-black navy background, very few large shapes, strong contrast, recognizable at tiny size, hand-painted 2D style, full square image with no border, no rounded corners, no text.
```

제목 글자는 생성하지 않는다. 한글이 깨지기 쉬우므로 폰트로 따로 만든다.

## 7. 챕터 2~5 교체 표

배경은 5-1의 `A colossal ruined castle gate ... in clear perspective.` 문장을, 보스는 4-5의 첫 문장부터 피부 묘사까지를 아래로 바꾼다. 나머지 문장은 그대로 둔다. 스타일을 정하는 부분이기 때문이다.

| 챕터 | 배경 문장 | 보스 문장 |
|---|---|---|
| 2 가라앉은 성당 | `A flooded gothic cathedral seen straight on, broken arches on both sides, still black water on the floor, an unlit stone beacon above the altar at the top.` | `Game boss sprite of a gigantic wolf king standing upright facing the viewer, full body, low camera angle, ash-gray fur, crown of black antlers, long clawed arms, torn royal mantle.` |
| 3 잿빛 숲 | `A dead ash-covered forest seen straight on, giant bare trees leaning inward on both sides, an unlit stone beacon on a rocky hill at the top.` | `Game boss sprite of a towering undead high priest facing the viewer, full body, low camera angle, tall broken mitre, face hidden by hanging prayer cloth, heavy waterlogged robes, long bony arms.` |
| 4 용의 용광로 | `A vast abandoned forge built inside a dragon skeleton, seen straight on, giant ribs arching on both sides, cold dark furnaces, an unlit stone beacon inside the dragon skull at the top.` | `Game boss sprite of a huge armored forge knight facing the viewer, full body, low camera angle, thick blackened plate armor like an iron furnace, narrow grated visor, cooled dark lava crust over the shoulders.` |
| 5 검은 왕좌 | `A black throne hall seen straight on, endless pillars on both sides, torn royal banners, an empty broken throne on high stairs, an unlit stone beacon above it at the top.` | `Game boss sprite of a shadow knight facing the viewer, full body, low camera angle, the same dented round helm and short torn cape as the hero knight but pitch black and much larger, edges of the armor sharp and jagged.` |

보스마다 `gripping a hammer handle`은 실제 무기에 맞게 바꾼다. 챕터 2의 보스는 라미아로 바뀌어 표의 늑대왕 문장은 쓰지 않았다. 늑대왕은 맨손 발톱이므로 `claws open`으로 쓴다.

## 8. 고르는 기준

- **검게 칠해 보기:** 캐릭터를 검은색으로 채워도 누구인지, 어떤 자세인지 알 수 있는가?
- **작게 보기:** 높이 200px로 줄여도 무기와 팔이 구분되는가?
- **겹침:** 팔과 몸통 사이가 떨어져 있어 부위별로 자를 수 있는가?
- **색:** 불꽃 말고 주황이나 금색이 크게 들어간 곳이 없는가?
- **나란히 놓기:** 기존 캐릭터와 선 굵기, 질감, 머리 크기 비율이 맞는가?

상업 출시 전에는 사용한 생성 도구의 상업적 이용 조건을 확인하고, 에셋별로 도구와 프롬프트를 기록해 둔다.
