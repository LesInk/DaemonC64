"""Generate deliberately simple, deterministic C64 HUD and sprite assets."""
from pathlib import Path


def generate(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    pixels = [[0] * 320 for _ in range(40)]

    def box(x, y, w, h, fill=False):
        for yy in range(y, min(y + h, 40)):
            for xx in range(x, min(x + w, 320)):
                if fill or yy in (y, y + h - 1) or xx in (x, x + w - 1):
                    pixels[yy][xx] = 1

    # Reservoir outlines, six powers, and six status markers.
    for cx in (24, 240):
        for y in range(6, 39):
            for x in range(cx - 16, cx + 17):
                d = (x - cx) ** 2 + (y - 22) ** 2
                if 13 ** 2 <= d <= 16 ** 2 or (d < 13 ** 2 and y > 19):
                    pixels[y][x] = 1
    digits = ("111/001/111/100/111", "111/001/111/001/111",
              "101/101/111/001/001", "111/100/111/001/111",
              "111/100/111/101/111", "111/001/001/001/001")
    # Slot labels are actual 1..6, independent of game input choice.
    digits = ("010/110/010/010/111",) + digits[:5]
    for i in range(6):
        x = 56 + i * 24
        box(x, 12, 22, 26)
        box(x + 8, 2, 8, 7, i % 2 == 0)
        for y, row in enumerate(digits[i].split('/')):
            for dx, bit in enumerate(row):
                if bit == '1':
                    box(x + 9 + dx * 2, 19 + y * 2, 2, 2, True)
    box(271, 3, 34, 34)
    for y in range(32):
        for x in range(32):
            # One map pixel covers a 2x2 group of 16px world tiles.
            if ((x % 4 == 0 and y % 4 != 2) or (y % 4 == 0 and x % 4 != 2)):
                pixels[y + 4][x + 272] = 1
    bitmap = bytearray(1600)
    for y in range(40):
        for x in range(320):
            if pixels[y][x]:
                bitmap[(y // 8) * 320 + (x // 8) * 8 + y % 8] |= 128 >> (x % 8)
    (out / 'hud.bin').write_bytes(bitmap)
    sprites = bytearray()
    for i in range(8):
        for y in range(21):
            bits = 0
            for x in range(24):
                on = (4 <= x < 20 and 3 <= y < 19 and
                      (x in (4, 19) or y in (3, 18) or (x + y + i) % 7 == 0))
                if i >= 5:
                    on = (y == 10 and 3 <= x <= 20) or (abs(y - 10) == 20 - x and x >= 14)
                if on:
                    bits |= 1 << (23 - x)
            sprites.extend(bits.to_bytes(3, 'big'))
        sprites.append(0)
    (out / 'sprites.bin').write_bytes(sprites)
    patterns = (0, 0, 16, 0, 0, 0, 0, 0, 255, 129, 129, 129, 255, 24, 24, 24)
    glyphs = bytes(patterns[(pair // 2 if row + phase < 8 else pair % 2) * 8 + (row + phase) % 8]
                   for phase in range(8) for pair in range(4) for row in range(8))
    (out / 'glyphs.bin').write_bytes(glyphs)
    # @ player, three creature shapes, then gold/key/potion/weapon.
    chars = ((0x3c,0x42,0x5a,0x5a,0x5e,0x40,0x3c,0),
             (0x42,0x66,0x5a,0x42,0x42,0x42,0,0),
             (0x3c,0x66,0xff,0xdb,0xff,0x24,0x42,0),
             (0x18,0x3c,0x7e,0xdb,0x7e,0x24,0x42,0),
             (0,0x18,0x3c,0x7e,0x3c,0x18,0,0),
             (0,0x60,0x90,0x68,0x14,0x0a,0x04,0),
             (0x18,0x18,0x3c,0x24,0x7e,0x7e,0x3c,0),
             (0x04,0x0c,0x18,0x30,0x68,0x44,0x80,0))
    (out / 'grid-chars.bin').write_bytes(bytes(v for char in chars for v in char))
    effects = bytearray()
    for dx,dy in ((1,0),(1,1),(0,1),(-1,1),(-1,0),(-1,-1),(0,-1),(1,-1)):
        points={(12+dx*t,10+dy*t) for t in range(-5,6)}
        points.update(((12,8),(12,12),(10,10),(14,10)))
        for y in range(21):
            bits=sum(1 << (23-x) for x in range(24) if (x,y) in points)
            effects.extend(bits.to_bytes(3,'big'))
        effects.append(0)
    (out / 'effects.bin').write_bytes(effects)


if __name__ == '__main__':
    generate(Path(__file__).resolve().parents[1] / 'build' / 'stress' / 'assets')
