"""assets/prototype의 원본 이미지에서 배경을 지워 assets/sprites에 저장한다.

실행: python tools/cut_sprites.py   (Pillow, numpy, scipy 필요)

자세 시트는 원본과 같은 배치를 유지한다(윗줄과 아랫줄이 겹치는 시트는 아랫줄을 DROP만큼 내린다). 그래서 data/*_sheet.tres에 적는 좌표를
원본 이미지에서 바로 읽을 수 있다. 끝나면 자세별 영역(Rect2)을 출력한다.
그림자는 거꾸로 data/*_sheet.tres의 영역과 발 위치를 읽어 만든다. 배경은 build_gate.py가 만든다.
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "prototype"
TARGET = ROOT / "assets" / "sprites"
# 아랫줄의 무기가 윗줄의 발과 같은 높이까지 올라온 시트에서 아랫줄을 내리는 거리(픽셀).
DROP = 100


def load(name: str) -> np.ndarray:
    return np.asarray(Image.open(SOURCE / name).convert("RGB")).astype(np.float32)


def key_out(image: np.ndarray, near: float, far: float, min_hole: int, min_flat: float, floors: tuple = ()) -> np.ndarray:
    """배경색과의 거리로 투명도를 정한다. 몸 안쪽의 비슷한 색은 작은 조각이면 남긴다.

    floors는 바닥 그림자가 그려진 줄의 범위다. 그 안의 색 없는 회색도 배경으로 본다.
    그림자에 푸른 기가 돌면 세 번째 값으로 회색으로 볼 색의 폭을 넓힌다.
    """
    border = np.concatenate([image[:6].reshape(-1, 3), image[-6:].reshape(-1, 3)])
    background = np.median(border, axis=0)
    distance = np.abs(image - background).max(axis=2)
    for top, bottom, *tint in floors:
        band = image[top:bottom]
        gray = (band.max(axis=2) - band.min(axis=2) < (tint[0] if tint else 15.0)) & (band.mean(axis=2) > 82.0)
        # 돌이나 장화 안의 작은 회색 점은 그림자가 아니다.
        distance[top:bottom][ndimage.binary_opening(gray, iterations=2)] = 0.0
    labels, count = ndimage.label(distance < far)
    sizes = ndimage.sum_labels(np.ones_like(labels), labels, np.arange(count + 1))
    # 진짜 배경은 넓고, 대부분이 배경색과 거의 같다.
    flat = ndimage.mean(distance < near, labels, np.arange(count + 1))
    is_background = (sizes >= min_hole) & (flat > min_flat)
    is_background[0] = False
    outside = is_background[labels]
    alpha = np.where(outside, np.clip((distance - near) / (far - near), 0.0, 1.0), 1.0)
    # 경계에 섞인 배경색을 빼서 밝은 테두리가 남지 않게 한다.
    a = np.maximum(alpha, 0.05)[..., None]
    color = np.clip((image - background * (1.0 - a)) / a, 0, 255)
    return np.dstack([color, alpha * 255.0])


def drop_specks(rgba: np.ndarray, keep: int, reach: int) -> tuple[np.ndarray, list[tuple[int, int, int, int]]]:
    """큰 덩어리와 그 가까이에 떨어진 조각만 남기고, 덩어리별 영역을 돌려준다."""
    solid = rgba[..., 3] > 24
    labels, count = ndimage.label(ndimage.binary_dilation(solid, iterations=reach))
    sizes = ndimage.sum_labels(solid, labels, np.arange(count + 1))
    big = [i for i in range(1, count + 1) if sizes[i] >= keep]
    rgba[..., 3] *= np.isin(labels, big)
    boxes = []
    for i in big:
        ys, xs = np.nonzero((labels == i) & solid)
        boxes.append((int(xs.min()) - 3, int(ys.min()) - 3, int(np.ptp(xs)) + 7, int(np.ptp(ys)) + 7))
    return rgba, boxes


def split_rows(rgba: np.ndarray, reach: int) -> np.ndarray:
    """아랫줄 자세를 DROP만큼 내려, 한 자세의 영역에 다른 자세의 조각이 들어오지 않게 한다."""
    solid = rgba[..., 3] > 0
    labels, count = ndimage.label(ndimage.binary_dilation(solid, iterations=reach))
    centers = ndimage.center_of_mass(solid, labels, np.arange(1, count + 1))
    low = np.array([False] + [y > rgba.shape[0] / 2 for y, _ in centers])[labels]
    result = np.zeros((rgba.shape[0] + DROP, rgba.shape[1], 4), rgba.dtype)
    result[:-DROP] = rgba * ~low[..., None]
    lowered = rgba * low[..., None]
    result[DROP:] = np.where(lowered[..., 3:] > 0, lowered, result[DROP:])
    return result


def save(rgba: np.ndarray, name: str) -> None:
    rgba[rgba[..., 3] <= 0] = 0
    Image.fromarray(rgba.round().astype(np.uint8), "RGBA").save(TARGET / name, optimize=True)


def cut_pose_sheet(folder: str, name: str, min_hole: int, min_flat: float, far=44, floors: tuple = (), retouch=None,
                   overlapping=False) -> None:
    rgba = key_out(load(f"{folder}/{name}-pose-sheet.png"), near=14, far=far, min_hole=min_hole, min_flat=min_flat, floors=floors)
    if retouch:
        rgba = retouch(rgba)
    rgba, boxes = drop_specks(rgba, keep=20000, reach=2)
    if overlapping:
        rgba, boxes = drop_specks(split_rows(rgba, reach=2), keep=20000, reach=2)
    save(rgba, f"{name}.png")
    # 위 줄 왼쪽부터: 대기, 준비, 정지, 베기, 튕김, 무릎
    boxes.sort(key=lambda b: (b[1] + b[3] / 2 > rgba.shape[0] / 2, b[0] + b[2] / 2))
    print(name)
    for box in boxes:
        print("  Rect2(%d, %d, %d, %d)" % box)


def turn_wraith_sword(rgba: np.ndarray) -> np.ndarray:
    """망령의 베기 자세에서 칼을 손을 축으로 돌린다.

    원화의 칼은 몸 바깥으로 뻗어 있어, 칼날을 접점에 맞추면 몸이 화면 밖으로 밀려난다.
    """
    outline = [(390, 984), (410, 977), (440, 981), (452, 978), (460, 971), (470, 966), (482, 973), (497, 977), (530, 974),
               (560, 984), (558, 998), (530, 1000), (515, 1001), (530, 1030), (640, 1200), (640, 1264), (610, 1264),
               (478, 1048), (462, 1020), (458, 1003), (420, 1003), (390, 998)]
    pivot, turn = np.array([975.0, 475.0]), np.radians(60.0)
    mask = Image.new("L", (rgba.shape[1], rgba.shape[0]))
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    inside = np.asarray(mask) > 0
    sword = rgba * inside[..., None]
    sword[..., :3] *= sword[..., 3:] / 255.0
    # 결과의 (행, 열)에서 원본의 (행, 열)을 찾는 회전이다.
    back = np.array([[np.cos(turn), -np.sin(turn)], [np.sin(turn), np.cos(turn)]])
    turned = np.dstack([ndimage.affine_transform(sword[..., i], back, pivot - back @ pivot, order=1) for i in range(4)])
    base = rgba.copy()
    base[inside] = 0
    over = turned[..., 3:] / 255.0
    under = base[..., 3:] / 255.0 * (1.0 - over)
    total = over + under
    color = (turned[..., :3] + base[..., :3] * under) / np.maximum(total, 1e-4)
    return np.dstack([color, total * 255.0])


def fade_lamia_flame(rgba: np.ndarray) -> np.ndarray:
    """베기 자세의 불꽃 끝을 흐려, 옆 칸의 튕김 자세에서 뻗어 나온 칼끝과 영역이 겹치지 않게 한다."""
    rgba[676:1060, 585:640, 3] *= np.clip((611.0 - np.arange(585, 640)) / 26.0, 0.0, 1.0)
    return rgba


def wipe(rgba: np.ndarray, *areas: list[tuple[int, int]]) -> np.ndarray:
    """막는 자세에 함께 그려진 불꽃을 지운다. 불꽃은 게임이 접점에 직접 그린다."""
    mask = Image.new("L", (rgba.shape[1], rgba.shape[0]))
    for area in areas:
        ImageDraw.Draw(mask).polygon(area, fill=255)
    rgba[np.asarray(mask) > 0, 3] = 0
    return rgba


def wipe_crimson_sparks(rgba: np.ndarray) -> np.ndarray:
    return wipe(rgba, [
        (1505, 20), (1570, 30), (1572, 50), (1584, 76), (1598, 97), (1616, 120), (1633, 143), (1650, 168), (1666, 188), (1680, 208),
        (1690, 226), (1676, 243), (1668, 246), (1650, 240), (1636, 228), (1612, 216), (1592, 212), (1588, 190), (1580, 168),
        (1560, 152), (1556, 140), (1556, 120), (1505, 112),
    ], [
        (1575, 20), (1575, 34), (1590, 48), (1614, 80), (1637, 108), (1655, 135), (1675, 160), (1693, 183), (1707, 205), (1725, 212),
        (1738, 204), (1750, 207), (1800, 207), (1800, 20),
    ])


def wipe_rogue_sparks(rgba: np.ndarray) -> np.ndarray:
    return wipe(rgba, [
        (1240, 0), (1545, 0), (1545, 46), (1536, 50), (1520, 60), (1504, 76), (1494, 95), (1482, 112), (1469, 128), (1460, 138),
        (1452, 142), (1450, 150), (1438, 153), (1431, 165), (1430, 185), (1416, 203), (1416, 215), (1385, 225), (1355, 228),
        (1335, 240), (1312, 262), (1285, 290), (1240, 290),
    ], [
        (1556, 78), (1548, 90), (1538, 108), (1533, 130), (1518, 148), (1500, 160), (1483, 148), (1481, 140), (1491, 127), (1503, 110),
        (1519, 90), (1545, 55),
    ], [
        (1582, 50), (1592, 52), (1603, 68), (1617, 87), (1629, 106), (1642, 122), (1656, 138), (1662, 150), (1650, 165), (1613, 150),
        (1612, 120), (1604, 95), (1590, 75),
    ], [
        (1585, 0), (1900, 0), (1900, 290), (1730, 290), (1730, 198), (1716, 182), (1715, 168), (1708, 153), (1698, 146), (1688, 139),
        (1674, 128), (1661, 112), (1648, 94), (1635, 78), (1621, 62), (1607, 50), (1590, 41),
    ])


def wipe_warden_sparks(rgba: np.ndarray) -> np.ndarray:
    # 상자에서 방패와 팔을 뺀 나머지. 방패의 왼쪽 위를 돌아 바깥을 모두 지운다.
    return wipe(rgba, [
        (1190, 20), (1480, 20), (1480, 205), (1452, 215), (1461, 175), (1453, 150), (1434, 137), (1410, 140), (1386, 152),
        (1366, 169), (1347, 190), (1332, 213), (1323, 239), (1320, 262), (1322, 284), (1333, 300), (1350, 306), (1372, 300),
        (1400, 285), (1410, 287), (1424, 293), (1445, 294), (1470, 312), (1470, 380), (1190, 380),
    ])


def wipe_valkyrie_sparks(rgba: np.ndarray) -> np.ndarray:
    return wipe(rgba, [
        (1510, 0), (1768, 0), (1768, 11), (1754, 21), (1739, 37), (1730, 55), (1719, 75), (1707, 98), (1697, 118), (1685, 135),
        (1672, 155), (1660, 175), (1649, 194), (1637, 206), (1633, 225), (1627, 234), (1614, 222), (1601, 213), (1590, 212),
        (1565, 208), (1575, 175), (1577, 140), (1565, 138), (1510, 140),
    ], [
        (1774, 0), (1774, 30), (1767, 57), (1755, 80), (1747, 97), (1736, 112), (1725, 132), (1713, 152), (1703, 167), (1695, 184),
        (1685, 200), (1675, 217), (1671, 236), (1664, 244), (1674, 254), (1688, 266), (1692, 276), (1700, 430), (1840, 430), (1840, 0),
    ])


def fill_warden_fur(rgba: np.ndarray) -> np.ndarray:
    """어깨의 흰 털은 배경과 색이 같아 구멍이 난다. 털 안쪽은 원화를 그대로 쓴다."""
    mask = Image.new("L", (rgba.shape[1], rgba.shape[0]))
    for area in [
        [(255, 207), (268, 193), (285, 183), (298, 176), (316, 178), (332, 195), (332, 235), (290, 232), (258, 218)],
        [(362, 180), (385, 180), (410, 186), (425, 198), (435, 212), (438, 232), (430, 236), (395, 238), (362, 225)],
        [(232, 876), (240, 862), (250, 850), (265, 843), (285, 838), (292, 850), (280, 865), (275, 885), (250, 886), (236, 884)],
        [(982, 835), (1000, 836), (1012, 840), (1022, 850), (1028, 859), (1015, 857), (1000, 849), (986, 843)],
        [(1513, 901), (1530, 898), (1550, 896), (1575, 898), (1595, 906), (1610, 919), (1622, 931), (1629, 948), (1627, 965),
         (1610, 977), (1585, 972), (1580, 950), (1572, 935), (1555, 918), (1540, 915), (1518, 920)],
    ]:
        ImageDraw.Draw(mask).polygon(area, fill=255)
    fur = np.dstack([load("characters/warden-pose-sheet.png"), np.full(rgba.shape[:2], 255.0, np.float32)])
    return np.where(np.asarray(mask)[..., None] > 0, fur, rgba)


def spread_warden(rgba: np.ndarray) -> np.ndarray:
    """찌르기 자세의 창끝이 옆 자세의 망토 위로 뻗어 있어, 아랫줄의 나머지 두 자세를 오른쪽으로 옮긴다."""
    labels, _ = ndimage.label(ndimage.binary_dilation(rgba[..., 3] > 24, iterations=2))
    result = np.pad(rgba, ((0, 0), (0, 240), (0, 0)))
    for (x, y), shift in {(1000, 950): 130, (1530, 1000): 240}.items():
        part = rgba * (labels == labels[y, x])[..., None]
        result[:, :rgba.shape[1]] *= (labels != labels[y, x])[..., None]
        moved = result[:, shift:shift + rgba.shape[1]]
        moved[part[..., 3] > 0] = part[part[..., 3] > 0]
    return result


def cut_sword() -> None:
    """왕의 검 여섯 단계. 손잡이 끝을 맞춰 같은 너비의 칸에 나란히 놓는다. 칸과 칼끝의 높이는 ui/king_sword.gd가 쓴다."""
    rgba = key_out(load("knight/knight-sword-stages.png"), near=20, far=44, min_hole=40, min_flat=0.5)
    cells = [rgba[56:1228, center - 136:center + 136] for center in (192, 501, 805, 1113, 1408, 1712)]
    save(np.hstack(cells), "sword.png")


def cut_ui() -> None:
    """남색 바탕의 UI 부품. 틀과 바탕의 색이 비슷하므로 바깥 윤곽을 찾아 속을 채운다."""
    image = load("ui/ui-parts.png")
    rgba = key_out(image, near=7, far=20, min_hole=400, min_flat=0.4)
    for name, (x, y, w, h) in {
            "gauge": (66, 266, 726, 144), "ring": (480, 448, 324, 324), "heart": (296, 888, 180, 180),
            "button": (886, 474, 566, 248)}.items():
        solid = np.pad(rgba[y:y + h, x:x + w, 3] > 60, 8)
        shape = ndimage.binary_closing(solid, iterations=6)
        shape = ndimage.binary_opening(ndimage.binary_fill_holes(shape), iterations=2)[8:-8, 8:-8]
        alpha = ndimage.gaussian_filter(shape.astype(np.float32), 0.8)
        part = np.dstack([image[y:y + h, x:x + w], alpha * 255.0])
        if name == "ring":
            yy, xx = np.mgrid[:h, :w]
            part[..., 3] *= np.clip(np.hypot(xx - 161.0, yy - 161.0) - 112.0, 0.0, 1.0)
        if name == "heart":
            part[..., :3] = teal_to_red(part[..., :3])
        if name == "button":
            # 늘려 쓰는 틀이라 모서리 두께를 버튼 크기에 맞춘다.
            part = np.asarray(Image.fromarray(part.round().astype(np.uint8), "RGBA").resize((w * 7 // 10, h * 7 // 10), Image.LANCZOS)).astype(np.float32)
        save(part, f"ui_{name}.png")


def teal_to_red(color: np.ndarray) -> np.ndarray:
    """하트로 쓸 보석을 피격 색인 붉은색으로 바꾼다. 청록은 환영 공격의 색이다."""
    r, g, b = color[..., 0], color[..., 1], color[..., 2]
    teal = np.clip((np.minimum(g, b) - r - 15.0) / 40.0, 0.0, 1.0)[..., None]
    red = np.dstack([np.minimum(g * 1.45, 255.0), g * 0.24, g * 0.26])
    return color * (1.0 - teal) + red * teal


def bake_shadow(name: str) -> None:
    """자세마다 바닥에 드리울 그림자를 만든다. 칸의 배치는 PoseSheet의 SHADOW_* 상수와 같아야 한다.

    빨강은 몸 전체의 그림자(발에서 멀수록 흐리다), 초록은 발바닥이 바닥에 닿은 곳의 짙은 그늘이다.
    """
    sheet = (ROOT / "data" / f"{name}_sheet.tres").read_text(encoding="utf-8")
    regions = [[float(n) for n in r.split(",")] for r in re.findall(r"Rect2\(([^)]*)\)", sheet)]
    feet = np.array([float(n) for n in re.search(r"feet = PackedVector2Array\(([^)]*)\)", sheet)[1].split(",")]).reshape(-1, 2)
    alpha = np.asarray(Image.open(TARGET / f"{name}.png"))[..., 3].astype(np.float32) / 255.0
    cell_w, cell_h, foot_x, foot_y = 880, 800, 440, 700
    atlas = np.zeros((cell_h * 2 // 4, cell_w * 3 // 4, 3), np.float32)
    for i, ((x, y, w, h), (fx, fy)) in enumerate(zip(regions, feet)):
        cell = np.zeros((cell_h, cell_w), np.float32)
        left, top = int(x - fx + foot_x), int(y - fy + foot_y)
        part = alpha[int(y):int(y + h), int(x):int(x + w)][:cell_h - top, :cell_w - left]
        cell[top:top + part.shape[0], left:left + part.shape[1]] = part
        small = cell.reshape(cell_h // 4, 4, cell_w // 4, 4).mean(axis=(1, 3))
        above = np.clip((foot_y / 4 - np.arange(cell_h // 4)) / (foot_y / 4), 0.0, 1.0)[:, None]
        sharp, middle, soft = (ndimage.gaussian_filter(small, sigma) for sigma in (1.0, 3.5, 8.0))
        cast = np.where(above < 0.4, sharp + (middle - sharp) * above / 0.4, middle + (soft - middle) * (above - 0.4) / 0.6)
        # 발보다 아래로 내려온 칼끝은 뒤집으면 발 위에 그려지므로 뺀다.
        cast *= np.arange(cell_h // 4)[:, None] <= foot_y / 4 + 6

        contact = np.zeros_like(small)
        rows, columns = np.mgrid[:cell_h // 4, :cell_w // 4]
        solid = cell > 0.5
        lowest = np.where(solid.any(axis=0), cell_h - 1 - np.argmax(solid[::-1], axis=0), 0)
        # 망령의 옷자락처럼 가닥가닥 닿은 곳은 하나로 잇는다.
        touching = np.pad(np.abs(lowest - foot_y) < 42, 16)
        soles, count = ndimage.label(ndimage.binary_closing(touching, iterations=12)[16:-16])
        for sole in range(1, count + 1):
            xs = np.nonzero(soles == sole)[0]
            if len(xs) < 10:
                continue
            wide = len(xs) * 0.42 + 14.0
            at_x, at_y = xs.mean() / 4, np.percentile(lowest[xs][touching[16:-16][xs]], 70) / 4
            contact = np.maximum(contact, np.exp(-(((columns - at_x) * 4 / wide) ** 2 + ((rows - at_y) * 4 / 17.0) ** 2)))
        oy, ox = i // 3 * cell_h // 4, i % 3 * cell_w // 4
        atlas[oy:oy + cell_h // 4, ox:ox + cell_w // 4, 0] = cast
        atlas[oy:oy + cell_h // 4, ox:ox + cell_w // 4, 1] = contact
    Image.fromarray((np.clip(atlas, 0, 1) * 255).round().astype(np.uint8)).save(TARGET / f"{name}_shadow.png", optimize=True)


def main() -> None:
    TARGET.mkdir(parents=True, exist_ok=True)
    # 해골에는 배경과 비슷한 회색이 없어 뼈 사이의 아주 좁은 틈까지 지워도 안전하다.
    cut_pose_sheet("knight", "knight", min_hole=40, min_flat=0.5)
    cut_pose_sheet("characters", "crimson", min_hole=40, min_flat=0.5, floors=((640, 690), (1190, 1230)), retouch=wipe_crimson_sparks)
    cut_pose_sheet("characters", "rogue", min_hole=40, min_flat=0.5, floors=((640, 690), (1190, 1260)), retouch=wipe_rogue_sparks)
    # 은빛 갑옷과 털은 배경과 색이 비슷하다. 넓고 고른 곳만 배경으로 본다.
    cut_pose_sheet("characters", "warden", min_hole=120, min_flat=0.75, far=30, floors=((655, 700), (1205, 1240)),
                   retouch=lambda rgba: spread_warden(fill_warden_fur(wipe_warden_sparks(rgba))))
    cut_pose_sheet("characters", "valkyrie", min_hole=40, min_flat=0.5, floors=((625, 660), (1195, 1240)), retouch=wipe_valkyrie_sparks)
    cut_pose_sheet("chapter1/monsters", "skeleton", min_hole=4, min_flat=0.0)
    cut_pose_sheet("chapter1/monsters", "goblin", min_hole=14, min_flat=0.25)
    cut_pose_sheet("chapter1/monsters", "wraith", min_hole=4, min_flat=0.0, far=34, retouch=turn_wraith_sword, overlapping=True)
    cut_pose_sheet("chapter1/monsters", "ogre", min_hole=14, min_flat=0.3, floors=((590, 690), (1170, 1280)), overlapping=True)
    cut_pose_sheet("chapter2/monsters", "orc", min_hole=14, min_flat=0.25, overlapping=True)
    cut_pose_sheet("chapter2/monsters", "lizardman", min_hole=14, min_flat=0.25, floors=((590, 645, 36), (1205, 1270, 36)),
                   overlapping=True)
    # 갈기의 회색이 배경과 비슷하므로 거의 배경색인 곳만 지운다.
    cut_pose_sheet("chapter2/monsters", "werewolf", min_hole=14, min_flat=0.5, floors=((585, 670), (1180, 1280, 30)),
                   overlapping=True)
    cut_pose_sheet("chapter2/monsters", "lamia", min_hole=14, min_flat=0.25, floors=((625, 670, 36), (1185, 1240, 36)))
    cut_pose_sheet("chapter2/monsters", "lamia_enraged", min_hole=8, min_flat=0.1, floors=((622, 662, 36), (1205, 1262, 36)),
                   retouch=fade_lamia_flame)
    cut_sword()
    cut_ui()
    for name in ["skeleton", "goblin", "wraith", "ogre", "orc", "lizardman", "werewolf", "lamia", "lamia_enraged"]:
        bake_shadow(name)


if __name__ == "__main__":
    main()
