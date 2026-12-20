"""Build the fixture for the camera-anchor PRG. Coordinates are 8-pixel cells."""
from pathlib import Path
from random import Random

from composite_art import definition

# Centers, not room boundaries. Each diagonal has a 2:1 slope so the camera
# advances 4 pixels horizontally and 2 vertically on every scrolling frame.
CENTERS = ((32, 48), (52, 38), (48, 56))
# (source anchor, player x, player y, direction, destination anchor).
# Both sides use the same threshold. Require an outward step to avoid
# immediately returning to the old camera upon arrival.
DOORS = ((0,41,42,0,1), (1,41,42,2,0), (0,39,51,0,2), (2,39,51,2,0))
# Waypoints form a continuous walk. Destinations mark door thresholds.
# Player coordinates refer to its top-left cell.
PATH = ((31,47), (36,47), (36,42), (41,42), (47,42), (47,37),
        (47,42), (41,42), (36,42), (36,47), (31,47),
        (34,47), (34,51), (39,51), (45,51), (45,55),
        (45,51), (39,51), (34,51), (34,47), (31,47))
EXITS = {3:1, 7:0, 13:2, 17:0}
# One rotation per 32 simulation frames. Balance footprint work across frames.
GROUPS = [(2,1,1) if i % 8 == 0 else None for i in range(32)]
remaining = iter([(3,1,1), (2,2,1)]*10 + [(2,1,1,1)]*4 + [(2,2,1)]*2 + [(2,1,1)]*2)
GROUPS = [g or next(remaining) for g in GROUPS]
SIZES = [2] + [size for group in GROUPS for size in group]
assert len(SIZES) == 101
# A solid blank between the dragon's feet must still block other actors.
# 26 is a blank sword corner, 27 is the test player's reserved walking lane.
TINT = [12,12,1,1,1,1,7,1,1]+[5]*8+[7]+[9]*4+[2,12,12,5,12,12]
LOOT = ((4,24,45),(5,26,49),(6,30,43),(7,22,50),
        (5,51,36),(6,55,39),(7,50,56),(4,46,58),
        (4,38,49),(6,29,51),(5,57,37),(7,54,54))


def walk():
    steps = []
    x,y = PATH[0]
    for i,(tx,ty) in enumerate(PATH[1:],1):
        assert x == tx or y == ty
        while (x,y) != (tx,ty):
            direction = 0 if tx>x else 2 if tx<x else 1 if ty>y else 3
            x += (tx>x)-(tx<x)
            y += (ty>y)-(ty<y)
            steps.append((direction,x,y,EXITS.get(i,255) if (x,y)==(tx,ty) else 255))
    return steps


def cells(x,y,n):
    return [128*(y+j)+x+i for j in range(n) for i in range(n)]


def fixture():
    glyphs,maps,pairs = definition()
    shapes = [[v or (25 if i==3 else 26) for row in shape for v in row]
              for i,shape in enumerate(maps)]
    ground = bytearray(128*128)
    # Surround the level, carve three unequal chambers out of a wall mass.
    for y in range(128):
        for x in range(128):
            solid = min(x,y,127-x,127-y)<2 or (12<=x<=70 and 24<=y<=68)
            if 15<=x<=67 and 27<=y<=65:
                dx,dy = abs(x-30),abs(y-48)
                if (dx<=11 and dy<=7 and dx+dy<=14 or
                    44<=x<=61 and 32<=y<=43 or
                    41<=x<=56 and 50<=y<=61 and abs(x-48)+abs(y-55)<=11 or
                    35<=x<=47 and 41<=y<=44 or 34<=x<=46 and 50<=y<=53):
                    solid = False
            # Open the east and west ends into the rest of the level.
            if (10<=x<=20 and 46<=y<=49 or 60<=x<=72 and 37<=y<=40
                    or 46<=x<=49 and 60<=y<=69):
                solid = False
            ground[y*128+x] = int(solid)
    for _,x,y,_ in walk():
        for pos in cells(x,y,2):
            assert ground[pos] in (0,27), (x,y)
            ground[pos]=27
    for k,x,y in LOOT:
        for pos,v in zip(cells(x,y,len(maps[k])),shapes[k]):
            assert ground[pos]==0,(k,x,y)
            ground[pos]=v
    # Seed multiple visible monsters and distant groups. The first goblin
    # walks over gold. Other free-running actors turn at walls and each other.
    rng=Random(6400)
    positions=[PATH[0]]
    directions=[0]
    used=set(cells(*PATH[0],2))
    starts={1:(25,42,0),2:(23,45,0),3:(29,52,0),4:(20,46,0),
            5:(53,35,1),6:(46,57,0),7:(39,45,3),8:(50,39,1),
            9:(52,58,2),10:(32,44,0)}
    for i,n in enumerate(SIZES[1:],1):
        while True:
            if i in starts:
                x,y,d=starts[i]
            else:
                x,y,d=rng.randrange(3,122),rng.randrange(3,122),rng.randrange(4)
            area=cells(x,y,n)
            if not used.intersection(area) and all(ground[a]==0 for a in area):
                break
            assert i not in starts,(i,n,x,y)
        positions.append((x,y))
        directions.append(d)
        used.update(area)
    return ground,shapes,positions,directions


