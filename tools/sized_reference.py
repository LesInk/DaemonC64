"""Independent rectangle-world model for the sized-character experiment."""
from functools import lru_cache
from grid_reference import DX, DY, ART, wall, simulate

SCHEDULE=(3,5,7,13,15,21,23,29,31)
START_X=(12,13,20,24,28,20,24,28,20,24,28,20)
START_Y=(22,24,20,20,20,24,24,24,28,28,28,36)
BASE_ART=((0,0,16,0,0,0,0,0),(255,129,129,129,255,24,24,24),
          ART[0],ART[1],ART[2],ART[3],ART[4],ART[6],ART[7])


def cells(x,y,size):
    return {(x+dx,y+dy) for dy in range(size) for dx in range(size)}


def item_size(kind):
    return 1 if kind in (1,3) else 2


@lru_cache(maxsize=64)
def model(scenario,frames,c,e,it):
    s=simulate(scenario,frames,c,e,it,32,True).copy()  # Shared, independent FX oracle.
    x=list(START_X[:c+1]); y=list(START_Y[:c+1])
    size=[2]+[1+(i-1)%3 for i in range(1,c+1)]
    direction=[i&7 for i in range(c+1)]; steps=[0]*(c+1)
    ix=[14]+[18+(i&7) for i in range(1,it)]
    iy=[24]+[20+(i>>3) for i in range(1,it)]
    kind=[1+i%4 for i in range(it)]; qty=[7 if k==1 else 1 for k in kind]
    inventory=[0]*4
    moves=blocked=pickups=drops=covered=exposed=recovered=turn=0
    was_covered=False
    occupied=set().union(*(cells(xx,yy,z) for xx,yy,z in zip(x,y,size)))
    for step in range(1,frames+1):
        if step%32==1:
            turn+=1
        if step%8==3 or step%32 in SCHEDULE[1:c+1]:
            i=0 if step%8==3 else SCHEDULE.index(step%32)
            steps[i]=(steps[i]+1)&255
            if steps[i]%8==0:
                direction[i]=(direction[i]+1)&7
            skip=scenario==1 and i==0
            if not skip:
                if scenario in (1,2) and i==0:
                    phase=(steps[i]-1)&7
                    nx=(12,13,14,14,14,13,12,12)[phase]
                    ny=(23,23,23,24,23,23,23,22)[phase]
                elif scenario in (1,2) and i==1:
                    phase=(turn-1)&3
                    nx=(14,14,13,13)[phase]; ny=(24,25,25,24)[phase]
                else:
                    nx=x[i]+DX[direction[i]]; ny=y[i]+DY[direction[i]]
                occupied-=cells(x[i],y[i],size[i])
                target=cells(nx,ny,size[i])
                if all(2<=a<126 and 2<=b<126 and not wall(a,b) for a,b in target) and not target&occupied:
                    x[i],y[i]=nx,ny; moves+=1
                else:
                    direction[i]=(direction[i]+1)&7; blocked+=1
                occupied|=cells(x[i],y[i],size[i])
                if scenario==2 and i==0:
                    if steps[0]%8==4:
                        for j in reversed(range(it)):
                            if kind[j] and x[0]<=ix[j]<x[0]+2 and y[0]<=iy[j]<y[0]+2:
                                inventory[kind[j]-1]+=qty[j]; kind[j]=0; pickups+=1
                    elif steps[0]%8==0 and not kind[0]:
                        kind[0]=1; qty[0]=7; drops+=1
        if kind[0]:
            if (ix[0],iy[0]) in occupied:
                covered+=1; was_covered=True
            else:
                exposed+=1; recovered+=was_covered; was_covered=False
        else:
            was_covered=False
    s.update(x=x,y=y,size=size,directions=direction,steps=steps,ix=ix,iy=iy,kind=kind,qty=qty,
             inventory=inventory,moves=moves,blocked=blocked,pickups=pickups,drops=drops,
             covered=covered,exposed=exposed,recovered=recovered,turn=turn,was_covered=int(was_covered))
    return s


def world(s):
    base=bytearray(int(wall(x,y)) for y in range(128) for x in range(128))
    # Lower record index wins when ground records overlap, as in the original.
    for i in reversed(range(len(s['kind']))):
        k=s['kind'][i]
        if k:
            code={1:6,3:7}.get(k,8)
            for x,y in cells(s['ix'][i],s['iy'][i],item_size(k)):
                base[y*128+x]=code
    for i in reversed(range(len(s['x']))):
        for x,y in cells(s['x'][i],s['y'][i],s['size'][i]):
            base[y*128+x]=2 if i==0 else 2+s['size'][i]
    return bytes(128+base[y*128+x]*9+base[((y+1)&127)*128+x] for y in range(128) for x in range(128))


def camera(scenario,frames):
    x,y=64,128
    for step in range(frames):
        if scenario>=6:
            x=(x+(-1 if step&64 else 1))&255
        if scenario==7:
            y=(y+(-1 if ((step<<1)^step)&128 else 1))&255
    return x,y


