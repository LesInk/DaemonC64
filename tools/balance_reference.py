"""Controlled tactics against a live, full-health arena. No combat patches."""
import struct
from collections import deque


def trials(advance, read, write, plane, expect, half, matrix=False):
    def attempt(name, level, base, gear, active=False):
        # Set up at the counter. The regular equipment code derives all
        # combat stats. Re-enter through the generator for each trial.
        assert sum(base)==16+5*(level-1) and len(gear)==11
        assert level==1 or max(base)<=level*3
        write('panel',6)
        write('health',20)
        write('char_level',level)
        write('permanent',bytes(base))
        write('pack',bytes(gear)+bytes(16))
        write('levels',bytes(level-1 if g else 0 for g in gear)+bytes(16))
        write('repaint',128)
        for field in ('victory','player_flash','ward_phase','unspent','swing_delay',
                      'ward','shield_clock','pulse','recovery_phase','invincible','walk_power',
                      'a_play','a_anchor','portal_trip','fallen','game_started'):
            write(field,0)
        write('xp',bytes(2))
        write('a_cursor',1)
        write('rounds',0)
        write('campaign',bytes((19,66)))
        write('a_play',bytes(2))
        write('skill_delay',bytes(6))
        write('potions',bytes((4,4)))
        write('depth',16)
        advance(15)
        hp,mp=read('max_hp'),read('max_mp')
        write('health',hp)
        write('mana',mp)
        write('mana_clock',half)
        write('town_ready',1)
        write('must_generate',1)
        write('stair_cmd',1)
        advance(235)
        return battle(advance, read, write, plane, expect, half, name, active)

    normal=[0x31,0x32,0x23,0x13,0x24,0x35,0x26,0x27,0x38,0x29,0x2a]
    geared=normal.copy()
    geared[5]=0x45
    if matrix:
        # Five builds use the same equipment at a given level. Spend a
        # legal batch per level, including the 3*level cap for the tank.
        # A balanced batch rotates its fifth point among the attributes.
        builds = {'warrior': (2, 0, 1, 2), 'ranger': (0, 1, 2, 2),
                  'mage': (0, 2, 1, 2), 'tank': (1, 0, 1, 3),
                  'balanced': (1, 1, 1, 1)}
        runs = []
        for level in (5, 10, 15, 20, 25, 30):
            if level in (5, 10):
                rank = 0 if level == 5 else 1
                gear = [(rank << 4) | (item & 15) for item in normal]
            else:
                gear = normal if level == 15 else geared
            for name, weights in builds.items():
                stats = [4] * 4
                for step in range(2, level+1):
                    for i, count in enumerate(weights):
                        stats[i] += count
                    if name == 'balanced':
                        stats[(step-2) % 4] += 1
                    if stats[3] > 3*step:
                        stats[3] -= 1
                        stats[0] += 1
                runs.append(attempt(name, level, stats, gear, True))
        if not any(run['win'] for run in runs):
            raise AssertionError('No active build won the matrix')
        return runs

    runs = [
        attempt('starter',1,[4]*4,[0,2]+[0]*9),
        attempt('idle',20,[20,24,40,27],normal),
        attempt('stationary',20,[20,24,40,27],normal),
        attempt('ranger',22,[21,25,45,30],geared,True),
        attempt('veteran',30,[32,38,50,41],geared,True),
        attempt('novice',5,[7,7,12,10],[0,2]+[0]*9,True),
        attempt('poor',10,[10,11,24,16],[1,2]+[0]*9,True),
        attempt('mage',15,[12,40,12,22],normal,True),
        attempt('scout',18,[15,22,34,30],normal,True),
        attempt('balanced',22,[30,30,30,31],geared,True),
        attempt('tank',25,[20,22,28,66],geared,True),
        attempt('exceptional',32,[32,40,54,45],[0x50+k for k in plane('slot_type',11)],True),
    ]
    # Two late-game characters with one legendary and one relic.
    runs.append(attempt('warrior',22,[46,13,12,50],[0x61]+geared[1:],True))
    runs.append(attempt('haste',22,[21,25,45,30],geared[:7]+[0x67]+geared[8:],True))
    runs.append(attempt('mage22',22,[12,54,15,40],geared,True))
    if not any(run['win'] for run in runs):
        raise AssertionError('No full-health victory with any active tactic')
    return runs


