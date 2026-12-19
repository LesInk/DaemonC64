"""World-layer and display-scheduler reference for character creatures."""
from functools import lru_cache
import hashlib

DX=(1,1,0,-1,-1,-1,0,1)
DY=(0,1,1,1,0,-1,-1,-1)
FXDX=(3,2,0,-2,-3,-2,0,2)
FXDY=(0,2,3,2,0,-2,-3,-2)
ART=((0x3c,0x42,0x5a,0x5a,0x5e,0x40,0x3c,0),
     (0x42,0x66,0x5a,0x42,0x42,0x42,0,0),
     (0x3c,0x66,0xff,0xdb,0xff,0x24,0x42,0),
     (0x18,0x3c,0x7e,0xdb,0x7e,0x24,0x42,0),
     (0,0x18,0x3c,0x7e,0x3c,0x18,0,0),
     (0,0x60,0x90,0x68,0x14,0x0a,0x04,0),
     (0x18,0x18,0x3c,0x24,0x7e,0x7e,0x3c,0),
     (0x04,0x0c,0x18,0x30,0x68,0x44,0x80,0))


def wall(x,y):
    return ((x//2)&7)==0 and ((y//2)&7) not in (4,5) or ((y//2)&7)==0 and ((x//2)&7) not in (4,5)


@lru_cache(maxsize=32)
def simulate(scenario, frames, creatures, effects, items, period, stagger_fx=False):
    x=[12,13]+[20+((i-2)&7) for i in range(2,creatures+1)]
    y=[22,24]+[26+((i-2)>>3) for i in range(2,creatures+1)]
    directions=[i&7 for i in range(creatures+1)]
    ix=[14]+[18+((i-1)&7) for i in range(1,items)]
    iy=[24]+[20+((i-1)>>3) for i in range(1,items)]
    kind=[(i&3)+1 for i in range(items)]
    qty=[7 if k==1 else 1 for k in kind]
    inventory=[0]*4
    fx=[16+(i*13)%216 for i in range(effects)]
    fy=[24+(i*7)%88 for i in range(effects)]
    fd=[i&7 for i in range(effects)]
    age=[0]*effects
    seen=[0]*effects
    cursor=maxgap=turn=moves=blocked=pickups=drops=covered=recovered=exposed=0
    was_covered=False
    occupied=set(zip(x,y))
    ids=[255]*8
    for step in range(1,frames+1):
        if step%period==0:
            turn+=1
            for i in range(creatures+1):
                if turn%8==0:
                    directions[i]=(directions[i]+1)&7
                if scenario in (1,2) and i==0:
                    if scenario==1:
                        continue
                    phase=(turn-1)&7
                    nx=(12,13,14,14,14,13,12,12)[phase]
                    ny=(23,23,23,24,23,23,23,22)[phase]
                elif scenario in (1,2) and i==1:
                    phase=(turn-1)&3
                    nx=(14,14,13,13)[phase]
                    ny=(24,25,25,24)[phase]
                else:
                    nx,ny=x[i]+DX[directions[i]],y[i]+DY[directions[i]]
                good=2<=nx<126 and 2<=ny<126
                if i>=2 and scenario in (1,2,5):
                    good=good and 20<=nx<31 and 26<=ny<31
                good=good and not wall(nx,ny) and (nx,ny) not in occupied
                if good:
                    occupied.remove((x[i],y[i]))
                    x[i],y[i]=nx,ny
                    occupied.add((nx,ny))
                    moves+=1
                else:
                    directions[i]=(directions[i]+1)&7
                    blocked+=1
            if scenario==2:
                if turn%8==4:
                    for i in reversed(range(items)):
                        if kind[i] and (ix[i],iy[i])==(x[0],y[0]):
                            inventory[kind[i]-1]+=qty[i]
                            kind[i]=0
                            pickups+=1
                if turn%8==0 and kind[0]==0:
                    kind[0]=((turn>>3)&3)+1
                    qty[0]=7 if kind[0]==1 else 1
                    drops+=1
        for i in reversed(range(effects)):
            age[i]=(age[i]+1)&255
            if step%32==(i if stagger_fx else 0):
                fd[i]=(fd[i]+1)&7
            nx,ny=(fx[i]+FXDX[fd[i]])&255,(fy[i]+FXDY[fd[i]])&255
            if 8<=nx<233 and 24<=ny<121:
                fx[i],fy[i]=nx,ny
            else:
                fd[i]=(fd[i]+4)&7
            if scenario in (4,7):
                fy[i]=72
        for slot in range(min(8,effects)):
            i=(cursor+slot)%effects
            ids[slot]=i
            maxgap=max(maxgap,age[i])
            age[i]=0
            seen[i]=(seen[i]+1)&65535
        cursor=(cursor+min(8,effects))%effects
        if kind[0]:
            if (ix[0],iy[0]) in occupied:
                covered+=1
                was_covered=True
            else:
                exposed+=1
                recovered+=was_covered
                was_covered=False
        else:
            was_covered=False
    return dict(x=x,y=y,directions=directions,ix=ix,iy=iy,kind=kind,qty=qty,inventory=inventory,
                fx=fx,fy=fy,fd=fd,age=age,seen=seen,cursor=cursor,maxgap=maxgap,turn=turn,
                moves=moves,blocked=blocked,pickups=pickups,drops=drops,covered=covered,
                recovered=recovered,exposed=exposed,was_covered=int(was_covered),ids=ids)


def verify(monitor,symbols,scenario,frames,config,camera,expected_cells,font,present_turn):
    c,e,it,period=(config[k] for k in ('creatures','effects','items','step_period'))
    s=simulate(scenario,frames,c,e,it,period)
    visible=simulate(scenario,present_turn*period,c,e,it,period)
    arrays={'g_x':s['x'],'g_y':s['y'],'g_dir':s['directions'],
            'g_steps':[(frames//period)&255]*(c+1),
            'g_item_x':s['ix'],'g_item_y':s['iy'],'g_item_kind':s['kind'],'g_item_qty':s['qty'],
            'g_inventory_lo':[v&255 for v in s['inventory']],
            'g_inventory_hi':[v>>8 for v in s['inventory']],
            'g_fx_x':s['fx'],'g_fx_y':s['fy'],'g_fx_dir':s['fd'],
            'g_fx_ticks':[frames&255]*e,'g_fx_age':s['age'],
            'g_fx_seen_lo':[v&255 for v in s['seen']],
            'g_fx_seen_hi':[v>>8 for v in s['seen']], 'g_fx_ids':s['ids'],
            'g_fx_cursor':[s['cursor']], 'g_fx_maxgap':[s['maxgap']],
            'g_was_covered':[s['was_covered']]}
    signature=bytearray()
    for name,values in arrays.items():
        data=monitor.memory(symbols[name],len(values))
        if data!=bytes(values):
            raise AssertionError(f'{name}: reference mismatch {list(data)} != {values}')
        signature.extend(data)
    for name,key in (('g_turn','turn'),('g_moves','moves'),('g_blocked','blocked'),
                     ('g_pickups','pickups'),('g_drops','drops'),('g_covered','covered'),
                     ('g_recovered','recovered'),('g_exposed','exposed')):
        if int.from_bytes(monitor.memory(symbols[name],2),'little')!=s[key]&65535:
            raise AssertionError(f'{name}: event counter mismatch')
    occupancy=bytearray(2048)
    for x,y in zip(s['x'],s['y']):
        occupancy[y*16+x//8]|=128>>(x&7)
    if monitor.memory(0x6800,2048)!=occupancy:
        raise AssertionError('Actor occupancy bitmap mismatch')
    if monitor.memory(symbols['g_job_overrun'],1)!=b'\0':
        raise AssertionError('Board builder did not finish before the next actor turn')
    if monitor.memory(font+128,64)!=bytes(v for char in ART for v in char):
        raise AssertionError('Actor/item character art mismatch')
    cx,cy=camera[0]//8,camera[1]//8
    def paint(x,y,code):
        if 0<=x-cx<32 and 0<=y-cy<18:
            expected_cells[(y-cy)*32+x-cx]=code
    for i in reversed(range(it)):
        if visible['kind'][i]:
            paint(visible['ix'][i],visible['iy'][i],147+visible['kind'][i])
    for i in reversed(range(c+1)):
        paint(visible['x'][i],visible['y'][i],144 if i==0 else 145+(i&1))
    active=min(8,e)
    slots=s['ids'][:active]
    hx=[(s['fx'][i]+56)&255 for i in slots]
    hy=[s['fy'][i]+67 for i in slots]
    pointers=[64+s['fd'][i] for i in slots]
    msb=sum(1<<slot for slot,i in enumerate(slots) if s['fx'][i]+56>255)
    for name,values in (('actor_x',hx),('actor_y',hy),('grid_fx_pointer',pointers),
                        ('grid_fx_msb',[msb]),('grid_fx_enable',[(1<<active)-1])):
        if monitor.memory(symbols[name],len(values))!=bytes(values):
            raise AssertionError(f'{name}: effect staging mismatch')
    if s['maxgap']>(e+7)//8 or min(s['seen'])<frames*active//e:
        raise AssertionError('Effect display scheduler starved an effect')
    return {'creatures':c,'effects':e,'items':it,'actor_steps':s['turn'],
            'inventory':s['inventory'],'covered_frames':s['covered'],
            'item_reappearances':s['recovered'],'pickups':s['pickups'],'drops':s['drops'],
            'effect_max_display_gap_frames':s['maxgap'],
            'effect_visible_rate_hz_ntsc':round(59.826*active/e,2),
            'board_presentation_latency_frames':3+(it+15)//16+(c+16)//16,
            'presented_actor_turn':present_turn,
            'state_sha256':hashlib.sha256(signature).hexdigest()}
