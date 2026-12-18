"""Independent logical model and pixel compositor for the larger test tier."""
from functools import lru_cache
import hashlib

DX = (3, 3, 2, 1, 0, -1, -2, -3, -3, -3, -2, -1, 0, 1, 2, 3)
DY = (0, 1, 2, 3, 3, 3, 2, 1, 0, -1, -2, -3, -3, -3, -2, -1)
SHAPE = (0x3c, 0x7e, 0xdb, 0xff, 0xff, 0x5a, 0xa5, 0x42)


def wall(x, y):
    return int(((x & 7) == 0 and (y & 7) not in (4, 5)) or
               ((y & 7) == 0 and (x & 7) not in (4, 5)))


@lru_cache(maxsize=32)
def simulate(scenario, frames, fixed=False):
    bx = [104, 24, 52, 80, 108, 136, 164, 192, 220]
    by = [64, 32, 48, 64, 80, 96, 112, 40, 88]
    vx = [1, 1, -1, 2, -2, 1, -1, 2, -2]
    vy = [1, -1, 1, 1, -1, 2, -2, 1, -1]
    moved = [0] * 9
    px = [8 + (i & 3) * 8 for i in range(16)]
    py = [24 + (i >> 2) * 8 for i in range(16)]
    directions = list(range(16))
    inputs_x, inputs_y, reasons = [0] * 16, [0] * 16, [0] * 16
    camera_x, camera_y = 64, 128
    collisions = respawns = merges = peak_drawn = peak_cells = 0
    for t in range(frames):
        step = t + 1
        speed = 2 if scenario >= 6 else 1
        if not fixed and scenario in (2, 4, 6, 7):
            camera_x = (camera_x + (-speed if t & 64 else speed)) & 255
        if not fixed and scenario in (3, 4, 6, 7):
            camera_y = (camera_y + (-speed if ((t << 1) ^ t) & 128 else speed)) & 255
        origin_x = ((t >> 8) & 3) * 16 if scenario == 1 and not fixed else 0
        origin_y = ((t >> 10) & 3) * 16 if scenario == 1 and not fixed else 0
        coarse_x, coarse_y = camera_x // 8 + origin_x, camera_y // 8 + origin_y
        fine = 7 - camera_x % 8
        for i in reversed(range(9)):
            if scenario in (2, 6) and i and step % 8 == 0:
                vx[i] = 1 if bx[i] < bx[0] else -1
                vy[i] = 1 if by[i] < by[0] else -1
            if scenario == 5 and step % 32 == 0:
                vx[i], vy[i] = -vx[i], -vy[i]
            if 8 <= bx[i] + vx[i] <= 232:
                bx[i] += vx[i]
                moved[i] = (moved[i] + 1) & 255
            else:
                vx[i] = -vx[i]
            if 24 <= by[i] + vy[i] <= 112:
                by[i] += vy[i]
            else:
                vy[i] = -vy[i]
            if scenario == 1 or scenario >= 6:
                by[i] = 64
        soft_col, soft_row = (bx[8] - fine) // 8, by[8] // 8
        drawn, cells = 0, set()
        for i in reversed(range(16)):
            if scenario == 4 and step % 32 == 0:
                px[i], py[i], directions[i] = (bx[0] + 24) & 255, by[0], i
            if scenario == 7 and step % 16 == 0:
                px[i] = (bx[0] + (14 if i & 1 else -14)) & 255
                py[i], directions[i] = by[0] + 8, 8 if i & 1 else 0
            ix = inputs_x[i] = (px[i] + DX[directions[i]]) & 255
            iy = inputs_y[i] = (py[i] + DY[directions[i]]) & 255
            cx, cy = (ix - fine) // 8, iy // 8
            if not (8 <= ix < 240 and 16 <= iy < 128):
                reason = 3
            elif (ix - bx[0]) & 255 < 16 and (iy - by[0]) & 255 < 16:
                reason = 2
            elif soft_col <= cx <= soft_col + 1 and soft_row <= cy <= soft_row + 1:
                reason = 4
            elif wall((coarse_x + cx) // 2, (coarse_y + cy) // 2) or wall((coarse_x + cx) // 2, ((coarse_y + cy + 1) & 127) // 2):
                reason = 1
            else:
                reason = 0
            reasons[i] = reason
            if reason:
                respawns += 1
                collisions += reason != 3
                owner = (i & 7) + 1
                px[i], py[i] = bx[owner] + 4, by[owner] + 4
                directions[i] = (i + (step >> 4)) & 15
            else:
                px[i], py[i] = ix, iy
                drawn += 1
                merges += (cx, cy) in cells
                cells.add((cx, cy))
        peak_drawn, peak_cells = max(peak_drawn, drawn), max(peak_cells, len(cells))
    return dict(bx=bx, by=by, vx=vx, vy=vy, moved=moved, px=px, py=py, directions=directions,
                inputs_x=inputs_x, inputs_y=inputs_y, reasons=reasons, collisions=collisions & 65535,
                respawns=respawns & 65535, merges=merges & 65535,
                peak_drawn=peak_drawn, peak_cells=peak_cells)


def verify(monitor, symbols, scenario, steps, expected_cells, terrain_glyphs, fine, font, fixed=False):
    state = simulate(scenario, steps, fixed)
    arrays = {'crowd_x': state['bx'], 'crowd_y': state['by'], 'crowd_vx': state['vx'],
              'crowd_vy': state['vy'], 'crowd_moved': state['moved'],
              'crowd_ticks': [steps & 255] * 9, 'shot_ticks': [steps & 255] * 16,
              'shot_x': state['px'], 'shot_y': state['py'], 'shot_dir': state['directions'],
              'shot_input_x': state['inputs_x'], 'shot_input_y': state['inputs_y'], 'shot_reason': state['reasons']}
    signature = bytearray()
    for name, values in arrays.items():
        expected = bytes(value & 255 for value in values)
        actual = monitor.memory(symbols[name], len(values))
        if actual != expected:
            raise AssertionError(f'{name}: assembly state differs from independent reference: {list(actual)} != {list(expected)}')
        signature.extend(actual)
    for name, value in (('crowd_merges', state['merges']), ('crowd_respawns', state['respawns']),
                        ('collisions', state['collisions'])):
        if int.from_bytes(monitor.memory(symbols[name], 2), 'little') != value:
            raise AssertionError(f'{name}: event counter differs from reference')
    for name, value in (('crowd_peak_drawn', state['peak_drawn']), ('crowd_peak_glyphs', state['peak_cells']), ('crowd_overflow', 0)):
        if monitor.memory(symbols[name], 1)[0] != value:
            raise AssertionError(f'{name}: rendering coverage differs from reference')
    expected_msb = sum(1 << i for i in range(8) if state['bx'][i] + 56 > 255)
    if monitor.memory(symbols['crowd_hw_msb'], 1)[0] != expected_msb:
        raise AssertionError('Hardware X coordinate high bits mismatch')
    if monitor.memory(symbols['actor_x'], 8) != bytes((x + 56) & 255 for x in state['bx'][:8]):
        raise AssertionError('Hardware X positions mismatch')
    if monitor.memory(symbols['actor_y'], 8) != bytes(y + 67 for y in state['by'][:8]):
        raise AssertionError('Hardware Y positions mismatch')
    # Rebuild the software creature and all particle overlaps pixel by pixel.
    glyphs = {}
    sx, sy = state['bx'][8] - fine, state['by'][8]
    for cell in range(4):
        col, row = sx // 8 + cell % 2, sy // 8 + cell // 2
        index = row * 32 + col
        code = expected_cells[index]
        data = bytearray(terrain_glyphs[(code - 128) * 8:(code - 127) * 8])
        for yy in range(8):
            for xx in range(8):
                x, y = col * 8 + xx - sx, row * 8 + yy - sy
                if 0 <= x < 8 and 0 <= y < 8 and SHAPE[y] & (128 >> x):
                    data[yy] |= 128 >> xx
        expected_cells[index] = 132 + cell
        glyphs[132 + cell] = data
    next_code = 144
    for i in reversed(range(16)):
        if state['reasons'][i]:
            continue
        x, y = state['inputs_x'][i] - fine, state['inputs_y'][i]
        index = y // 8 * 32 + x // 8
        code = expected_cells[index]
        if code == 128:
            code = next_code
            next_code += 1
            expected_cells[index] = code
            glyphs[code] = bytearray(8)
        if code < 144:
            raise AssertionError('Reference particle unexpectedly overlaps terrain/creature')
        glyphs[code][y % 8] |= 128 >> (x % 8)
    for code in list(range(132, 136)) + list(range(144, 160)):
        if monitor.memory(font + (code - 128) * 8, 8) != bytes(glyphs.get(code, bytes(8))):
            raise AssertionError(f'Composited software glyph {code} differs from expected pixels')
    return {'logical_objects': 25, 'creatures': 8, 'projectiles': 16,
            'state_sha256': hashlib.sha256(signature).hexdigest(), 'peak_particles_drawn': state['peak_drawn'],
            'peak_particle_cells': state['peak_cells'], 'merged_particle_cells': state['merges'],
            'contacts': state['collisions'], 'respawns': state['respawns']}
