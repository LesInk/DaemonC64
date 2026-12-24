"""Exercise the shipping travel, room and AI code through VICE's monitor."""
from depths import FAMILIES, art_page, roster


def verify_instruments(monitor, symbols, track):
    """Inspect the live gate instructions after selection, including returns to town."""
    # All three special themes restore the pulse lead. The arena
    # drives SID voice 2 directly with percussion instead of bass.
    instrument = 0 if track in (3, 4, 5) else track
    lead, bass = ((0x40, 0x10), (0x10, 0x40), (0x20, 0x40))[instrument]
    for voice, wave in (('lead', lead), ('bass', bass)):
        for state, gate in (('off', 0), ('on', 1)):
            name = f'{voice}_gate_{state}'
            operand = monitor.memory(symbols[name] + 1, 1, 1)[0]
            if operand != wave | gate:
                raise AssertionError(f'Track {track} left {name} at ${operand:02x}')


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
        panel=read('panel')
        advance()
        if not panel:
            # The shipping game ignores the debug keys. Drive the same
            # pending command as walking onto a stair for the floor tour.
            expect('travel_edge',0)
            expect('generating',0)
            write('stair_cmd',mask)
        advance()

    playlist=[]
    def check_song():
        track=read('song')
        if track>=3 or (playlist and playlist[-1]==track):
            raise AssertionError(f'Dungeon track repeated on floor {read("depth")}: {playlist} -> {track}')
        verify_instruments(monitor, symbols, track)
        playlist.append(track)
        if len(playlist)%3==0 and len(set(playlist[-3:]))!=3:
            raise AssertionError(f'Incomplete three-song group: {playlist}')

    def arrive(number):
        nonlocal frame_break
        advance(11)
        expect('depth', number)
        expect('generating', 1)
        if number == 16:
            expect('song', 4)
            verify_instruments(monitor, symbols, 4)
        else:
            check_song()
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
                elite = number>=4 and actor%32==(24,26,25)[(number-4)%3]
                if hp[actor]!=((0,4,10,24)[size]+(number-1)*size)*(2 if elite else 1):
                    raise AssertionError(f'Incorrect HP on floor {number}, actor {actor}')
            return verify_floor()

    def defeat():
        # Accept the game-over prompt with an actual RETURN edge.
        write(0xdc01,253)
        write(0xdc03,2)
        advance()
        write(0xdc03,0)
        advance(14)
        expect('panel',6)
        expect('fallen',1)
        expect('health',read('max_hp'))
        expect('mana',read('max_mp'))

    def check_defeat():
        # Every survivor was wounded, including 8 elites and ID 255.
        # Keep one ordinary corpse in its pending flash slot.
        full=bytearray(plane('enemy_hp',256))
        full[3]=0
        write('enemy_hp',bytes(min(v,1) if i else v for i,v in enumerate(full)))
        write('flash_ring',3)
        write('gold',(131079).to_bytes(3,'little'))
        write('xp',17)
        write('bag',0x12)
        write('health',0)
        advance()
        defeat()
        expect('gold',117972,3)
        expect('potion_price',8)
        expect('scroll_price',15)
        expect('enemy_hp',full[0])
        if plane('enemy_hp',256)[255]!=1:
            raise AssertionError('The heal pass ran before returning')
        expect('song',3)
        verify_instruments(monitor, symbols, 3)
        key(1)
        advance(32)
        check_song()
        for name,value in [('panel',0),('game_started',0),('a_x',2),('a_y',2),
                           ('depth',4),('fallen',0),('stair_lock',1),('bag',0x12),('xp',17)]:
            expect(name,value)
        if plane('enemy_hp',256)!=full:
            raise AssertionError('Return did not heal exactly the living monsters')
        write('walk_tap',1)
        advance(2)
        expect('a_x',3)
        expect('game_started',1)
        write('game_started',0)
        write('bag',0)
        write('xp',0)

    def test_elites(number):
        # Preserve the real elite IDs, sizes and table-driven XP for
        # this floor. Stage clear terrain and a straight pursuit so
        # the same checks cover all three footprint sizes.
        slot=read('elite_slot')
        size=plane('a_size',256)[slot]
        hp=2*((0,4,10,24)[size]+(number-1)*size)
        sample=(0,2,1,9)[size]
        tactics=plane('tactic',3)
        write('tactic',bytes(3))

        def stage(trait,x=10):
            actor=slot+32*trait
            arena(sample,x)
            write('game_started',0)
            write(symbols['enemy_hp']+sample,0)
            write(symbols['a_x']+actor,x)
            write(symbols['a_y']+actor,5)
            write(symbols['enemy_hp']+actor,hp)
            write(symbols['row_heads']+5,actor)
            write('a_cursor',actor)
            point(35+8*x,60)
            expect('hud_target',32+trait%4)
            write('game_started',1)
            return actor

        def tile(x):
            return monitor.memory(0x8000+5*128+x,1,1)[0]

        actor=stage(0)
        advance()
        if plane('a_x',256)[actor]!=9 or tile(9+size)!=60:
            raise AssertionError('Missing fire trail on the trailing edge')
        # A valuable underlay must survive the same move.
        actor=stage(0)
        write(0xf400+actor+256*(size-1),17)
        advance()
        if tile(9+size)!=17:
            raise AssertionError('Burning destroyed covered loot')

        actor=stage(1,7)
        write(symbols['enemy_hp']+actor,hp-1)
        write('invincible',3)
        advance()
        if plane('enemy_hp',256)[actor]!=hp-1:
            raise AssertionError('Vampire drained through protection')
        write('invincible',0)
        write('a_cursor',actor)
        write(symbols['enemy_phase']+actor,0)
        advance()
        if read('health')>=20 or plane('enemy_hp',256)[actor]!=hp:
            raise AssertionError('Vampire healing or cap failed')

        actor=stage(3)
        advance()
        if live()!=[7]*3 or len(set(zip(plane('shot_vx')[1:4],plane('shot_vy')[1:4])))!=3:
            raise AssertionError('Enchanted volley is missing a direction')

        actor=stage(2)
        write(symbols['enemy_hp']+actor,0)
        write(symbols['flash_ring']+1,actor)
        advance()
        expect('blast_fuse',half+8)
        advance(half)
        expect('hud_target',36)
        if live():
            raise AssertionError('Explosion fired during warning')
        advance(8)
        expect('blast_fuse',0)
        if live()!=[8]*8:
            raise AssertionError(f'Incomplete burst from explosive elite: {live()}')
        write('game_started',0)
        write('tactic',tactics)
        expect('a_fault',0)

    def step_on(tile):
        # Stage the stair in reach. Use the normal movement collision,
        # underlay and pickup path to trigger the transition.
        write(0x8000+5*128+7, tile)
        write('walk_tap', 1)
        advance(2)

    expect('panel', 6)
    expect('song',3)
    verify_instruments(monitor, symbols, 3)
    key(1)
    first = arrive(1)
    write('gold', 35)
    key(8)
    advance(13)
    expect('panel', 6)
    expect('song',3)
    verify_instruments(monitor, symbols, 3)
    key(1)
    advance(13)
    expect('panel', 0)
    check_song()
    if first != verify_floor():
        raise AssertionError('Going to town replaced the live dungeon')
    # Right click on the floor must not trigger a descent.
    click(3, right=True)
    expect('depth', 1)
    expect('generating', 0)
    write('walk_auto', 0)
    write('a_play', bytes(2))
    step_on(37)
    arrive(2)
    key(8)
    rebuilt = arrive(1)
    expect('a_x', 123)
    expect('a_y', 122)
    expect('a_anchor', 143)
    expect('gold', 35, 3)
    if any((a in (1,31)) != (b in (1,31)) for a,b in zip(first, rebuilt)):
        raise AssertionError('Revisiting floor 1 changed its layout')
    key(1)
    arrive(2)
    step_on(34)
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
        if number==4:
            check_defeat()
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
        if 4<=number<=6:
            test_elites(number)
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
             click, live, point, button, half, key, until, defeat, arrive)
    return dict(floors=16, species=len(seen)+1, tactical_mixes=len(patterns), victory=True)
