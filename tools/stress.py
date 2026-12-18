"""Build/run the stock-C64 block-out regression suite. Python standard library only."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import struct
import subprocess
import sys
import time
import zlib

from blockout_art import generate
from crowd_reference import verify as verify_crowd

ROOT = Path(__file__).resolve().parents[1]
SCENARIOS = ('stationary', 'rooms', 'horizontal', 'vertical', 'diagonal',
             'combat', 'combined', 'sustained-ui')
CROWD_SCENARIOS = ('spread', 'same-band-rooms', 'converging-horizontal', 'crossfire-vertical',
                   'radial-diagonal', 'reversals', 'crowded-scroll', 'hit-storm-scroll')
CROWD_FIXED_SCENARIOS = ('spread', 'same-band', 'converging', 'crossfire', 'radial-bursts',
                         'reversals', 'crowded-room', 'hit-storm')
PERIOD = {'ntsc': 65 * 263, 'pal': 63 * 312}
TAIL_ALLOWANCE = 1024  # Conservative reserve for initiating IRQ, timer reads, and bookkeeping.


class Monitor:
    def __init__(self, sock, deadline):
        self.sock, self.deadline, self.request = sock, deadline, 0
        self.last_notice = time.monotonic()
        sock.settimeout(1)

    def exact(self, count):
        result = bytearray()
        while len(result) < count:
            if time.monotonic() > self.deadline:
                raise TimeoutError('VICE watchdog expired; missing or incomplete benchmark')
            try:
                data = self.sock.recv(count - len(result))
            except socket.timeout:
                if time.monotonic() - self.last_notice >= 20:
                    print('  running at stock emulated speed...', flush=True)
                    self.last_notice = time.monotonic()
                continue
            if not data:
                raise RuntimeError('VICE disconnected before completion')
            result.extend(data)
        return bytes(result)

    def receive(self):
        header = self.exact(12)
        stx, version, size, kind, error, request = struct.unpack('<BBIBBI', header)
        if stx != 2 or version != 2 or size > 2_000_000:
            raise RuntimeError('Invalid VICE binary-monitor packet')
        body = self.exact(size)
        if error:
            raise RuntimeError(f'VICE command {kind:02x} failed: {error:02x}')
        return kind, request, body

    def command(self, kind, body=b''):
        self.request += 1
        self.sock.sendall(struct.pack('<BBIIB', 2, 2, len(body), self.request, kind) + body)
        while True:
            response, request, data = self.receive()
            if request == self.request:
                return data

    def memory(self, start, size):
        data = self.command(1, struct.pack('<BHHBH', 0, start, start + size - 1, 0, 0))
        if len(data) != size + 2 or struct.unpack_from('<H', data)[0] != size:
            raise RuntimeError('Short memory response')
        return data[2:]

    def checkpoint(self, addr):
        self.command(0x12, struct.pack('<HHBBBBB', addr, addr, 1, 1, 4, 0, 0))

    def resource_int(self, name):
        encoded = name.encode('ascii')
        try:
            data = self.command(0x51, bytes([len(encoded)]) + encoded)
        except RuntimeError as exc:
            raise RuntimeError(f'Reading VICE resource {name}: {exc}') from exc
        if data[0] != 1 or len(data) != data[1] + 2:
            raise RuntimeError(f'Unexpected integer resource response for {name}')
        return int.from_bytes(data[2:], 'little')

    def wait_stop(self):
        while True:
            kind, _, data = self.receive()
            if kind == 0x62:
                return struct.unpack_from('<H', data)[0]

    def screenshot(self, path):
        data = self.command(0x84, b'\x01\x00')
        fields, width, height, xo, yo, iw, ih, bpp, size = struct.unpack_from('<IHHHHHHBI', data)
        # FL counts fields after its own four bytes in VICE's protocol.
        pixels = data[4 + fields:]
        if len(pixels) != width * height:
            pixels = data[-size:]
        if bpp != 8 or len(pixels) != width * height:
            raise RuntimeError('Unsupported VICE display format')
        colors = self.command(0x91, b'\x01')
        palette = bytearray()
        count = struct.unpack_from('<H', colors)[0]
        offset = 2
        for _ in range(count):
            length = colors[offset]
            palette.extend(colors[offset + 1:offset + 4])
            offset += length + 1
        palette.extend(bytes(768 - len(palette)))
        raw = b''.join(b'\0' + pixels[y * width:(y + 1) * width] for y in range(height))

        def chunk(name, payload):
            return struct.pack('>I', len(payload)) + name + payload + struct.pack('>I', zlib.crc32(name + payload))

        path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 3, 0, 0, 0)) +
                         chunk(b'PLTE', bytes(palette)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
        self.last_display = (width, height, xo, yo, pixels)
        return {'width': width, 'height': height, 'inner': [xo, yo, iw, ih]}


def expected_state(scenario, warmup, frames, fixed=False):
    x, y, checksum = 64, 128, 0
    speed = 2 if scenario >= 6 else 1
    for step in range(warmup + frames):
        if not fixed and scenario in (2, 4, 6, 7):
            x = (x + (-speed if step & 64 else speed)) & 255
        if not fixed and scenario in (3, 4, 6, 7):
            up = bool(((step << 1) ^ step) & 128)
            y = (y + (-speed if up else speed)) & 255
        if step >= warmup:
            checksum = (checksum + x + y + ((step + 1) & 255)) & 65535
    return x, y, checksum


def world_tile(x, y):
    return int(((x & 7) == 0 and (y & 7) not in (4, 5)) or ((y & 7) == 0 and (x & 7) not in (4, 5)))


def verify_view(monitor, state, scenario, steps, symbols, crowd=False, fixed=False):
    x, y = state
    origin_x = (((steps - 1) >> 8) & 3) * 16 if scenario == 1 and not fixed else 0
    origin_y = (((steps - 1) >> 10) & 3) * 16 if scenario == 1 and not fixed else 0
    front = monitor.memory(0x3c20 + scenario * 32 + 17, 1)[0]
    base = 0x5400 if front == 0 else 0x4400  # Last completed back buffer.
    screen = monitor.memory(base, 1024)
    expected = bytearray()
    actual = bytearray()
    for row in range(18):
        wy = y // 8 + origin_y + row
        for col in range(32):
            wx = x // 8 + origin_x + col
            a = world_tile(wx // 2, (wy & 127) // 2)
            b = world_tile(wx // 2, ((wy + 1) & 127) // 2)
            expected.append(128 + a * 2 + b)
            actual.append(screen[(row + 2) * 40 + col + 4])
    patterns = (0, 0, 16, 0, 0, 0, 0, 0, 255, 129, 129, 129, 255, 24, 24, 24)
    if crowd:
        patterns = (0,) * 8 + patterns[8:]
    glyphs = bytes(patterns[(pair // 2 if row + y % 8 < 8 else pair % 2) * 8 + (row + y % 8) % 8]
                   for pair in range(4) for row in range(8))
    font = 0x5c00 if front == 0 else 0x4c00
    if crowd:
        monitor.crowd_result = verify_crowd(monitor, symbols, scenario, steps, expected, glyphs, 7 - x % 8, font, fixed)
    if actual != expected:
        raise AssertionError(f'{SCENARIOS[scenario]}: viewport differs from world map')
    if monitor.memory(font, 32) != glyphs:
        raise AssertionError('Vertical scrolling glyphs differ from expected phase')
    for guard in (0x3f00, 0x7800):
        if monitor.memory(guard, 256) != b'\xa5' * 256:
            raise AssertionError(f'Memory guard ${guard:04x} corrupted')
    selected = (steps & 255) >> 5
    selected = selected if selected < 6 else 0
    hud_matrix = monitor.memory(0x4320, 200)
    for skill in range(6):
        for row in range(1, 5):
            for col in range(7 + skill * 3, 10 + skill * 3):
                if hud_matrix[row * 40 + col] != (0x70 if skill == selected else 0xb0):
                    raise AssertionError('Selected-skill highlight mismatch')
    marker = int.from_bytes(monitor.memory(symbols['map_previous'], 2), 'little')
    if steps >= 8:
        service_step = steps // 8 * 8
        mx, my, _ = expected_state(scenario, 0, service_step, fixed)
        ox = (((service_step - 1) >> 8) & 3) * 16 if scenario == 1 and not fixed else 0
        oy = (((service_step - 1) >> 10) & 3) * 16 if scenario == 1 and not fixed else 0
        map_x, map_y = (mx // 8 + ox + 16) // 4, (my // 8 + oy + 9) // 4 + 4
        expected_marker = 0x7900 + map_y // 8 * 320 + 272 + (map_x // 8) * 8 + map_y % 8
        if marker != expected_marker:
            raise AssertionError('Mini-map marker address mismatch')
        static = monitor.memory(marker - 0x1900, 1)[0]
        if monitor.memory(marker, 1)[0] != (static ^ (128 >> (map_x & 7))):
            raise AssertionError('Mini-map marker mismatch')
    elif marker:
        raise AssertionError('Unexpected early map marker')
    return hashlib.sha256(actual + glyphs).hexdigest()


def labels(path):
    return {name: int(value, 16) for name, value in re.findall(r'^\s*(\w+)\s*=\s*\$([0-9a-fA-F]+)', path.read_text(), re.M)}


def verify_split_pixels(monitor, symbols):
    width, height, xo, yo, pixels = monitor.last_display
    font_a = monitor.memory(0x4800, 2048)
    header = monitor.memory(0x4400, 32)

    def char_row(codes, font, row):
        return bytes(12 if font[code * 8 + row] & (128 >> bit) else 0
                     for code in codes for bit in range(8))

    expected_header = [char_row(header, font_a, row) for row in range(8)]
    # Debug-frame origins differ from the nominal inner rectangle slightly
    # between PAL/NTSC. Calibrate using the fixed, sprite-free header.
    origins = []
    for dy in range(-2, 3):
        for dx in range(9):
            if all(pixels[(yo + dy + row) * width + xo + dx:
                          (yo + dy + row) * width + xo + dx + 256] == expected_header[row]
                   for row in range(8)):
                origins.append((xo + dx, yo + dy))
    if len(origins) != 1:
        raise AssertionError('Fixed text-header pixels do not match the expected font/layout')
    origin_x, origin_y = origins[0]
    front = monitor.memory(symbols['front'], 1)[0]
    fine = monitor.memory(symbols['fine_front'], 1)[0]
    screen = monitor.memory(0x5450 if front else 0x4450, 40)
    font = monitor.memory(0x5800 if front else 0x4800, 2048)
    for row in range(8):
        unshifted = char_row(screen, font, row)
        expected = (bytes(fine) + unshifted)[:320]
        start = (origin_y + 16 + row) * width + origin_x
        if pixels[start + 32:start + 288] != expected[32:288]:
            raise AssertionError(f'Text/playfield split pixel mismatch on scanline {row}; possible scroll seam')
    return {'origin': [origin_x, origin_y], 'scanlines_checked': 8}


def build(args, model, out):
    generate(ROOT / 'build' / 'stress' / 'assets')
    command = [str(args.acme), '--strict-segments', '--cpu', '6510', '-f', 'cbm',
               f'-DMEASURE_FRAMES={args.frames}', f'-DWARMUP_FRAMES={args.warmup}',
               f'-DFORCE_OVERLOAD={2 if args.long_stall else int(args.overload)}', f'-DPAL={int(model == "pal")}',
               f'-DFORCE_SEAM={int(args.scroll_seam)}',
               f'-DCROWD={int(args.tier == "crowd")}',
               f'-DCROWD_PROFILE={int(args.profile_stages)}',
               f'-DFIXED_CAMERA={int(args.camera == "fixed")}',
               f'-DFREEZE_SHOT={int(args.freeze_shot)}',
               '-l', str(out / 'stress.labels'), '-r', str(out / 'stress.report'),
               '-o', str(out / 'stress.prg'), 'src/stress.asm']
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (out / 'build.log').write_text(result.stdout + result.stderr)
    if result.returncode:
        raise RuntimeError((result.stdout + result.stderr).strip())
    return labels(out / 'stress.labels')


def run_model(args, model, out):
    started = time.monotonic()
    out.mkdir(parents=True, exist_ok=True)
    symbols = build(args, model, out)
    profile = 'full' if (args.frames, args.warmup) == (18000, 300) else 'quick' if (args.frames, args.warmup) == (600, 120) else 'custom'
    names = CROWD_SCENARIOS if args.tier == 'crowd' else SCENARIOS
    if args.tier == 'crowd' and args.camera == 'fixed':
        names = CROWD_FIXED_SCENARIOS
    report = {'schema': 1, 'scenario_version': 1, 'tier': args.tier, 'model': model, 'profile': profile,
              'camera': args.camera,
              'profile_stages': args.profile_stages, 'frozen_projectile': args.freeze_shot,
              'frames': args.frames, 'warmup': args.warmup, 'forced_overload': args.overload or args.long_stall,
              'long_stall': args.long_stall,
              'forced_scroll_seam': args.scroll_seam,
              'tail_allowance_cycles': TAIL_ALLOWANCE, 'frame_cycles': PERIOD[model],
              'prg_sha256': hashlib.sha256((out / 'stress.prg').read_bytes()).hexdigest(),
              'scope': 'block-out renderer, collision probes, eight sprites, incremental HUD, tiny SID tone; not full game AI/music',
              'scenarios': [], 'pass': False}
    if args.tier == 'crowd':
        report['scope'] = 'one player, eight creatures (seven hardware/one software), sixteen independent software projectiles; simplified collision/AI'
    report['commit'] = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    report['dirty'] = bool(subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT))
    report['acme'] = subprocess.check_output([str(args.acme), '--version'], text=True).strip()
    config = out / 'vice.ini'
    config.write_text('[C64SC]\n')
    with socket.socket() as reservation:
        reservation.bind(('127.0.0.1', 0))
        port = reservation.getsockname()[1]
    command = [str(args.vice), '-config', str(config), '-default', '+saveres', '+confirmonexit',
               '-model', 'ntsc' if model == 'ntsc' else 'c64', '-speed', '100', '+warp',
               '+autostart-warp', '-autostartprgmode', '1', '+sound', '-jamaction', '5',
               '-binarymonitor', '-binarymonitoraddress', f'ip4://127.0.0.1:{port}',
               '-logfile', str(out / 'vice.log'), '-autostart', str(out / 'stress.prg')]
    if args.visible:
        command += ['-windowxpos', '100', '-windowypos', '100']
    report['vice_command'] = command
    startup = None
    if os.name == 'nt' and not args.visible:
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    process = None
    monitor = None
    print(f'{model}: tier={args.tier}, camera={args.camera}, {args.frames} measured frames per scenario', flush=True)
    try:
        with (out / 'process.log').open('w') as log:
            process = subprocess.Popen(command, cwd=args.vice.parent, startupinfo=startup,
                                       stdout=log, stderr=log)
        deadline = time.monotonic() + (args.frames + args.warmup) * 8 / (50 if model == 'pal' else 59.826) * 2 + 60
        if args.watchdog_seconds is not None:
            deadline = time.monotonic() + args.watchdog_seconds
        for _ in range(100):
            if process.poll() is not None:
                raise RuntimeError('VICE exited during startup; see process.log and vice.log')
            try:
                sock = socket.create_connection(('127.0.0.1', port), timeout=1)
                break
            except OSError:
                time.sleep(.1)
        else:
            raise TimeoutError('VICE binary monitor did not start')
        monitor = Monitor(sock, deadline)
        version = monitor.command(0x85)
        report['vice_version'] = list(version[1:1 + version[0]])
        report['vice_speed_settings'] = {name: monitor.resource_int(name)
                                         for name in ('Speed', 'InitialWarpMode', 'AutostartWarp')}
        if report['vice_speed_settings'] != {'Speed': 100, 'InitialWarpMode': 0, 'AutostartWarp': 0}:
            raise RuntimeError('VICE speed/initial-warp/autostart-warp settings are not stock')
        monitor.checkpoint(symbols['scenario_checkpoint'])
        monitor.checkpoint(symbols['benchmark_done'])
        scenario_started = time.monotonic()
        monitor.command(0xaa)
        for index, name in enumerate(names):
            pc = monitor.wait_stop()
            scenario_wall = time.monotonic() - scenario_started
            if pc != symbols['scenario_checkpoint']:
                raise RuntimeError(f'Unexpected stop at ${pc:04x}; expected scenario checkpoint')
            data = monitor.memory(0x3c00, 288)
            if data[:5] != b'D64B\x01' or data[13] != index or data[5] != int(model == 'pal') or data[14] != int(args.tier == 'crowd'):
                raise RuntimeError('Invalid or out-of-sequence benchmark result')
            raw = data[32 + index * 32:64 + index * 32]
            measured, misses, late, worst, checksum = struct.unpack_from('<5H', raw)
            elapsed, completed = struct.unpack_from('<HH', raw, 11)
            step, hud, collisions = struct.unpack_from('<HHH', raw, 18)
            min_interval, max_interval, rendered = struct.unpack_from('<HHH', raw, 24)
            expected_x, expected_y, expected_sum = expected_state(index, args.warmup, args.frames, args.camera == 'fixed')
            errors = []
            if measured != args.frames or completed != args.frames or elapsed != args.frames:
                errors.append(f'frame count mismatch: measured/completed/elapsed={measured}/{completed}/{elapsed}')
            if misses or late:
                errors.append(f'{misses} missed frames, {late} late splits')
            if not PERIOD[model] - 128 <= min_interval <= max_interval <= PERIOD[model] + 128:
                errors.append('measured video-frame period differs from selected machine model')
            if monitor.resource_int('Speed') != 100:
                errors.append('VICE is not running at stock non-warp speed')
            stock_seconds = (args.frames + args.warmup) * PERIOD[model] / (985248 if model == 'pal' else 1022727)
            if scenario_wall < stock_seconds * .95 - .1:
                errors.append('scenario completed faster than stock speed; possible warp')
            budget = worst + TAIL_ALLOWANCE
            if budget > PERIOD[model] * .9:
                errors.append('less than 10% frame reserve')
            if (raw[15], raw[16], checksum) != (expected_x, expected_y, expected_sum):
                errors.append('scripted movement/checksum mismatch')
            expected_hud = step if index >= 6 else max(0, step - 7)
            if step != args.frames + args.warmup or rendered != step or hud != expected_hud or raw[10] > 8:
                errors.append('engine progress or HUD service latency mismatch')
            # Map service runs every eighth update, so its marker can lag seven frames.
            view_hash = verify_view(monitor, (expected_x, expected_y), index, step, symbols, args.tier == 'crowd', args.camera == 'fixed')
            actor_hash = hashlib.sha256(monitor.memory(symbols['actor_x'], 32)).hexdigest()
            display = monitor.screenshot(out / f'{index}-{name}.png')
            split_check = verify_split_pixels(monitor, symbols)
            item = {'name': name, 'frames': measured, 'elapsed_frames': elapsed, 'completed_frames': completed,
                    'missed_frames': misses, 'late_splits': late, 'worst_work_cycles': worst,
                    'budgeted_cycles': budget, 'reserve_percent': round(100 * (1 - budget / PERIOD[model]), 2),
                    'checksum': checksum, 'view_sha256': view_hash, 'actor_sha256': actor_hash, 'max_ui_age_frames': raw[10],
                    'collisions': collisions, 'display': display, 'pass': not errors, 'errors': errors}
            item['video_frame_interval_cycles'] = [min_interval, max_interval]
            item['wall_seconds'] = round(scenario_wall, 3)
            item['split_pixel_check'] = split_check
            if args.tier == 'crowd':
                item['crowd'] = monitor.crowd_result
            if args.profile_stages:
                stamps = struct.unpack('<7H', monitor.memory(symbols['prof_stamps'], 14))
                item['stage_cycles'] = dict(zip(('movement', 'background', 'terrain-glyphs', 'software-objects', 'hud'),
                                                ((stamps[i] - stamps[i + 1]) & 65535 for i in range(5))))
                item['stage_cycles']['software-creature'] = (stamps[3] - stamps[6]) & 65535
                item['stage_cycles']['projectiles'] = (stamps[6] - stamps[4]) & 65535
                print(item['stage_cycles'], flush=True)
            report['scenarios'].append(item)
            print(f'{model} {name}: {"PASS" if not errors else "FAIL"} | worst {worst} cycles | '
                  f'reserve {item["reserve_percent"]}% | misses {misses}, late splits {late}', flush=True)
            (out / 'results.json').write_text(json.dumps(report, indent=2) + '\n')
            scenario_started = time.monotonic()
            monitor.command(0xaa)
        if monitor.wait_stop() != symbols['benchmark_done'] or monitor.memory(0x3c0c, 1) != b'\x02':
            raise RuntimeError('Missing final completion marker')
        report['pass'] = all(x['pass'] for x in report['scenarios'])
        baseline_path = args.baseline
        if not baseline_path and not args.no_baseline and not args.profile_stages and args.frames == 600 and args.warmup == 120:
            prefix = f'crowd-{args.camera}' if args.tier == 'crowd' else 'blockout' if args.camera == 'scroll' else 'blockout-fixed'
            candidate = ROOT / 'tests' / 'baselines' / f'{prefix}-{model}-quick.json'
            if candidate.exists():
                baseline_path = candidate
        if baseline_path:
            baseline = json.loads(baseline_path.read_text())
            if baseline.get('tier', 'base') != args.tier:
                raise ValueError('Baseline workload tier differs from this run')
            if baseline.get('camera', 'scroll') != args.camera:
                raise ValueError('Baseline camera mode differs from this run')
            if baseline.get('profile_stages', False) != args.profile_stages:
                raise ValueError('Baseline timing instrumentation differs from this run')
            if (baseline['model'], baseline['frames'], baseline['warmup'], baseline['scenario_version']) != (model, args.frames, args.warmup, 1):
                raise ValueError('Baseline configuration differs from this run')
            if not baseline['pass'] or [x['name'] for x in baseline['scenarios']] != list(names):
                raise ValueError('Baseline is incomplete or not passing')
            report['baseline_cycle_changes'] = {
                current['name']: current['worst_work_cycles'] - previous['worst_work_cycles']
                for current, previous in zip(report['scenarios'], baseline['scenarios'])}
            report['baseline'] = str(baseline_path)
            for current, previous in zip(report['scenarios'], baseline['scenarios']):
                if (current['checksum'], current['view_sha256']) != (previous['checksum'], previous['view_sha256']):
                    current['errors'].append('deterministic state differs from accepted baseline')
                    current['pass'] = False
                    report['pass'] = False
                if args.tier == 'crowd' and current['crowd']['state_sha256'] != previous['crowd']['state_sha256']:
                    current['errors'].append('crowd state differs from accepted baseline')
                    current['pass'] = False
                    report['pass'] = False
                if current['actor_sha256'] != previous.get('actor_sha256', current['actor_sha256']):
                    current['errors'].append('actor state differs from accepted baseline')
                    current['pass'] = False
                    report['pass'] = False
            print(f'{model} baseline cycle deltas: {report["baseline_cycle_changes"]}', flush=True)
    except Exception as exc:
        report['pass'] = False
        report['error'] = str(exc)
        print(f'{model}: ERROR: {exc}', file=sys.stderr, flush=True)
    finally:
        if monitor:
            try:
                monitor.command(0xbb)
            except Exception:
                pass
            monitor.sock.close()
        if process:
            try:
                process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
        report['elapsed_wall_seconds'] = round(time.monotonic() - started, 2)
        (out / 'results.json').write_text(json.dumps(report, indent=2) + '\n')
    return report['pass']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--acme', type=Path, default=Path(shutil.which('acme') or 'G:/Apps/acme0.97win/acme/acme.exe'))
    parser.add_argument('--vice', type=Path, default=Path('G:/Apps/GTK3VICE-3.8-win64/bin/x64sc.exe'))
    parser.add_argument('--model', choices=('ntsc', 'pal', 'both'), default='ntsc')
    parser.add_argument('--tier', choices=('base', 'crowd'), default='base', help='original eight-object or larger hybrid workload')
    parser.add_argument('--camera', choices=('fixed', 'scroll'), help='default: fixed for crowd, scroll for base')
    parser.add_argument('--profile-stages', action='store_true', help='diagnostic stage timestamps, crowd tier only')
    parser.add_argument('--freeze-shot', action='store_true', help='negative control: skip one crowd projectile update')
    parser.add_argument('--full', action='store_true', help='18,000 measured + 300 warmup frames per scenario')
    parser.add_argument('--frames', type=int)
    parser.add_argument('--warmup', type=int)
    parser.add_argument('--visible', action='store_true')
    parser.add_argument('--overload', action='store_true', help='negative control: must return failure')
    parser.add_argument('--long-stall', action='store_true', help='negative control exceeding a 16-bit timer period')
    parser.add_argument('--scroll-seam', action='store_true', help='negative control: late scroll register write')
    parser.add_argument('--build-only', action='store_true')
    parser.add_argument('--watchdog-seconds', type=float, help='override watchdog, useful for failure-path checks')
    parser.add_argument('--baseline', type=Path)
    parser.add_argument('--no-baseline', action='store_true', help='skip automatic accepted-baseline comparison')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    args.camera = args.camera or ('fixed' if args.tier == 'crowd' else 'scroll')
    args.frames = args.frames if args.frames is not None else (18000 if args.full else 600)
    args.warmup = args.warmup if args.warmup is not None else (300 if args.full else 120)
    if not 1 <= args.frames <= 60000 or not 1 <= args.warmup <= 1000 or args.frames + args.warmup > 65535:
        parser.error('Frames must be 1..60000 and warmup 1..1000, totaling at most 65535')
    if args.baseline and args.model == 'both':
        parser.error('Compare one model per baseline')
    if args.baseline and args.no_baseline:
        parser.error('Choose baseline or no-baseline, not both')
    if args.profile_stages and args.tier != 'crowd':
        parser.error('Stage profiling requires the crowd tier')
    if args.freeze_shot and args.tier != 'crowd':
        parser.error('Frozen-projectile control requires the crowd tier')
    if args.watchdog_seconds is not None and args.watchdog_seconds <= 0:
        parser.error('Watchdog must be positive')
    args.acme, args.vice = args.acme.resolve(), args.vice.resolve()
    root = (args.output or ROOT / 'build' / 'stress' / time.strftime('%Y%m%d-%H%M%S')).resolve()
    success = True
    for model in ('ntsc', 'pal') if args.model == 'both' else (args.model,):
        out = root / model
        if args.build_only:
            out.mkdir(parents=True, exist_ok=True)
            build(args, model, out)
            print(out / 'stress.prg')
        else:
            success = run_model(args, model, out) and success
    print(f'Results: {root}', flush=True)
    return 0 if success else 1


if __name__ == '__main__':
    sys.exit(main())
