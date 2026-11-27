"""按定稿 SVG 几何栅格化 App 图标，纯标准库，无第三方依赖。

输出（圆角绿底：角部透明，视觉上是圆角矩形）：
  iOS     1024x1024 AppIcon（直角铺满，系统自动裁圆角，Apple 规范）
  iOS     LaunchImage 三档（圆角图标，替换默认 Flutter logo）
  Android 各密度 legacy 图标（圆角）/ 自适应前景层(透明) / 启动页图标
  预览图  圆角
"""
import math
import os
import struct
import zlib

TEAL = (0x0A, 0xBA, 0xB5)
WHITE = (0xFF, 0xFF, 0xFF)
SS = 3  # 超采样倍数（圆角抗锯齿）
CORNER_RATIO = 0.225  # 圆角半径占边长比例（近似 iOS squircle）

# 中凹方框：M384 384 L640 384 Q608 512 640 640 L384 640 Q416 512 384 384 Z
STROKE_W = 26.0
HALF = STROKE_W / 2.0

# 左右箭头多边形（箭头已收细到 2/3）
ARROW_L = [(250, 475), (340, 475), (340, 459), (376, 512),
           (340, 565), (340, 549), (250, 549)]
ARROW_R = [(774, 475), (684, 475), (684, 459), (648, 512),
           (684, 565), (684, 549), (774, 549)]


def bezier_points(p0, p1, p2, steps=16):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        x = u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0]
        y = u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


def build_box_segments():
    raw = []
    raw.append(((384, 384), (640, 384)))
    curve = bezier_points((640, 384), (608, 512), (640, 640))
    raw += list(zip(curve[:-1], curve[1:]))
    raw.append(((640, 640), (384, 640)))
    curve = bezier_points((384, 640), (416, 512), (384, 384))
    raw += list(zip(curve[:-1], curve[1:]))
    segs = []
    for (x1, y1), (x2, y2) in raw:
        segs.append((
            x1, y1, x2, y2,
            min(x1, x2) - HALF, max(x1, x2) + HALF,
            min(y1, y2) - HALF, max(y1, y2) + HALF,
        ))
    return segs


BOX_SEGS = build_box_segments()


def point_in_poly(px, py, poly):
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > py) != (yj > py)) and \
           (px < (xj - xi) * (py - yi) / (yj - yi) + xi):
            inside = not inside
        j = i
    return inside


def near_polys(px, py):
    return point_in_poly(px, py, ARROW_L) or point_in_poly(px, py, ARROW_R)


def near_box(px, py):
    h2 = HALF * HALF
    for (x1, y1, x2, y2, mnx, mxx, mny, mxy) in BOX_SEGS:
        if px < mnx or px > mxx or py < mny or py > mxy:
            continue
        dx = x2 - x1
        dy = y2 - y1
        if dx == 0 and dy == 0:
            d2 = (px - x1) ** 2 + (py - y1) ** 2
        else:
            t = ((px - x1) * dx + (py - y1) * dy) / (dx * dx + dy * dy)
            t = 0.0 if t < 0 else (1.0 if t > 1 else t)
            cx = x1 + t * dx
            cy = y1 + t * dy
            d2 = (px - cx) ** 2 + (py - cy) ** 2
        if d2 <= h2:
            return True
    return False


BBOX = (250 - HALF, 774 + HALF, 384 - HALF, 640 + HALF)


def in_rounded_rect(x, y, r):
    """点是否落在 1024x1024 圆角矩形内。"""
    cx = r if x < r else (1024 - r if x > 1024 - r else x)
    cy = r if y < r else (1024 - r if y > 1024 - r else y)
    dx = x - cx
    dy = y - cy
    return dx * dx + dy * dy <= r * r


def is_corner_zone(sx0, sy0, r):
    """是否处于需要圆角裁切的角落区域（内矩形之外）。"""
    return (sx0 < r or sx0 > 1024 - r) and (sy0 < r or sy0 > 1024 - r)


