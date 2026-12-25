"""assets/prototype/chapter2/background의 숲 원화로 게임 배경 두 장을 만들어 assets/sprites에 저장한다.

실행: python tools/build_forest.py   (Pillow, numpy, scipy 필요)

원화는 바닥이 화면 높이 62%에서 시작해, 65%에 놓이는 적의 발이 지평선에 붙는다. 하늘을 줄이고 바닥을
늘려 폐허를 적의 뒤쪽으로 물린다. 봉화가 켜진 원화는 없으므로 챕터 1의 불꽃을 폐허 위에 옮겨 놓고
그 불빛을 그린다.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.interpolate import PchipInterpolator

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "prototype"
TARGET = ROOT / "assets" / "sprites"
WIDTH, HEIGHT = 1152, 2048
LUMA = np.array([0.3, 0.4, 0.3])

## 원화의 줄이 놓일 줄. 폐허(970~1270)는 비율을 거의 지킨다.
ROWS_FROM = [0, 500, 970, 1270, 1560, 2048]
ROWS_TO = [0, 350, 715, 1000, 1360, 2048]
## 챕터 1 원화에서 불꽃이 화로에 닿는 점과, 숲에서 그 점이 놓일 자리(폐허의 아치 위).
FLAME_FROM = (578, 158)
FLAME_TO = (577, 806)
FLAME_SCALE = 0.95


def load(name: str) -> np.ndarray:
    return np.asarray(Image.open(SOURCE / name).convert("RGB")).astype(np.float32) / 255.0


def smoothstep(low: float, high: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def sample(image: np.ndarray, rows: np.ndarray, columns: np.ndarray) -> np.ndarray:
    grid = np.broadcast_arrays(rows[:, None], columns[None, :])
    return np.dstack([ndimage.map_coordinates(image[..., i], grid, order=1, mode="nearest") for i in range(3)])


def flame() -> np.ndarray:
    """켜진 원화에서 꺼진 원화를 빼 불꽃과 불티만 남긴다. 화로와 하늘은 빠진다."""
    glow = np.clip(load("chapter1/background/gate-beacon-on.png") - load("chapter1/background/gate-beacon-off.png"), 0.0, 1.0)
    rows = (np.arange(HEIGHT) - FLAME_TO[1]) / FLAME_SCALE + FLAME_FROM[1]
    columns = (np.arange(WIDTH) - FLAME_TO[0]) / FLAME_SCALE + FLAME_FROM[0]
    moved = sample(glow, rows, columns)
    x = np.abs(columns - FLAME_FROM[0])
    inside = smoothstep(150.0, 95.0, x)[None, :] * smoothstep(FLAME_FROM[1] + 6.0, FLAME_FROM[1] - 22.0, rows)[:, None]
    inside *= smoothstep(0.0, 26.0, rows)[:, None]
    # 하늘에 번진 옅은 빛은 덜고 또렷한 불꽃만 남긴다.
    return moved * inside[..., None] * smoothstep(0.06, 0.3, moved.max(axis=2))[..., None]


def main() -> None:
    forest = sample(load("chapter2/background/forest-beacon-off.png"), PchipInterpolator(ROWS_TO, ROWS_FROM)(np.arange(HEIGHT)), np.arange(WIDTH))
    y = np.arange(HEIGHT, dtype=np.float32)[:, None]
    x = np.arange(WIDTH, dtype=np.float32)[None, :]
    ground = smoothstep(930.0, 1120.0, y)

    # 꺼진 그림. 성문 배경과 밝기를 맞춘다. 다시 어둡게 만드는 일은 게임의 조명이 맡는다.
    dark = forest * (4.2 * (1.0 - ground) + 0.62 * ground)[..., None]
    dark = dark + ((dark @ LUMA)[..., None] - dark) * 0.4
    dark = 0.6 * (1.0 - np.exp(-dark / 0.6))
    pool = np.exp(-((x - WIDTH / 2) / 520.0) ** 2) * (1.0 - 0.5 * smoothstep(1450.0, 1980.0, y))
    dark *= (1.0 - ground * (1.0 - (0.25 + 0.75 * pool)))[..., None]

    # 켜진 그림. 폐허에서 퍼지는 불빛이 나무껍질과 바닥을 물들인다.
    away = np.hypot((x - FLAME_TO[0]) / 1.0, (y - FLAME_TO[1] + 50.0) / 0.9)
    near = np.exp(-away / 210.0)
    wide = np.exp(-away / 520.0)
    base = forest * (0.62 * (1.0 - ground) + 0.10 * ground)[..., None]
    paint = np.clip((forest @ LUMA) * (1.9 * (1.0 - ground) + 0.62 * ground), 0.0, 1.0)
    fire = flame()
    lit = base + paint[..., None] * (near[..., None] * np.array([1.0, 0.50, 0.17]) * 0.8 + wide[..., None] * np.array([0.30, 0.15, 0.06]))
    lit = lit + near[..., None] ** 2 * np.array([0.10, 0.04, 0.01])
    lit = 1.0 - (1.0 - np.clip(lit, 0.0, 1.0)) * (1.0 - fire)

    for state, picture in {"off": dark, "on": lit}.items():
        Image.fromarray((np.clip(picture, 0.0, 1.0) * 255.0).round().astype(np.uint8)).save(TARGET / f"forest_{state}.webp", quality=93, method=6)


if __name__ == "__main__":
    main()
