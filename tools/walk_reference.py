"""Frame-by-frame VICE checks against the ordinary interactive walk.prg."""
import struct


def verify(monitor, symbols, model, out, period, allowance):
    half = 25 if model == 'pal' else 30
    stop = symbols['finish_work']

    def read(name, size=1):
        return int.from_bytes(monitor.memory(symbols[name], size, 1), 'little')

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

    if monitor.memory(0x4428,40,1)!=bytes([32])*40:
        raise AssertionError('Room diagnostics still present')
    if read('music_index')==255:
        raise AssertionError('Background track did not start')
    expect('mouse_target',7)
    advance(half+4)
    if b'20 / 20' not in header():
        raise AssertionError('Health readout must persist')
    point(79,64)
    expect('mouse_target',11)
    point(32,18)
    if header()!=monitor.memory(symbols['title'],20):
        raise AssertionError('Wall did not restore the standard header')
    point(59,52)
    expect('mouse_target',12)
    click()
    expect('mana',95)
    expect('fx_priority',1)
    advance(8)
    expect('fx_priority',2)
    expect('a_fault',0)
    if plane('enemy_hp')[2] or not plane('enemy_flash')[2]:
        raise AssertionError('Lethal hit did not trigger a red flash')
    monitor.screenshot(out/'impact.png')
    advance(10)
    if plane('enemy_flash')[2] or plane('enemy_hp')[2]:
        raise AssertionError('Goblin still active after the lethal flash')
    monitor.screenshot(out/'drop.png')
    point(67,52)
    click(right=True)
    advance(17)
    expect('a_x',4)
    expect('a_y',4)
    expect('gold',2,2)
    expect('hud_target',23)
    monitor.screenshot(out/'pickup.png')

    # Open and close from the belt. Neither AI nor missiles advance.
    font=monitor.memory(0x5800,2048,1)
    point(291,180)
    click()
    advance(20)
    expect('map_mode',1)
    play=read('a_play',2)
    advance(10)
    expect('a_play',play,2)
    monitor.screenshot(out/'map.png')
    plan=plane('map_plan',2048)
    masked=monitor.memory(0x5800,2048,1)
    expected=bytes(v if (i//128*8+i%8<20 and i%128<32) else 0 for i,v in enumerate(plan))
    if masked!=expected or not any(masked):
        raise AssertionError('Large map revealed unseen cells or missed visible terrain')
    click()
    advance(20)
    expect('map_mode',0)
    if font!=monitor.memory(0x5800,2048,1):
        raise AssertionError('Map did not restore scrolling font')
    known=plane('map_known',128)
    if sum(n.bit_count() for n in known)!=40:
        raise AssertionError('Expected only the initial 8 by 5 map sample')
    write('invincible',245)
    point(187,186)
    click()
    expect('walk_power',5)
    point(120,80)
    click()
    point(187,186)
    advance(18)
    expect('hud_target',6)
    monitor.screenshot(out/'nova.png')
    point(79,154)
    click(right=True)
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

    # Controlled encounters in the same executable. Stage a flat room via
    # the RAM monitor between frames. Retain all VIC/IRQ and timing state.
    # The real movement, actor art, hit lookup and clock run unmodified.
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
        write(0x400,bytes(768))
        write('enemy_hp',bytes([20])+bytes(255))
        write('enemy_phase',bytes(512))
        write(0xf400,bytes(2304))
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
                    'invincible','fx_priority','fx_pending','fx_time'):
            write(key,0)
        write('a_play',bytes(2))
        write('a_cursor',actor or 1)
        write('health',20)
        write('mana',100)
        write('mana_clock',half)
        write('potions',bytes((2,2)))

    def live():
        return [kind for kind,life in zip(plane('shot_type'),plane('shot_life')) if life]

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
    arena(items=[(9,6,30)])
    point(207,64)
    click()
    advance(24)
    if live()!=[0] or max(plane('shot_x'))<=9:
        raise AssertionError('Bolt hit decorative trim')

    arena()
    point(207,64)
    click(hold=18)
    if live()!=[0,0,0]:
        raise AssertionError(f'Expected three independent bolts, got {live()}')
    expect('mana',85)
    if len(set(plane('shot_x')[1:4]))!=3 or not any(plane('skill_delay',6)):
        raise AssertionError('Repeated bolts did not travel independently')
    advance(72)
    if live():
        raise AssertionError('Missiles did not expire at maximum range')
    # Exercise every belt button and reject an underfunded cast.
    for i,(cost,count,cooldown) in enumerate(zip((5,8,12,16,18,24),(1,2,3,4,4,8),(8,16,32,32,64,128))):
        arena()
        point(67+24*i,186)
        click()
        expect('walk_power',i)
        expect('mana',100)
        if live() or any(plane('skill_delay',6)):
            raise AssertionError('Picking a slot should not cast')
        point(207,64)
        click()
        expect('mana',100-cost)
        if live()!=[i]*count or plane('skill_delay',6)[i]!=cooldown-1:
            raise AssertionError(f'Wrong volley or delay for skill {i+1}')
        if monitor.memory(0x4320+40+8+3*i,1,1)!=bytes([0xb0]):
            raise AssertionError(f'Power {i+1} did not gray out')
    arena()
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

    arena(items=[(13,6,31)])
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
    if monitor.memory(0x7906+176,2,1)!=bytes([255]*2):
        raise AssertionError('Missing two-pixel cooldown bar')
    advance(128)
    if plane('skill_delay',6)[5] or any(monitor.memory(0x7906+176,2,1)):
        raise AssertionError('Cooldown bar did not clear')

    # The leading edge of the 2x2 knight covers both potion kinds.
    arena(items=[(x,y,t) for x in (7,8,9) for y,t in ((5,22),(6,27))]+[(10,5,28),(10,6,29)])
    for count in (3,4,4,4,4,4):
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
        codes=plane('a_single',96)
        for dy,line in enumerate(tiles):
            actual=monitor.memory(0x4400+40*(2+y+dy)+3+x,len(line),1)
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
    pose(7,5,((6,),),32)
    expect('fx_priority',3)
    if live():
        raise AssertionError('Goblin used a ranged attack')

    advance(16)
    pose(7,5,((6,),),0)
    arena(1,7)
    advance()
    pose(7,5,skull,32)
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
    point(207,64)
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
    pose(7,5,dragon,32)
    write('a_cursor',9)
    advance()
    expect('health',10)
    write('a_cursor',9)
    advance()
    if plane('enemy_phase')[9]!=3:
        raise AssertionError('Dragon did not pause after its second strike')
    arena(9,11)
    advance()
    pose(11,5,dragon,64)
    if live()!=[8]*3:
        raise AssertionError('Expected fire cone at five cells')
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
    advance(20)
    expect('map_mode',1)
    if monitor.memory(0x5800,2048,1)!=plan:
        raise AssertionError('Full map does not match the dungeon plan')
    monitor.screenshot(out/'full-map.png')
    click()
    advance(20)
    expect('map_mode',0)
    # Exercise the entire score in idle mode. A forced effect in the
    # ten-second gap verifies that the SID event channel still runs.
    write('game_started',0)
    write('walk_auto',0)
    write('music_rest',0)
    write('music_clock',1)
    write('music_index',255)
    advance()
    for step in range(128):
        expect('music_index',step)
        expect('music_volume',min(11,step+1,128-step))
        advance(note_ticks)
    expect('music_rest',20)
    expect('music_volume',0)
    write('fx_pending',2)
    advance()
    expect('fx_priority',2)
    advance(half*20-2)
    expect('music_rest',1)
    expect('music_volume',0)
    advance()
    expect('music_rest',0)
    expect('music_index',0)
    expect('music_volume',1)
    expect('misses',0,2)
    expect('late_splits',0,2)
    if monitor.resource_int('Speed')!=100:
        raise AssertionError('Expected stock VICE speed')
    worst=read('max_cycles',2)
    budget=worst+allowance
    reserve=round(100*(1-budget/period),2)
    if budget>period*.9:
        raise AssertionError(f'{reserve}% frame reserve, peak {worst} at step {read("c_peak_step",2)}')
    return dict(name='cavern-combat',frames=read('measured',2),worst_work_cycles=worst,
                budgeted_cycles=budget,reserve_percent=reserve,misses=0,late_splits=0,
                peak_step=read('c_peak_step',2),passed=True)
