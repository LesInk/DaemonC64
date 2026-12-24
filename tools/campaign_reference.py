"""Exercise the real floor, death, loot and XP paths before a live arena.

This is a progression fixture, not an autonomous dungeon player. We supply
lethal hits and stair commands. The game generates terrain, resolves drops,
awards XP and fights the final battle. No campaign state is restored.
"""
import random
import struct

from balance_reference import battle


def campaign_tour(monitor, symbols, frame_break, advance, read, write, plane, expect, half, kills_per_floor,
                  seed=0x4213, field=False, shop=False, button=None):
    rng = random.Random(seed)
    # Keep the sampled victim IDs stable when comparing collection rules.
    pickups = random.Random(seed ^ 0x8531)
    wallet = 20
    shopping_cost = 0
    bottles = [2, 2]
    spent = [0, 0]
    shortfalls = [0, 0]
    floors = []
    targets = struct.unpack('<32H', plane('xp_targets', 64))
    slots = plane('slot_type', 11)
    equipment = [(0, 0)] * 11
    level, xp = 1, 0

    def descend(depth):
        nonlocal frame_break
        write('stair_cmd', 1)
        advance(11)
        expect('depth', depth)
        expect('generating', 1)
        if depth == 1:
            # The game saves this seed, then derives each subsequent floor.
            write('seed', struct.pack('<H', seed))
        monitor.command(0x13, frame_break[:4])
        stop = monitor.checkpoint(symbols['enter_floor'])
        monitor.command(0xaa)
        if monitor.wait_stop() != symbols['enter_floor']:
            raise AssertionError('Unexpected stop during floor generation')
        monitor.command(0x13, stop[:4])
        frame_break = monitor.checkpoint(symbols['finish_work'])
        advance(15)
        for field in ('generating', 'game_started', 'repaint', 'panel', 'a_fault', 'unspent'):
            expect(field, 0)
        expect('campaign', seed, 2)
        expect('xp', xp, 2)
        expect('char_level', level)
        if list(zip(plane('pack', 11), plane('levels', 11))) != equipment:
            raise AssertionError(f'Equipped items changed on entry to floor {depth}')

    def fit(item, item_level):
        # Accept only gear the game successfully placed. Keep the highest
        # rarity in each compatible slot, breaking ties by item level.
        choices = [i for i, kind in enumerate(slots) if kind == (item & 15)]
        index = min(choices, key=equipment.__getitem__)
        equipment[index] = max(equipment[index], (item, item_level))

    def equip_and_allocate():
        # Model looting and a balanced stat allocation between rooms.
        # The gear and UI suites check individual pickups and clicks.
        write('game_started', 0)
        write('pack', bytes(item for item, _ in equipment))
        write('levels', bytes(lvl for _, lvl in equipment))
        write('permanent', bytes(4 + (5*(level-1) + 3-i)//4 for i in range(4)))
        write('unspent', 0)
        write('repaint', 128)
        advance(14)
        expect('repaint', 0)

    for depth in range(1, 16):
        descend(depth)
        start_level = level
        sizes = plane('a_size', 256)
        actors = rng.sample(range(1, 256), kills_per_floor)
        elite_slot = (24, 26, 25)[(depth-4) % 3] if depth >= 4 else 255
        expect('elite_slot', elite_slot)
        write('game_started', 1)
        write('invincible', kills_per_floor + 1)
        placed = rolls = elites = earned = 0
        tiers = [0] * 7
        collected = 0
        # Use the actual supplies in the generated room centers. Sample
        # one site per two kills. Allow one requested drink of each type
        # per 16 kills. An unavailable drink stays unavailable.
        centers = plane('axis', 12)
        world = monitor.memory(0x8000, 16384, 1)
        loose = [world[(y+1)*128+x-3] for y in centers for x in centers][1:]
        pickups.shuffle(loose)
        for tick, actor in enumerate(actors, 1):
            if field:
                # Reserve the same two draws per victim. A blocked item or
                # a missed drink must not change all later collection choices.
                keep_bottle = pickups.randrange(4) != 0
                keep_gear = pickups.randrange(2) != 0
                if tick % 16 == 0:
                    for i in range(2):
                        if bottles[i]:
                            spent[i] += 1
                            bottles[i] -= 1
                        else:
                            shortfalls[i] += 1
                if tick % 2 == 0:
                    tile = loose.pop()
                    if tile in (22, 27):
                        i = int(tile == 27)
                        bottles[i] = min(4, bottles[i]+1)
                write('potions', bytes(bottles))
                write('drop_tile', 0)
            # Stage the last red flash of one distinct monster per frame.
            # Its actual coordinates, underlay and neighboring bodies
            # determine whether the 2x2 drop can be placed.
            write(symbols['enemy_hp'] + actor, 0)
            write(symbols['flash_ring'] + (tick & 7), actor)
            write('placed_tile', 0)
            advance()
            elite = actor % 32 == elite_slot
            elites += elite
            size = sizes[actor] - 1
            award = ((1, 2, 4)[size] + ((9, 19, 36)[size]*(depth-1) + 7)//14)
            award *= 3 if elite else 1
            earned += award
            if level < 32:
                xp += award
                while level < 32 and xp >= targets[level-1]:
                    xp -= targets[level-1]
                    level += 1
            expect('char_level', level)
            expect('xp', xp, 2)
            rolled = read('dropped_gear')
            stamped = read('placed_tile')
            if elite and rolled < (0xa0 if depth >= 9 else 0x90):
                raise AssertionError(f'Elite guaranteed roll missing on floor {depth}')
            if field and read('drop_tile') == 22 and keep_bottle:
                bottles[0] = min(4, bottles[0]+1)
            if field and read('drop_tile') in (17,41,42,43) and tick % 2:
                wallet += {17:1,41:10,42:100,43:1000}[read('drop_tile')]
            rolls += bool(rolled)
            if stamped:
                if stamped != rolled or not 1 <= (stamped & 15) <= 10:
                    raise AssertionError(f'Wrong equipment record on floor {depth}')
                item_level = min(2*depth, level) - 1
                expect('gear_level', item_level)
                if not field or keep_gear:
                    fit(stamped & 127, item_level)
                    collected += 1
                tiers[(stamped & 127) >> 4] += 1
                placed += 1
        expect('unspent', level-start_level)
        expect('a_play', len(actors), 2)
        hp = plane('enemy_hp', 256)
        if {i for i in range(1, 256) if not hp[i]} != set(actors):
            raise AssertionError('Wrong set of monsters after flash processing')
        equip_and_allocate()
        floors.append(dict(depth=depth, kills=len(actors), elites=elites, earned=earned,
                           level=level, xp=xp, rolls=rolls, placed=placed, tiers=tiers,
                           equipped=equipment.copy(), collected=collected, belt=bottles.copy()))
        print(f'Floor {depth}: +{earned} XP, level {level}, gear placed {placed}/{rolls}', flush=True)

    if shop:
        # Spend only the sampled wallet through the actual shop. Use a
        # staged visit, then check prices, capacity and the town handoff.
        write('gold',wallet.to_bytes(3,'little'))
        write('potions',bytes(bottles))
        write('stair_cmd',2)
        advance(16)
        expect('panel',6)
        for i in range(2):
            while bottles[i]<4 and wallet-shopping_cost>=30:
                button(4+i*8,14)
                bottles[i]+=1
                shopping_cost+=30
                expect('gold',wallet-shopping_cost,3)
                if list(plane('potions',2))!=bottles:
                    raise AssertionError('Wrong belt after shopping')
        button(4,16)
        expect('panel',0)
    descend(16)
    # Benchmark the earned equipment with the same supplies and tactic
    # as the reference balanced build. Only gameplay inputs change after
    # combat starts.
    write('potions', bytes(bottles if field else (4, 4)))
    write('health', read('max_hp'))
    write('mana', read('max_mp'))
    write('mana_clock', half)
    write('invincible', 0)
    trial = battle(advance, read, write, plane, expect, half, 'campaign', True)
    return dict(floors=floors, arena=trial, seed=seed, partial_collection=field,
                drinks_spent=spent, missed_drinks=shortfalls, shopping_cost=shopping_cost, sampled_gold=wallet,
                starting_belt=bottles if field else [4,4])
