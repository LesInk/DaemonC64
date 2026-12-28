"""Deterministic full-level fixture. Positions use 8-pixel world cells."""
from random import Random
from typing import NamedTuple

from anchor_level import TINT, cells, write_assets
from composite_art import artwork

# A closed serpentine circuit visits every camera anchor once. The first column
# is the return corridor. Extra doors give the dungeon shorter alternate paths.
AXIS = (6,16,26,36,48,60,70,80,90,100,112,122)
ORDER = [(0,0)]
for row in range(12):
    ORDER.extend((x,row) for x in (range(1,12) if row%2==0 else range(11,0,-1)))
ORDER.extend((0,y) for y in range(11,0,-1))
assert len(set(ORDER)) == len(ORDER) == 144
WAYPOINTS = [(AXIS[x],AXIS[y]) for x,y in ORDER]
# The camera stops at level edges. Keep room IDs independent from camera
# coordinates so that narrow edge rooms can share most of their views.
CAMERA_X = (16,18,*AXIS[2:-2],109,111)
CENTERS = [(CAMERA_X[col],max(9,min(118,AXIS[row]))) for col,row in ORDER]
DELTA=((1,0),(0,1),(-1,0),(0,-1))
GOLD=(4,4)
# A unit is one former room site. Merge rectangles of sites into chambers,
# retaining the original waypoints for the camera, walk and population.
# Each record is (left, top, width, height) in the 12 by 12 plan.
MERGES = (
    (1,0,2,1), (3,0,1,2), (4,0,3,3), (7,0,2,2), (9,0,3,1),
    (0,1,1,3), (1,1,2,3), (9,1,3,2), (7,2,1,2),
    (3,3,2,1), (9,3,2,1), (11,3,1,3),
    (0,4,3,2), (4,4,1,3), (6,4,2,2), (8,4,2,3),
    (1,6,1,2), (2,6,2,2), (5,6,3,1), (10,6,2,1),
    (5,7,3,3), (9,7,1,2), (10,7,2,2),
    (0,8,2,3), (2,9,3,2), (8,9,1,3), (10,9,2,1),
    (5,10,2,1), (9,10,3,2), (1,11,3,1),
)


class Room(NamedTuple):
    col: int
    row: int
    width: int
    height: int

    @property
    def bounds(self):
        """Half-open floor rectangle in world cells, including former walls."""
        return (AXIS[self.col]-4, AXIS[self.row]-4,
                AXIS[self.col+self.width-1]+4, AXIS[self.row+self.height-1]+4)


def plan():
    owners={}
    for rect in MERGES:
        room=Room(*rect)
        for x in range(room.col,room.col+room.width):
            for y in range(room.row,room.row+room.height):
                if (x,y) not in ORDER or (x,y) in owners:
                    raise ValueError(f'Invalid chamber {room} at {(x,y)}')
                owners[x,y]=room
    # Assign stable room numbers in first-visit order, even when the walk
    # returns to a different part of the same chamber several legs later.
    sites=[owners.get(site,Room(*site,1,1)) for site in ORDER]
    rooms=list(dict.fromkeys(sites))
    assert {(r.width,r.height) for r in rooms}=={(w,h) for w in (1,2,3) for h in (1,2,3)}
    return rooms,[rooms.index(r) for r in sites]


ROOMS,ROOM_ID=plan()


# Spread dragons and 2x2 figures evenly. The player acts on ticks 0/8/16/24.
GROUPS=[(2,1,1,2,1,1,1,1) if i%4==0 else (3,2,2,1,1,1,1,1) for i in range(32)]
GROUPS[-1]=GROUPS[-1][:-1]
SIZES=[2]+[n for batch in GROUPS for n in batch]
assert len(SIZES)==256
assert max(sum(n*(n+1) for n in g)+(6 if i%8==0 else 0)
           for i,g in enumerate(GROUPS))<=64


def edge(src,dst):
    x,y=WAYPOINTS[src]
    tx,ty=WAYPOINTS[dst]
    assert (x==tx) != (y==ty)
    d=0 if tx>x else 2 if tx<x else 1 if ty>y else 3
    return d,abs(x-tx)+abs(y-ty),(x+tx)//2-1,(y+ty)//2-1


def links():
    """Camera crossings. Internal crossings do not need a doorway."""
    for i,(x,y) in enumerate(ORDER):
        yield i,(i+1)%len(ORDER)
        for neighbor in ((x+1,y),(x,y+1)):
            if neighbor not in ORDER:
                continue
            j=ORDER.index(neighbor)
            if (i-j)%144 not in (1,143) and (i*7+j*13)%5<2:
                yield i,j


def passages():
    return [(a,b) for a,b in links() if ROOM_ID[a]!=ROOM_ID[b]]


