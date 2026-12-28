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
from grid_reference import verify as verify_grid
from sized_reference import verify as verify_sized

ROOT = Path(__file__).resolve().parents[1]
SCENARIOS = ('stationary', 'rooms', 'horizontal', 'vertical', 'diagonal',
             'combat', 'combined', 'sustained-ui')
GRID_SCENARIOS = ('roaming', 'loot-cover', 'pickup-drop', 'blocked-movement',
                  'same-band-effects', 'crowded-grid', 'horizontal-grid', 'diagonal-grid')
PERIOD = {'ntsc': 65 * 263, 'pal': 63 * 312}
TAIL_ALLOWANCE = 1024  # Conservative reserve for initiating IRQ, timer reads, and bookkeeping.


class Monitor:
    def __init__(self, sock, deadline):
        self.sock, self.deadline, self.request = sock, deadline, 0
        self.last_notice = time.monotonic()
        self.work_probe = None
        self.work_cycles = []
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

    def memory(self, start, size, bank=0):
        data = self.command(1, struct.pack('<BHHBH', 0, start, start + size - 1, 0, bank))
        if len(data) != size + 2 or struct.unpack_from('<H', data)[0] != size:
            raise RuntimeError('Short memory response')
        return data[2:]

    def checkpoint(self, addr):
        return self.command(0x12, struct.pack('<HHBBBBB', addr, addr, 1, 1, 4, 0, 0))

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
                pc = struct.unpack_from('<H', data)[0]
                if self.work_probe and pc == self.work_probe[0]:
                    # VICE is already stopped here. Read the completed CIA
                    # measurement without putting profiler code in the PRG.
                    raw = self.memory(self.work_probe[1], 2, 1)
                    self.work_cycles.append(int.from_bytes(raw, 'little'))
                return pc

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


def expected_state(scenario, warmup, frames, characters=False, camera='grid', period=8):
    x, y, checksum = 64, 128, 0
    speed = 2 if scenario >= 6 else 1
    for step in range(warmup + frames):
        if characters:
            if camera == 'scroll' and scenario >= 6:
                x = (x + (-1 if step & 64 else 1)) & 255
                if scenario == 7:
                    y = (y + (-1 if ((step << 1) ^ step) & 128 else 1)) & 255
            elif camera == 'grid' and scenario >= 6 and step % period == 0:
                x = (x + (-8 if step & 64 else 8)) & 255
                if scenario == 7:
                    y = (y + (-8 if ((step << 1) ^ step) & 128 else 8)) & 255
        elif scenario in (2, 4, 6, 7):
            x = (x + (-speed if step & 64 else speed)) & 255
        if not characters and scenario in (3, 4, 6, 7):
            up = bool(((step << 1) ^ step) & 128)
            y = (y + (-speed if up else speed)) & 255
        if step >= warmup:
            checksum = (checksum + x + y + ((step + 1) & 255)) & 65535
    return x, y, checksum


def world_tile(x, y):
    return int(((x & 7) == 0 and (y & 7) not in (4, 5)) or ((y & 7) == 0 and (x & 7) not in (4, 5)))


