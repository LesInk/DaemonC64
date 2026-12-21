"""Exercise the shipping travel, room and AI code through VICE's monitor."""
from depths import FAMILIES, art_page, roster


def tour(monitor, symbols, out, frame_break, advance, read, write, expect,
         plane, click, arena, live, verify_floor, point, button, half):
    def until(label):
        pc = symbols[label]
        checkpoint = monitor.checkpoint(pc)
        monitor.command(0xaa)
        if monitor.wait_stop() != pc:
            raise AssertionError(f'Missed {label}')
        monitor.command(0x13, checkpoint[:4])

    def key(mask):
        # Simulate a closed switch only while PA5 is selected. A mouse
        # instead grounds PB0 throughout the entire matrix scan.
        until('travel_sample')
        write(0xdc01, 255-mask)
        write(0xdc03, mask)
        until('travel_release')
        write(0xdc03, 0)
        advance(2)

    def arrive(number):
        nonlocal frame_break
        advance(11)
        expect('depth', number)
        expect('generating', 1)
        # Skip 250+ socket round trips. Every VIC frame is still measured.
        monitor.command(0x13, frame_break[:4])
        until('enter_floor')
        frame_break = monitor.checkpoint(symbols['finish_work'])
        advance(15)
        for field in ('a_fault', 'panel', 'generating', 'repaint', 'game_started'):
            expect(field, 0)
        expect('misses', 0, 2)
        expect('late_splits', 0, 2)
        if plane('title', 23)[21:] != f'{number:02}'.encode():
            raise AssertionError(f'Incorrect header on floor {number}')
        if number != 16:
            sizes=plane('a_size',256)
            hp=plane('enemy_hp',256)
            for actor,size in enumerate(sizes[1:],1):
                if hp[actor]!=(0,4,10,24)[size]+(number-1)*size:
                    raise AssertionError(f'Incorrect HP on floor {number}, actor {actor}')
            return verify_floor()

    def step_on(tile):
        # Stage the stair in reach. Use the normal movement collision,
        # underlay and pickup path to trigger the transition.
        write(0x8000+5*128+7, tile)
        write('walk_tap', 1)
        advance(2)

    expect('panel', 6)
    key(1)
    first = arrive(1)
    write('gold', 35)
    key(8)
    advance(13)
    expect('panel', 6)
    key(1)
    advance(13)
    expect('panel', 0)
    if first != verify_floor():
        raise AssertionError('Going to town replaced the live dungeon')
    # Right click on the floor must not trigger a descent.
    click(3, right=True)
    expect('depth', 1)
    expect('generating', 0)
    write('walk_auto', 0)
    write('a_play', bytes(2))
    step_on(29)
    arrive(2)
    key(8)
    rebuilt = arrive(1)
    expect('a_x', 123)
    expect('a_y', 122)
    expect('a_anchor', 122)
    expect('gold', 35, 3)
    if any((a in (1,31)) != (b in (1,31)) for a,b in zip(first, rebuilt)):
        raise AssertionError('Revisiting floor 1 changed its layout')
    key(1)
    arrive(2)
    step_on(28)
    arrive(1)

    # Expected first turn against the knight at (5,5) from (14,5).
    # Check actual displacement and missile types, not just the AI table.
    close = (13,5,[])
    side = (14,4,[])
    wait = (14,5,[])
    bolt = (14,5,[6])
    ball = (14,5,[7])
    cone = (14,5,[8]*3)
    actions = (close,bolt,ball,side,bolt,bolt,wait,cone,wait,close,
               bolt,bolt,ball,close,side,close)
    # On recovery, a warden waits, a beholder circles, a warlock
    # backs away and a dragon advances. Re-schedule the same actor.
    follow = ((12,5),(14,5),(13,5),(13,4),(14,5),(14,4),(14,5),(15,5),
              (13,5),(12,5),(13,5),(14,4),(14,5),(12,5),(13,4),(12,5))
    # At four cells from the knight, several species switch tactics.
    near = ([],[6],[8]*3,[],[6],[6],[],[8]*3,[],[6],[6],[6],[8]*3,[8]*3,[6],[])
    seen = set()
    patterns = set()
    for number in range(1,16):
        if number > 1:
            key(1)
            arrive(number)
        trio = roster(number-1)
        tactics = tuple(FAMILIES[f][size][2] for size,f in enumerate(trio))
        patterns.add(tactics)
        if plane('family',3) != bytes(trio) or plane('tactic',3) != bytes(tactics):
            raise AssertionError(f'Incorrect roster on floor {number}')
        if number <= 8 or number == 15:
            monitor.screenshot(out/f'level-{number:02}.png')
        # Leave all 255 actors active during a burst of player fire.
        write('game_started',1)
        write('invincible',100)
        write('mana',100)
        write('walk_cast',6)
        advance(40)
        write('game_started',0)
        for size,actor in enumerate((2,1,9)):
            page = art_page(trio[size])
            begin,end = (0,8,24,88)[size:size+2]
            if monitor.memory(0x4800+102*8+begin,end-begin,1) != page[begin:end]:
                raise AssertionError(f'Wrong art for size {size+1} on floor {number}')
            species = FAMILIES[trio[size]][size]
            if species in seen:
                continue
            seen.add(species)
            arena(actor,14)
            write('game_started',1)
            advance()
            actual = plane('a_x')[actor],plane('a_y')[actor],live()
            if actual != actions[species[2]]:
                raise AssertionError(f'{species[0]} first turn {actual}, expected {actions[species[2]]}')
            write('a_cursor',actor)
            advance()
            pos = plane('a_x')[actor],plane('a_y')[actor]
            if pos != follow[species[2]]:
                raise AssertionError(f'{species[0]} recovery at {pos}, expected {follow[species[2]]}')
            arena(actor,10)
            advance()
            if live() != near[species[2]]:
                raise AssertionError(f'{species[0]} at four cells fired {live()}')
            write('game_started',0)
        if number % 8 == 0:
            print(f'Checked {number} floors', flush=True)
    if len(seen) != 24 or len(patterns) != 15:
        raise AssertionError('Missing species or repeated tactical mix')
    key(1)
    arrive(16)
    key(1)
    expect('depth',16)
    expect('generating',0)
    from finale_reference import showdown
    showdown(monitor, symbols, out, advance, read, write, expect, plane,
             click, live, point, button, half, key, until)
    return dict(floors=16, species=len(seen)+1, tactical_mixes=len(patterns), victory=True)
