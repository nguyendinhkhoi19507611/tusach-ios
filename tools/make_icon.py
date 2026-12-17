"""Tạo icon ứng dụng 1024x1024 (PNG, không có kênh alpha theo yêu cầu của App Store).

Chỉ dùng thư viện chuẩn của Python. Chạy:
    python tools/make_icon.py
"""
import math
import struct
import zlib
from pathlib import Path

SIZE = 1024
SS = 2  # khử răng cưa: lấy mẫu 2x2 cho mỗi điểm ảnh
OUT = Path(__file__).resolve().parent.parent / "Ebook/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

TOP = (30, 64, 175)      # xanh dương đậm
BOTTOM = (13, 148, 136)  # xanh ngọc
PAGE = (255, 255, 255)
LINE = (203, 213, 225)
RIBBON = (249, 115, 22)

SPINE_X = 512
PAGE_W = 300


def page_top(dx):
    # Mép trên trang cong nhẹ, cao nhất ở gáy sách.
    t = dx / PAGE_W
    return 300 + 70 * t * t


def page_bottom(dx):
    t = dx / PAGE_W
    return 735 + 45 * t * t


def color_at(x, y):
    dx = abs(x - SPINE_X)
    if 6 <= dx <= PAGE_W:
        top, bottom = page_top(dx), page_bottom(dx)
        if top <= y <= bottom:
            # Dải ruy băng đánh dấu trang bên phải.
            # Đuôi ruy băng hình chữ V.
            if 620 <= x <= 668 and y <= 540 + abs(x - 644):
                return RIBBON
            # Các dòng chữ mô phỏng.
            rel = y - top
            if 60 <= dx <= PAGE_W - 40 and rel > 70 and (bottom - y) > 60:
                if int(rel - 70) % 52 < 12:
                    return LINE
            return PAGE
    # Nền chuyển màu chéo.
    t = (x + y) / (2 * SIZE)
    return tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))


def main():
    rows = []
    for py in range(SIZE):
        row = bytearray([0])  # bộ lọc PNG: None
        for px in range(SIZE):
            r = g = b = 0
            for sy in range(SS):
                for sx in range(SS):
                    c = color_at(px + (sx + 0.5) / SS, py + (sy + 0.5) / SS)
                    r += c[0]; g += c[1]; b += c[2]
            n = SS * SS
            row += bytes((r // n, g // n, b // n))
        rows.append(bytes(row))

    raw = b"".join(rows)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))  # RGB 8-bit, không alpha
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(png)
    print(f"Đã tạo {OUT}")


if __name__ == "__main__":
    main()
