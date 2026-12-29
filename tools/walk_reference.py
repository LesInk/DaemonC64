"""Frame-by-frame VICE checks against the ordinary interactive walk.prg."""
import json
from pathlib import Path
import struct

from depth_reference import verify_instruments


def verify(monitor, symbols, model, out, period, allowance, depths=False, gear=False,
           balance=False, builds=False, campaign=False, campaign_seed=0x4213, field_supplies=False, save=None, restock=False):
    half = 25 if model == 'pal' else 30
    stop = symbols['finish_work']

    def read(name, size=1):
        return int.from_bytes(monitor.memory(symbols[name], size, 1), 'little')

    def write(address, data):
        # Use RAM for game state and CPU-visible I/O for the CIA pins.
        # Named state can live under the VIC/SID window. Always use
        # the RAM bank there. Only explicit I/O addresses drive hardware.
        named = isinstance(address, str)
        if named:
            address = symbols[address]
        if isinstance(data, int):
            data = bytes([data])
        bank = 0 if not named and 0xd000 <= address < 0xe000 else 1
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

    # The opening uses RAM which becomes the dungeon after starting.
    splash = monitor.checkpoint(symbols['title_poll'])
    def splash_frame(key=0):
        if key:
            write('title_key',key)
        monitor.command(0xaa)
        if monitor.wait_stop()!=symbols['title_poll']:
            raise AssertionError('Unexpected stop during title input')
    splash_frame()
    splash_frame()
    # Check the displayed pixels, including the C64 V (screen code 22),
    # on the same row as ESC MENU and the changing F3 difficulty.
    version = bytes([22]) + (Path(__file__).resolve().parents[1] / 'VERSION').read_bytes().rstrip(b'\r\n')
    font = monitor.memory(0x4800, 512, 1)
    badge = b''.join(font[c*8:c*8+8] for c in version)
    def check_version():
        cell = 21*40 + 31
        if (monitor.memory(0xa000 + 8*cell, len(badge), 1) != badge or
                monitor.memory(0x8c00 + cell, len(version), 1) != bytes([0xc0])*len(version)):
            raise AssertionError('Title version pixels or colors changed')
    check_version()
    # Read the rendered crosshair and its black outline from the VIC.
    # At X=239 only the white sprite has crossed the 9-bit boundary.
    ox, oy = (140, 50 if model == 'pal' else 31)
    def check_pointer(name, x, y):
        splash_frame()
        monitor.screenshot(out/name)
        width, _, _, _, pixels = monitor.last_display
        center = (oy+y)*width+ox+x
        for arm,side in ((1,width),(width,1)):
            for distance in (-7,-4,4,7):
                p = center + distance*arm
                if (pixels[p-side],pixels[p],pixels[p+side]) != (0,1,0):
                    raise AssertionError(f'Title pointer missing at {x},{y} offset {distance}')
    check_pointer('title.png',160,88)
    hint = 'ALT+M MOUSE GRAB'
    glyphs = b''.join(font[(ord(c)&63)*8:(ord(c)&63)*8+8] for c in hint)
    if monitor.memory(0xa000+23*320+20*8,len(glyphs),1)!=glyphs:
        raise AssertionError('Missing mouse capture hint')
    px,py = monitor.memory(symbols['mouse_pot'],2)
    write('mouse_pot', bytes([(px-42)&126,(py+26)&126]))
    splash_frame()
    expect('mouse_x',181,2)
    expect('mouse_y',101)
    write('mouse_x',struct.pack('<HB',239,120))
    splash_frame()
    check_pointer('title-outline.png',239,120)
    write('mouse_x',struct.pack('<HB',160,88))
    splash_frame()
    expect('song',3)
    verify_instruments(monitor, symbols, 3)
    if read('music_index')==255:
        raise AssertionError('No SID tick on the title')
    if gear:
        # Enter the boot-only menu, click the ordinary controls, cancel
        # an exit, and verify the bitmap survives a complete round trip.
        menu_pc=symbols['title_menu_poll']
        menu_break=monitor.checkpoint(menu_pc)
        def menu_frame(col=None,row=None,esc=False):
            if col is not None:
                write('mouse_x',struct.pack('<HB',35+col*8,20+row*8))
                write('mouse_click',16)
            if esc:
                write('panel_keys',4)
            monitor.command(0xaa)
            if monitor.wait_stop()!=menu_pc:
                raise AssertionError('Title options closed unexpectedly')
        before=monitor.memory(0xa000,8000,1)
        write('title_key',128)
        menu_frame()
        menu_frame()
        expect('panel',4)
        monitor.screenshot(out/'title-settings.png')
        # The two disk rows in the pause menu are hidden at the title.
        for row in (1,3):
            menu_frame(12,row)
            expect('panel',4)
        menu_frame(10,5)
        expect('master',10)
        menu_frame(20,5)
        expect('master',11)
        for row,name in ((7,'music_on'),(9,'smooth')):
            menu_frame(12,row)
            expect(name,0)
            menu_frame(12,row)
            expect(name,1)
        menu_frame(12,15)
        expect('panel',5)
        expect('save_prompt',3)
        menu_frame(esc=True)
        expect('panel',4)
        write('panel_keys',4)
        monitor.command(0x13,menu_break[:4])
        splash_frame()
        expect('panel',0)
        if before!=monitor.memory(0xa000,8000,1):
            raise AssertionError('Options overwrote the title bitmap')
        write('mouse_x',struct.pack('<HB',160,88))
        start=read('music_index')
        for _ in range(half*3):
            splash_frame()
        expect('music_index', (start+3)&255)
        check_pointer('title-back.png',160,88)
    for mode in (2,0,1):
        splash_frame(32)
        expect('difficulty',mode)
        check_version()
    if save=='reject':
        splash_frame(64)
        expect('loaded',0)
        monitor.screenshot(out/'rejected.png')
        splash_frame(32)
        splash_frame(32)
        expect('difficulty',0)
    if save=='write':
        splash_frame(32)
        expect('difficulty',2)
    if gear:
        # Hold fire over the first shop item through the title transition.
        # A click that starts the game must not buy a sword as well.
        write('mouse_x',struct.pack('<HB',67,36))
        write(0xdc01,239)
        write(0xdc03,16)
    else:
        write('title_key',64 if save=='read' else 2)
    monitor.command(0x13,splash[:4])
    if save=='read':
        event=monitor.checkpoint(symbols['read_error'])
        monitor.command(0xaa)
        if monitor.wait_stop()!=symbols['read_error']:
            raise AssertionError('Load did not reach file close')
        monitor.command(0x13,event[:4])
        if not read('loaded'):
            raise AssertionError(f"Rejected valid save, status={monitor.memory(0x90,1).hex()}, "
                                 f"pointer={monitor.memory(0xfb,4).hex()}, "
                                 f"metadata={monitor.memory(0x6700,36,1).hex()}")
    frame_break = monitor.checkpoint(stop)
    advance(36)
    if gear:
        expect('panel',6)
        expect('gold',20,3)
        write(0xdc03,0)
        write('mouse_x',struct.pack('<HB',160,88))
    # Make accidental writes into extension space visible. Use the current
    # link boundaries so adding code or data shortens the guard automatically.
    guards = {}
    gaps = json.loads((out / 'memory.json').read_text())['gaps']
    for label, gap in gaps.items():
        if gap['bytes']:
            free = symbols[label]
            guards[free] = bytes([0xa5]) * gap['bytes']
            # A named destination selects RAM even in the I/O window.
            write(label, guards[free])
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
    for x,y in ((300,7), (150,16), (230,92), (272,160), (24,182)):
        point(x,y)
        advance(3)
        monitor.screenshot(out/f'cursor-{y}.png')
        width, _, _, _, pixels = monitor.last_display
        center = (oy+y)*width+ox+x
        for distance in (-7,-4,4,7):
            if pixels[center+distance] != 1 or pixels[center+width*distance] != 1:
                raise AssertionError(f'Missing cursor pixels at {x},{y} offset {distance}')

    def click(hold=1, right=False):
        # Drive the CIA input pin to ground until the requested release.
        mask=1 if right else 16
        write(0xdc01,255-mask)
        write(0xdc03,mask)
        advance(hold)
        write(0xdc03,0)
        advance()

    def plane(name,n=16):
        return monitor.memory(symbols[name],n,1)

    if read('music_index')==255:
        raise AssertionError('Background track did not start')
    def button(col,row):
        point(35+col*8,20+row*8)
        click()
        advance(14)

    def descend(seed):
        point(91,148)
        click()
        advance(14)
        expect('generating',1)
        write('seed',struct.pack('<H',seed))
        point(250,8)
        advance(60)
        monitor.screenshot(out/'generating.png')
        width, _, _, _, pixels = monitor.last_display
        if header()[:14] != bytes((7,5,14,5,18,1,20,9,14,7,32,46,46,46)):
            raise AssertionError('Missing GENERATING header')
        for y in range(16,160):
            start=(oy+y)*width+ox
            if any(pixels[start:start+320]):
                raise AssertionError(f'Non-black pixel in GENERATING row {y}')
        advance(234)
        expect('town_ready',1)
        expect('generating',0)
        expect('a_fault',0)
        expect('misses',0,2)

    def escape():
        # PB7 with the RUN/STOP column selected (VICE maps ESC here).
        write(0xdc01,127)
        write(0xdc03,128)
        advance(2)
        write(0xdc03,0)
        advance(14)

    def sheet(number):
        # Exercise the real paint/restore code and CIA mouse input.
        # Host key bindings are also checked in a visible GTK session.
        write('panel',number)
        write('repaint',1)
        advance(14)
        expect('repaint',0)

    def verify_floor():
        # Ignore mobile occupants and loot when checking the bare layout.
        world=monitor.memory(0x8000,16384,1)
        for pos,steps in ((2,(28,32,34,36)),(121,(29,33,35,37))):
            if tuple(world[129*pos+i] for i in (0,1,128,129))!=steps:
                raise AssertionError(f'Broken 2x2 stairs at {pos}')
        valid={(x,y) for x in range(127) for y in range(127)
               if all(world[128*y+x+k] not in (1,31) for k in (0,1,128,129))}
        seen={(5,5)}
        todo=list(seen)
        while todo:
            x,y=todo.pop()
            for point in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                if point in valid and point not in seen:
                    seen.add(point)
                    todo.append(point)
        centers = plane('axis',12)
        if depths and any((x-1,y-1) not in seen for x in centers for y in centers):
            raise AssertionError(f"Unreachable room on floor {read('depth')}")
        if (122,122) not in seen or len(seen)<(4000 if read('room_style') else 7000):
            raise AssertionError(f'Unreachable dungeon exit or undersized floor ({len(seen)})')
        ids=set()
        heads=plane('row_heads',128)
        links=plane('actor_next',256)
        xs,ys,sizes=(plane(k,256) for k in ('a_x','a_y','a_size'))
        occupied=set()
        for row,actor in enumerate(heads):
            while actor:
                if actor in ids or ys[actor]!=row:
                    raise AssertionError('Invalid generated actor link')
                ids.add(actor)
                for y in range(row,row+sizes[actor]):
                    for x in range(xs[actor],xs[actor]+sizes[actor]):
                        if (x,y) in occupied or world[128*y+x] not in (*range(4,17),25):
                            raise AssertionError(f'Invalid actor footprint {actor} at {x},{y}')
                        occupied.add((x,y))
                actor=links[actor]
        if len(ids)!=255:
            raise AssertionError('Expected 255 generated monsters')
        return world

    # Stage a flat room between frames without replacing movement,
    # combat, the VIC display, IRQs or the timing counters.
    def arena(actor=0, x=0, y=5, items=()):
        world=bytearray([1])*0x4000
        for row in range(2,17):
            world[row*128+2:row*128+31]=bytes(29)
        for col,row,tile in items:
            world[row*128+col]=tile
        def stamp(col,row,shape):
            for dy,line in enumerate(shape):
                start=(row+dy)*128+col
                world[start:start+len(line)]=bytes(line)
        stamp(5,5,((2,3),(4,5)))
        write(0x400,bytes(0x250))
        write('enemy_hp',bytes([20])+bytes(255))
        write('enemy_phase',bytes(512))
        write(0xf400,bytes(4*256+5*32))
        write('a_x',5)
        write('a_y',5)
        if actor:
            shape={1:((7,8),(4,5)),2:((6,),),9:((9,10,11),(12,13,14),(15,25,16))}
            stamp(x,y,shape[actor])
            write(symbols['a_x']+actor,x)
            write(symbols['a_y']+actor,y)
            write(symbols['enemy_hp']+actor,{1:10,2:4,9:24}[actor])
            write(symbols['row_heads']+y,actor)
        write(0x8000,world)
        for key in ('coarse_x','coarse_y','a_anchor','a_mode','walk_auto',
                    'walk_cast','walk_tap','walk_power','shot_cursor','hud_time',
                    'invincible','fx_priority','fx_pending','fx_time',
                    'player_flash','portal_live','portal_trip','return_glow'):
            write(key,0)
        write('a_play',bytes(2))
        write('a_cursor',actor or 1)
        write('chill',0)
        write('ember_count',0)
        write('burn_x',bytes(128))
        write('health',20)
        write('mana',100)
        write('mana_clock',half)
        write('potions',bytes((2,2)))

    def live():
        return [kind for kind,life in zip(plane('shot_type'),plane('shot_life')) if life]

    def report(name):
        expect('misses',0,2)
        expect('late_splits',0,2)
        if monitor.resource_int('Speed') != (1000 if depths else 100):
            raise AssertionError('Unexpected VICE speed')
        for free,guard in guards.items():
            actual=monitor.memory(free,len(guard),1)
            if actual!=guard:
                offset=next(i for i,v in enumerate(actual) if v!=guard[i])
                raise AssertionError(f'Game wrote into free RAM at ${free+offset:04x}')
        worst=read('max_cycles',2)
        budget=worst+allowance
        reserve=round(100*(1-budget/period),2)
        if budget>period*.9:
            raise AssertionError(f'{reserve}% frame reserve, peak {worst} at step {read("c_peak_step",2)}')
        return dict(name=name,frames=read('measured',2),worst_work_cycles=worst,
                    budgeted_cycles=budget,reserve_percent=reserve,misses=0,late_splits=0,
                    peak_step=read('c_peak_step',2),passed=True)

    if save:
        # The title ROM reader has returned and the game has borrowed
        # $90..$bf. Neither opening a panel nor a disk operation can
        # corrupt the saved ROM workspace beside the two staging rows.
        serial = plane('serial_backup',48)
        expect('panel',6)
        def check_monsters(mode):
            # The saved difficulty must follow the hero across a reboot.
            expect('difficulty',mode)
            expect('death_divisor',4 if mode==2 else 10)
            sizes=plane('a_size',256)
            hp=plane('enemy_hp',256)
            for actor in range(1,256):
                base=(0,4,10,24)[sizes[actor]]
                want=base+(base//4)*(mode-1)
                if actor==2 and save=='read':
                    want=0
                if hp[actor]!=want:
                    raise AssertionError(f'Difficulty {mode}: actor {actor} has {hp[actor]} HP, expected {want}')

        if save=='write':
            descend(0x4213)
            check_monsters(2)
            write('char_level',10)
            write('unspent',2)
            write('permanent',bytes((14,13,12,12)))
            write('gold',bytes((0xef,0xff,1)))
            write('potions',bytes((3,1)))
            write('scrolls',4)
            write('bag',bytes((0x52,0x46)))
            write('bag_levels',bytes((9,8)))
            sheet(2)
            button(21,3)
            expect('held',0x46)
            button(8,5)
            expect('held',0)
            expect('log_floor',1)
            expect('log_x',8)
            expect('log_y',5)
            sheet(0)
            write('xp',42)
            write('walk_power',2)
            write('game_started',1)
            write(symbols['enemy_hp']+2,0)
            write(symbols['flash_ring']+1,2)
            advance(1)
            write('game_started',0)
            # A valid file alone cannot detect a jam on the next aimed
            # shot. The gap guards also check RAM beneath KERNAL ROM.
            aim_pc=symbols['player_aim']
            aim_size=symbols['aim_vector']-aim_pc
            aim_code=monitor.memory(aim_pc,aim_size,1)
            escape()
            expect('panel',4)
            button(12,1)
            expect('panel',5)
            button(12,7)
            expect('disk_result',1)
            expect('panel',4)
            if monitor.memory(0x440a,5,1)!=bytes((19,1,22,5,4)):
                raise AssertionError('Missing SAVED acknowledgement')
            monitor.screenshot(out/'saved.png')
            after=monitor.memory(aim_pc,aim_size,1)
            if after!=aim_code:
                changed=[aim_pc+i for i,(a,b) in enumerate(zip(aim_code,after)) if a!=b]
                raise AssertionError(f'Save overwrote {len(changed)} aiming bytes at '
                                     f'${changed[0]:04x}-${changed[-1]:04x}')
            escape()
            expect('panel',0)
            arena(1,9)
            write('game_started',1)
            point(107,64)
            click()
            if 0 not in live():
                raise AssertionError('No player bolt after saving and resuming play')
        if save=='read':
            expect('char_level',10)
            expect('unspent',2)
            expect('gold',0x1ffef,3)
            expect('bag',0x52)
            expect('bag_levels',9)
            expect('potions',0x103,2)
            expect('scrolls',4)
            expect('xp',43,2)
            expect('walk_power',2)
            expect('campaign',0x4213,2)
            button(4,16)
            advance(298)
            expect('generating',0)
            expect('game_started',0)
            expect('campaign',0x4213,2)
            check_monsters(2)
            if plane('enemy_hp',3)[2] or not plane('enemy_hp',3)[1]:
                raise AssertionError('Wrong monster restored after loading')
            def restored_drop():
                if monitor.memory(0x8203,2,1)!=bytes([17,17]):
                    raise AssertionError('Lost an uncollected entrance coin after the goblin died')
                addr=0x8000+5*128+8
                cells=monitor.memory(addr,2,1)+monitor.memory(addr+128,2,1)
                if cells!=bytes((148,216,190,232)):
                    raise AssertionError(f'Lost level 9 legendary shield: {cells.hex()}')
            restored_drop()
            monitor.screenshot(out/'restored.png')
            # Make a round trip on the shipping stair commands.
            for cmd,floor in ((1,2),(8,1)):
                write('stair_cmd',cmd)
                advance(320)
                expect('depth',floor)
                expect('generating',0)
            restored_drop()
            if plane('enemy_hp',3)[2] or plane('map_known',1)[0]!=255:
                raise AssertionError('Stairs lost the original kill or discovery')
            expect('a_anchor',143)
        if save=='reject':
            descend(0x4213)
            check_monsters(0)
        if save!='write':
            # This menu must still work once generation has overwritten
            # the entire boot image. Neither cancellation nor an invalid
            # file may replace the current hero, world or floor history.
            def campaign_state():
                return (read('gold',3),read('char_level'),read('difficulty'),
                        read('campaign',2),plane('pack',27),plane('levels',27),
                        plane('history',1176),monitor.memory(0x8000,16384,1))
            def ask_load():
                button(12,3)
                expect('panel',5)
                expect('save_prompt',5)
                if monitor.memory(0x4400,7,1)!=bytes((21,14,19,1,22,5,4)):
                    raise AssertionError('Missing UNSAVED progress warning')
            write('gold',bytes([97,0,0]))
            write('char_level',11)
            live_state=campaign_state()
            escape()
            expect('panel',4)
            monitor.screenshot(out/'menu-list.png')
            ask_load()
            monitor.screenshot(out/'load-confirm.png')
            button(12,10)
            expect('panel',4)
            ask_load()
            escape()
            expect('panel',4)
            if live_state!=campaign_state():
                raise AssertionError('Cancelled Load changed the campaign')
            ask_load()
            button(12,7)
            if save=='read':
                expect('disk_result',3)
                expect('panel',6)
                expect('char_level',10)
                expect('unspent',2)
                expect('gold',0x1ffef,3)
                expect('campaign',0x4213,2)
                expect('bag',0x52)
                expect('bag_levels',9)
                expect('difficulty',2)
                expect('restore_seed',1)
                monitor.screenshot(out/'menu-loaded.png')
                button(4,16)
                advance(320)
                expect('generating',0)
                expect('game_started',0)
                expect('panel',0)
                restored_drop()
                check_monsters(2)
            else:
                expect('disk_result',2)
                expect('panel',4)
                if live_state!=campaign_state():
                    raise AssertionError('Rejected Load changed the campaign')
                if monitor.memory(0x440a,11,1)!=bytes((12,15,1,4,32,6,1,9,12,5,4)):
                    raise AssertionError('Missing LOAD FAILED warning')
                monitor.screenshot(out/'load-failed.png')
                button(12,13)
                expect('panel',0)
            # Exercise the two non-default loss rates with a 24-bit balance.
            wallet=131079
            write('gold',wallet.to_bytes(3,'little'))
            write('health',0)
            advance()
            write(0xdc01,253)
            write(0xdc03,2)
            advance()
            write(0xdc03,0)
            advance(14)
            expect('panel',6)
            expect('gold',wallet-(wallet//4 if save=='read' else 0),3)
        if plane('serial_backup',48) != serial:
            raise AssertionError('KERNAL workspace backup was overwritten')
        return report('save-'+save)
    if campaign:
        from campaign_reference import campaign_tour
        run = campaign_tour(monitor, symbols, frame_break, advance, read, write, plane, expect,
                            half, kills_per_floor=campaign, seed=campaign_seed, field=field_supplies, shop=restock, button=button)
        if run['arena']['win']:
            # Move the pointer off the final gold total before capture.
            point(14,148)
            advance(18)
            expect('panel',8)
            monitor.screenshot(out/'victory.png')
        return {**report('campaign'), **run}
    if balance or builds:
        from balance_reference import trials
        runs = trials(advance, read, write, plane, expect, half, matrix=builds)
        return {**report('builds' if builds else 'balance'), 'trials': runs}
    if gear:
        from gear_reference import check_items, check_counter
        check_counter(monitor, symbols, write, expect)
        descend(0x4213)
        check_items(monitor, symbols, out, advance, read, write, expect, plane,
                    click, point, button, sheet, arena, half)
        return report('equipment')
    if depths:
        from depth_reference import tour
        counts = tour(monitor, symbols, out, frame_break, advance, read, write,
                      expect, plane, click, arena, live, verify_floor, point, button, half)
        return {**report('dungeon-depths'), **counts}

    expect('panel',6)
    monitor.screenshot(out/'town.png')
    # Every shop frame drives the same note divider, including transactions.
    expect('song',3)
    verify_instruments(monitor, symbols, 3)
    divider=half
    for _ in range(divider*3):
        before=read('music_clock')
        advance()
        expect('music_clock',before-1 or divider)
    for slot in range(6):
        point(65+slot*24,184)
        expect('tip',0xb1+slot)
        click()
        expect('walk_power',slot)
        expect('mana',100)
        expect('panel',6)
        if slot==3:
            monitor.screenshot(out/'shop-skill.png')
    write('walk_pick',1)
    advance()
    expect('walk_power',0)
    def shop_input(field,value):
        pc=symbols['panel_input']
        check=monitor.checkpoint(pc)
        monitor.command(0xaa)
        if monitor.wait_stop()!=pc:
            raise AssertionError('Missed shop input')
        monitor.command(0x13,check[:4])
        write(field,value)
        advance(15)
    def check_quote(expected,level,mythic=False):
        def row(addr,width):
            return ''.join(chr(c+64 if 0<c<27 else c) for c in monitor.memory(addr,width,1))
        stats=row(0x4400,40) if mythic else row(0x442b,32)
        quote=row(0x4453,32)
        if not stats.rstrip().endswith(' LEVEL '+str(level)) or not quote.endswith(' '+expected):
            raise AssertionError(f'Bad price or level: {stats!r}, {quote!r}')
        expect('tip_rows',2)
    # The boxed + can be clicked at the counter without bypassing
    # town when the player closes the stat editor.
    write('unspent',1)
    point(204,196)
    click()
    advance(14)
    expect('panel',7)
    shop_input('panel_keys',16)
    expect('panel',6)
    expect('fitting',0)
    expect('unspent',1)
    write('unspent',0)
    point(67,36)
    check_quote('BUY 10 GOLD',1)
    advance(2)
    monitor.screenshot(out/'shop-buy.png')
    # Three-digit sales must not overwrite a fifth stat or any power.
    for item,price in ((0x51,174),(0x61,244),(0x6a,244)):
        write('bag',item)
        write('bag_levels',31)
        point(171,44)
        check_quote(f'SELL {price} GOLD',32,item==0x51)
        advance(2)
        monitor.screenshot(out/f'shop-price-{item:02x}.png')
    write('bag',0)
    write('bag_levels',0)
    write('stock',0x61)
    write('gold',struct.pack('<H',2439))
    write('char_level',32)
    point(67,36)
    check_quote('BUY 2440 GOLD',32)
    button(4,2)
    expect('bag',0)
    expect('gold',2439,3)
    write('stock',0x31)
    write('gold',struct.pack('<H',837))
    point(67,36)
    expect('tip',0x31)
    check_quote('BUY 752 GOLD',32)
    button(4,2)
    expect('bag',0x31)
    expect('bag_levels',31)
    expect('gold',85,3)
    shop_input('panel_keys',1)
    expect('panel',3)
    expect('fitting',1)
    # With both shop sheets open, right click equips and consumes
    # the edge only once. Holding it across redraw cannot swap back.
    point(171,44)
    click(hold=18,right=True)
    advance(14)
    expect('bag',0)
    expect('pack',0x31)
    expect('levels',31)
    expect('attack_rating',8)
    monitor.screenshot(out/'shop-equipped.png')
    button(1,4)
    button(17,3)
    expect('pack',0)
    expect('bag_levels',31)
    shop_input('panel_keys',1)
    expect('panel',6)
    expect('fitting',0)
    point(171,44)
    check_quote('SELL 94 GOLD',32)
    # Ground PB4 for the mouse. Supply left Shift after scanning so
    # the simulated pin does not also assert RUN/STOP in another row.
    write(0xdc01,239)
    write(0xdc03,16)
    shop_input('walk_keys',128)
    write(0xdc03,0)
    advance()
    expect('bag',0)
    expect('gold',179,3)
    write('stock',1)
    expect('held',0)
    expect('a_play',0,2)
    write('char_level',1)
    write('gold',20)
    button(4,2)
    expect('bag',1)
    expect('gold',10,3)
    point(171,44)
    check_quote('SELL 2 GOLD',1)
    button(17,3)
    expect('held',1)
    button(6,15)
    expect('panel',5)
    expect('gold',10,3)
    button(12,10)
    expect('panel',6)
    expect('bag',1)
    button(6,15)
    escape()
    expect('panel',6)
    expect('bag',1)
    # A full bag and a carry into the high wallet byte. Keep both
    # the equipped gear and its level, even after a held item.
    write('bag',bytes([0x65]*16))
    write('bag_levels',bytes([31]*16))
    write('pack',0x31)
    write('levels',8)
    write('gold',(65535).to_bytes(3,'little'))
    button(6,15)
    monitor.screenshot(out/'sell-all.png')
    button(12,7)
    expect('panel',6)
    expect('gold',65535+16*246,3)
    if any(plane('bag',16)+plane('bag_levels',16)):
        raise AssertionError('Sell All left stale item records')
    expect('pack',0x31)
    expect('levels',8)
    write('pack',0)
    write('levels',0)
    write('gold',bytes((12,0,0)))
    button(4,2)
    escape()
    expect('panel',4)
    monitor.screenshot(out/'options.png')
    button(12,15)
    expect('panel',5)
    expect('save_prompt',3)
    button(12,10)
    expect('panel',4)
    button(10,7)
    expect('music_on',0)
    button(10,7)
    expect('music_on',1)
    button(10,9)
    expect('smooth',0)
    button(10,9)
    expect('smooth',1)
    for _ in range(11):
        point(110,60)
        click()
    expect('master',0)
    button(22,5)
    expect('master',1)
    button(12,11)
    expect('panel',5)
    button(12,10)
    expect('panel',4)
    expect('bag',1)
    escape()
    expect('panel',6)
    descend(0xa427)
    first=verify_floor()
    escape()
    button(12,11)
    button(12,7)
    expect('panel',6)
    expect('master',1)
    expect('gold',20,3)
    expect('bag',0)
    write('master',11)
    button(4,2)
    button(17,3)
    button(6,15)
    button(12,7)
    button(4,2)
    descend(0x4213)
    if first==verify_floor():
        raise AssertionError('Two different seeds generated the same dungeon')
    expect('a_fault',0)
    expect('panel',0)
    expect('gold',2,3)
    point(24,182)
    expect('mouse_target',7)
    advance(half+4)
    if b'20 / 20' not in header():
        raise AssertionError('Health readout must persist')
    point(79,64)
    expect('mouse_target',11)
    point(32,18)
    if header()!=monitor.memory(symbols['arrival_text'],20):
        raise AssertionError('Wall did not restore the arrival prompt')
    point(59,52)
    expect('mouse_target',12)
    click()
    expect('game_started',0)
    expect('mana',100)
    expect('a_play',0,2)
    # Start the impact fixture at the known spawn coordinates. The travel
    # suite also exercises the normal first step and return from town.
    write('game_started',1)
    click()
    expect('mana',95)
    expect('fx_priority',1)
    advance(8)
    expect('fx_priority',2)
    expect('a_fault',0)
    if plane('enemy_hp')[2] or not plane('enemy_flash')[2]:
        raise AssertionError('Lethal hit did not trigger a red flash')
    monitor.screenshot(out/'impact.png')
    # Fix the new optional death roll to a single coin for this path.
    write('seed',bytes((2,0)))
    advance(10)
    if plane('enemy_flash')[2] or plane('enemy_hp')[2]:
        raise AssertionError('Goblin still active after the lethal flash')
    monitor.screenshot(out/'drop.png')
    point(67,52)
    click()
    advance(17)
    expect('a_x',4)
    expect('a_y',4)
    expect('gold',4,3)
    expect('hud_target',23)
    monitor.screenshot(out/'pickup.png')

    def wall_pixels():
        # Independent reference for the live dungeon, including staged rooms.
        world=monitor.memory(0x8000,16384,1)
        pixels=bytearray(2048)
        for i,t in enumerate(world):
            y,x=divmod(i,128)
            if t in (1,31):
                pixels[(y//8)*128+(x//8)*8+y%8] |= 128>>(x&7)
        pixels[:8]=monitor.memory(0x4800+124*8,8,1)
        if read('depth')!=16:
            pixels[-8:]=monitor.memory(0x4800+125*8,8,1)
        return bytes(pixels)

    # Open and close from the belt. Neither AI nor missiles advance.
    font=monitor.memory(0x4800,2048,1)
    point(291,180)
    click()
    advance(84)
    expect('map_mode',1)
    play=read('a_play',2)
    advance(10)
    expect('a_play',play,2)
    monitor.screenshot(out/'map.png')
    plan=wall_pixels()
    masked=monitor.memory(0x6000,2048,1)
    expected=bytes(v if (i//128*8+i%8<20 and i%128<32) else 0 for i,v in enumerate(plan))
    if masked!=expected or not any(masked):
        raise AssertionError('Large map revealed unseen cells or missed visible terrain')
    click()
    advance(20)
    expect('map_mode',0)
    if font!=monitor.memory(0x4800,2048,1):
        raise AssertionError('Map modified the live font')
    known=plane('map_known',128)
    if sum(n.bit_count() for n in known)!=40:
        raise AssertionError('Expected only the initial 8 by 5 map sample')
    write('invincible',245)
    point(187,186)
    click()
    expect('walk_power',5)
    point(91,76)
    click()
    point(187,186)
    advance(18)
    expect('hud_target',6)
    monitor.screenshot(out/'nova.png')
    point(75,154)
    click()
    expect('walk_auto',1)
    # Both phases of a pan freeze combat but never the score. Force a
    # simultaneous melody and bass change on a heavy vertical copy frame.
    note_ticks=11 if model=='pal' else 13
    checked=set()
    for _ in range(176):
        mode=read('a_mode')
        if mode and mode not in checked:
            write('music_index',3)
            write('music_clock',1)
            checked.add(mode)
        clock=read('music_clock')
        advance()
        if mode:
            expect('music_clock',clock-1 or note_ticks)
    if checked!={1,2}:
        raise AssertionError('Missing a camera phase')
    monitor.screenshot(out/'south.png')
    expect('a_transitions',1)
    expect('a_fault',0)
    seen=plane('map_known',128)
    if known==seen or any(a & ~b for a,b in zip(known,seen)):
        raise AssertionError('Pan lost discovery or failed to extend the map')

    # Keep all 255 slots scheduled while stressing sustained, overlapping
    # fire. Refill only resources, never timers, enemy health or shot slots.
    point(180,88)
    for skill in (1,6,3,4,5,2):
        write('mana',100)
        write('invincible',200)
        write('walk_cast',skill)
        advance(20)
    expect('a_fault',0)
    monitor.screenshot(out/'combat.png')

    # Exercise the three inventory layouts, swaps, drops and pickup.
    arena()
    write('pack',bytes(27))
    write('levels',bytes(27))
    write('bag',bytes((1,6,2,3)))
    sheet(3)
    # Prefer a free second ring. With both occupied replace ring 1
    # and deliver the old ring to exactly the clicked inventory cell.
    write(symbols['pack']+2,0x33)
    write(symbols['levels']+2,7)
    write(symbols['bag_levels']+3,3)
    point(267,44)
    click(right=True)
    advance(14)
    if plane('pack',4)[2:]!=bytes((0x33,3)):
        raise AssertionError('Empty ring was not preferred')
    write(symbols['bag']+3,0x43)
    write(symbols['bag_levels']+3,9)
    click(hold=20,right=True)
    advance(14)
    if (plane('pack',4)[2:]!=bytes((0x43,3)) or plane('levels',4)[2:]!=bytes((9,3))
            or plane('bag',4)[3]!=0x33 or plane('bag_levels',4)[3]!=7):
        raise AssertionError('Quick swap lost or duplicated a ring')
    write(symbols['pack']+2,bytes(2))
    write(symbols['levels']+2,bytes(2))
    write(symbols['bag']+3,3)
    write(symbols['bag_levels']+3,0)
    button(17,3)
    expect('held',1)
    button(1,4)
    expect('pack',1)
    expect('held',0)
    expect('attack_rating',4)
    button(21,3)
    button(4,5)
    expect('armor_rating',1)
    monitor.screenshot(out/'equipment.png')
    button(25,3)
    button(1,4)  # Bow cannot replace the sword in the melee slot.
    expect('held',2)
    click(right=True)
    expect('held',0)
    button(1,4)
    button(17,3)
    expect('bag',1)
    expect('attack_rating',2)
    sheet(2)
    button(17,3)
    button(7,5)
    expect('held',0)
    expect('bag',0)
    if monitor.memory(0x8000+128*5+7,2,1)!=bytes((128,208)):
        raise AssertionError('Missing upper sword quadrants after drop')
    sheet(0)
    write('walk_tap',1)
    advance(8)
    expect('bag',1)
    write('walk_tap',3)
    advance(8)
    for y in (5,6):
        if any(monitor.memory(0x8000+128*y+7,2,1)):
            raise AssertionError('Sword quadrants survived pickup')
    sheet(1)
    button(4,5)
    button(17,8)
    expect('armor_rating',0)
    sheet(0)
    if monitor.memory(0x8000+128*8+17,2,1)!=bytes((148,208)):
        raise AssertionError('Shield did not drop from the character sheet')
    arena(items=[(7,5,128),(8,5,208),(7,6,168),(8,6,224)])
    write('bag',bytes([1])*16)
    for direction in (1,3):
        write('walk_tap',direction)
        advance(8)
    if monitor.memory(0x8000+128*5+7,1,1)!=bytes([128]):
        raise AssertionError('Full bag destroyed a pickup')
    write('pack',bytes(27))
    write('levels',bytes(27))
    # Step through the entrance and return with dungeon state intact.
    arena(items=[(7,5,28)])
    write('stair_lock',0)
    write('walk_tap',1)
    advance(18)
    expect('panel',6)
    button(4,16)
    expect('panel',0)
    expect('a_x',6)
    write('walk_tap',3)
    advance(8)
    expect('panel',0)
    expect('a_x',5)
    # No resource consumption on failed drinks or free adjacent attacks.
    arena()
    write(0xdc01,191)
    write(0xdc03,64)
    advance(2)
    write(0xdc03,0)
    advance()
    expect('fx_priority',4)
    expect('potions',514,2)
    arena(2,7)
    write('swing_delay',0)
    write('mana',0)
    point(91,60)
    click()
    expect('mana',0)
    if plane('enemy_hp')[2]!=2 or live():
        raise AssertionError('Expected a free 2 damage melee hit')
    click()
    if plane('enemy_hp')[2]!=2:
        raise AssertionError('Melee lockout failed')
    advance(31)
    expect('swing_delay',0)
    click()
    if plane('enemy_hp')[2]!=0:
        raise AssertionError('Free melee never recovered')
    arena(2,7)
    write('swing_delay',0)
    write('a_cursor',30)
    point(91,60)
    click(right=True)
    expect('mana',100)
    if plane('enemy_hp')[2]!=2 or live():
        raise AssertionError('Right-click failed to strike with full mana')
    # The last flash expires after aiming but before a low-mana cast.
    # A strike on that tick must not search the row list for bare floor.
    arena(2,7)
    write('mana',0)
    write('walk_cast',1)
    write('swing_delay',0)
    write('seed',bytes((4,1)))  # no-drop roll 130
    write(symbols['enemy_hp']+2,0)
    write(symbols['flash_ring']+1,2)
    advance()
    expect('a_fault',0)
    expect('swing_delay',0)
    # Disabling animation still changes the camera and discovery mask.
    arena()
    write('smooth',0)
    write('a_x',10)
    write(0x8000+128*5+10,bytes((2,3)))
    write(0x8000+128*6+10,bytes((4,5)))
    write('walk_tap',1)
    copies=0
    for _ in range(18):
        advance()
        copies+=read('a_mode')==2
    if copies!=1 or read('a_anchor')!=1:
        raise AssertionError('Camera jump rendered intermediate phases')
    write('smooth',1)

    # Exercise both sides of the map's vertical click boundary. A held
    # HUD click dragged onto the field must never become a cast.
    arena()
    for y in (160,163,196,199):
        point(291,y)
        click()
        expect('map_mode',0)
    point(67,186)
    write(0xdc01,239)
    write(0xdc03,16)
    advance()
    point(170,80)
    write(0xdc03,0)
    advance()
    expect('mana',100)
    expect('map_mode',0)

    # Cover every cardinal direction, reject diagonal and two-cell
    # misses, and verify the pointer itself never moves under aim assist.
    arena(2,10)
    write('a_cursor',32)
    for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
        px,py=31+8*(10+dx)+2,16+8*(5+dy)+3
        point(px,py)
        expect('mouse_target',12)
        expect('aim_x',84)
        expect('aim_y',44)
        expect('mouse_x',px,2)
        expect('mouse_y',py)
    for dx,dy in ((1,1),(0,2)):
        point(31+8*(10+dx)+2,16+8*(5+dy)+3)
        expect('mouse_target',0)
    point(115,68)
    click()
    advance(26)
    if plane('enemy_hp')[2]:
        raise AssertionError('Near-miss bolt failed to hit its target')

    # Appearance and collision are separate for the low edge. Verify
    # restoration after the knight, a monster, and a bolt cross the trim.
    arena(items=[(7,5,30),(7,6,30),(9,5,31)])
    for _ in range(4):
        write('walk_tap',1)
        advance(8)
    expect('a_x',7)
    for _ in range(2):
        write('walk_tap',3)
        advance(8)
    if monitor.memory(0x8000+128*5+7,1,1)!=bytes([30]):
        raise AssertionError('Knight lost the shaded edge')
    arena(2,9,items=[(8,5,30)])
    advance()
    write('a_cursor',2)
    advance()
    if plane('a_x')[2]!=7 or monitor.memory(0x8000+128*5+8,1,1)!=bytes([30]):
        raise AssertionError('Monster failed to traverse or restore the edge')
    arena(2,22,6,items=[(9,6,30)])
    write('a_cursor',32)
    point(207,64)
    click()
    advance(24)
    if live()!=[0] or max(plane('shot_x'))<=9:
        raise AssertionError('Bolt hit decorative trim')

    arena(2,22,6)
    write('a_cursor',32)
    point(207,64)
    click(hold=2*(half*2//5)+1)
    if live()!=[0,0,0]:
        raise AssertionError(f'Expected three independent bolts, got {live()}')
    expect('mana',85)
    if len(set(plane('shot_x')[1:4]))!=3 or not any(plane('skill_delay',6)):
        raise AssertionError('Repeated bolts did not travel independently')
    advance(72)
    if live():
        raise AssertionError('Missiles did not expire at maximum range')
    # Exercise every belt button and reject an underfunded cast.
    for i,(cost,count,cooldown) in enumerate(zip((5,8,10,16,18,24),(1,2,3,4,4,8),(half*2//5,16,24,half*6,64,128))):
        arena(2,22,6)
        write('a_cursor',32)
        point(67+24*i,186)
        click()
        expect('walk_power',i)
        expect('mana',100)
        if live() or any(plane('skill_delay',6)):
            raise AssertionError('Picking a slot should not cast')
        point(207,64)
        click()
        expect('mana',100-cost)
        if i==3:
            expect('invincible',half-1)
        elif i==4:
            expect('chill',2*half-2)
        if live()!=[i]*count or plane('skill_delay',6)[i]!=cooldown-1:
            raise AssertionError(f'Wrong volley or delay for skill {i+1}')
        if monitor.memory(symbols["HUD_SCREEN"]+40+8+3*i,1,1)!=bytes([0xb0]):
            raise AssertionError(f'Power {i+1} did not gray out')
    arena(2,22,6)
    write('a_cursor',32)
    write('mana',23)
    write('walk_power',5)
    click()
    expect('mana',23)
    expect('hud_target',19)
    if live():
        raise AssertionError('Insufficient mana should cancel the volley')
    advance(half)
    expect('mana',24)

    # Fill every slot on consecutive frames, then try to shoot into
    # the full pool. New casts may never erase older missiles.
    arena()
    point(207,64)
    for skill in (6,4,5):
        write('walk_cast',skill)
        advance()
    if len(live())!=16:
        raise AssertionError('Expected a full pool')
    write('walk_cast',1)
    advance()
    expect('mana',42)
    if len(live())!=16 or 0 in live():
        raise AssertionError('A cast overwrote an existing volley')
    advance(72)
    if live():
        raise AssertionError('A projectile slot leaked')

    arena(2,22,6,items=[(13,6,31)])
    write('a_cursor',32)
    click()
    advance(36)
    if live():
        raise AssertionError('A bolt passed through rock')
    point(187,186)
    click()
    point(207,64)
    click()
    if live()!=[5]*8:
        raise AssertionError('Expected all eight nova rays')
    before=read('mana')
    click()
    expect('mana',before)
    if monitor.memory(symbols["HUD_BITMAP"]+6+176,2,1)!=bytes([255]*2):
        raise AssertionError('Missing two-pixel cooldown bar')
    advance(128)
    if plane('skill_delay',6)[5] or any(monitor.memory(symbols["HUD_BITMAP"]+6+176,2,1)):
        raise AssertionError('Cooldown bar did not clear')

    # The leading edge of the 2x2 knight covers both potion kinds.
    arena(items=[(x,y,t) for x in (7,8,9) for y,t in ((5,22),(6,27))]+[(10,5,28),(10,6,29)])
    write('stair_lock',1)
    for count in (3,4,4,4,4,4):
        write('stair_lock',1)
        write('walk_tap',1)
        advance(8)
        expect('potions',count*257,2)
    for y,items in ((5,(22,28)),(6,(27,29))):
        if monitor.memory(0x8000+128*y+7,4,1)!=bytes((0,0,*items)):
            raise AssertionError('Lost a full-stack potion or covered stairs')
    advance(4)  # the step to column 11 started a horizontal pan
    expect('a_mode',2)
    write('health',7)
    write('mana',20)
    write('mana_clock',half)
    # Q and E share PB6 on different keyboard columns. Pulling PB6 low
    # makes the actual keyboard scanner see both keys in the same frame.
    write(0xdc01,191)
    write(0xdc03,64)
    advance()
    advance(2)
    write(0xdc03,0)
    advance(12)
    expect('a_mode',0)
    expect('health',17)
    expect('mana',70)
    expect('potions',3*257,2)
    expect('a_fault',0)

    def pose(x,y,tiles,offset):
        codes=plane('a_single',128)
        for dy,line in enumerate(tiles):
            actual=monitor.memory(0x4400+40*(symbols["FIELD_ROW"]+y+dy)+3+x,len(line),1)
            expected=bytes(codes[offset+t] for t in line)
            if actual!=expected:
                raise AssertionError(f'Pose {offset} at {x},{y+dy}: {actual} != {expected}')

    skull=((7,8),(4,5))
    dragon=((9,10,11),(12,13,14),(15,25,16))
    arena(2,8)
    advance()
    if plane('a_x')[2]!=7 or live():
        raise AssertionError('Goblin failed to pursue in melee')
    write('a_cursor',2)
    advance(2)
    expect('health',19)
    expect('player_flash',10)
    pose(7,5,((6,),),96)
    expect('fx_priority',3)
    if live():
        raise AssertionError('Goblin used a ranged attack')

    advance(16)
    pose(7,5,((6,),),0)
    arena(1,7)
    advance()
    pose(7,5,skull,96)
    arena(1,13)
    advance()
    pose(13,5,skull,64)
    if live()!=[6]:
        raise AssertionError('Skeleton did not shoot')
    for pos in (13,12,11):
        write('a_cursor',1)
        advance()
        if plane('a_x')[1]!=pos:
            raise AssertionError('Skeleton pause or step cadence changed')
    # Verify partial damage, surviving a hit, restoration, and lethal
    # removal on a multi-character opponent.
    arena(1,9)
    point(107,64)
    click()
    advance(23)
    if plane('enemy_hp')[1]!=6 or plane('enemy_flash')[1]:
        raise AssertionError(f"Skeleton HP {plane('enemy_hp')[1]}, flash {plane('enemy_flash')[1]}, expected 6 and 0")
    write('walk_cast',6)
    advance(26)
    if plane('enemy_hp')[1] or plane('row_heads')[5]:
        raise AssertionError('Defeated skeleton remained linked')
    arena(9,7)
    advance(13)
    expect('health',15)
    pose(7,5,dragon,96)
    write('a_cursor',9)
    advance()
    expect('health',10)
    write('a_cursor',9)
    advance()
    if plane('enemy_phase')[9]!=3:
        raise AssertionError('Dragon did not pause after its second strike')
    arena(9,11)
    write('game_started',0)
    sheet(0)
    write('game_started',1)
    write('a_cursor',9)
    advance()
    pose(11,5,dragon,64)
    if live()!=[8]*3:
        raise AssertionError('Expected fire cone at five cells')
    advance()
    expect('fx_priority',1)
    expect('fx_time',28)
    write('invincible',200)
    advance(32)
    fire=monitor.memory(0x8000,16384,1)
    if fire.count(60)<4 or len(set(i//128 for i,t in enumerate(fire) if t==60))<3:
        raise AssertionError('Dragon cone left no fan of embers')
    monitor.screenshot(out/'dragon-fire.png')
    write(symbols['enemy_hp']+9,0)
    advance(144)
    if 60 in monitor.memory(0x8000,16384,1):
        raise AssertionError('Dragon fire did not expire')
    arena(9,15)
    advance()
    if live()!=[7]:
        raise AssertionError('Missing long-range dragon fireball')
    for _ in range(3):
        write('walk_tap',2)
        advance(8)
    advance(90)
    expect('health',20)
    if read('a_y')!=8:
        raise AssertionError('Knight failed to dodge')
    expect('a_fault',0)
    # Sustain overlapping attacks from all sides. Force high pressure
    # without altering the actual turn, hit or missile budgets.
    arena()
    positions=((9,8,4),(17,3,8),(25,2,2),(1,8,2),(4,9,8),(10,12,4),(2,4,6),(3,6,4))
    for actor,x,y in positions:
        shape={1:((6,),),2:((7,8),(4,5)),3:((9,10,11),(12,13,14),(15,25,16))}
        n=plane('a_size',26)[actor]
        for dy,line in enumerate(shape[n]):
            write(0x8000+(y+dy)*128+x,bytes(line))
        write(symbols['a_x']+actor,x)
        write(symbols['a_y']+actor,y)
        write(symbols['enemy_hp']+actor,{1:4,2:10,3:24}[n])
        write(symbols['actor_next']+actor,plane('row_heads')[y])
        write(symbols['row_heads']+y,actor)
    for skill in (6,3,2,5,4,1,6,3,2,1):
        write('health',20)
        write('mana',100)
        write('walk_cast',skill)
        write('a_cursor',1)
        advance(10)
        expect('a_fault',0)
    if plane('enemy_hp')[2] or plane('enemy_hp')[3]:
        raise AssertionError('Nearby goblins survived the overlapping volleys')
    # Simulate full discovery and check all 16,384 terrain pixels against
    # the generated level plan. This runs only after the fog checks above.
    write('map_known',bytes([255])*128)
    point(291,180)
    click()
    advance(84)
    expect('map_mode',1)
    plan=wall_pixels()
    if monitor.memory(0x6000,2048,1)!=plan:
        raise AssertionError('Full map does not match the dungeon plan')
    monitor.screenshot(out/'full-map.png')
    click()
    advance(20)
    expect('map_mode',0)
    # Isolate the VIC from combat. Deliberately form arbitrary tile
    # neighbors, including combinations impossible in a real dungeon.
    # Inspect completed frames at the next top IRQ. A long copy can cross
    # the frame boundary, so finish_work alone is not a display checkpoint.
    arena()
    write('game_started',0)
    write('grid_fx_enable',0)
    write('mouse_x',struct.pack('<HB',307,4))
    write('smooth',1)
    # Use visible, stationary animation frames during this pixel test.
    write(0x4800+168*8,monitor.memory(0x4800+172*8,32,1))
    write(0x4800+238*8,plane('flame_art',8))
    tiles=(*range(18),22,25,*range(27,38),*range(41,65))
    world=bytearray(tiles[(7*y*y+x*(1+y%3))%len(tiles)] for y in range(58) for x in range(128))
    codes=plane('a_single',256)
    inks=plane('a_tint',256)
    expected_codes=bytearray(codes[t] for t in world)
    expected_inks=bytearray(inks[t] for t in world)
    # Interleave real item records with arbitrary terrain. Each pan
    # crosses both clipped edges. Check every pixel against the same
    # equipment glyphs as the inventory and a single rarity ink.
    for y in range(1,57,3):
        for x in range(1+(y%5),126,7):
            kind,rank,level=(x+y)%10,(x//7+y)%7,(x+2*y)%32
            right=208+2*rank+(level>>4)
            item=(128+4*kind+(level&3),right,168+4*kind+((level>>2)&3),right+16)
            for q,tile in enumerate(item):
                pos=128*(y+q//2)+x+q%2
                world[pos]=tile
                expected_codes[pos]=196+4*kind+q
                expected_inks[pos]=(12,1,6,7,8,4,9)[rank]
    write(0x8000,bytes(world))
    sheet(0)
    font=monitor.memory(0x4800,2048,1)
    addr=symbols['irq_top']

    def next_top():
        while True:
            monitor.command(0xaa)
            pc=monitor.wait_stop()
            if pc==addr:
                return
            if pc!=stop:
                raise AssertionError(f'Unexpected checkpoint {pc:04x}')
            if not read('a_mode'):
                write('game_started',0)

    centers=[(x,y) for y in plane('view_y',12) for x in plane('view_x',12)]
    def pan(start, target, smooth):
        sx,sy=start
        tx,ty=target
        dx,dy=abs(tx-sx),abs(ty-sy)
        length=2*(dx+dy)
        # Mark one previously discovered cell in every byte. Independently
        # project the 32x18 destination into the 32x32 discovery bitmap.
        known = bytearray([0x08] * 128)
        write('map_known', bytes(known))
        for y in range(ty, ty+18):
            for x in range(tx, tx+32):
                known[(y//4)*4 + x//32] |= 0x80 >> ((x//4) % 8)
        write('smooth',smooth)
        for name,value in dict(a_min_y=min(sy,ty),a_min_x=min(sx,tx),
                               a_vertical_pan=int(dy!=0),a_pan_height=18+dy,
                               a_pan_width=32+dx,a_len=length,a_progress=0,a_prep_row=0,
                               a_mode=1,game_started=1,a_target=centers.index(target),
                               a_anchor_x=tx,a_anchor_y=ty).items():
            write(name,value)
        advance((18+dy+1)//2)
        expect('a_mode',2)
        if plane('map_known',128) != known:
            raise AssertionError(f'Incorrect discovery mask at {target=} {smooth=}')
        checkpoint=monitor.command(0x12,struct.pack('<HHBBBBB',addr,addr,1,1,4,0,0))
        next_top()
        for i in (range(length+1) if smooth else (0,length)):
            next_top()
            px=sx*8+(4*i if tx>sx else -4*i if tx<sx else 0)
            py=sy*8+(4*i if ty>sy else -4*i if ty<sy else 0)
            expect('s_phase_front',(py%8)//2)
            expect('fine_front',7-px%8)
            monitor.screenshot(out/f'pan-{sx}-{sy}-{smooth}-{i}.png')
            w,_,_,_,pix=monitor.last_display
            # On arrival the minimap viewport sprite and orb shine resume.
            fixed=b''.join(pix[y*w+ox:y*w+ox+320] for y in range(oy,oy+200)
                           if y<oy+16 or y>=oy+160)
            if i==0:
                # The header spacer no longer has a matrix row. Check
                # its actual pixels away from the cursor at the far right.
                if any(fixed[y*320+x] for y in range(8,16) for x in range(288)):
                    raise AssertionError('Unexpected text below status line')
                bands=fixed
            elif i<length and fixed!=bands:
                raise AssertionError(f'Header or HUD moved at {start=} {i=}')
            for y in range(144):
                row,line=divmod(py+y,8)
                first=row*128+px//8
                buf=bytearray()
                for pos in range(first,first+33):
                    v=font[expected_codes[pos]*8+line]
                    buf.extend(expected_inks[pos] if v&(128>>bit) else 0 for bit in range(8))
                off=(oy+16+y)*w+ox+31
                if pix[off:off+256]!=buf[px%8:px%8+256]:
                    x=next(j for j in range(256) if pix[off+j]!=buf[px%8+j])
                    tile=world[first+(px%8+x)//8]
                    raise AssertionError(f'Pan pixel mismatch at {start=} {target=} {smooth=} {i=} {x=} {y=} {tile=}')
        monitor.command(0x13,checkpoint[:4])
        write('game_started',0)
        advance()
        expect('coarse_x',tx)
        expect('coarse_y',ty)
        expect('a_mode',0)

    # Exercise partial pages, the maximum 12-cell sweep, and the jump
    # path which must prime its own addresses without an edge frame.
    # Muting music on the long pans makes the copy start earlier, the
    # worst case for tearing when a band catches up to the raster.
    # The rightmost views reveal nine map pixels through column 31.
    for start,target in [((0,0),(0,7)), ((20,0),(32,0)), ((0,27),(0,39)),
                         ((93,0),(95,0))]:
        write('coarse_x',start[0])
        write('coarse_y',start[1])
        write('a_anchor',centers.index(start))
        sheet(0)
        write('music_on',int(start==(0,0)))
        for smooth in (1,0):
            pan(start,target,smooth)
            pan(target,start,smooth)
    write('music_on',1)
    write('smooth',1)
    # Exercise the entire score in idle mode. A forced effect in the
    # ten-second gap verifies that the SID event channel still runs.
    write('game_started',0)
    write('walk_auto',0)
    write('music_rest',0)
    write('music_loops',4)
    write('music_clock',1)
    write('music_index',255)
    advance()
    for step in range(512):
        expect('music_index',step%128)
        expect('music_loops',4-step//128)
        expect('music_volume',min(11,step+1,512-step))
        advance(note_ticks)
    expect('music_rest',20)
    expect('music_volume',0)
    write('fx_pending',2)
    advance()
    expect('fx_priority',2)
    previous=read('song')
    advance(half*20-2)
    expect('music_rest',1)
    expect('music_volume',0)
    advance()
    expect('music_rest',0)
    expect('music_index',0)
    expect('music_volume',1)
    for index in range(6):
        if index:
            write('music_rest',1)
            write('music_clock',1)
            advance()
        track=read('song')
        if track==previous or track>=3:
            raise AssertionError(f'Dungeon playlist repeated {track}')
        verify_instruments(monitor, symbols, track)
        previous=track
        score=('melody','bells','march')[track]
        for label,off in (('lead_read',0),('bass_read',128)):
            addr=monitor.memory(symbols[label]+1,2,1)
            if int.from_bytes(addr,'little')!=symbols[score]+off:
                raise AssertionError(f'Wrong {label} for {score}')
    return report('cavern-combat')