def published_step(scenario,frames):
    for step in range(frames-1,-1,-1):
        if step%2==0 or tuple(v//8 for v in camera(scenario,step))!=tuple(v//8 for v in camera(scenario,step-1)):
            return step
    return 0


def verify(monitor,symbols,scenario,frames,config):
    import hashlib
    c,e,it=(config[k] for k in ('creatures','effects','items'))
    s=model(scenario,frames,c,e,it)
    arrays={'g_x':s['x'],'g_y':s['y'],'g_dir':s['directions'],'g_size':s['size'],'g_steps':s['steps'],
            'g_item_x':s['ix'],'g_item_y':s['iy'],'g_item_kind':s['kind'],'g_item_qty':s['qty'],
            'g_inventory_lo':[v&255 for v in s['inventory']],'g_inventory_hi':[v>>8 for v in s['inventory']],
            'g_fx_x':s['fx'],'g_fx_y':s['fy'],'g_fx_dir':s['fd'],'g_fx_ticks':[frames&255]*e,
            'g_fx_age':s['age'],'g_fx_seen_lo':[v&255 for v in s['seen']],
            'g_fx_seen_hi':[v>>8 for v in s['seen']],'g_fx_cursor':[s['cursor']],
            'g_fx_maxgap':[s['maxgap']],'g_fx_ids':s['ids'],'g_was_covered':[s['was_covered']]}
    for name,values in arrays.items():
        actual=monitor.memory(symbols[name],len(values))
        if actual!=bytes(values):
            raise AssertionError(f'{name}: sized reference mismatch {list(actual)} != {values}')
    active=min(8,e)
    ids=s['ids'][:active]
    hx=[(s['fx'][i]+56)&255 for i in ids]
    hy=[s['fy'][i]+67 for i in ids]
    msb=sum(1<<slot for slot,i in enumerate(ids) if s['fx'][i]+56>255)
    for name,values in (('actor_x',hx),('actor_y',hy),('grid_fx_pointer',[64+s['fd'][i] for i in ids]),
                        ('grid_fx_msb',[msb]),('grid_fx_enable',[(1<<active)-1])):
        if monitor.memory(symbols[name],len(values))!=bytes(values):
            raise AssertionError(f'{name}: sized effect staging mismatch')
    previous=model(scenario,frames-1,c,e,it)
    pointers=(30,31,63,95,127,159,191,223)
    displayed=bytes(pointers[previous['fd'][i]] for i in previous['ids'][:active])
    for screen in (0xc3f8,0xcbf8):
        if monitor.memory(screen,active)!=displayed:
            raise AssertionError('Published bank-3 sprite pointers mismatch')
    for name,key in (('g_turn','turn'),('g_moves','moves'),('g_blocked','blocked'),('g_pickups','pickups'),
                     ('g_drops','drops'),('g_covered','covered'),('g_exposed','exposed'),('g_recovered','recovered')):
        if int.from_bytes(monitor.memory(symbols[name],2),'little')!=s[key]:
            raise AssertionError(f'{name}: sized event mismatch')
    occ=bytearray(2048)
    for x,y,size in zip(s['x'],s['y'],s['size']):
        for a,b in cells(x,y,size):
            occ[b*16+a//8]|=128>>(a&7)
    if monitor.memory(0x6800,2048)!=occ:
        raise AssertionError('Footprint occupancy mismatch')
    expected_world=world(s)
    actual_world=monitor.memory(0x8000,16384)
    if expected_world!=actual_world:
        bad=[(i%128,i//128,a,b) for i,(a,b) in enumerate(zip(actual_world,expected_world)) if a!=b]
        raise AssertionError(f'World layers/pairs mismatch: {bad[:12]}')
    shown=published_step(scenario,frames)
    if int.from_bytes(monitor.memory(symbols['g_front_step'],2),'little')!=shown:
        raise AssertionError('Sized matrix publication generation mismatch')
    snapshot=world(model(scenario,shown,c,e,it))
    cx,cy=(v//8 for v in camera(scenario,shown))
    front=monitor.memory(symbols['front'],1)[0]
    matrix=monitor.memory(0xc000+front*2048,1024)
    for row in range(18):
        wanted=snapshot[((cy+row)&127)*128+cx:((cy+row)&127)*128+cx+33]
        got=matrix[(row+2)*40+3:(row+2)*40+36]
        if got!=wanted:
            raise AssertionError(f'Sized matrix row {row} mismatch')
    phase=camera(scenario,frames-1)[1]&7
    if monitor.memory(symbols['s_phase_front'],1)[0]!=phase*2:
        raise AssertionError('Vertical camera phase did not advance with the video frame')
    for p in range(8):
        font=monitor.memory(0xc400+p*2048,81*8,bank=1)
        wanted=bytes((BASE_ART[a]+BASE_ART[b])[p+row] for a in range(9) for b in range(9) for row in range(8))
        if font!=wanted:
            raise AssertionError(f'Precomputed smooth vertical-pair font mismatch at phase {p}')
        tail=monitor.memory(0xc690+p*2048,30*8,bank=1)
        if any(tail[7::8]):
            raise AssertionError('Bank-switch header alphabet has a nonblank last scanline')
    monitor.grid_result={'creatures':c,'effects':e,'items':it,'player_footprint':[2,2],
                         'creature_sizes':s['size'][1:],'actor_steps':s['steps'],
                         'inventory':s['inventory'],'pickups':s['pickups'],'drops':s['drops'],
                         'item_reappearances':s['recovered'],'covered_frames':s['covered'],
                         'presented_world_step':shown,'smooth_camera_phase':phase,
                         'state_sha256':hashlib.sha256(actual_world+bytes(s['x']+s['y'])).hexdigest()}
    return hashlib.sha256(matrix+font).hexdigest()