def write_assets(out,ground,shapes,positions,sizes):
    _,_,pairs=definition()
    world=ground.copy()
    for i,((x,y),n) in enumerate(zip(positions,sizes)):
        for cell,v in zip(cells(x,y,n),shapes[n if i else 0]):
            world[cell]=v
    (out/'anchor-world.bin').write_bytes(world)
    # Use the existing composite atlas, including all legal vertical edges.
    # During play only the upper half is sampled, so any pair with this
    # upper glyph is a valid stationary character.
    ids=list(range(25))+[0,0,0]
    pair_code={p:i for i,p in enumerate(pairs)}
    lookup=bytearray([255]*1024)
    for a,upper in enumerate(ids):
        for b,lower in enumerate(ids):
            lookup[a*32+b]=pair_code.get((upper,lower),255)
    (out/'anchor-pairs.bin').write_bytes(lookup)
    single=[next(i for i,p in enumerate(pairs) if p[0]==a) for a in ids]
    assert [i for i,(a,b) in enumerate(pairs) if not a and b>1]==list(range(4,20))
    colors=[TINT[a or b] for a,b in pairs]
    (out/'anchor-colors.bin').write_bytes(bytes(colors))
    # Feed the existing HUD renderer a map of this dungeon, four cells/pixel.
    hud=bytearray((out/'hud.bin').read_bytes())
    for y in range(32):
        for x in range(32):
            off=(y+4)//8*320+272+x//8*8+(y+4)%8
            mask=128>>(x&7)
            hud[off]&=255-mask
            if sum(ground[p]==1 for p in cells(x*4,y*4,4))>=8:
                hud[off]|=mask
    (out/'anchor-hud.bin').write_bytes(hud)
    return single


def generate(out: Path):
    ground,shapes,positions,directions=fixture()
    single=write_assets(out,ground,shapes,positions,SIZES)
    lines=[]
    def table(name,values):
        lines.append(name+': !byte '+','.join(map(str,values)))
    table('a_x',[x for x,y in positions])
    table('a_y',[y for x,y in positions])
    table('a_dir',directions)
    table('a_size',SIZES)
    table('a_shape',[0]+SIZES[1:])
    table('a_count',list(map(len,GROUPS)))
    table('a_single',single)
    table('a_tint',TINT)
    table('a_art',[v for shape in shapes[:4] for v in shape+[0]*(9-len(shape))])
    table('a_anchor_x',[x-16 for x,y in CENTERS])
    table('a_anchor_y',[y-9 for x,y in CENTERS])
    table('a_walk_dir',[v[0] for v in walk()])
    for src,x,y,d,dst in DOORS:
        dx,dy=(abs(a-b) for a,b in zip(CENTERS[src],CENTERS[dst]))
        assert 0<dx<=20 and dx==2*dy
        assert all(cx-16<=x<=cx+14 and cy-9<=y<=cy+7
                   for cx,cy in (CENTERS[src],CENTERS[dst]))
    for name,field in zip(('from','x','y','dir','to'),zip(*DOORS)):
        table('a_door_'+name,field)
    lines.append(f'A_DOORS = {len(DOORS)}')
    lines.append(f'A_PATH_LEN = {len(walk())}')
    (out/'anchor-data.asm').write_text('\n'.join(lines)+'\n')