def walk():
    steps=[]
    x,y=WAYPOINTS[0]
    for i in range(len(WAYPOINTS)):
        nxt=(i+1)%len(WAYPOINTS)
        d,length,_,_=edge(i,nxt)
        dx,dy=DELTA[d]
        for k in range(1,length+1):
            x+=dx
            y+=dy
            steps.append((d,x-1,y-1,nxt if k==length//2 else 255))
    assert (x,y)==WAYPOINTS[0]
    return steps


def pan(src,dst):
    dist=sum(abs(a-b) for a,b in zip(CENTERS[src],CENTERS[dst]))
    return 9+(abs(CENTERS[src][1]-CENTERS[dst][1])+1)//2,dist*2


TOUR_FRAMES=8*len(walk())+sum(sum(pan(i,(i+1)%144)) for i in range(144))


def door_width(a,b):
    # Keep some defensible choke points. Both wider sizes fit a dragon.
    return (2,3,4,4)[(a*3+b//2)%4]


def fixture(playable=False):
    rng=Random(64144)
    _,maps=artwork()
    shapes=[[v or (25 if i==3 else 26) for row in shape for v in row]
            for i,shape in enumerate(maps)]
    ground=bytearray([1])*16384
    # Carve a single floor across each footprint, including the four-way
    # intersections. Only small rooms retain their original pillar motifs.
    for i,room in enumerate(ROOMS):
        left,top,right,bottom=room.bounds
        cut=0 if i==0 else (i*7)%3
        for y in range(top,bottom):
            for x in range(left,right):
                u=min(x-left,right-1-x)
                v=min(y-top,bottom-1-y)
                if u+v<cut:
                    continue
                if room.width==room.height==1 and i%7==3 and u==v==1:
                    continue
                ground[y*128+x]=0
    # No doorway or interior wall may survive a merge. Test this before
    # carving corridors so the walk itself cannot conceal a narrow opening.
    for room in ROOMS:
        left,top,right,bottom=room.bounds
        for x in AXIS[room.col:room.col+room.width]:
            for y in AXIS[room.row:room.row+room.height]:
                if x!=AXIS[room.col]:
                    assert all(ground[p]==0 for p in cells(x-6,y-2,4))
                if y!=AXIS[room.row]:
                    assert all(ground[p]==0 for p in cells(x-2,y-6,4))
        if room.width*room.height>1:
            assert all(ground[y*128+x]==0 for x in range(left+2,right-2)
                       for y in range(top+2,bottom-2))
    for src,dst in passages():
        d,length,_,_=edge(src,dst)
        dx,dy=DELTA[d]
        cx,cy=WAYPOINTS[src]
        width = door_width(src,dst) if playable else 2
        for step in range(length+1):
            for p in cells(cx+dx*step-width//2,cy+dy*step-width//2,width):
                ground[p]=0
    for _,x,y,_ in walk():
        for p in cells(x,y,2):
            assert ground[p] in (0,27)
            ground[p]=27
    # Every unit has a drop. The first goblin covers gold then reveals it.
    positions=[(5,5)]+[None]*255
    directions=[0]*256
    positions[2]=(3,4)
    used=set(cells(3,4,1)+cells(5,5,2))
    first_step={4*128+4,4*128+5}
    for i,(cx,cy) in enumerate(WAYPOINTS):
        kind=4+i%4
        n=len(maps[kind])
        candidates=[(x,y) for x in range(cx-4,cx+5-n) for y in range(cy-4,cy+5-n)]
        rng.shuffle(candidates)
        if not i:
            candidates=[GOLD]
        for x,y in candidates:
            area=cells(x,y,n)
            if all(not ground[p] and p not in used for p in area):
                for p,v in zip(area,shapes[kind]):
                    ground[p]=v
                break
        else:
            raise ValueError(f'No loot space at waypoint {i}')
    # Give every unit a guardian, then distribute the remainder. Reserve
    # a first legal step for each monster so even a dragon can leave spawn.
    ids=sorted((i for i in range(1,256) if i!=2),key=lambda i:-SIZES[i])
    spawn_sites=list(range(1,144))
    rng.shuffle(spawn_sites)
    spawn_sites+=list(range(144))
    for i,start in zip(ids,spawn_sites):
        n=SIZES[i]
        for offset in range(144):
            cx,cy=WAYPOINTS[(start+offset)%144]
            candidates=[(x,y,d) for x in range(cx-4,cx+5-n)
                        for y in range(cy-4,cy+5-n) for d in range(4)]
            rng.shuffle(candidates)
            for x,y,d in candidates:
                dx,dy=DELTA[d]
                area=set(cells(x,y,n))
                dest=set(cells(x+dx,y+dy,n))
                if (not (area|dest)&(used|first_step)
                        and all(ground[p]==0 for p in area)
                        and all(ground[p] not in (1,27) for p in dest)):
                    positions[i]=(x,y)
                    directions[i]=d
                    used.update(area)
                    first_step.update(dest)
                    break
            else:
                continue
            break
        else:
            raise ValueError(f'No room for actor {i}')
    assert all(any(cx-4<=x<cx+4 and cy-4<=y<cy+4 for x,y in positions[1:])
               for cx,cy in WAYPOINTS)
    if playable:
        ground=ground.replace(bytes([27]), bytes([0]))
        for a,b in passages():
            d,length,_,_=edge(a,b)
            n=door_width(a,b)
            x,y=WAYPOINTS[a]
            dx,dy=DELTA[d]
            for k in range(length+1):
                assert all(ground[p]!=1 for p in cells(x+dx*k-n//2,y+dy*k-n//2,n))
        # Ground codes 27..29 are unique to the interactive build. Put one
        # of each potion near the entrance as well as throughout the level.
        for p in rng.sample([p for p,v in enumerate(ground) if v==22],18):
            ground[p]=27
        for x,y,tile in [(3,3,28),(122,122,29),(6,3,22),(7,4,27)]:
            choices=[(x+i,y+j) for j in (0,1,-1,2,-2) for i in (0,1,-1,2,-2)]
            p=next(128*v+u for u,v in choices
                   if ground[128*v+u]==0 and 128*v+u not in used)
            ground[p]=tile
    return ground,shapes,positions,directions


def walk_camera():
    """Map each legal top-left cell of the knight to its nearest waypoint."""
    # Each step changes at most one axis. Select a new camera over the entire
    # width of a hall, including steps well away from the scripted path.
    axis = [min(range(len(AXIS)), key=lambda i: abs(AXIS[i]-p-1)) for p in range(128)]
    by_site = [ORDER.index((x,y)) for y in range(12) for x in range(12)]
    # pan-copy.asm patches only the low byte when sliding horizontally.
    # Both glyph and ink planes cover the full sweep. Horizontal rows
    # span at most 45 cells. Vertical sweeps have 30 rows of 33 cells.
    for a,b in zip(axis,axis[1:]):
        if a != b:
            dx = abs(CAMERA_X[b] - CAMERA_X[a])
            dy = abs(CENTERS[by_site[b*12]][1] - CENTERS[by_site[a*12]][1])
            if dx+33 > 45 or dy+18 > 30:
                raise ValueError(f'Camera step {a} to {b} overflows the frozen strip')
    for p in range(2,125):
        for neighbor in (p-1,p,p+1):
            i = axis[neighbor]
            assert 0 <= p-(CAMERA_X[i]-16) <= 30
            assert 0 <= p-(max(9,min(118,AXIS[i]))-9) <= 16
    return axis, [12*i for i in axis], by_site


def check_walk_map(ground, start, columns, rows, sites):
    """Check reachability for a 2x2 knight before actors occupy the floor."""
    assert ground.count(27)==19 and ground.count(28)==ground.count(29)==1
    valid = {(x,y) for y in range(127) for x in range(127)
             if all(ground[p] != 1 for p in cells(x,y,2))}
    assert start in valid
    pending = [start]
    seen = {start}
    while pending:
        x,y = pending.pop()
        for dx,dy in DELTA:
            dest = (x+dx,y+dy)
            if dest in valid and dest not in seen:
                seen.add(dest)
                pending.append(dest)
    assert seen == valid, 'Disconnected walkable floor'
    cameras = {sites[columns[x]+rows[y]] for x,y in seen}
    assert cameras == set(range(len(CENTERS))), 'Unreachable camera position'


def orb_tables(table):
    """One 4-byte bitmap span per interior scanline, bottom to top."""
    # The 25 interior rows cover y=10..34. Both reservoirs have the same
    # pixel alignment, so the two shapes can share their empty/full bytes.
    ys=range(34,9,-1)
    for col in range(4):
        for full in (False,True):
            def pixel(x,y):
                radius=(x-24)**2+(y-22)**2
                # Keep a narrow glass rim, a dark separation and a glint.
                glint=(x-19)**2+(y-16)**2<=5
                return 14**2<=radius<=16**2 or (full and radius<13**2 and not glint)
            table(('orb_full' if full else 'orb_empty')+str(col),
                  [sum(128>>bit for bit in range(8) if pixel(8+col*8+bit,y)) for y in ys])


def generate(out, playable=False):
    ground,shapes,positions,directions=fixture(playable)
    if playable:
        from cavern_art import prepare, attack_tables
        from depths import generate as build_depths
        build_depths(out)
        # Retain the host fixture for shape IDs and geometry checks.
        # The playable PRG ignores its world blob. generate.asm fills the
        # live world, actor positions, plan and discovery map on the 6510.
        single=prepare(out)
    else:
        single=write_assets(out,ground,shapes,positions,SIZES)
    lines=[]
    def table(name,values):
        lines.append(name+': !byte '+','.join(map(str,values)))
    table('a_x',[x for x,y in positions])
    table('a_y',[y for x,y in positions])
    table('a_dir',directions)
    table('a_size',SIZES)
    if playable:
        table('enemy_hp',[20]+[{1:4,2:10,3:24}[n] for n in SIZES[1:]])
    else:
        table('a_shape',[0]+SIZES[1:])
    if not playable:
        table('a_room_id',ROOM_ID)
        lines.append('!if * > $57c0 { !error "Room IDs overlap cursor" }')
        lines.append('* = $ca00')
        table('a_room_width',[48+r.width for r in ROOMS])
        table('a_room_height',[48+r.height for r in ROOMS])
        lines.append('!if * > $cc00 { !error "Room dimensions overlap pair lookup" }')
    lines.append('* = $e900')
    if not playable: table('a_count',list(map(len,GROUPS)))
    if playable:
        single,tints=attack_tables(single,TINT[:27]+[14,14,6,11,12])
        (out/'ground-inks.bin').write_bytes(bytes(tints))
        assert all(i%8==1 for i,n in enumerate(SIZES) if n==3)
    table('a_single',single)
    if playable: lines.append('a_tint = $0300')
    else: table('a_tint',TINT)
    if playable:
        # The movement kernel can bake in the actual world IDs, including
        # the duplicate legs on the two medium shapes. Spawning needs a
        # sequential copy, so emit precisely the occupied cells for it.
        art = shapes[:4]
        assert list(map(len, art)) == [4, 1, 4, 9]
        lines.append('!set actor_tiles = ' + str(art))
        table('art_start', [sum(map(len, art[:i])) for i in range(4)])
        table('a_art', [v for shape in art for v in shape])
    else:
        table('a_art',[v for shape in shapes[:4] for v in shape+[0]*(9-len(shape))])
    if not playable:
        table('a_anchor_x',[x-16 for x,y in CENTERS])
        table('a_anchor_y',[y-9 for x,y in CENTERS])
    if playable:
        columns,rows,sites=walk_camera()
        check_walk_map(ground,positions[0],columns,rows,sites)
        # The game uses row-major view IDs. Leave the serpentine
        # 144-stop path and its expanded tables to the scripted tour.
        table('view_start',[columns.index(i) for i in range(12)])
        table('view_x',[CENTERS[sites[i]][0]-16 for i in range(12)])
        table('view_y',[CENTERS[sites[12*i]][1]-9 for i in range(12)])
        table('view_row',[i*12 for i in range(12)])
        lines.extend(['a_anchor_x: !byte 0','a_anchor_y: !byte 0'])
        orb_tables(table)
        for code,name in ((28,'UP'),(29,'DOWN')):
            pos=ground.index(code)
            lines.append(f'STAIR_{name} = {(pos//512)*32+(pos%128)//4}')
        (out/'anchor-data.asm').write_text('\n'.join(lines)+'\n')
        return
    legs=[edge(i,(i+1)%144) for i in range(144)]
    table('a_walk_dir',[d for d,_,_,_ in legs])
    table('a_walk_len',[n for _,n,_,_ in legs])
    lines.append('A_PATH_LEN = 144')
    # Direct anchor/direction lookup bounds exit work independently of room count.
    doors=[[(255,255,255)]*144 for _ in range(4)]
    for u,v in links():
        for src,dst in ((u,v),(v,u)):
            d,length,x,y=edge(src,dst)
            assert doors[d][src][2]==255, 'Two exits assigned to the same direction'
            doors[d][src]=(x,y,dst)
            # Audit the scripted route and alternate crossings in both directions.
            dx,dy=DELTA[d]
            cx,cy=WAYPOINTS[src]
            for step in range(length+1):
                area=cells(cx+dx*step-1,cy+dy*step-1,2)
                assert all(ground[p]!=1 for p in area), (src,dst,step)
            assert 0<pan(src,dst)[1]<=28, 'Pan exceeds the 64x32 staging buffer'
            assert all(cx-16<=x<=cx+14 and cy-9<=y<=cy+7
                       for cx,cy in (CENTERS[src],CENTERS[dst]))
    for d,entries in enumerate(doors):
        for key,values in zip(('x','y','to'),zip(*entries)):
            table(f'a_door_{key}_{d}',values)
    (out/'anchor-data.asm').write_text('\n'.join(lines)+'\n')
