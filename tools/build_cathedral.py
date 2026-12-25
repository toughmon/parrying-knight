"""assets/prototype/chapter2/background의 성당 원화로 게임 배경 두 장을 만들어 assets/sprites에 저장한다.

실행: python tools/build_cathedral.py   (Pillow, numpy, scipy 필요)

원화는 물이 화면 높이 62%에서 시작해, 65%에 놓이는 적의 발이 물가에 붙는다. 장미창은 둥근 모양 그대로 두고
그 아래 벽을 줄여 물을 위로 끌어올린다. 봉화가 켜진 원화는 없으므로, 창 뒤에서 봉화가 타올라
장미창과 물에 비친 빛이 금빛으로 바뀐 모습을 그린다.
"""
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.interpolate import PchipInterpolator

from build_forest import HEIGHT, LUMA, TARGET, WIDTH, load, sample, smoothstep

## 원화의 줄이 놓일 줄. 장미창(225~640)은 비율을 지킨다.
ROWS_FROM = [0, 200, 660, 1190, 1290, 2048]
ROWS_TO = [0, 130, 590, 985, 1085, 2048]
## 옮긴 뒤의 장미창 중심과 반지름, 양옆 창의 왼쪽·위·오른쪽·아래.
ROSE = (580, 361)
ROSE_RADIUS = 200.0
LANCETS = [(362, 560, 432, 770), (732, 560, 794, 770)]
WATER_Y = 1010.0


def main() -> None:
    hall = sample(load("chapter2/background/cathedral-beacon-off.png"), PchipInterpolator(ROWS_TO, ROWS_FROM)(np.arange(HEIGHT)), np.arange(WIDTH))
    y = np.arange(HEIGHT, dtype=np.float32)[:, None]
    x = np.arange(WIDTH, dtype=np.float32)[None, :]
    water = smoothstep(WATER_Y - 40.0, WATER_Y + 110.0, y)
    away = np.hypot(x - ROSE[0], y - ROSE[1])
    rose = smoothstep(ROSE_RADIUS + 8.0, ROSE_RADIUS - 6.0, away)
    lancets = np.zeros_like(rose)
    for left, top, right, bottom in LANCETS:
        inside = smoothstep(left - 6.0, left + 6.0, x) * smoothstep(right + 6.0, right - 6.0, x)
        lancets = np.maximum(lancets, inside * smoothstep(top - 10.0, top + 30.0, y) * smoothstep(bottom + 10.0, bottom - 60.0, y))
    window = np.maximum(rose, lancets * 0.8)

    # 꺼진 그림. 성문 배경과 밝기를 맞춘다. 게임의 어둠은 남색이라 붉은 기를 더해 두어야 보랏빛이 남는다.
    dark = hall * np.array([2.5, 2.3, 1.35]) * (1.25 * (1.0 - water) + 0.72 * water + 1.6 * window)[..., None]
    grey = (dark @ LUMA)[..., None]
    dark = dark + (grey - dark) * (0.30 * (1.0 - window) + 0.25 * water * (1.0 - window))[..., None]
    dark = 1.0 - np.exp(-dark)
    pool = np.exp(-((x - WIDTH / 2) / 520.0) ** 2) * (1.0 - 0.5 * smoothstep(1450.0, 1980.0, y))
    dark = dark * (1.0 - water * (1.0 - (0.3 + 0.7 * pool)))[..., None]

    # 켜진 그림. 창이 타오르고, 그 빛이 벽을 훑고 내려와 물 위에 길게 눕는다.
    light = hall.max(axis=2)
    glass = np.clip(light * 1.75, 0.0, 1.0) ** 1.5 * window
    heat = np.clip(1.15 - away / ROSE_RADIUS * 0.55, 0.45, 1.0)
    fire = glass[..., None] * (np.array([1.0, 0.62, 0.22]) * heat[..., None] + np.array([0.0, 0.12, 0.10]) * (heat[..., None] ** 4)) * 0.62
    halo = sum(ndimage.gaussian_filter(glass, s) * k for s, k in ((14, 0.35), (60, 0.45), (170, 0.55)))
    near = np.exp(-away / 330.0)
    wide = np.exp(-away / 900.0)
    stone = np.clip(light * 1.5, 0.0, 1.0) * (1.0 - water)
    beam = np.exp(-((x - ROSE[0]) / (150.0 + 0.10 * np.maximum(y - WATER_Y, 0.0))) ** 2)
    ripple = np.clip(light * 1.9, 0.0, 1.0) ** 1.35 * water
    lit = hall * np.array([0.38, 0.46, 0.42])
    lit = lit + stone[..., None] * (near[..., None] * np.array([1.0, 0.60, 0.28]) * 0.40 + wide[..., None] * np.array([0.13, 0.09, 0.06]))
    lit = lit + ripple[..., None] * (beam[..., None] * np.array([1.0, 0.60, 0.25]) * 0.50 + np.array([0.12, 0.08, 0.05]))
    lit = lit * (1.0 - window[..., None]) + fire
    lit = 1.0 - (1.0 - np.clip(lit, 0.0, 1.0)) * (1.0 - np.clip(halo[..., None] * np.array([0.30, 0.16, 0.05]), 0.0, 1.0))

    for state, picture in {"off": dark, "on": lit}.items():
        Image.fromarray((np.clip(picture, 0.0, 1.0) * 255.0).round().astype(np.uint8)).save(TARGET / f"cathedral_{state}.webp", quality=93, method=6)


if __name__ == "__main__":
    main()