def render(size, with_bg, rounded=False):
    """渲染图标。

    with_bg=True  绿底（rounded=True 时四角透明）
    with_bg=False 透明底，仅白色符号（自适应前景层）
    """
    buf = bytearray(size * size * 4)
    scale = 1024.0 / size
    r = 1024 * CORNER_RATIO if rounded else 0
    for py in range(size):
        sy0 = (py + 0.5) * scale
        for px in range(size):
            idx = (py * size + px) * 4
            sx0 = (px + 0.5) * scale

            # 圆角覆盖率：角落区域做超采样，其余为 1
            if rounded and is_corner_zone(sx0, sy0, r):
                rin = 0
                for oy in range(SS):
                    vy = (py + (oy + 0.5) / SS) * scale
                    for ox in range(SS):
                        vx = (px + (ox + 0.5) / SS) * scale
                        if in_rounded_rect(vx, vy, r):
                            rin += 1
                ra = rin / (SS * SS)
            else:
                ra = 1.0

            # 符号覆盖率
            in_bbox = (BBOX[0] <= sx0 <= BBOX[1] and BBOX[2] <= sy0 <= BBOX[3])
            if in_bbox:
                cov = 0
                for oy in range(SS):
                    vy = (py + (oy + 0.5) / SS) * scale
                    for ox in range(SS):
                        vx = (px + (ox + 0.5) / SS) * scale
                        if near_polys(vx, vy) or near_box(vx, vy):
                            cov += 1
                sa = cov / (SS * SS)
            else:
                sa = 0.0

            if with_bg:
                # 绿底与白色符号混合，再乘圆角 alpha
                rr = int(round(255 * sa + TEAL[0] * (1 - sa)))
                gg = int(round(255 * sa + TEAL[1] * (1 - sa)))
                bb = int(round(255 * sa + TEAL[2] * (1 - sa)))
                aa = int(round(255 * ra))
            else:
                # 前景层：仅白色符号，符号外透明
                rr = gg = bb = 255
                aa = int(round(255 * sa))
            buf[idx:idx + 4] = bytes((rr, gg, bb, aa))
    return buf


def png_chunk(typ, data):
    c = struct.pack('>I', len(data)) + typ + data
    c += struct.pack('>I', zlib.crc32(typ + data) & 0xFFFFFFFF)
    return c


def write_png(path, size, rgba):
    raw = bytearray()
    stride = size * 4
    for y in range(size):
        raw.append(0)
        raw += rgba[y * stride:(y + 1) * stride]
    out = b'\x89PNG\r\n\x1a\n'
    out += png_chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
    out += png_chunk(b'IDAT', zlib.compress(bytes(raw), 9))
    out += png_chunk(b'IEND', b'')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(out)
    print('wrote', path, size)


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

    # iOS AppIcon：直角铺满不透明（Apple 要求，系统自动裁 squircle）
    write_png(os.path.join(root, 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-1024.png'),
              1024, render(1024, True, rounded=False))

    # iOS 启动图：圆角图标（替换默认 Flutter logo），三档尺寸
    ls = os.path.join(root, 'ios/Runner/Assets.xcassets/LaunchImage.imageset')
    write_png(os.path.join(ls, 'LaunchImage.png'), 168, render(168, True, rounded=True))
    write_png(os.path.join(ls, 'LaunchImage@2x.png'), 336, render(336, True, rounded=True))
    write_png(os.path.join(ls, 'LaunchImage@3x.png'), 504, render(504, True, rounded=True))

    # Android 自适应图标各密度
    densities = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216,
                 'xxhdpi': 324, 'xxxhdpi': 432}
    for name, size in densities.items():
        d = os.path.join(root, 'android/app/src/main/res/mipmap-' + name)
        # 前景层：透明底白符号
        write_png(os.path.join(d, 'ic_launcher_foreground.png'), size, render(size, False))
        # legacy 图标：圆角绿底
        write_png(os.path.join(d, 'ic_launcher.png'), size, render(size, True, rounded=True))
        # 启动页图标：圆角绿底（与桌面图标一致）
        write_png(os.path.join(d, 'launch_image.png'), size, render(size, True, rounded=True))

    # 预览图：圆角
    write_png(os.path.join(root, 'assets/icons/icon-preview.png'), 512, render(512, True, rounded=True))


if __name__ == '__main__':
    main()
