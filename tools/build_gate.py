"""assets/prototype/chapter1/background의 성문 원화로 게임 시점에 맞는 배경을 만들어 assets/sprites에 저장한다.

실행: python tools/build_gate.py   (Pillow, numpy, scipy 필요)

원화는 땅바닥 높이에서 올려다본 그림이라 돌길이 화면 맨 아래에만 있다. 게임은 적의 발이 기사의
머리보다 위에 보이는 높은 시점이므로, 성문을 적의 뒤쪽으로 물리고 그 앞에 같은 시점의 돌바닥을
새로 깐다. 원화의 돌무더기는 비율을 지킨 채 성벽 밑에 다시 놓는다.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.interpolate import PchipInterpolator

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "prototype" / "chapter1" / "background"
TARGET = ROOT / "assets" / "sprites"
WIDTH, HEIGHT = 1152, 2048

## 바닥의 소실선과 성벽이 바닥에 닿는 줄. 적의 발은 1310줄 근처에 놓인다.
HORIZON = 700.0
WALL_BASE = 1000
## 성문을 줄이는 비율. 멀리 있어 보이게 한다.
GATE_SCALE = 0.86
FEET_ROW = 1310.0
## 적의 발밑에서 돌 한 장의 폭(픽셀)과 화각.
STONE_PX = 96.0
FOCAL = 1500.0
LUMA = np.array([0.3, 0.4, 0.3])

## 원화에서 돌무더기의 윤곽.
RUBBLE = [
    [(0, 1300), (60, 1300), (150, 1335), (205, 1400), (235, 1490), (285, 1545), (345, 1565), (362, 1585), (300, 1640),
     (375, 1665), (400, 1715), (445, 1795), (432, 1822), (360, 1845), (300, 1855), (225, 1885), (185, 1902), (0, 1902)],
    [(1152, 1225), (1105, 1240), (1050, 1335), (950, 1435), (890, 1495), (830, 1560), (870, 1600), (800, 1650),
     (705, 1690), (690, 1730), (745, 1745), (700, 1795), (620, 1840), (690, 1862), (850, 1862), (862, 1905), (900, 1930),
     (1080, 1930), (1152, 1900)],
]


def load(name: str) -> np.ndarray:
    return np.asarray(Image.open(SOURCE / name).convert("RGB")).astype(np.float32) / 255.0


def smoothstep(low: float, high: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def sample(image: np.ndarray, rows: np.ndarray, columns: np.ndarray) -> np.ndarray:
    grid = np.broadcast_arrays(rows, columns)
    planes = image[..., None] if image.ndim == 2 else image
    out = np.dstack([ndimage.map_coordinates(planes[..., i], grid, order=1, mode="mirror") for i in range(planes.shape[2])])
    return out[..., 0] if image.ndim == 2 else out


def wall(image: np.ndarray) -> np.ndarray:
    """성문. 위쪽은 비율대로 줄이고, 세로로 긴 기둥만 더 짧게 한다. 좁아진 양옆은 하늘과 성벽을 늘려 채운다."""
    portcullis = 860 * GATE_SCALE
    rows = PchipInterpolator([0, portcullis * 0.5, portcullis, WALL_BASE, HEIGHT], [0, 430, 860, 1310, 2900])(np.arange(HEIGHT))
    half = WIDTH / 2
    across = np.array([0.0, 200.0, 400.0])
    columns = PchipInterpolator(np.append(across * GATE_SCALE, half), np.append(across, half - 1))(np.abs(np.arange(WIDTH) - half))
    columns = half + np.sign(np.arange(WIDTH) - half) * columns
    return sample(image, rows[:, None], columns[None, :])


def rubble_masks() -> list[np.ndarray]:
    masks = []
    for outline in RUBBLE:
        mask = Image.new("L", (WIDTH, HEIGHT))
        ImageDraw.Draw(mask).polygon(outline, fill=255)
        inner = ndimage.binary_erosion(np.asarray(mask) > 0, iterations=5, border_value=1)
        masks.append(ndimage.gaussian_filter(inner.astype(np.float32), 4.0))
    return masks


def lay(base: np.ndarray, image: np.ndarray, mask: np.ndarray, scale: float, source: tuple, target: tuple, flip=False,
        gain=1.0) -> np.ndarray:
    """원화의 일부를 비율대로 옮겨 놓는다. source의 점이 target에 온다. 좌표는 (x, y)이다."""
    rows = (np.arange(HEIGHT) - target[1]) / scale + source[1]
    columns = (np.arange(WIDTH) - target[0]) / scale * (-1.0 if flip else 1.0) + source[0]
    inside = ((rows >= 0) & (rows < HEIGHT))[:, None] * ((columns >= 0) & (columns < WIDTH))[None, :]
    alpha = (sample(mask, rows[:, None], columns[None, :]) * inside)[..., None]
    return base * (1.0 - alpha) + sample(image, rows[:, None], columns[None, :]) * gain * alpha


def noise(shape: tuple, sigma: tuple, seed: int) -> np.ndarray:
    field = ndimage.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), sigma, mode="wrap")
    return (field / field.std()).astype(np.float32)


def floor_light() -> np.ndarray:
    """게임 시점의 돌바닥. 0(틈)에서 1(달빛을 받은 돌)까지의 밝기."""
    zoom = 2
    y, x = np.mgrid[WALL_BASE - 60:HEIGHT:1 / zoom, 0:WIDTH:1 / zoom].astype(np.float32)
    below = y - HORIZON
    camera = (FEET_ROW - HORIZON) / STONE_PX
    depth = FOCAL * camera / below
    u = (x - WIDTH / 2) * depth / FOCAL
    v = depth
    # 줄이 자로 그은 듯 곧지 않게 흔든다.
    wobble = [noise((256, 256), (9, 9), seed) for seed in (1, 2)]
    at = [(v * 14.0) % 255, (u * 14.0) % 255]
    u = u + 0.13 * ndimage.map_coordinates(wobble[0], at, order=1, mode="wrap")
    v = v + 0.13 * ndimage.map_coordinates(wobble[1], at, order=1, mode="wrap")

    # 어긋나게 쌓은 돌. 가장 가까운 두 돌과의 거리 차이가 틈이 된다.
    row = np.floor(v)
    first = np.full(u.shape, 9.0, np.float32)
    second = np.full(u.shape, 9.0, np.float32)
    owner = np.zeros(u.shape, np.int32)
    table = np.random.default_rng(7).random((64, 64, 3)).astype(np.float32)
    for dv in (-1, 0, 1):
        r = row + dv
        shift = (r % 2) * 0.5
        column = np.floor(u / 1.35 - shift)
        for du in (-1, 0, 1):
            c = column + du
            key = (r.astype(np.int32) % 64, c.astype(np.int32) % 64)
            cu = (c + shift + 0.5 + (table[key][..., 0] - 0.5) * 0.45) * 1.35
            cv = r + 0.5 + (table[key][..., 1] - 0.5) * 0.4
            distance = np.maximum(np.abs(u - cu) / 1.35, np.abs(v - cv)) * 0.75 + np.hypot((u - cu) / 1.35, v - cv) * 0.25
            closer = distance < first
            second = np.where(closer, first, np.minimum(second, distance))
            owner = np.where(closer, key[0] * 64 + key[1], owner)
            first = np.where(closer, distance, first)
    edge = second - first
    tone = table.reshape(-1, 3)[owner][..., 2]
    grain = ndimage.map_coordinates(noise((512, 512), (1.2, 2.6), 3), [(v * 70.0) % 511, (u * 70.0) % 511], order=1, mode="wrap")
    broad = ndimage.map_coordinates(noise((512, 512), (7, 11), 4), [(v * 50.0) % 511, (u * 50.0) % 511], order=1, mode="wrap")
    stroke = np.repeat(np.repeat(noise((y.shape[0] // 2, y.shape[1] // 2), (0.9, 7.0), 5), 2, 0), 2, 1)

    chipped = edge + 0.035 * grain + 0.03 * broad
    top = smoothstep(0.03, 0.10, chipped)
    stone = 0.34 + 0.34 * tone + 0.09 * broad + 0.06 * grain + 0.06 * stroke
    # 달빛은 성문 쪽에서 온다. 돌의 먼 쪽 모서리가 빛나고 가까운 쪽은 그늘진다.
    slope = np.gradient(ndimage.gaussian_filter(top, 1.2), axis=0)
    size = np.clip(below / 600.0, 0.3, 2.0)
    light = top * stone + np.clip(slope * size, 0.0, 0.2) * 1.9 * (0.5 + 0.8 * tone) - np.clip(-slope * size, 0.0, 0.2) * 0.7
    # 금이 간 돌
    crack = np.abs(ndimage.map_coordinates(noise((512, 512), (10, 14), 6), [(v * 40.0) % 511, (u * 40.0) % 511], order=1, mode="wrap"))
    light *= 1.0 - 0.6 * smoothstep(0.05, 0.015, crack) * (tone > 0.55)
    light = np.clip(light, 0.02, 1.0)
    h, w = light.shape[0] // zoom, light.shape[1] // zoom
    small = light[:h * zoom, :w * zoom].reshape(h, zoom, w, zoom).mean(axis=(1, 3))
    full = np.zeros((HEIGHT, WIDTH), np.float32)
    full[HEIGHT - h:] = small
    return full


def compose(image: np.ndarray, floor: np.ndarray, dark: bool) -> np.ndarray:
    """원화를 밝혀 새로 배치한다. 다시 어둡게 만드는 일은 게임의 조명이 맡는다."""
    y = np.arange(HEIGHT, dtype=np.float32)[:, None]
    x = np.arange(WIDTH, dtype=np.float32)[None, :]
    if dark:
        image = image * 5.5
        # 주황 불빛을 받았을 때 파랗게 뜨지 않도록 돌의 색을 뺀다.
        image = image + ((image @ LUMA)[..., None] - image) * 0.5
    limit = 0.8 if dark else 1.6
    image = limit * (1.0 - np.exp(-image / limit))

    result = wall(image)
    # 가운데가 밝고 양옆과 앞쪽이 어두워 시선이 적에게 모인다.
    pool = np.exp(-((x - WIDTH / 2) / 470.0) ** 2) * (0.35 + 0.65 * smoothstep(960.0, 1180.0, y)) * (1.0 - 0.6 * smoothstep(1420.0, 1980.0, y))
    tint = np.array([0.38, 0.45, 0.55]) if dark else np.array([0.095, 0.12, 0.155])
    ground = (floor * (0.12 + 0.88 * pool))[..., None] * tint
    if not dark:
        # 켜진 봉화의 불빛이 성문 앞에 내려앉는다.
        ground += (floor * np.exp(-((x - WIDTH / 2) / 420.0) ** 2) * smoothstep(1500.0, 1050.0, y))[..., None] * np.array([0.15, 0.085, 0.04])
    doorway = smoothstep(235.0, 205.0, np.abs(x - WIDTH / 2))
    start = WALL_BASE - 45.0 * doorway
    result = result * (1.0 - smoothstep(-160.0, 0.0, y - start) * 0.55)[..., None]
    cover = smoothstep(-4.0, 5.0, y - start)
    settle = smoothstep(-5.0, 70.0, y - start)
    result = result * (1.0 - cover[..., None]) + ground * (0.25 + 0.75 * settle)[..., None] * cover[..., None]

    left, right = rubble_masks()
    # 돌무더기가 바닥에 드리운 그늘
    for mask, source, target in ((left, (0, 1690), (-10, 1005)), (right, (WIDTH, 1690), (WIDTH + 10, 1005))):
        shade = lay(np.zeros((HEIGHT, WIDTH, 1), np.float32), np.ones((HEIGHT, WIDTH, 1), np.float32), mask, 0.92, source, (target[0], target[1] + 26))
        result *= 1.0 - 0.75 * ndimage.gaussian_filter(shade, (14, 14, 0)) * (y > WALL_BASE - 40)[..., None]
        result = lay(result, image, mask, 0.92, source, target, gain=0.62)
    # 화면 앞쪽 가장자리의 큰 돌
    result = lay(result, image, right, 1.5, (WIDTH, 1900), (WIDTH + 260, 1850), gain=0.3)
    result = lay(result, image, left, 1.6, (0, 1900), (-150, 1830), gain=0.3)
    return np.clip(result, 0.0, 1.0)


def main() -> None:
    floor = floor_light()
    for state in ["off", "on"]:
        gate = compose(load(f"gate-beacon-{state}.png"), floor, dark=state == "off")
        Image.fromarray((gate * 255.0).round().astype(np.uint8)).save(TARGET / f"gate_{state}.webp", quality=93, method=6)


if __name__ == "__main__":
    main()