def melee_step(x, y, sizes, enemies, target, tick):
    """Choose one normal movement key for the knight's 2x2 footprint."""
    # The arena is open except for the bodies. Mark all knight origins
    # that would overlap them. In particular, a seal guard can shelter
    # behind the boss. Alternating X/Y alone can run into him forever.
    occupied = set()
    for i in range(1, 256):
        if enemies[i]:
            for col in range(x[i]-1, x[i]+sizes[i]):
                for row in range(y[i]-1, y[i]+sizes[i]):
                    occupied.add((col, row))
    # A shortest path ends anywhere in melee range, including diagonals.
    # Prefer the old alternating approach when two paths have equal cost.
    right = x[target] > x[0]
    down = y[target] > y[0]
    horizontal = [(1, 0, 1), (-1, 0, 3)]
    vertical = [(0, 1, 2), (0, -1, 4)]
    if not right:
        horizontal.reverse()
    if not down:
        vertical.reverse()
    steps = horizontal + vertical if (tick//8) % 2 else vertical + horizontal
    queue = deque([(x[0], y[0], 0)])
    occupied.add((x[0], y[0]))
    while queue:
        col, row, first = queue.popleft()
        if (x[target]-2 <= col <= x[target]+sizes[target] and
                y[target]-2 <= row <= y[target]+sizes[target]):
            return first
        for dx, dy, direction in steps:
            nx, ny = col+dx, row+dy
            if 2 <= nx <= 29 and 2 <= ny <= 14 and (nx, ny) not in occupied:
                occupied.add((nx, ny))
                queue.append((nx, ny, first or direction))
    return 0


def battle(advance, read, write, plane, expect, half, name, active):
    level = read('char_level')
    hp, mp = read('max_hp'), read('max_mp')
    expect('panel',0)
    expect('generating',0)
    expect('game_started',0)
    enemies=plane('enemy_hp',256)
    if enemies[255]!=160 or sum(bool(v) for v in enemies[1:255])!=12:
        raise AssertionError('Encounter did not start at full strength')
    sizes=plane('a_size',256)
    write('mouse_x',struct.pack('<HB',179,84))
    write('walk_tap',2)
    advance()
    expect('game_started',1)
    expect('mouse_target',14)
    # The simple tactic repeats the original hold-Bolt experiment.
    # The active tactic tracks nearby threats and both seals. It can
    # drink, choose Twin, and step off an eruption. No stat refills.
    melee=name=='warrior'
    if name!='idle':
        mask=1 if melee else 16
        write(0xdc01,255-mask)
        write(0xdc03,mask)
    for tick in range(0,half*150,8):
        if read('victory') or not read('health'):
            break
        if active:
            enemies=plane('enemy_hp',256)
            x,y=(plane(k,256) for k in ('a_x','a_y'))
            def distance(i):
                return max(abs(x[i]-x[0]),abs(y[i]-y[0]))
            targets=[i for i in range(1,255) if enemies[i]]
            threats=[i for i in targets if distance(i)<=7]
            seals=[i for i in (49,153) if enemies[i]]
            actor=min(threats or seals or [255],key=distance)
            px=35+8*x[actor]+4*(sizes[actor]-1)
            py=20+8*y[actor]+4*(sizes[actor]-1)
            write('mouse_x',struct.pack('<HB',px,py))
            write('walk_power',2 if name.startswith('mage') else 1)
            drinks=0
            if read('health')<=hp//2 and read('potions'):
                drinks|=32
            if read('mana')<=mp//2 and read('potions',2)>255:
                drinks|=64
            if drinks:
                write('queued_drinks',drinks)
            if read('eruption'):
                write('walk_tap',2 if y[0]<10 else 4)
            elif melee:
                direction = melee_step(x, y, sizes, enemies, actor, tick)
                if direction:
                    write('walk_tap', direction)
            elif distance(actor)>12:
                write('walk_tap',1 if x[actor]>x[0] else 3)
        advance(8)
    write(0xdc03,0)
    expect('a_fault',0)
    ticks=read('a_play',2)
    enemies=plane('enemy_hp',256)
    result=dict(name=name,level=level,ticks=ticks,hp=read('health'),max_hp=hp,
                phase=read('boss_phase'),boss_hp=enemies[255],
                guards=sum(bool(v) for v in enemies[1:255]),win=bool(read('victory')),
                regen_ticks=read('regen_ticks'),mana=read('mana'),max_mp=mp,
                health_bottles=read('potions'),mana_bottles=read('potions',2)>>8)
    print(result,flush=True)
    if not active and (result['win'] or result['hp']):
        raise AssertionError('Stationary trial should end in defeat')
    return result
