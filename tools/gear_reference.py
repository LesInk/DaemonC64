"""Exercise item identity and effects in the ordinary interactive PRG."""
import struct


def check_counter(monitor, symbols, write, expect):
    """Check individual VIC screen writes, including those between frames."""
    # An unused bag cell stays dotted throughout these trades. A transient
    # world/blank write would be invisible in an end-of-frame screenshot.
    cell=0x4400+40*(symbols['FIELD_ROW']+5)+3+17
    watch=monitor.command(0x12,struct.pack('<HHBBBBB',cell,cell,1,1,2,0,0))
    writes=0
    def until(label='finish_work'):
        nonlocal writes
        target=symbols[label]
        checkpoint=monitor.checkpoint(target) if label!='finish_work' else None
        while True:
            monitor.command(0xaa)
            pc=monitor.wait_stop()
            if pc==target:
                break
            if pc==symbols['finish_work']:
                raise AssertionError(f'Missed {label}')
            writes+=1
            if monitor.memory(cell,1,1)!=bytes([194]):
                raise AssertionError(f'Exposed the background while trading at PC {pc:04x}')
        if checkpoint:
            monitor.command(0x13,checkpoint[:4])

    def press(key):
        # Ground the shared PB4 line only on the selected keyboard column.
        until(key+'_sample')
        write(0xdc01,239)
        write(0xdc03,16)
        until(key+'_release')
        write(0xdc03,0)
        until()

    def toggle():
        press('character')
        press('character')
        for _ in range(14):
            until()

    def click_cell(col,row,shift=False):
        write('mouse_x',struct.pack('<HB',35+col*8,20+row*8))
        if shift:
            press('shift')
        else:
            until()
        write(0xdc01,239)
        write(0xdc03,16)
        until()
        write(0xdc03,0)
        for _ in range(14):
            until()

    stock=monitor.memory(symbols["stock"],11,1)
    click_cell(4,2)
    expect('bag',1)
    toggle()
    expect('panel',3)
    click_cell(17,3)
    click_cell(1,4)
    expect('pack',1)
    click_cell(1,4)
    click_cell(17,3)
    expect('bag',1)
    press('space')
    press('space')
    for _ in range(14):
        until()
    expect('panel',6)
    if stock!=monitor.memory(symbols['stock'],11,1):
        raise AssertionError('Fitting screen rerolled counter')
    click_cell(17,3,shift=True)
    expect('gold',12,3)
    expect('bag',0)
    expect('game_started',0)
    monitor.command(0x13,watch[:4])
    if writes!=6:
        raise AssertionError(f'Expected one write per redraw, observed {writes}')
    # Check prices for every template at the cap. Ensure even a
    # four-digit quote keeps the whole power area clear of its digits.
    def quote():
        return ''.join(chr(c+64 if 0<c<27 else c)
                       for c in monitor.memory(0x4453+19,13,1)).strip()
    write('char_level',32)
    write('bag_levels',31)
    for rank,bonus in enumerate((0,5,14,30,60,110,180)):
        for i,base in enumerate((2,3,1,3,4,2,3,2,1,2),1):
            slot=i-1+(i>=4)
            item=16*rank+i
            value=base+62+bonus
            write(symbols['stock']+slot,item)
            write('bag',item)
            for x,y,label,price in ((4,2+slot,'BUY',value*min(5+rank,10)),
                                    (17,3,'SELL',value)):
                write('mouse_x',struct.pack('<HB',35+8*x,20+8*y))
                until()
                if quote()!=f'{label} {price} GOLD':
                    raise AssertionError(f'Wrong {label} for {item:02x}: {quote()}')
    # Borrow from the third wallet byte when buying the most
    # expensive armor, then sell it and check both item fields.
    write('bag',0)
    write('gold',(65536).to_bytes(3,'little'))
    click_cell(4,7)
    expect('bag',0x65)
    expect('bag_levels',31)
    expect('gold',65536-2460,3)
    click_cell(17,3,shift=True)
    expect('bag',0)
    expect('bag_levels',0)
    expect('gold',65536-2460+246,3)
    write('gold',bytes((20,0,0)))
    write('stock',stock)
    write('char_level',1)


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

    # Verify the four real VIC character codes and all four color
    # cells for every item and tier, including level bit four.
    def ground_record(k,rank,level):
        right=208+2*rank+(level>>4)
        return bytes((128+4*k+(level&3),right,168+4*k+((level>>2)&3),right+16))

    def check_art(x,y,k,rank):
        addr=0x4400+40*(symbols['FIELD_ROW']+y)+3+x
        def cells(a,bank=1):
            return monitor.memory(a,2,bank)+monitor.memory(a+40,2,bank)
        screen=cells(addr)
        colors=bytes(v&15 for v in cells(addr+0x9400,0))
        if screen!=bytes(range(196+4*k,200+4*k)) or colors!=bytes([(12,1,6,7,8,4,9)[rank]])*4:
            raise AssertionError(f'Floor item {k+1} rank {rank}: {screen.hex()} colors {colors.hex()}')

    # Inspect a real generated item before switching to the flat room.
    # Move the camera only. Decode the tooltip and compare it with the
    # screen codes and actual color RAM rather than the palette table.
    board=world(0,0,16384)
    pos=next(i for i,tile in enumerate(board) if 128<=tile<168
             and 6<=i%128<=98 and 6<=i//128<=112)
    row,col=divmod(pos,128)
    write('coarse_x',col-6)
    write('coarse_y',row-6)
    sheet(0)
    cell(7,7)
    desc=read('tip')
    if not 1<=desc&15<=10 or desc>>4>6:
        raise AssertionError('Missing generated gear tooltip')
    check_art(6,6,(desc&15)-1,desc>>4)
    point(250,8)
    write('coarse_x',0)
    write('coarse_y',0)
    sheet(0)

    # Start just below the threshold, then let an actual lethal bolt
    # and its flash retire. Keep overflow and bank exactly five points.
    write('pack',bytes(27))
    write('levels',bytes(27))
    arena(1,10)
    write('game_started',1)
    write('xp',53)
    write('a_cursor',25)
    write(symbols['enemy_hp']+1,4)
    write('shot_life',6)
    write('shot_x',10)
    write('shot_y',5)
    advance(12)
    expect('xp',1)
    expect('char_level',2)
    expect('xp_target',62,2)
    expect('unspent',1)
    if plane('HUD_SCREEN',185)[167:]!=bytes([0xb0]*18):
        raise AssertionError('XP bar did not roll over')
    point(204,196)
    click()
    advance(13)
    expect('panel',7)
    expect('draft_left',5)
    button(20,14)
    expect('panel',1)
    sheet(3)
    inks=set()
    for _ in range(33):
        inks.add(plane('HUD_SCREEN',186)[185])
        advance()
    if inks!={0,0x70} or plane('HUD_BITMAP',1488)[1480:]!=bytes.fromhex('ff8199bdbd9981ff'):
        raise AssertionError('Missing flashing XP button or border')
    for _ in range(32):
        if plane('HUD_SCREEN',186)[185]:
            advance(2)
            break
        advance()
    picture('level-ready')
    point(204,196)
    click()
    advance(13)
    expect('panel',7)
    button(20,14)
    expect('panel',3)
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
    if plane('HUD_SCREEN',186)[185]:
        raise AssertionError('Upgrade indicator remained on after OK')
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
    for shift in (1,2,3,4,5,6,0):
        drops=[]
        for k in range(10):
            x,y=9+4*(k%5),5+4*(k//5)
            for q,tile in enumerate(ground_record(k,(k+shift)%7,3*k)):
                drops.append((x+q%2,y+q//2,tile))
        arena(items=drops)
        sheet(0)
        for k in range(10):
            x,y=9+4*(k%5),5+4*(k//5)
            check_art(x,y,k,(k+shift)%7)
            if not shift:
                cell(x+(k&1),y+((k>>1)&1))
                expect('tip',16*(k%7)+k+1)
                expect('tip_level',3*k)
    cell(9,5)
    picture('floor-items')

    # One half of a row can be under an actor while the other half
    # remains visible. Exercise both sides, shared legs and all three
    # widths, including the dragon's packed underlay planes.
    point(250,8)
    for actor,width in ((0,2),(2,1),(1,2),(9,3)):
        for side in (0,1):
            ax=12 if actor else 5
            ay=5
            x=ax-1 if side==0 else ax+width-1
            y=ay+max(0,width-2)
            record=ground_record(5,3,25)
            arena(actor,ax,ay,[(x+q%2,y+q//2,t) for q,t in enumerate(record)])
            for dy in range(min(width,2)):
                index=(y+dy-ay)*width+(0 if side==0 else width-1)
                addr=(0xf400+256*index+actor if index<4 else
                      0xf800+32*(index-4)+actor//8)
                write(addr,record[dy*2+1-side])
            sheet(0)
            for dy in range(2):
                addr=0x4400+40*(symbols['FIELD_ROW']+y+dy)+3+x+side
                if (monitor.memory(addr,1,1)[0]!=216+2*dy+side or
                        monitor.memory(addr+0x9400,1,0)[0]&15!=7):
                    raise AssertionError(f'Hidden half broke item under actor {actor}, side {side}')
    # Leave a rare shield on the ground while a real goblin walks
    # across it. The dirty-cell queue must restore all four quarters.
    record=ground_record(5,3,25)
    arena(2,12,5,[(10+q%2,5+q//2,t) for q,t in enumerate(record)])
    sheet(0)
    write('game_started',1)
    for x in (11,10,9):
        write('a_cursor',2)
        advance()
        if plane('a_x',3)[2]!=x:
            raise AssertionError('Goblin did not walk across the item')
    write('game_started',0)
    check_art(10,5,5,3)

    arena()
    ranks = [0x01,0x12,0x23,0x34,0x45,0x52,0x61,0x66,0x47,0x58,0x69,0x6a]
    write('bag',bytes(ranks))
    sheet(3)
    cell(1,4)
    if not header().startswith('SLOT: SWORD'):
        raise AssertionError('Missing empty weapon prompt: '+header())
    picture('slots')
    for i,stat in enumerate(('STR','INT','DEX','CON','MEL','DEF','BOW','SPL','FIR','REG')):
        cell(1+8*(i%2),12+i//2)
        if not header().startswith(stat+'  '):
            raise AssertionError('Missing stat explanation: '+header())
    picture('stat-help')
    for i,item in enumerate(ranks):
        cell(17+4*(i%4),2+3*(i//4))
        expect('tip',item)
        rank=item>>4
        stats=text(0x442b)
        if stats.count('+') != (1,2,3,4,4,5,4)[rank]:
            raise AssertionError(f'{header()} has wrong modifiers: {stats}')
        expect('tip_rows',2)
        if 'VAL ' not in text(0x4453):
            raise AssertionError('Missing resale value')
        if rank>=4 and not text(0x4453,19):
            raise AssertionError('Missing gear power')
        if i in (3,5,6):
            picture('tier-'+str(rank))
    cell(1,17)
    expect('tip_rows',0)
    picture('inventory')
    button(21,5)     # Mythic crossbow
    button(13,4)
    expect('pack',0x5200,2)
    expect('power',16)
    if read('max_mp')<=100 or read('max_hp')<=20 or read('shot_bonus')<=2:
        raise AssertionError('Equipped bonuses did not change derived stats')
    button(25,5)     # Unique sword
    button(1,4)
    expect('pack',0x61)
    picture('equipped')
    sheet(1)
    button(13,4)
    button(17,7)
    expect('power',0)
    expect('max_mp',104)  # Sword grants STR, INT and DEX
    sheet(0)
    if world(17,7,2)+world(17,8,2)!=ground_record(1,5,0):
        raise AssertionError(f'Ground crossbow lost rarity: {world(17,7)}')
    check_art(17,7,1,5)
    cell(17,7)
    expect('tip',0x52)
    picture('ground')
    cell(22,7)
    expect('tip_rows',0)
    # Verify all four quadrant bytes on a manually dropped unique sword.
    sheet(1)
    button(1,4)
    button(17,9)
    sheet(0)
    if world(17,9,2)+world(17,10,2)!=ground_record(0,6,0):
        raise AssertionError('Bad unique sword quadrants')
    check_art(17,9,0,6)
    cell(18,10)
    expect('tip',0x61)
    cell(21,7)
    write('bag',bytes(16))
    # Picking up the logged sword should also remove its return record.
    idx=(read('drop_cursor')-1)%28
    if plane('log_floor',28)[idx]!=1 or plane('log_kind',28)[idx]!=0xe1:
        raise AssertionError('Manual drop missing from floor history')
    # Approach with the right edge of the knight. Picking up one corner
    # must remove the entire object and preserve the tier in the bag.
    arena(items=[(7,5,128),(8,5,220),(7,6,168),(8,6,236)])
    for name,pos in (('log_x',7),('log_y',5)):
        coords=bytearray(plane(name,28))
        coords[idx]=pos
        write(name,coords)
    write('walk_tap',1)
    advance(2)
    expect('bag',0x61)
    if plane('log_floor',28)[idx]:
        raise AssertionError('Picked-up sword still in floor history')
    if world(8,5)+world(8,6)!=bytes(2):
        raise AssertionError('Stale right half after picking up gear')

    # Use real equip clicks to start the periodic barrier.
    write('bag',bytes([0x41]))
    sheet(3)
    button(17,3)
    button(1,4)
    expect('power',12)
    sheet(0)
    arena(2,7)
    write('pulse',0)
    write('ward_phase',0)
    write('game_started',1)
    advance()
    expect('ward',11)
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
    expect('ward',12)
    advance(10*half-1)
    expect('ward',12)
    advance()
    expect('ward',0)
    advance(10*half)
    expect('ward',12)
    sheet(3)
    button(1,4)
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
                valid = (tile==41 if roll<100 else tile==22 if roll<threshold
                         else tile==0 if roll<146 else tile>=128)
                if not valid:
                    raise AssertionError(f'Roll {roll} actor {actor} belt {bottles} gave {tile}')
    # All ten classes must be able to roll unique. Use seeds whose
    # next accepted state has high byte $fe and drop roll 146..155.
    # The same rolls on floor 1 should produce epic items at level 2.
    write('char_level',32)
    for depth,rank,level in ((1,2,1),(15,6,29)):
        write('depth',depth)
        for k in range(10):
            arena(2,12)
            write('game_started',1)
            write('seed',struct.pack('<H',((0x4a00 | (0xfe ^ (146+(k-4)%10)))<<1)|1))
            write(symbols['enemy_hp']+2,0)
            write(symbols['flash_ring']+1,2)
            write('a_cursor',25)
            advance()
            expected=ground_record(k,rank,level)
            check_art(12,5,k,rank)
            if world(12,5,2)+world(12,6,2)!=expected:
                raise AssertionError(f'Bad drop from small monster, floor {depth} class {k+1}')
            write('game_started',0)
            cell(13,6)
            expect('tip',16*rank+k+1)
            expect('tip_level',level)
            cell(18,7)
    # Keep all four candidates blocked with a mix of walls and loot.
    arena(2,12,items=[(11,5,1),(13,5,17),(12,4,1),(12,6,27)])
    write('game_started',1)
    write('seed',struct.pack('<H',292))
    write(symbols['enemy_hp']+2,0)
    write(symbols['flash_ring']+1,2)
    write('a_cursor',25)
    advance()
    if world(11,5,3)!=bytes((1,0,17)) or world(12,4)+world(12,6)!=bytes((1,27)):
        raise AssertionError('Blocked equipment drop overwrote ground')
    write('depth',1)
    write('char_level',1)
    write('game_started',0)
    # Test high-level swaps with a stronger ward and numeric passive.
    arena()
    write('pack',bytes(27))
    write('bag',bytes((0x61,0x52)))
    write('bag_levels',bytes((31,31)))
    sheet(3)
    button(17,3)
    button(1,4)
    expect('levels',31)
    expect('power',0x0400,2)
    if 'LEECH +4' not in text(0x4453) or 'LEVEL 32' not in text(0x442b) or 'VAL 244 GOLD' not in text(0x4453):
        raise AssertionError('Level 32 power label does not match equipment')
    button(21,3)
    button(13,4)
    expect('power',32)
    if '32 HP' not in text(0x4453):
        raise AssertionError('Incorrect level 32 ward')
    picture('leveled')
    sheet(1)
    button(1,4)
    button(17,7)
    sheet(0)
    cell(18,8)
    expect('tip',0x61)
    expect('tip_level',31)
    cell(19,9)
    write('levels',bytes(27))
    # Stress the longest stat pass and every power icon with real swaps.
    # Both ring slots can hold a ring, but the unique passive is a flag.
    slots = plane('slot_type',11)
    for rank in (5,6):
        write('pack',bytes(rank*16+k for k in slots)+bytes(16))
        sheet(3)
        button(1,4)
        button(1,4)
        cell(1,4)
        expect('tip',rank*16+1)
        if rank==5:
            expect('power',16)
            expect('max_hp',32)
            expect('max_mp',124)
            if min(plane('strength',4))<48:
                raise AssertionError('Full mythic gear failed to grant four attributes')
        else:
            if plane('power',11)!=bytes((0,1,3,1,1,1,2,1,6,1,1)):
                raise AssertionError('Missing unique powers')
            for index in range(1,11):
                pixels=monitor.memory(symbols['HUD_BITMAP']+56+8*index,6,1)
                icon=monitor.memory(symbols['badges']+8*index,5,1)
                if pixels!=bytes(1)+icon:
                    raise AssertionError(f'Clipped or misaligned power icon {index}')
                point(59+index*8,162)
                expect('tip',144+index)
        picture('full-'+str(rank))
        sheet(0)
    # Freeze the simulation in the inventory while both bulbs continue
    # to animate. Check every byte against the geometry rather than the
    # game's scale, address or art tables. Reverse a partially filled bulb
    # before it settles, then hold both stable for two extra frames.
    sheet(2)
    hp, mp = plane('max_hp',2)
    for resource, table in ((hp,'hp_scale'), (mp,'mp_scale')):
        if plane(table,26) != bytes(resource*i//25 for i in range(26)):
            raise AssertionError(f'Equipment failed to rebuild {table}')
    def bulb_rows(health, mana, ticks, expected):
        write('health',bytes((health,mana)))
        advance(ticks)
        if plane('orb_rows',2) != bytes(expected):
            actual = tuple(plane('orb_rows',2))
            raise AssertionError(f'Liquid levels at {health=} {mana=} {ticks=}: {actual} != {expected}')
        bitmap = plane('HUD_BITMAP',1600)
        for offset, rows in zip((8,224), expected):
            for y in range(10,35):
                start = 320*(y//8) + y%8 + offset
                for col in range(4):
                    ink = 0
                    for bit in range(8):
                        x = 8 + col*8 + bit
                        r2 = (x-24)**2 + (y-22)**2
                        liquid = y >= 35-rows and r2 < 169 and (x-19)**2+(y-16)**2 > 5
                        if 196 <= r2 <= 256 or liquid:
                            ink |= 128 >> bit
                    if bitmap[start+col*8] != ink:
                        raise AssertionError(f'Incorrect orb pixels at {offset=} {rows=} {y=} {col=}')
    bulb_rows(0,0,25,(0,0))
    bulb_rows(hp,mp,4,(4,4))
    bulb_rows(0,mp,2,(2,6))
    bulb_rows(hp,mp,25,(25,25))
    half_hp, half_mp = hp//2, mp//2
    middle = ((25*half_hp+hp-1)//hp, (25*half_mp+mp-1)//mp)
    bulb_rows(half_hp,half_mp,27,middle)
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
        expect('health',18 if kind==7 else 19)
    expect('a_fault',0)

    # A physical block takes sixteen active half-second pulses to
    # charge. A spell or an already protected hit cannot consume it.
    arena()
    write('pulse',0)
    write('shield_clock',0)
    advance(15*half)
    expect('shield_clock',15)
    advance()
    expect('shield_clock',16)
    point(147,162)
    expect('tip',155)
    if not text(0x4400).startswith('BLOCK READY'):
        raise AssertionError('Missing physical block hover')
    if monitor.memory(symbols['HUD_BITMAP']+145,5,1)!=plane('badges',93)[88:]:
        raise AssertionError('Missing charged shield icon')
    picture('shield-ready')
    for kind,grace,remain,loss in ((7,0,16,2),(6,6,16,0),(6,0,0,0),(6,0,0,1)):
        arena()
        write('pulse',half-1)
        write('invincible',grace)
        write('shot_type',kind)
        write('shot_life',4)
        write('shot_x',5)
        write('shot_y',5)
        advance(2)
        expect('shield_clock',remain)
        expect('health',20-loss)
    if any(monitor.memory(symbols['HUD_BITMAP']+145,5,1)):
        raise AssertionError('Spent block remained visible')
    # Ground a single matrix switch between reads. For left Shift,
    # keep the mouse button down too. Right Shift shares PB4 with fire
    # and is latched during the frame just before a click.
    def key(name,mask,mouse=0):
        for suffix in ('_sample','_release'):
            target=symbols[name+suffix]
            cp=monitor.checkpoint(target)
            monitor.command(0xaa)
            if monitor.wait_stop()!=target:
                raise AssertionError(f'Missed {name+suffix}')
            monitor.command(0x13,cp[:4])
            pins=mouse | (mask if suffix=='_sample' else 0)
            write(0xdc01,255-pins)
            write(0xdc03,pins)
        advance()
    for layout in (1,2,3):
        sheet(layout)
        key('space',16)
        key('space',16)
        advance(14)
        expect('panel',0)
        expect('held',0)

    # Fire and right Shift share PB4. Start a click at two points in
    # the frame, with and without Shift. When the button goes down
    # mid-scan the previous clean right Shift reading must survive.
    for modifier,mid_scan in ((None,False),(None,True),('left',False),
                              ('right',False),('right',True)):
        arena()
        write('game_started',1)
        write('skill_delay',bytes(6))
        cell(19,6)
        expect('mouse_target',0)
        if modifier=='right':
            key('shift',16)
        if mid_scan:
            key('shift',0,16)  # button starts after mouse_read, stays down
        else:
            write(0xdc01,239)
            write(0xdc03,16)
        if modifier=='left':
            key('left_shift',128,16)
        else:
            advance()
        write(0xdc03,0)
        expect('mouse_click',16)
        expect('mouse_fire',int(modifier is not None))
        expect('walk_auto',int(modifier is None))
        if modifier is None:
            expect('dest_x',19)
            expect('dest_y',6)
            advance(10)
            expect('mana',100)
            if read('a_x')<=5 or any(plane('shot_life')):
                raise AssertionError('Ground click should walk without firing')
        else:
            if not any(plane('shot_life')):
                raise AssertionError('Shift+click did not fire on empty ground')
            advance(10)
            expect('a_x',5)
            expect('a_y',5)

    # Drive the real R/F keys, including cooldown, release and equipment.
    for upgraded in (False,True):
        arena()
        write('game_started',1)
        write('pack',bytes(4)+bytes([0x25,0,0x27] if upgraded else [0,0,0])+bytes(4))
        write('skill_delay',bytes(6))
        write('power',bytes(6))
        write('health',8)
        write('max_hp',20)
        write('pulse',0)
        key('scroll',2)
        expect('health',13)
        funds=82 if upgraded else 76
        expect('mana',funds)
        advance()
        key('scroll',2)
        expect('health',13)
        expect('mana',funds)
        key('scroll',32)
        expect('mana',funds-18)
        expect('invincible',(3 if upgraded else 2)*half)
        timers=plane('skill_delay',6)
        if not timers[3] or not timers[5]:
            raise AssertionError('Support spells did not lock Cross and Nova')
        advance()
        write('invincible',0)
        key('scroll',32)
        expect('mana',funds-18)
        expect('invincible',0)
    write('pack',bytes(11))
    write('game_started',0)

    # A late elite is the one case that can cross two early thresholds
    # at once. Use the same 3x3 fixture with its ID marked for this case.
    write('depth',15)
    write('harm_band',3)
    write('elite_slot',9)
    write('char_level',1)
    write('xp',bytes(2))
    write('unspent',0)
    arena(9,12)
    write('game_started',1)
    write('seed',bytes((2,0)))  # a common roll before the elite upgrade
    write(symbols['enemy_hp']+9,0)
    write(symbols['flash_ring']+1,9)
    write('a_cursor',25)
    advance()
    expect('char_level',3)
    expect('xp',4,2)
    expect('unspent',2)
    if world(13,6)[0]!=228:
        raise AssertionError('An elite failed to drop at least epic gear')
    # A natural mythic already clears the minimum. CMP leaves N clear,
    # which once sent this gear byte through the single-coin path.
    arena(9,12)
    write('game_started',1)
    write('seed',bytes((1,0x90)))  # LFSR $fc00 -> tier sample 126
    write(symbols['enemy_hp']+9,0)
    write(symbols['flash_ring']+1,9)
    write('a_cursor',25)
    advance()
    if world(13,6)[0]!=234:
        raise AssertionError('Natural mythic elite roll did not leave a complete item')
    write('elite_slot',25)

    # The mitigation limits apply even when both unique powers and
    # ratings exceed the incoming hit. Check physical and fire rounding.
    for kind,loss in ((6,3),(7,4),(8,3),(9,6)):
        arena()
        write('game_started',1)
        write('armor_rating',30)
        write('fire_res',30)
        write('ward',0)
        write('shot_type',kind)
        write('shot_life',4)
        write('shot_x',5)
        write('shot_y',5)
        advance(2)
        expect('health',20-loss)

    # Scale a six-point hit after mitigation, rounding the adjustment down.
    for mode,loss in ((0,5),(2,9),(1,6)):
        arena()
        write('difficulty',mode)
        write('game_started',1)
        write('ward',0)
        write('shot_type',9)
        write('shot_life',4)
        write('shot_x',5)
        write('shot_y',5)
        advance(2)
        expect('health',20-loss)
        expect('last_harm',loss)

    # Force an actual death on the last ordinary floor. Check a 16-bit
    # target, a nearly full bar, carry into the cap and the max lock.
    targets=struct.unpack('<32H',plane('xp_targets',64))
    if targets!=tuple(round(54*1.15**i) for i in range(31))+(0,):
        raise AssertionError('Incorrect XP curve')
    write('depth',15)
    write('char_level',31)
    write('unspent',0)
    write('xp',struct.pack('<H',3534))
    for level,xp,segments in ((31,3574,17),(32,39,18),(32,39,18)):
        arena(9,12)
        write('game_started',1)
        write(symbols['enemy_hp']+9,0)
        write(symbols['flash_ring']+1,9)
        write('a_cursor',25)
        advance()
        expect('char_level',level)
        expect('xp',xp,2)
        expect('xp_segments',segments)
        if level==31:
            sheet(1)
            if '3574/3575' not in text(0x4400+40*(symbols['FIELD_ROW']+17)+3,16):
                raise AssertionError('Four digit XP failed to fit on the sheet')
            sheet(0)
    expect('unspent',1)
