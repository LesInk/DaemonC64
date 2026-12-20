"""Deterministic full-level fixture. Positions use 8-pixel world cells."""
from random import Random

from anchor_level import TINT, cells, write_assets
from composite_art import definition

# A closed serpentine circuit visits every chamber once. The first column
# is the return corridor. Extra doors give the dungeon shorter alternate paths.
AXIS = (6,16,26,36,48,60,70,80,90,100,112,122)
ORDER = [(0,0)]
for row in range(12):
    ORDER.extend((x,row) for x in (range(1,12) if row%2==0 else range(11,0,-1)))
ORDER.extend((0,y) for y in range(11,0,-1))
assert len(set(ORDER)) == len(ORDER) == 144
ROOMS = [(AXIS[x],AXIS[y]) for x,y in ORDER]
# The camera stops at level edges. Keep room IDs independent from camera
# coordinates so that narrow edge rooms can share most of their views.
CAMERA_X = (16,18,*AXIS[2:-2],109,111)
CENTERS = [(CAMERA_X[col],max(9,min(118,AXIS[row]))) for col,row in ORDER]
DELTA=((1,0),(0,1),(-1,0),(0,-1))
GOLD=(4,4)
# Spread dragons and 2x2 figures evenly. The player acts on ticks 0/8/16/24.
GROUPS=[(2,1,1,2,1,1,1,1) if i%4==0 else (3,2,2,1,1,1,1,1) for i in range(32)]
GROUPS[-1]=GROUPS[-1][:-1]
SIZES=[2]+[n for batch in GROUPS for n in batch]
assert len(SIZES)==256
assert max(sum(n*(n+1) for n in g)+(6 if i%8==0 else 0)
           for i,g in enumerate(GROUPS))<=64


def edge(src,dst):
    x,y=ROOMS[src]
    tx,ty=ROOMS[dst]
    assert (x==tx) != (y==ty)
    d=0 if tx>x else 2 if tx<x else 1 if ty>y else 3
    return d,abs(x-tx)+abs(y-ty),(x+tx)//2-1,(y+ty)//2-1


def links():
    for i,(x,y) in enumerate(ORDER):
        yield i,(i+1)%len(ORDER)
        for neighbor in ((x+1,y),(x,y+1)):
            if neighbor not in ORDER:
                continue
            j=ORDER.index(neighbor)
            if (i-j)%144 not in (1,143) and (i*7+j*13)%5<2:
                yield i,j


def walk():
    steps=[]
    x,y=ROOMS[0]
    for i in range(len(ROOMS)):
        nxt=(i+1)%len(ROOMS)
        d,length,_,_=edge(i,nxt)
        dx,dy=DELTA[d]
        for k in range(1,length+1):
            x+=dx
            y+=dy
            steps.append((d,x-1,y-1,nxt if k==length//2 else 255))
    assert (x,y)==ROOMS[0]
    return steps


def pan(src,dst):
    dist=sum(abs(a-b) for a,b in zip(CENTERS[src],CENTERS[dst]))
    return 9+(abs(CENTERS[src][1]-CENTERS[dst][1])+1)//2,dist*2


TOUR_FRAMES=8*len(walk())+sum(sum(pan(i,(i+1)%144)) for i in range(144))


def fixture():
    rng=Random(64144)
    _,maps,_=definition()
    shapes=[[v or (25 if i==3 else 26) for row in shape for v in row]
            for i,shape in enumerate(maps)]
    ground=bytearray([1])*16384
    # Unequal rectangles with clipped corners, pillared halls and alcoves.
    # Leave at least two wall cells between neighboring rooms before doors.
    for i,(cx,cy) in enumerate(ROOMS):
        cut=rng.choice((0,0,1,2))
        for y in range(cy-4,cy+4):
            for x in range(cx-4,cx+4):
                u,v=abs(x-cx+.5),abs(y-cy+.5)
                if u+v>7-cut and i!=0:
                    continue
                if i%7==3 and u==v==2.5:
                    continue
                ground[y*128+x]=0
        if i%3==1:
            for y in range(cy-2,cy+2):
                ground[y*128+cx+4]=0
    for src,dst in links():
        d,length,_,_=edge(src,dst)
        dx,dy=DELTA[d]
        cx,cy=ROOMS[src]
        for step in range(length+1):
            for p in cells(cx+dx*step-1,cy+dy*step-1,2):
                ground[p]=0
    for _,x,y,_ in walk():
        for p in cells(x,y,2):
            assert ground[p] in (0,27)
            ground[p]=27
    # Every room has a drop. The first goblin covers gold then reveals it.
    positions=[(5,5)]+[None]*255
    directions=[0]*256
    positions[2]=(3,4)
    used=set(cells(3,4,1)+cells(5,5,2))
    first_step={4*128+4,4*128+5}
    for i,(cx,cy) in enumerate(ROOMS):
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
            raise ValueError(f'No loot space in room {i}')
    # Give every room a guardian, then distribute the remainder. Reserve
    # a first legal step for each monster so even a dragon can leave spawn.
    ids=sorted((i for i in range(1,256) if i!=2),key=lambda i:-SIZES[i])
    room_ids=list(range(1,144))
    rng.shuffle(room_ids)
    room_ids+=list(range(144))
    for i,start in zip(ids,room_ids):
        n=SIZES[i]
        for offset in range(144):
            cx,cy=ROOMS[(start+offset)%144]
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
               for cx,cy in ROOMS)
    return ground,shapes,positions,directions


def generate(out):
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
    lines.append('!if * > $5800 { !error "Dungeon actors overlap phase font" }')
    lines.append('* = $e900')
    table('a_count',list(map(len,GROUPS)))
    table('a_single',single)
    table('a_tint',TINT)
    table('a_art',[v for shape in shapes[:4] for v in shape+[0]*(9-len(shape))])
    table('a_anchor_x',[x-16 for x,y in CENTERS])
    table('a_anchor_y',[y-9 for x,y in CENTERS])
    legs=[edge(i,(i+1)%144) for i in range(144)]
    table('a_walk_dir',[d for d,_,_,_ in legs])
    table('a_walk_len',[n for _,n,_,_ in legs])
    lines.append('A_PATH_LEN = 144')
    # Direct room/direction lookup bounds exit work independently of room count.
    doors=[[(255,255,255)]*144 for _ in range(4)]
    for u,v in links():
        for src,dst in ((u,v),(v,u)):
            d,length,x,y=edge(src,dst)
            assert doors[d][src][2]==255, 'Two exits assigned to the same direction'
            doors[d][src]=(x,y,dst)
            # Audit alternate links too. The scripted circuit traverses 144
            # passages, but all 192 must fit a knight in either direction.
            dx,dy=DELTA[d]
            cx,cy=ROOMS[src]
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