def verify_view(monitor, state, scenario, steps, symbols, config=None, camera='grid'):
    if config and config.get('footprints'):
        digest=verify_sized(monitor,symbols,scenario,steps,config)
        verify_hud(monitor,steps,symbols,scenario,config,camera)
        return digest
    x, y = state
    origin_x = (((steps - 1) >> 8) & 3) * 16 if scenario == 1 and config is None else 0
    origin_y = (((steps - 1) >> 10) & 3) * 16 if scenario == 1 and config is None else 0
    front = monitor.memory(0x3c20 + scenario * 32 + 17, 1)[0]
    present_turn=0
    if config:
        jobs=3+(config['items']+15)//16+(config['creatures']+16)//16
        present_turn=max(0,(steps-jobs)//config['step_period'])
        actual_turn=int.from_bytes(monitor.memory(symbols['g_front_turn'],2),'little')
        if actual_turn!=present_turn:
            raise AssertionError(f'Presented actor turn mismatch: {actual_turn} != {present_turn}')
        px,py,_=expected_state(scenario,0,present_turn*config['step_period'],True,camera,config['step_period'])
        x=monitor.memory(symbols['g_front_cx'],1)[0]*8
        y=monitor.memory(symbols['g_front_cy'],1)[0]*8
        if (x,y)!=(px,py):
            raise AssertionError('Published board camera differs from its actor-turn snapshot')
        base=0x4400 if front==0 else 0x5400
    else:
        base = 0x5400 if front == 0 else 0x4400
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
    glyphs = bytes(patterns[(pair // 2 if row + y % 8 < 8 else pair % 2) * 8 + (row + y % 8) % 8]
                   for pair in range(4) for row in range(8))
    font = 0x5c00 if front == 0 else 0x4c00
    if config is not None:
        font=0x4c00 if front==0 else 0x5c00
        monitor.grid_result = verify_grid(monitor, symbols, scenario, steps, config, (x,y), expected, font, present_turn)
    if actual != expected:
        label=GRID_SCENARIOS[scenario] if config else SCENARIOS[scenario]
        raise AssertionError(f'{label}: viewport differs from expected layers')
    if monitor.memory(font, 32) != glyphs:
        raise AssertionError('Vertical scrolling glyphs differ from expected phase')
    verify_hud(monitor,steps,symbols,scenario,config,camera)
    return hashlib.sha256(actual + glyphs).hexdigest()


def verify_hud(monitor,steps,symbols,scenario,config,camera):
    for guard in (0x3f00, 0x7800):
        if monitor.memory(guard, 256) != b'\xa5' * 256:
            raise AssertionError(f'Memory guard ${guard:04x} corrupted')
    sized=config and config.get('footprints')
    service_phase=2 if config and config.get('composite_art') else 3
    serviced=max(0,steps-(steps-service_phase)%8) if sized else steps
    selected = (serviced & 255) >> 5
    selected = selected if selected < 6 else 0
    hud_matrix = monitor.memory(0x4320, 200)
    for skill in range(6):
        for row in range(1, 5):
            for col in range(7 + skill * 3, 10 + skill * 3):
                if hud_matrix[row * 40 + col] != (0x70 if skill == selected else 0xb0):
                    raise AssertionError('Selected-skill highlight mismatch')
    marker = int.from_bytes(monitor.memory(symbols['map_previous'], 2), 'little')
    if steps >= (18 if config and config.get('composite_art') else 3 if sized else 8):
        service_step = serviced if sized else steps // 8 * 8
        if config and config.get('composite_art'):
            service_step=18+(steps-18)//64*64 if steps>=18 else 0
        mx, my, _ = expected_state(scenario, 0, service_step, config is not None, camera, config['step_period'] if config else 8)
        ox = (((service_step - 1) >> 8) & 3) * 16 if scenario == 1 and config is None else 0
        oy = (((service_step - 1) >> 10) & 3) * 16 if scenario == 1 and config is None else 0
        map_x, map_y = (mx // 8 + ox + 16) // 4, (my // 8 + oy + 9) // 4 + 4
        expected_marker = 0x7900 + map_y // 8 * 320 + 272 + (map_x // 8) * 8 + map_y % 8
        if marker != expected_marker:
            raise AssertionError('Mini-map marker address mismatch')
        static = ((ROOT / 'build/stress/assets/hud.bin').read_bytes()[marker - 0x7900]
                  if config and config.get('composite_art') else monitor.memory(marker - 0x1900, 1)[0])
        if monitor.memory(marker, 1)[0] != (static ^ (128 >> (map_x & 7))):
            raise AssertionError('Mini-map marker mismatch')
    elif marker:
        raise AssertionError('Unexpected early map marker')

def labels(path):
    return {name: int(value, 16) for name, value in re.findall(r'^\s*(\w+)\s*=\s*\$([0-9a-fA-F]+)', path.read_text(), re.M)}


def verify_split_pixels(monitor, symbols):
    width, height, xo, yo, pixels = monitor.last_display
    anchors='a_play' in symbols
    composite='c_bank_front' in symbols
    font_a = monitor.memory(0x7000 if composite else 0x4800, 2048)
    header = monitor.memory(0x4400, 32)

    def char_row(codes, font, row,colors=None):
        return bytes((colors[i]&15 if colors is not None else 12) if font[code * 8 + row] & (128 >> bit) else 0
                     for i,code in enumerate(codes) for bit in range(8))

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
    sized='s_phase_front' in symbols
    if sized:
        subtitle=monitor.memory(0x4428,32)
        for row in range(8):
            expected=char_row(subtitle,font_a,row)
            start=(origin_y+8+row)*width+origin_x
            if pixels[start:start+256]!=expected:
                raise AssertionError(f'Fixed subtitle scanline {row} corrupted during graphics-bank switch')
    screen = monitor.memory((0xc850 if front else 0xc050) if sized else (0x5450 if front else 0x4450), 40)
    if composite:
        phase=monitor.memory(symbols['s_phase_front'],1)[0]//2
        fontbase=(0x4800,0x5000,0xd000,0xd800,0xe000,0xe800,0xf000,0xf800)[phase]
        if anchors:
            fontbase=(0x4800,0x5800,0x6000,0x6800)[monitor.memory(symbols['s_phase_front'],1)[0]]
        base=0x4000 if monitor.memory(symbols['c_bank_front'],1)[0]==2 else 0xc000
        screen=monitor.memory(0x4450 if anchors else base+front*1024+80,720)
        font=monitor.memory(fontbase,2048,bank=1)
        attrs=monitor.memory(0xd850,720)
    else:
        attrs=None
        font = monitor.memory(0xc000+monitor.memory(symbols['s_phase_front'],1)[0]*1024 if sized else (0x5800 if front else 0x4800), 2048, bank=1 if sized else 0)
    rows=144 if sized else 8
    if anchors:
        boxes=monitor.anchor_boxes
    elif sized:
        if not composite:
            screen=monitor.memory(0xc050+front*2048,720)
        # Sprites are viewport effects, written from the previous completed
        # update. Ignore their bounding boxes while checking every tile pixel.
        from sized_reference import model as sized_model
        fx=sized_model(monitor.current_scenario,monitor.current_step if composite else monitor.current_step-1,
                       monitor.current_config['creatures'],monitor.current_config['effects'],monitor.current_config['items'],composite)
        boxes=[(fx['fx'][i]+32,fx['fy'][i]+16,24,21) for i in fx['ids'] if i!=255]
    else:
        boxes=[]
    for row in range(rows):
        codes=screen[(row//8)*40:(row//8+1)*40] if sized else screen
        unshifted = char_row(codes, font, row&7,attrs[(row//8)*40:(row//8+1)*40] if attrs else None)
        expected = (bytes(fine) + unshifted)[:320]
        start = (origin_y + 16 + row) * width + origin_x
        bad=[(x,pixels[start+x],expected[x]) for x in range(32,288)
             if pixels[start+x]!=expected[x] and
             not any(bx<=x<bx+bw and by<=16+row<by+bh for bx,by,bw,bh in boxes)]
        if bad:
            raise AssertionError(f'Text/playfield split pixel mismatch on scanline {row}; possible scroll seam; '
                                 f'pixels (x,actual,expected)={bad[:12]}, phase={phase if composite else None}, fine={fine}')
    return {'origin': [origin_x, origin_y], 'scanlines_checked': rows, 'sprite_boxes_excluded':len(boxes)}


def report_game_space(symbols, out):
    """Measure usable RAM between linked modules, excluding transient data,
    artwork slots and the live world. PRG length includes
    padding, so it cannot tell us how much room the next feature has.
    """
    boundaries = (
        ('battle_lead_end', 'engine_script'),
        ('drum_end', 'test_loop'),
        ('adventure_end', 'a_copy_strip'),
        ('resident_end', 'HUD_SCREEN'),
        ('hover_end', 'PAN_BASE'),
        ('panels_end', 'grid_fx_pointer'),
        ('effects_end', 'music_start'),
        ('music_end', 'HUD_BITMAP'),
        ('depth_end', 'enemy_phase'),
        ('panel_data_end', 'combat_step'),
        ('combat_end', 'a_move_region'),
        ('trade_end', 'a_single'),
        ('panel_keys_end', 'hud_start'),
        ('options_end', 'A_SAVED'),
        ('underlays_end', 'vectors_start'),
    )
    gaps = {}
    for end, next_region in boundaries:
        start, limit = symbols[end], symbols[next_region]
        if start > limit:
            raise ValueError(f'{end} overlaps {next_region}')
        gaps[end] = dict(start=f'${start:04x}', limit=f'${limit:04x}', bytes=limit-start)
    total = sum(gap['bytes'] for gap in gaps.values())
    largest = max(gaps.values(), key=lambda gap: gap['bytes'])
    report = dict(free_bytes=total, largest_bytes=largest['bytes'], gaps=gaps)
    (out / 'memory.json').write_text(json.dumps(report, indent=2)+'\n')
    print(f"{out.name}: {total:,} bytes free, largest block {largest['bytes']:,} "
          f"at {largest['start']}", flush=True)


def build(args, model, out):
    if args.play and not re.fullmatch(rb'[0-9]\.[0-9]{2}(?:\r?\n)?', (ROOT / 'VERSION').read_bytes()):
        raise ValueError('VERSION must contain a four-character number such as 1.00')
    generate(ROOT / 'build' / 'stress' / 'assets', playable=args.play)
    if args.tier in ("anchors","dungeon"):
        if args.tier=='dungeon':
            from dungeon_level import generate as generate_anchors
        else:
            from anchor_level import generate as generate_anchors
        if args.play:
            generate_anchors(ROOT / "build/stress/assets", playable=True)
        else:
            generate_anchors(ROOT / "build/stress/assets")
    if args.composite_art:
        from composite_art import color_templates
        color_templates(ROOT / 'build' / 'stress' / 'assets',args.creatures,args.items)
    command = [str(args.acme), '--strict-segments', '--cpu', '6510', '-f', 'cbm',
               f'-DSTART_SCENARIO={args.scenario if args.scenario is not None else 0}',
               f'-DEND_SCENARIO={args.scenario+1 if args.scenario is not None else 8}',
               f'-DMEASURE_FRAMES={args.frames}', f'-DWARMUP_FRAMES={args.warmup}',
               f'-DFORCE_OVERLOAD={2 if args.long_stall else int(args.overload)}', f'-DPAL={int(model == "pal")}',
               f'-DFORCE_SEAM={int(args.scroll_seam)}',
               f'-DREPEAT_COMPOSITE={int(args.repeat_composite)}', f'-DWRONG_COMPOSITE_COLOR={int(args.wrong_composite_color)}',
               f'-DCOMPOSITE={int(args.composite_art or args.tier in ("anchors","dungeon"))}', f'-DSIZED={int(args.tier in ("sized","anchors","dungeon"))}', f'-DGRID={int(args.tier != "base")}', f'-DGRID_CAMERA={int(args.camera == "grid")}',
               f'-DCREATURE_COUNT={args.creatures}', f'-DEFFECT_COUNT={args.effects}',
               f'-DITEM_COUNT={args.items}', f'-DSTEP_PERIOD={args.step_period}',
               f'-DERASE_LOOT={int(args.erase_loot)}', f'-DSTARVE_FX={int(args.starve_effects)}',
               f'-DGRID_PROFILE={int(args.profile_stages)}',
               f'-DPOINT_COLLISION={int(args.point_collision)}', f'-DFREEZE_SCROLL={int(args.freeze_scroll)}',
               '-l', str(out / 'stress.labels'), '-r', str(out / 'stress.report'),
               '-o', str(out / ('walk.prg' if args.play else 'stress.prg')), 'src/DaemonC64.asm']
    if args.tier in ("anchors","dungeon"):
        command.insert(1,"-DANCHORS=1")
        if args.tier=='dungeon':
            command.insert(1,"-DDUNGEON=1")
    if args.play:
        command.insert(1, '-DWALK=1')
        if args.dev:
            command.insert(1, '-DDEVELOPMENT=1')
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (out / 'build.log').write_text(result.stdout + result.stderr)
    if result.returncode:
        raise RuntimeError((result.stdout + result.stderr).strip())
    symbols = labels(out / 'stress.labels')
    if args.play:
        report_game_space(symbols, out)
    return symbols


def run_model(args, model, out):
    started = time.monotonic()
    out.mkdir(parents=True, exist_ok=True)
    symbols = build(args, model, out)
    program = out / ("walk.prg" if args.play else "stress.prg")
    profile = 'full' if (args.frames, args.warmup) == (18000, 300) else 'quick' if (args.frames, args.warmup) == (600, 120) else 'custom'
    names = GRID_SCENARIOS if args.tier != 'base' else SCENARIOS
    if args.tier in ('anchors','dungeon'):
        names=('dungeon-tour' if args.tier=='dungeon' else 'anchor-tour',)
        profile={(1000,32):'quick',(18000,32):'full'}.get((args.frames,args.warmup),'custom')
        if args.tier=='dungeon':
            from dungeon_level import TOUR_FRAMES
            if args.frames==TOUR_FRAMES:
                profile='circuit'
    if args.tier == 'sized':
        names=GRID_SCENARIOS[:6]+('horizontal-scroll','diagonal-scroll')
    if args.tier != 'base' and args.camera == 'fixed':
        names = GRID_SCENARIOS[:6] + ('combined-fixed', 'effects-fixed')
    config = dict(creatures=args.creatures, effects=args.effects, items=args.items, step_period=args.step_period) if args.tier != 'base' else None
    if args.tier == 'sized':
        config['footprints'] = True
        if args.composite_art: config['composite_art']=True
    report = {'schema': 1, 'scenario_version': 1, 'model': model, 'profile': profile,
              'tier': args.tier, 'camera': args.camera, 'configuration': config,
              'profile_stages': args.profile_stages, 'scenario_filter':args.scenario,
              'point_collision_control':args.point_collision, 'frozen_scroll_control':args.freeze_scroll,
              'erased_loot_control': args.erase_loot, 'starved_effects_control': args.starve_effects,
              'frames': args.frames, 'warmup': args.warmup, 'forced_overload': args.overload or args.long_stall,
              'long_stall': args.long_stall,
              'forced_scroll_seam': args.scroll_seam,
              'tail_allowance_cycles': TAIL_ALLOWANCE, 'frame_cycles': PERIOD[model],
              'prg_sha256': hashlib.sha256(program.read_bytes()).hexdigest(),
              'scope': 'block-out renderer, collision probes, eight sprites, incremental HUD, tiny SID tone; not full game AI/music',
              'scenarios': [], 'pass': False}
    tail_allowance=1280 if config else TAIL_ALLOWANCE
    report['tail_allowance_cycles']=tail_allowance
    report['loot_visibility_probes']=[]
    if config:
        report['scope'] = 'character-grid actors, persistent ground items, frame-cycled sprite effects; prototype movement and pickup rules'
    if args.tier == 'sized':
        report['scope'] = 'mixed character footprints, 2x2 player, persistent 1x1/2x2 treasure, per-pixel X/Y camera, frame-cycled effects; scripted block-out'
    if args.tier in ('anchors','dungeon'):
        report['scope']=f'{args.creatures} persistent monsters, overlapping camera anchors, paused pans, frame-cycled projectiles'
    report['commit'] = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    report['dirty'] = bool(subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT))
    report['acme'] = subprocess.check_output([str(args.acme), '--version'], text=True).strip()
    vice_config = out / 'vice.ini'
    vice_config.write_text('[Version]\nConfigVersion=3.8\n\n[C64SC]\n')
    with socket.socket() as reservation:
        reservation.bind(('127.0.0.1', 0))
        port = reservation.getsockname()[1]
    command = [str(args.vice), '-config', str(vice_config), '-default', '+saveres', '+confirmonexit',
               '-model', 'ntsc' if model == 'ntsc' else 'c64', '-speed', '1000' if args.check_depths else '100', '+warp',
               '+autostart-warp', '-autostartprgmode', '1', '+sound', '-jamaction', '5',
               '-binarymonitor', '-binarymonitoraddress', f'ip4://127.0.0.1:{port}',
               '-logfile', str(out / 'vice.log'), '-autostart', str(program)]
    if args.check_play:
        # The monitor drives repeatable POT changes and PB4 clicks. Keep
        # the host pointer free throughout the automated run.
        command += ['-controlport1device', '3', '+mouse']
        # 143 room rolls, two starting coins and two starting bottles.
        config.update(items=147, logical_projectiles=16)
        report.update(profile='cavern-combat', frames=None, scope='town, inventory, procedural levels, 1351, combat, maps, SID and camera')
    if args.check_save:
        disk = out/'drive8'
        disk.mkdir(exist_ok=True)
        command += ['+drive8truedrive', '-virtualdev8', '-device8', '1', '-fs8', str(disk)]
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
    print(f'{model}: tier={args.tier}, camera={args.camera}, configuration={config}', flush=True)
    try:
        with (out / 'process.log').open('w') as log:
            process = subprocess.Popen(command, cwd=args.vice.parent, startupinfo=startup,
                                       stdout=log, stderr=log)
        deadline = time.monotonic() + (args.frames + args.warmup) * 8 / (50 if model == 'pal' else 59.826) * 2 + 60
        if args.check_play:
            # The four score repetitions alone take about 112 seconds at stock speed.
            deadline = time.monotonic() + (650 if args.check_depths else 300)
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
        if report['vice_speed_settings'] != {'Speed': 1000 if args.check_depths else 100, 'InitialWarpMode': 0, 'AutostartWarp': 0}:
            raise RuntimeError('Unexpected VICE speed/initial-warp/autostart-warp settings')
        if args.check_play:
            from walk_reference import verify
            if args.profile_work:
                monitor.work_probe = symbols['finish_work'], symbols['last_cycles']
            result = verify(monitor, symbols, model, out, PERIOD[model], tail_allowance, args.check_depths,
                            args.check_gear, args.check_balance, args.check_builds, args.check_campaign,
                            args.campaign_seed, args.field_supplies, args.check_save, args.restock)
            if args.profile_work:
                samples = monitor.work_cycles
                if not samples:
                    raise AssertionError('No frame timer samples at finish_work')
                (out / 'work.json').write_text(json.dumps(samples) + '\n')
                n = len(samples)
                result['work_profile'] = dict(samples=n, total=sum(samples),
                                              mean=round(sum(samples)/n, 1),
                                              p95=sorted(samples)[(95*n-1)//100])
            report['scenarios'].append(result)
            report['frames'] = result['frames']
            report['pass'] = True
            print(f"{model} {result['name']}: PASS | {result}", flush=True)
            return True
        monitor.checkpoint(symbols['scenario_checkpoint'])
        monitor.checkpoint(symbols['benchmark_done'])
        if args.tier in ('anchors','dungeon'):
            from anchor_reference import Tour
            tour=Tour(args.effects,dungeon=args.tier=='dungeon')
            monitor.checkpoint(symbols['a_checkpoint'])
        elif config:
            monitor.checkpoint(symbols['grid_loot_probe_checkpoint'])
        if args.composite_art:
            monitor.checkpoint(symbols['c_bank_probe_checkpoint'])
            monitor.checkpoint(symbols['c_hud_restored_checkpoint'])
            report['composite_bank_probes']=[]
            report['hud_restore_checks']=0
        scenario_started = time.monotonic()
        monitor.command(0xaa)
        for index, name in enumerate(names):
            if args.scenario is not None and index!=args.scenario:
                continue
            while True:
                pc = monitor.wait_stop()
                if args.composite_art and pc==symbols['c_hud_restored_checkpoint']:
                    expected=(ROOT / 'build/stress/assets/hud.bin').read_bytes()
                    if monitor.memory(0x7900,len(expected)) != expected:
                        raise AssertionError('Compressed HUD did not restore exactly')
                    if int.from_bytes(monitor.memory(symbols['dstptr'],2),'little') != 0x7f40:
                        raise AssertionError('Compressed HUD output pointer mismatch')
                    report['hud_restore_checks']+=1
                    monitor.command(0xaa)
                    continue
                if args.composite_art and pc==symbols['c_bank_probe_checkpoint']:
                    from sized_reference import verify_publication
                    report['composite_bank_probes'].append(verify_publication(monitor,symbols,config))
                    monitor.command(0xaa)
                    continue
                if args.tier in ('anchors','dungeon') and pc==symbols['a_checkpoint']:
                    previous=tour.transitions
                    tour.probe(monitor,symbols)
                    if args.tier=='dungeon' and tour.transitions!=previous and tour.transitions%12==0:
                        print(f'{model}: {tour.transitions} pans at frame {tour.frame}, '
                              f'{len(tour.visited)} anchors checked',flush=True)
                    monitor.command(0xaa)
                    continue
                if args.tier not in ('anchors','dungeon') and config and pc == symbols['grid_loot_probe_checkpoint']:
                    turn=int.from_bytes(monitor.memory(symbols['g_front_turn'],2),'little')
                    kind=monitor.memory(symbols['g_item_kind'],1)[0]
                    quantity=monitor.memory(symbols['g_item_qty'],1)[0]
                    if kind != 1 or quantity != 7:
                        raise AssertionError('Persistent ground item disappeared under a creature')
                    front=monitor.memory(symbols['front'],1)[0]
                    cx=monitor.memory(symbols['g_front_cx'],1)[0]
                    cy=monitor.memory(symbols['g_front_cy'],1)[0]
                    addr=((0x4000 if monitor.memory(symbols['c_bank_front'],1)[0]==2 else 0xc000)+front*1024 if config.get('composite_art') else (0xc000 if front==0 else 0xc800) if config.get('footprints') else (0x4400 if front==0 else 0x5400))+(24-cy+2)*40+14-cx+(3 if config.get('footprints') else 4)
                    char=monitor.memory(addr,1)[0]
                    expected_char=146 if turn==1 else 148
                    if config.get('composite_art'):
                        from composite_art import definition
                        _,maps,pairs=definition()
                        expected_char=maps[1 if turn==1 else 4][0][0]
                        char=pairs[char][0]
                    elif config.get('footprints'):
                        expected_char=3 if turn==1 else 6
                        char=(char-128)//9
                    if turn not in (1,2) or char!=expected_char:
                        raise AssertionError('Ground item did not reappear after creature movement')
                    report['loot_visibility_probes'].append(dict(turn=turn,covered=turn==1,character=char,kind=kind,quantity=quantity))
                    monitor.command(0xaa)
                    continue
                break
            scenario_wall = time.monotonic() - scenario_started
            if pc != symbols['scenario_checkpoint']:
                raise RuntimeError(f'Unexpected stop at ${pc:04x}; expected scenario checkpoint')
            data = monitor.memory(0x3c00, 288)
            if data[:5] != b'D64B\x01' or data[13] != index or data[5] != int(model == 'pal') or data[14] != int(config is not None):
                raise RuntimeError('Invalid or out-of-sequence benchmark result')
            raw = data[32 + index * 32:64 + index * 32]
            measured, misses, late, worst, checksum = struct.unpack_from('<5H', raw)
            elapsed, completed = struct.unpack_from('<HH', raw, 11)
            step, hud, collisions = struct.unpack_from('<HHH', raw, 18)
            min_interval, max_interval, rendered = struct.unpack_from('<HHH', raw, 24)
            expected_x, expected_y, expected_sum = expected_state(index, args.warmup, args.frames, config is not None, args.camera, args.step_period)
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
            budget = worst + tail_allowance
            late_publications=int.from_bytes(monitor.memory(symbols['c_late_publications'],2),'little') if args.composite_art else 0
            if late_publications:
                errors.append(f'{late_publications} late color/matrix publications')
            if budget > PERIOD[model] * .9:
                errors.append('less than 10% frame reserve')
            if args.tier in ('anchors','dungeon'):
                info=tour.finish(monitor,symbols,args.frames+args.warmup,out,verify_split_pixels)
                item=dict(name=name,frames=measured,elapsed_frames=elapsed,completed_frames=completed,
                          missed_frames=misses,late_splits=late,worst_work_cycles=worst,
                          budgeted_cycles=budget,reserve_percent=round(100*(1-budget/PERIOD[model]),2),
                          video_frame_interval_cycles=[min_interval,max_interval],errors=errors,**info)
                item['pass']=not errors
                report['scenarios'].append(item)
                status='PASS' if not errors else 'FAIL'
                print(f"{model} {name}: {status} | {info['monsters_moved']} monsters moved | "
                      f"{info['transitions']} pans | {worst} cycles | {item['reserve_percent']}% reserve | "
                      f"misses {misses}, late splits {late}",flush=True)
                monitor.command(0xaa)
                continue
            if (raw[15], raw[16], checksum) != (expected_x, expected_y, expected_sum):
                errors.append('scripted movement/checksum mismatch')
            expected_hud = step if index >= 6 else max(0, step - 7)
            if args.composite_art: expected_hud=max(0,(step-2)//8+1)
            if step != args.frames + args.warmup or rendered != step or hud != expected_hud or raw[10] > 8:
                errors.append('engine progress or HUD service latency mismatch')
            # Map service runs every eighth update, so its marker can lag seven frames.
            if args.profile_stages:
                times=struct.unpack('<5H',monitor.memory(symbols['g_stamps'],10))
                print('stage diagnostic',[(times[i]-times[i+1])&65535 for i in range(4)],flush=True)
                if args.composite_art:
                    extra=struct.unpack('<2H',monitor.memory(symbols['g_stamps']+10,4))
                    print('color build cycles',(extra[0]-extra[1])&65535,flush=True)
                    print('peak full step',int.from_bytes(monitor.memory(symbols['c_peak_step'],2),'little'),flush=True)
                if config.get('footprints'):
                    times=struct.unpack('<5H',monitor.memory(symbols['s_peak_stamps'],10))
                    print('peak step',monitor.memory(symbols['s_peak_step'],1)[0],[(times[i]-times[i+1])&65535 for i in range(4)],flush=True)
            view_hash = verify_view(monitor, (expected_x, expected_y), index, step, symbols, config, args.camera)
            actor_hash = hashlib.sha256(monitor.memory(symbols['actor_x'], 32)).hexdigest()
            display = monitor.screenshot(out / f'{index}-{name}.png')
            monitor.current_scenario=index
            monitor.current_step=step
            monitor.current_config=config
            split_check = verify_split_pixels(monitor, symbols)
            item = {'name': name, 'frames': measured, 'elapsed_frames': elapsed, 'completed_frames': completed,
                    'missed_frames': misses, 'late_splits': late, 'worst_work_cycles': worst,
                    'budgeted_cycles': budget, 'reserve_percent': round(100 * (1 - budget / PERIOD[model]), 2),
                    'checksum': checksum, 'view_sha256': view_hash, 'actor_sha256': actor_hash, 'max_ui_age_frames': raw[10]*(8 if args.composite_art else 1),
                    'collisions': collisions, 'display': display, 'pass': not errors, 'errors': errors}
            item['video_frame_interval_cycles'] = [min_interval, max_interval]
            if args.composite_art: item['late_publications']=late_publications
            item['wall_seconds'] = round(scenario_wall, 3)
            item['split_pixel_check'] = split_check
            if config:
                item['characters'] = monitor.grid_result
            if args.composite_art:
                item['peak_work_step']=int.from_bytes(monitor.memory(symbols['c_peak_step'],2),'little')
            if args.profile_stages:
                times=struct.unpack('<5H',monitor.memory(symbols['g_stamps'],10))
                item['stage_cycles']=dict(zip(('movement','effects','board-service','hud'),
                                              ((times[i]-times[i+1])&65535 for i in range(4))))
                print(item['stage_cycles'],flush=True)
            report['scenarios'].append(item)
            print(f'{model} {name}: {"PASS" if not errors else "FAIL"} | worst {worst} cycles | '
                  f'reserve {item["reserve_percent"]}% | misses {misses}, late splits {late}', flush=True)
            (out / 'results.json').write_text(json.dumps(report, indent=2) + '\n')
            scenario_started = time.monotonic()
            monitor.command(0xaa)
        if monitor.wait_stop() != symbols['benchmark_done'] or monitor.memory(0x3c0c, 1) != b'\x02':
            raise RuntimeError('Missing final completion marker')
        report['pass'] = all(x['pass'] for x in report['scenarios'])
        if config and args.scenario in (None,1) and [p['covered'] for p in report['loot_visibility_probes']] != [True,False]:
            raise AssertionError('Missing covered/restored treasure publication checks')
        if args.composite_art and args.scenario in (None,7) and sorted(p['phase'] for p in report['composite_bank_probes'])!=list(range(8)):
            raise AssertionError('Missing composite pixel-phase publication probes')
        baseline_path = args.baseline
        if not baseline_path and not args.no_baseline and not args.profile_stages and args.scenario is None and args.frames == 600 and args.warmup == 120:
            prefix = f'{"composite" if args.composite_art else args.tier}-c{args.creatures}-e{args.effects}-i{args.items}-s{args.step_period}-{args.camera}' if config else 'blockout'
            candidate = ROOT / 'tests' / 'baselines' / f'{prefix}-{model}-quick.json'
            if candidate.exists():
                baseline_path = candidate
        if baseline_path:
            baseline = json.loads(baseline_path.read_text())
            if baseline.get('tier', 'base') != args.tier or baseline.get('camera', 'scroll') != args.camera or baseline.get('configuration') != config:
                raise ValueError('Baseline workload configuration differs from this run')
            if baseline.get('profile_stages',False)!=args.profile_stages:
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
                if current['actor_sha256'] != previous.get('actor_sha256', current['actor_sha256']):
                    current['errors'].append('actor state differs from accepted baseline')
                    current['pass'] = False
                    report['pass'] = False
                if config and current['characters']['state_sha256'] != previous['characters']['state_sha256']:
                    current['errors'].append('character/item/effect state differs from baseline')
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
    parser.add_argument('--tier', choices=('base','characters','sized','anchors','dungeon'), default='base')
    parser.add_argument('--composite-art', action='store_true')
    parser.add_argument('--repeat-composite', action='store_true', help='negative control: repeat one tile across an object')
    parser.add_argument('--wrong-composite-color', action='store_true', help='negative control: paint all objects white')
    parser.add_argument('--camera', choices=('fixed','grid','scroll'))
    parser.add_argument('--creatures', type=int)
    parser.add_argument('--effects', type=int)
    parser.add_argument('--items', type=int)
    parser.add_argument('--step-period', type=int, choices=(8,16,32), default=8)
    parser.add_argument('--erase-loot', action='store_true', help='negative control: creatures delete covered treasure')
    parser.add_argument('--starve-effects', action='store_true', help='negative control: never rotate effect sprite slots')
    parser.add_argument('--profile-stages', action='store_true')
    parser.add_argument('--point-collision', action='store_true', help='negative control: check only the footprint anchor')
    parser.add_argument('--freeze-scroll', action='store_true', help='negative control: freeze vertical pixel phase')
    parser.add_argument('--full', action='store_true', help='18,000 measured + 300 warmup frames per scenario')
    parser.add_argument('--frames', type=int)
    parser.add_argument('--scenario', type=int, choices=range(8), help='single-scenario diagnostic; not acceptance')
    parser.add_argument('--warmup', type=int)
    parser.add_argument('--visible', action='store_true')
    parser.add_argument('--dev', action='store_true', help='play with +/- travel and in-place resurrection for testing')
    parser.add_argument('--check-save', choices=['write','read','reject'],
                        help='test native drive 8 checkpoints in a private test folder')
    parser.add_argument('--check-builds', action='store_true', help='compare five builds across six levels in accelerated VICE')
    parser.add_argument('--campaign-seed', type=lambda s:int(s,0), default=0x4213,
                        help='nonzero 16-bit map and encounter seed for --check-campaign')
    parser.add_argument('--restock', action='store_true',
                        help='spend sampled gold on missing potions before floor 16')
    parser.add_argument('--field-supplies', action='store_true',
                        help='sample partial loot collection and deplete potions between floors')
    parser.add_argument('--check-campaign', nargs='?', const=48, type=int, metavar='KILLS',
                        help='verify XP and gear across 15 floors with 1-128 staged kills per floor (default 48)')
    parser.add_argument('--check-balance', action='store_true', help='stage full-health boss fights in accelerated VICE')
    parser.add_argument('--check-gear', action='store_true', help='exercise gear, drops and powers in accelerated VICE')
    parser.add_argument('--check-depths', action='store_true', help='tour all floors and test monster tactics in accelerated VICE')
    parser.add_argument('--profile-work', action='store_true',
                        help='sample the CIA timer at playable test checkpoints into work.json')
    parser.add_argument('--check-play', action='store_true', help='run automated combat, 1351, exploration and timing checks on the playable PRG')
    parser.add_argument('--save-dir', type=Path, help='drive 8 directory for interactive play (default .local/saves)')
    parser.add_argument('--play', action='store_true', help='interactive dungeon with WASD and 1-6, no timed finish')
    parser.add_argument('--overload', action='store_true', help='negative control: must return failure')
    parser.add_argument('--long-stall', action='store_true', help='negative control exceeding a 16-bit timer period')
    parser.add_argument('--scroll-seam', action='store_true', help='negative control: late scroll register write')
    parser.add_argument('--build-only', action='store_true')
    parser.add_argument('--watchdog-seconds', type=float, help='override watchdog, useful for failure-path checks')
    parser.add_argument('--baseline', type=Path)
    parser.add_argument('--no-baseline', action='store_true', help='skip automatic accepted-baseline comparison')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if not 0 < args.campaign_seed <= 65535:
        parser.error('--campaign-seed must be between 1 and 65535')
    if args.restock:
        args.field_supplies = True
    if args.field_supplies and not args.check_campaign:
        parser.error('--field-supplies requires --check-campaign')
    if args.check_campaign is not None and not 1 <= args.check_campaign <= 128:
        parser.error('--check-campaign takes 1 to 128 distinct kills per floor')
    accelerated = [name for name in ('balance', 'builds', 'campaign', 'gear', 'depths', 'save')
                   if getattr(args, 'check_' + name)]
    if len(accelerated) > 1:
        parser.error('Run each accelerated gameplay check separately')
    if accelerated:
        args.check_depths = True
        name = 'depth' if accelerated[0] == 'depths' else accelerated[0]
        args.output = args.output or ROOT / 'build' / (name + '-check')
        if args.check_play:
            parser.error('Run --check-play separately at stock speed')
        args.check_play = True
    if args.check_play:
        if args.play or args.build_only:
            parser.error('--check-play runs the playable build automatically. Omit --play and --build-only.')
        args.play = True
        args.output = args.output or ROOT / 'build' / 'walk-check'
    if args.profile_work and not args.check_play:
        parser.error('--profile-work requires a playable --check-* test')
    if args.save_dir and (not args.play or args.check_play or args.build_only):
        parser.error('--save-dir requires interactive play')
    if args.dev and (not args.play or args.check_play):
        parser.error('--dev requires interactive play')
    if args.play:
        if (args.tier != 'dungeon' or args.effects is not None or args.frames is not None
                or args.warmup is not None or args.full or args.baseline or args.overload
                or args.long_stall or args.starve_effects or args.scroll_seam):
            parser.error('--play requires --tier dungeon and uses its own input and effects')
        if args.model == 'both' and not (args.build_only or args.check_play):
            parser.error('Choose one video model to play, or use --build-only for both')
        args.effects = 8
        args.output = args.output or ROOT / 'build' / 'walk'
    if args.tier in ('anchors','dungeon'):
        population,drops=(255,144) if args.tier=='dungeon' else (100,12)
        if (args.creatures not in (None,population) or args.items not in (None,drops)
                or args.scenario is not None or args.camera is not None or args.step_period not in (8,32)
                or args.profile_stages or args.erase_loot):
            parser.error(f'{args.tier} uses a single scripted route, {population} monsters, {drops} drops and a 32-tick schedule')
        if args.effects is not None and not 8 <= args.effects <= 32:
            parser.error('Anchor workload supports 8..32 projectiles')
        if args.frames is None and not args.full:
            if args.tier=='dungeon':
                from dungeon_level import TOUR_FRAMES
                args.frames=TOUR_FRAMES
            else:
                args.frames=1000
        if args.warmup is None:
            args.warmup=32
        args.camera='anchors'
        if args.effects is None:
            args.effects=32
        args.creatures=population
        args.items=drops
        args.scenario=0
        args.step_period=32
    args.creatures=args.creatures if args.creatures is not None else (3 if args.composite_art else 8)
    args.effects=args.effects if args.effects is not None else (8 if args.composite_art else 16)
    args.items=args.items if args.items is not None else (4 if args.composite_art else 16)
    if args.composite_art and (args.creatures>3 or args.items>8):
        parser.error('Composite prototype currently supports up to 3 creatures and 8 items')
    if args.composite_art and args.creatures+args.items+1>8:
        parser.error('Composite prototype supports eight actor/item records total, including the player')
    if args.composite_art and args.tier != 'sized':
        parser.error('Composite art requires --tier sized')
    if (args.repeat_composite or args.wrong_composite_color) and not args.composite_art:
        parser.error('Composite fault controls require --composite-art')
    args.camera = args.camera or ('grid' if args.tier == 'characters' else 'scroll')
    if (args.point_collision or args.freeze_scroll) and args.tier != 'sized':
        parser.error('Footprint/scroll fault controls require --tier sized')
    if args.tier == 'sized':
        if args.erase_loot:
            parser.error('Use the character tier for the erased-loot control')
        if args.step_period not in (8,32):
            parser.error('Sized tier uses staggered actor turns over 32 frames')
        args.step_period = 32
        if args.creatures > 8:
            parser.error('Sized tier currently supports at most 8 creatures')
        if args.camera != 'scroll':
            parser.error('Sized tier currently uses the smooth scroll camera')
    if args.tier not in ('anchors','dungeon') and not (
            1 <= args.creatures <= 31 and 1 <= args.effects <= 32 and 4 <= args.items <= 32):
        parser.error('Supported limits: 1..31 creatures, 1..32 effects, 4..32 item entries')
    if args.composite_art and args.effects > 24:
        parser.error('Composite effect state currently supports at most 24 effects')
    if args.tier == 'base' and (args.camera != 'scroll' or args.erase_loot or args.starve_effects or args.profile_stages or (args.creatures,args.effects,args.items,args.step_period)!=(8,16,16,8)):
        parser.error('Grid configuration and controls require --tier characters')
    if args.tier == 'characters' and args.camera == 'scroll':
        parser.error('Characters support --camera fixed or grid (8-pixel steps)')
    if args.tier == 'characters' and args.step_period < 8:
        parser.error('Board preparation needs a step period of at least 8 frames')
    if args.starve_effects and args.effects <= 8:
        parser.error('Starvation control needs more than eight effects')
    args.frames = args.frames if args.frames is not None else (18000 if args.full else 600)
    args.warmup = args.warmup if args.warmup is not None else (300 if args.full else 120)
    if args.tier != 'base':
        minimum=33 if args.tier=='dungeon' else 2*args.step_period+3+(args.items+15)//16+(args.creatures+16)//16
        if args.frames+args.warmup < minimum:
            parser.error(f'Character suite needs at least {minimum} total frames to check treasure cover/reveal')
    if not 1 <= args.frames <= 60000 or not 1 <= args.warmup <= 1000 or args.frames + args.warmup > 65535:
        parser.error('Frames must be 1..60000 and warmup 1..1000, totaling at most 65535')
    if args.baseline and args.scenario is not None:
        parser.error('Single-scenario diagnostics cannot use acceptance baselines')
    if args.baseline and args.model == 'both':
        parser.error('Compare one model per baseline')
    if args.baseline and args.no_baseline:
        parser.error('Choose baseline or no-baseline, not both')
    if args.watchdog_seconds is not None and args.watchdog_seconds <= 0:
        parser.error('Watchdog must be positive')
    args.acme, args.vice = args.acme.resolve(), args.vice.resolve()
    root = (args.output or ROOT / 'build' / 'stress' / time.strftime('%Y%m%d-%H%M%S')).resolve()
    success = True
    for model in ('ntsc', 'pal') if args.model == 'both' else (args.model,):
        out = root / model
        if args.build_only or (args.play and not args.check_play):
            out.mkdir(parents=True, exist_ok=True)
            build(args, model, out)
            program = out / ('walk.prg' if args.play else 'stress.prg')
            print(program)
            if args.play and not args.build_only:
                # Keep the user's VICE keyboard layout. No monitor, watchdog
                # or private configuration file is needed to play.
                disk = (args.save_dir or ROOT/'.local'/'saves').resolve()
                disk.mkdir(exist_ok=True, parents=True)
                print(f'Drive 8 for CINDER05: {disk}')
                subprocess.Popen([str(args.vice), '+saveres', '-debugcart', '+drive8truedrive',
                                  '-virtualdev8', '-device8', '1', '-fs8', str(disk), '-model',
                                  'ntsc' if model == 'ntsc' else 'c64',
                                  '-speed', '100', '+warp', '-autostartprgmode', '1',
                                  '-controlport1device', '3', '-mouse', '-sound',
                                  '-autostart', str(program)], cwd=args.vice.parent)
        else:
            success = run_model(args, model, out) and success
    print(f'Results: {root}', flush=True)
    return 0 if success else 1


if __name__ == '__main__':
    sys.exit(main())
