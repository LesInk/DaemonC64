"""Campaign finale and suspension checks on the shipping 6510 game."""
def showdown(monitor, symbols, out, advance, read, write, expect, plane,
             click, live, point, button, half, key, until):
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
    if ground.count(0)<320 or 29 in ground or ground.count(28)!=1:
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
    advance(20)
    expect('panel',6)
    expect('portal_trip',1)
    expect('a_x',6)
    expect('a_y',6)
    frozen = world()
    def state():
        return tuple(plane(k,n) for k,n in (
            ('a_play',2),('a_x',256),('a_y',256),('enemy_hp',256),
            ('shot_life',128),('map_known',128),('fire_clock',1),('blast_clock',1)))
    suspended=state()
    write('gold',30)
    for _ in range(4):
        button(5,13)
    expect('scrolls',4)
    expect('gold',30-3*(5-old_scrolls),3)
    picture('town')
    key(1)
    advance(28)
    expect('panel',0)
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
    expect('health',16)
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
    expect('health',4)
    # Fire through the mouse path. A finishing blow must stop the
    # remaining guards even if there are missiles still in flight.
    write('invincible',200)
    write('shot_life',bytes(16))
    write('walk_power',0)
    write('skill_delay',0)
    hp=boss_hp()
    at_boss()
    click()
    advance(16)
    if boss_hp()!=hp-4:
        raise AssertionError(f'Bolt did not hurt the boss: {hp} -> {boss_hp()}')
    write(symbols['enemy_hp']+255,4)
    at_boss()
    click()
    advance(28)
    expect('victory',1)
    expect('panel',8)
    play=read('a_play',2)
    key(8)
    advance(10)
    expect('a_play',play,2)
    expect('depth',16)
    picture('victory')
    button(15,13)
    expect('panel',6)
    expect('victory',0)
    expect('char_level',1)
    expect('unspent',0)
    expect('scrolls',2)
