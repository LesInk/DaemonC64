"""Campaign finale and suspension checks on the shipping 6510 game."""
def showdown(monitor, symbols, out, advance, read, write, expect, plane,
             click, live, point, button, half, key, until, defeat, arrive):
    def world():
        return monitor.memory(0x8000, 16384, 1)

    def picture(name):
        monitor.screenshot(out/(name+'.png'))

    def boss_hp():
        return plane('enemy_hp',256)[255]

    def at_boss():
        point(35+18*8,20+8*8)
        expect('mouse_target',14)

    ground = world()
    if (ground.count(0)<320 or any(t in ground for t in (29,33,35,37))
            or tuple(ground[258+i] for i in (0,1,128,129))!=(28,32,34,36)):
        raise AssertionError('Expected an open arena with only an up stair')
    if sum(bool(hp) for hp in plane('enemy_hp',256)[1:255])!=12:
        raise AssertionError('Missing arena guards')
    for i in range(16):
        if ground[(7+i//4)*128+17+i%4]!=44+i:
            raise AssertionError('Missing 4x4 demon footprint')
    at_boss()
    click(4)
    expect('a_play',0,2)
    expect('game_started',0)
    expect('mana',100)
    picture('level-16')
    # Run a complete arena loop while movement is paused. The clock
    # must land on the same frame of the same attack at either rate.
    expect('song',4)
    index, clock = read('music_index'), read('music_clock')
    lead = read('music_rest'), read('music_loops')
    start_frame = read('step_count',2)
    # Match the two gate writes against the packed score, including
    # sixteenth-note drum fills during notes held across several steps.
    hits=plane('battle_hits',64)
    lead_data=plane('battle_lead',symbols['battle_lead_end']-symbols['battle_lead'])
    lead_steps=set()
    step=0
    for code in lead_data:
        lead_steps.add(step)
        step+=1+(code>>4)
    if step!=256 or not any(hits):
        raise AssertionError('Missing percussion or incomplete battle melody')
    for offset in range(1,257):
        step=(index+offset)&255
        advance(read('music_clock')-1)
        if (hits[step//4]>>(2*(step%4)))&3:
            until('drum_strike')
        if step in lead_steps:
            until('special_lead_strike')
        advance()
        expect('music_index',step)
    # The tour usually began partway through the first step. Finish
    # at that same offset after the last attack, including on PAL.
    advance(plane('battle_frames',16)[index&15]-clock)
    expect('step_count',(start_frame+48*half)&65535,2)
    expect('song',4)
    expect('music_index',index)
    expect('music_rest',lead[0])
    expect('music_loops',lead[1])
    expect('music_clock',clock)
    expect('game_started',0)
    write('walk_tap',2)
    advance()
    expect('game_started',1)
    expect('a_y',6)
    write('invincible',220)
    advance(2*half+2)
    if world().count(60)<6 or 9 not in live() or 207 not in plane('shot_art'):
        raise AssertionError(f'Missing flames or heavy attack: {live()}, flames={world().count(60)}')
    picture('fire')
    # In the middle of an active wave, stage the T switch on port B.
    # Other keyboard columns share that row, so isolate the T sample.
    old_scrolls=read('scrolls')
    until('scroll_sample')
    write(0xdc01,191)
    write(0xdc03,64)
    until('scroll_release')
    write(0xdc03,0)
    advance(2)
    expect('portal_live',1)
    expect('scrolls',old_scrolls-1)
    expect('portal_col',7)
    expect('portal_row',6)
    def gate_cells(board):
        return bytes(board[y*128+x] for y in (6,7) for x in (7,8))
    if gate_cells(world()) != bytes((61,62,63,64)):
        raise AssertionError('Missing 2x2 portal')
    advance(3)
    picture('portal')
    write('walk_tap',1)
    for elapsed in range(1,10):
        advance()
        if read('stair_cmd')==2:
            break
    expect('stair_cmd',2)
    saved_seed=read('seed',2)
    until('stock_roll')
    # Predict the eleven offers from the actual shop seed. The final
    # floor caps routine stock at legendary.
    seed=read('seed',2)
    offers=bytearray(plane('slot_type',11))
    for i in reversed(range(11)):
        seed=(seed>>1)^(0xb400 if seed&1 else 0)
        roll=((seed^(seed>>8))&255)>>1
        offers[i]+=16*sum(roll>=cut for cut in (10,36,77,116))
    advance(20-elapsed)
    if plane('stock',11)!=offers:
        raise AssertionError('Deep shop did not apply the final floor rarity weights')
    expect('seed',saved_seed,2)
    expect('panel',6)
    expect('song',3)
    expect('portal_trip',1)
    expect('a_x',6)
    expect('a_y',6)
    frozen = world()
    def state():
        return tuple(plane(k,n) for k,n in (
            ('a_play',2),('a_x',256),('a_y',256),('enemy_hp',256),
            ('shot_life',128),('map_known',128),('fire_clock',1),('blast_clock',1)))
    suspended=state()
    write('gold',bytes((250,0,0)))
    for _ in range(4):
        button(5,13)
    expect('scrolls',4)
    expect('gold',250-63*(5-old_scrolls),3)
    picture('town')
    key(1)
    advance(28)
    expect('panel',0)
    expect('song',4)
    expect('game_started',0)
    expect('portal_live',0)
    at_boss()
    click(3)
    cleaned=bytearray(frozen)
    cleaned[6*128+8]=cleaned[7*128+8]=0
    if suspended!=state() or cleaned!=world():
        raise AssertionError('Shop visit advanced or regenerated the fight')
    write('walk_tap',3)
    advance()
    expect('game_started',1)
    expect('a_x',5)
    if gate_cells(world())!=bytes(4):
        raise AssertionError('Portal survived its return trip')

    # Stage the knight beside the first flame on the original board.
    # Walk across it with real collision and expire it while covered.
    # Repositioning from the clean spawn layout leaves the guards intact.
    board=bytearray(ground)
    for y in (5,6):
        board[y*128+5:y*128+7]=bytes(2)
    board[6*128+12:6*128+14]=bytes((2,3))
    board[7*128+12:7*128+14]=bytes((4,5))
    board[7*128+14]=60
    write(0x8000,board)
    write('a_x',12)
    write('a_y',6)
    write('shot_life',bytes(16))
    write('a_cursor',3)
    write('health',20)
    write('invincible',0)
    write('fire_clock',6*half-2)
    write('fire_wave',1)
    write('blast_clock',100)
    advance()
    write('a_play',bytes(2))
    write('walk_tap',1)
    advance()
    expect('a_x',13)
    expect('health',14)
    if monitor.memory(0xf700,1,1)!=bytes([60]):
        raise AssertionError('Missing fire in the lower right underlay')
    advance()
    if monitor.memory(0xf700,1,1)!=bytes(1) or world()[7*128+14]!=5:
        raise AssertionError('Extinguishing a covered flame damaged the knight')
    write('a_cursor',3)
    write('invincible',0)
    write('shot_type',9)
    write('shot_x',13)
    write('shot_y',6)
    write('shot_vx',0)
    write('shot_vy',0)
    write('shot_life',4)
    advance(2)
    expect('health',0)
    # A death resets the entire fight, even a broken final phase.
    write('boss_phase',3)
    write(symbols['enemy_hp']+49,0)
    write(symbols['enemy_hp']+255,2)
    defeat()
    expect('song',3)
    if plane('stock',11)!=offers:
        raise AssertionError('A second town visit rerolled stock')
    key(1)
    arrive(16)
    expect('boss_phase',1)
    expect('game_started',0)
    if boss_hp()!=160 or sum(bool(hp) for hp in plane('enemy_hp',256)[1:255])!=12:
        raise AssertionError('The full encounter did not reset')
    # Isolate the combat state machine from pathfinding. Stage actual
    # projectile impacts at the target. All damage is dealt by the PRG.
    write('walk_tap',2)
    advance()
    write('invincible',245)
    def strike(actor, size=1):
        x=plane('a_x',256)[actor]
        y=plane('a_y',256)[actor]
        write('shot_life',bytes(16))
        write('shot_type',0)
        write('shot_vx',0)
        write('shot_vy',0)
        write('shot_x',x+size//2)
        write('shot_y',y+size//2)
        write('shot_life',5)
        advance(2)
    write('shot_bonus',76)
    for actor in (49,153):
        strike(255,4)
        if boss_hp()!=160:
            raise AssertionError('A living giant failed to protect Daemon')
        strike(actor,3)
        if plane('enemy_hp',256)[actor]:
            raise AssertionError('A direct hit missed the giant')
    advance(10)
    for stage in (1,2,3):
        expect('boss_phase',stage)
        if boss_hp()!=160:
            raise AssertionError('Phase did not start at 160 HP')
        write('invincible',240)
        if stage>1:
            strike(255,4)
            if boss_hp()!=160:
                raise AssertionError('The phase transition was vulnerable')
            advance(2*half)
            write('blast_clock',half+2)
            advance(4)
            if not read('eruption'):
                raise AssertionError('Missing ground warning')
            picture(f'phase-{stage}')
            advance(half)
            expect('eruption',0)
            if stage==2 and 8 not in live():
                raise AssertionError('Missing second-phase cone')
            if stage==3:
                write('attack_number',3)
                write('blast_clock',1)
                write('shot_life',bytes(16))
                advance(8)
                if live().count(7)<8:
                    raise AssertionError(f'Missing radial burst: {live()}')
        for _ in range(4):
            strike(255,4)
        if boss_hp()!=80:
            raise AssertionError('Phase took incorrect damage')
        for _ in range(4):
            strike(255,4)
    advance(28)
    expect('victory',1)
    expect('panel',8)
    expect('song',5)
    if read('music_index') > 1:
        raise AssertionError('Victory did not start a fresh score')
    play=read('a_play',2)
    key(8)
    advance(10)
    expect('a_play',play,2)
    expect('depth',16)
    picture('victory')
    advance(32*half)
    expect('music_index',31)
    advance(2*half)
    expect('music_index',31)
    expect('song',5)
    expect('a_play',play,2)
    button(15,13)
    expect('panel',6)
    expect('song',3)
    expect('victory',0)
    expect('char_level',1)
    expect('unspent',0)
    expect('scrolls',2)
