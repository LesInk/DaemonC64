"""Frame-by-frame VICE checks against the ordinary interactive walk.prg."""
import struct


def verify(monitor, symbols, model, out):
    half = 25 if model == 'pal' else 30
    stop = symbols['finish_work']

    def read(name, size=1):
        return int.from_bytes(monitor.memory(symbols[name], size), 'little')

    def write(address, data):
        # Use RAM for game state and CPU-visible I/O for the CIA pins.
        if isinstance(address, str):
            address = symbols[address]
        if isinstance(data, int):
            data = bytes([data])
        bank = 0 if 0xd000 <= address < 0xe000 else 1
        request = struct.pack('<BHHBH', 0, address, address+len(data)-1, 0, bank)
        monitor.command(2, request+data)

    def advance(count=1):
        for _ in range(count):
            monitor.command(0xaa)
            if monitor.wait_stop() != stop:
                raise AssertionError('Unexpected monitor stop during walk test')

    def expect(name, value, size=1):
        actual = read(name, size)
        if actual != value:
            raise AssertionError(f"Frame {read('step_count',2)}: {name} = {actual}, expected {value}")

    def point(x, y):
        write('mouse_x', struct.pack('<HB', x, y))
        advance()

    def header():
        return monitor.memory(0x4400, 20)

    monitor.checkpoint(stop)
    advance(36)
    if monitor.resource_int('JoyPort1Device') != 3:
        raise AssertionError('Expected 1351 on control port 1')

    # Change the previous 6-bit samples to simulate relative movement
    # without relying on host cursor speed, keyboard mapping or window focus.
    px, py = monitor.memory(symbols['mouse_pot'], 2)
    write('mouse_pot', bytes([(px-42) & 126, (py+26) & 126]))
    advance()
    expect('mouse_x', 181, 2)
    expect('mouse_y', 101)
    write('mouse_pot', bytes([(px+36) & 126, (py-38) & 126]))
    advance()
    expect('mouse_x', 163, 2)
    expect('mouse_y', 82)

    # Check the actual sprite pixels above, below and across both splits.
    # Capture after two full publications to avoid mixing adjacent frames.
    ox, oy = (140, 50 if model == 'pal' else 31)
    for x,y in ((300,7), (150,16), (230,92), (272,160), (24,182)):
        point(x,y)
        advance(3)
        monitor.screenshot(out/f'cursor-{y}.png')
        width, _, _, _, pixels = monitor.last_display
        center = (oy+y)*width+ox+x
        for distance in (-7,-4,4,7):
            if pixels[center+distance] != 1 or pixels[center+width*distance] != 1:
                raise AssertionError(f'Missing cursor pixels at {x},{y} offset {distance}')

    expect('mouse_target', 7)
    if b'100 / 100' not in header():
        raise AssertionError('Health readout missing')
    point(79,64)
    expect('mouse_target', 11)  # center of the 2x2 knight
    point(24,182)
    write('health', 40)
    advance(16)
    expect('orb_rows', 10)
    if b'40 / 100' not in header():
        raise AssertionError('Stale health value')
    advance(half-16)
    if header() != monitor.memory(symbols['title'],20):
        raise AssertionError('Hover text did not expire after half a second')
    write('health', 100)
    point(203,54)
    write('mana_clock', half)
    remaining = 100
    for index,cost in enumerate((5,8,12,16,16,24)):
        point(67+24*index,186)
        expect('mouse_target', index+1)
        # Ground PB4 for two frames to simulate holding the left button.
        # Restoring DDRB to input releases it. Only one cast should fire.
        write(0xdc01, 0xef)
        write(0xdc03, 16)
        advance(2)
        write(0xdc03, 0)
        advance()
        remaining -= cost
        expect('mana', remaining)
        expect('walk_power', index)
        expect('selected_skill', index)
        if index == 0:
            # Three ticks from (48,48) toward (172,38), rounded to pixels.
            expect('g_fx_x', 57)
            expect('g_fx_y', 47)
    expect('orb_rows', 25)
    write('mana_clock', half)
    point(240,182)
    advance(half-2)
    expect('mana', remaining)
    advance()
    expect('mana', remaining+1)
    rows = monitor.memory(symbols['orb_rows'],2)
    if rows != bytes([25, (remaining+4)//4]):
        raise AssertionError(f'Unexpected health and mana levels {list(rows)}')
    write('walk_cast', 6)
    advance()
    expect('hud_target', 19)
    expect('mana', remaining+1)

    # Feed repeated southward steps while moving the cursor across the
    # HUD during a camera transition. The camera and world run unmodified.
    for _ in range(48):
        write('walk_tap', 2)
        advance(8)
        if read('a_mode'):
            break
    else:
        raise AssertionError('No camera transition reached')
    point(295,188)
    advance(48)
    if not read('a_transitions',2):
        raise AssertionError('Pan did not complete')
    expect('a_fault',0)
    expect('misses',0,2)
    expect('late_splits',0,2)
    return dict(name='walk-input', frames=read('measured',2), powers=6,
                worst_work_cycles=read('max_cycles',2), missed_frames=0,
                late_splits=0, **{'pass': True})
