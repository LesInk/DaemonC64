"""Exercise item identity and effects in the ordinary interactive PRG."""
import struct


def check_items(monitor, symbols, out, advance, read, write, expect, plane,
                click, point, button, sheet, arena, half):
    def cell(x,y):
        point(35+x*8,20+y*8)
        advance(2)

    def text(address, width=32):
        return ''.join(chr(c+64 if 0<c<27 else c)
                       for c in monitor.memory(address,width,1)).rstrip()

    def header():
        return text(0x4400,40)

    def world(x,y,n=1):
        return monitor.memory(0x8000+128*y+x,n,1)

    def picture(name):
        monitor.screenshot(out/(name+'.png'))

    # Start just below the threshold, then let an actual lethal bolt
    # and its flash retire. Keep overflow and bank exactly five points.
    write('pack',bytes(27))
    arena(1,10)
    write('game_started',1)
    write('xp',17)
    write('a_cursor',25)
    write(symbols['enemy_hp']+1,4)
    write('shot_life',6)
    write('shot_x',10)
    write('shot_y',5)
    advance(12)
    expect('xp',1)
    expect('char_level',2)
    expect('unspent',1)
    if plane('HUD_SCREEN',185)[167:]!=bytes([0xe0]+[0xb0]*17):
        raise AssertionError('XP bar did not roll over')
    sheet(3)
    picture('level-ready')
    button(11,17)
    expect('panel',7)
    button(14,4)  # cannot refund a base stat
    expect('draft_left',5)
    button(21,4)
    button(21,4)
    button(21,4)  # level 2 permits at most 6
    expect('draft',6)
    expect('draft_left',3)
    button(14,4)
    expect('draft',5)
    expect('draft_left',4)
    button(11,14)  # cannot commit a partial batch
    expect('panel',7)
    expect('permanent',4)
    # Close with C through the panel dispatcher. Keep inventory open.
    pc=symbols['panel_input']
    checkpoint=monitor.checkpoint(pc)
    monitor.command(0xaa)
    if monitor.wait_stop()!=pc:
        raise AssertionError('Missed panel dispatch')
    monitor.command(0x13,checkpoint[:4])
    write('panel_keys',1)
    advance(14)
    expect('panel',2)
    expect('permanent',4)
    expect('unspent',1)
    sheet(1)
    button(11,17)
    expect('draft',4)
    expect('draft_left',5)
    for row in (4,4,6,8,10):
        button(21,row)
    expect('draft_left',0)
    picture('level-up')
    button(11,14)
    expect('panel',1)
    expect('unspent',0)
    if plane('permanent',4)!=bytes((6,5,5,5)) or plane('strength',4)!=plane('permanent',4):
        raise AssertionError('Commit did not apply all permanent stats')
    picture('level-committed')
    # The next batch may not refund the previous one.
    write('char_level',3)
    write('unspent',1)
    button(11,17)
    button(14,4)
    expect('draft',6)
    expect('draft_left',5)
    button(20,14)
    expect('panel',1)
    # Fresh base for the original equipment ratings fixtures.
    write('char_level',1)
    write('unspent',0)
    write('xp',0)
    write('permanent',bytes([4]*4))
    write('repaint',128)
    advance(14)
    arena()
    write('game_started',0)
    ranks = [0x01,0x12,0x23,0x34,0x45,0x52,0x61,0x66,0x47,0x58,0x69,0x6a]
    write('bag',bytes(ranks))
    sheet(3)
    cell(1,2)
    if not header().startswith('SLOT: WEAPON'):
        raise AssertionError('Missing empty weapon prompt: '+header())
    picture('slots')
    for i,item in enumerate(ranks):
        cell(17+4*(i%4),2+3*(i//4))
        expect('tip',item)
        rank=item>>4
        stats=text(0x442b)
        if stats.count('+') != (1,2,3,4,4,5,4)[rank]:
            raise AssertionError(f'{header()} has wrong modifiers: {stats}')
        expect('tip_rows',1+(rank>=4))
        if rank>=4 and not text(0x4453):
            raise AssertionError('Missing gear power')
        if i in (3,5,6):
            picture('tier-'+str(rank))
    cell(1,17)
    expect('tip_rows',0)
    picture('inventory')
    button(21,5)     # Mythic crossbow
    button(5,2)
    expect('pack',0x5200,2)
    expect('power',5)
    if read('max_mp')<=100 or read('max_hp')<=20 or read('shot_bonus')<=2:
        raise AssertionError('Equipped bonuses did not change derived stats')
    button(25,5)     # Unique sword
    button(1,2)
    expect('pack',0x61)
    picture('equipped')
    sheet(1)
    button(5,2)
    button(17,7)
    expect('power',0)
    expect('max_mp',104)  # Sword grants STR, INT and DEX
    sheet(0)
    if world(17,7)!=bytes([0xe8]):
        raise AssertionError(f'Ground crossbow lost rarity: {world(17,7)}')
    cell(17,7)
    expect('tip',0x52)
    picture('ground')
    cell(22,7)
    expect('tip_rows',0)
    # Verify all four quadrant bytes on a manually dropped unique sword.
    sheet(1)
    button(1,2)
    button(17,9)
    sheet(0)
    if world(17,9,2)+world(17,10,2)!=bytes(range(244,248)):
        raise AssertionError('Bad unique sword quadrants')
    cell(18,10)
    expect('tip',0x61)
    cell(21,7)
    write('bag',bytes(16))
    # Approach with the right edge of the knight. Picking up one corner
    # must remove the entire object and preserve the tier in the bag.
    arena(items=[(7,5,244),(8,5,245),(7,6,246),(8,6,247)])
    write('walk_tap',1)
    advance(2)
    expect('bag',0x61)
    if world(8,5)+world(8,6)!=bytes(2):
        raise AssertionError('Stale right half after picking up gear')

    # Use real equip clicks to start the periodic barrier.
    write('bag',bytes([0x41]))
    sheet(3)
    button(17,3)
    button(1,2)
    expect('power',4)
    sheet(0)
    arena(2,7)
    write('pulse',0)
    write('ward_phase',0)
    write('game_started',1)
    advance()
    expect('ward',31)
    expect('health',20)
    point(59,162)
    expect('tip',144)
    advance(2)
    picture('barrier')
    write('game_started',0)
    arena()
    write('game_started',1)
    write('ward_phase',0)
    write('pulse',0)
    advance()
    expect('ward',32)
    advance(10*half-1)
    expect('ward',32)
    advance()
    expect('ward',0)
    advance(10*half)
    expect('ward',32)
    sheet(3)
    button(1,2)
    button(17,3)
    expect('ward',0)
    sheet(0)
    point(28,9)
    write('gold',bytes(3))
    for tile,total in ((17,1),(41,11),(42,111),(43,1111)):
        arena(items=[(7,5,tile)])
        cell(7,5)
        if text(0x442b)!='+'+str({17:1,41:10,42:100,43:1000}[tile])+' GOLD':
            raise AssertionError(f'Wrong gold tooltip for {tile}: {text(0x442b)}')
        write('a_play',bytes(2))
        write('walk_tap',1)
        advance()
        expect('gold',total,3)
    # Drive the actual lethal-flash expiry with seeds whose next LFSR
    # output falls immediately inside or outside each probability band.
    for actor,limit in ((2,102),(1,110),(9,120)):
        for bottles,threshold in ((4,limit),(0,min(120,100+2*(limit-100)))):
            for roll in (99,100,threshold-1,threshold,145,146):
                arena(actor,12)
                write('potions',bottles)
                write('seed',struct.pack('<H',2*(roll if roll else 1)))
                # For rolls >=128 the shifted 16-bit value is still roll.
                write(symbols['enemy_hp']+actor,0)
                write(symbols['flash_ring']+1,actor)
                write('a_cursor',25)
                advance()
                tile=world(12,5)[0]
                valid = (tile==43 if roll<100 else tile==22 if roll<threshold
                         else tile==0 if roll<146 else 32<=tile<=39 or tile>=160)
                if not valid:
                    raise AssertionError(f'Roll {roll} actor {actor} belt {bottles} gave {tile}')
    # Stress the longest stat pass and every power icon with real swaps.
    # Both ring slots can hold a ring, but the unique passive is a flag.
    slots = plane('slot_type',11)
    for rank in (5,6):
        write('pack',bytes(rank*16+k for k in slots)+bytes(16))
        sheet(3)
        button(1,2)
        button(1,2)
        cell(1,2)
        expect('tip',rank*16+1)
        if rank==5:
            expect('power',5)
            expect('max_hp',32)
            expect('max_mp',124)
            if min(plane('strength',4))<48:
                raise AssertionError('Full mythic gear failed to grant four attributes')
        else:
            if plane('power',11)!=bytes([0]+[6]*10):
                raise AssertionError('Missing unique powers')
            for index in range(1,11):
                point(59+index*8,162)
                expect('tip',144+index)
        picture('full-'+str(rank))
        sheet(0)
    # A unique sword heals on melee, while a defender with Stone can
    # absorb a goblin strike. The bow and spell paths use separate stats.
    arena(2,7)
    write('health',10)
    write('mana',0)
    write('swing_delay',0)
    write('game_started',0)
    cell(7,5)
    write('game_started',1)
    write('walk_cast',1)
    advance()
    expect('health',11)
    expect('outgoing_type',0)
    for kind,school,stat in ((0,0,'shot_bonus'),(2,1,'spell_bonus'),(5,2,'spell_bonus')):
        arena(1,10)
        write('mana',20)
        write('game_started',1)
        write('shot_type',kind)
        write('shot_life',6)
        write('shot_x',10)
        write('shot_y',5)
        write(symbols['enemy_hp']+1,60)
        write('a_cursor',25)
        advance(2)
        expect('outgoing_type',school)
        expected=60-plane('skill_damage',6)[kind]-read(stat)
        if plane('enemy_hp')[1]!=expected:
            raise AssertionError(f'Wrong damage from skill {kind+1}')
        expect('mana',21)
    for kind,school in ((6,0),(7,1),(8,1)):
        arena()
        write('incoming_type',255)
        write('shot_type',kind)
        write('shot_life',6)
        write('shot_x',5)
        write('shot_y',5)
        advance(2)
        expect('incoming_type',school)
        expect('health',20 if school else 19)
    expect('a_fault',0)
