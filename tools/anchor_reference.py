"""Reference simulation for --tier anchors. No assembly state drives the model."""
from anchor_level import CENTERS, GROUPS, SIZES, TINT, cells, fixture, walk
from composite_art import definition
from grid_reference import FXDX, FXDY


class Tour:
    def __init__(self, effects):
        self.ground,self.shapes,self.pos,self.direction=fixture()
        self.occupied=set()
        for (x,y),n in zip(self.pos,SIZES):
            self.occupied.update(cells(x,y,n))
        self.turns=[0]*101
        self.moves=[0]*101
        self.blocked=0
        self.steps=walk()
        self.frame=self.play=self.frozen=self.pan=self.anchor=self.path=0
        self.target=self.transitions=0
        self.cx,self.cy=self.origin(0)
        self.checkpoints=[]
        self.checked=0
        self.effects=effects
        self.fx=[16+(i*13)%216 for i in range(effects)]
        self.fy=[24+(i*7)%88 for i in range(effects)]
        self.fd=[i%8 for i in range(effects)]
        self.seen=[0]*effects
        self.ids=[]
        self.enabled=False
        self.marker=None
        self.visible=set()
        self.offscreen_moves=0
        self.glyphs,_,self.pairs=definition()
        self.covered=self.restored=False

    @staticmethod
    def origin(anchor):
        x,y=CENTERS[anchor]
        return (x-16)*8,(y-9)*8

    def move(self,i):
        # The reference checks the whole rectangle against a separate set
        # of occupied cells. The 6510 checks only the advancing edge.
        x,y=self.pos[i]
        n=SIZES[i]
        old=set(cells(x,y,n))
        self.turns[i]+=1
        if i:
            dx,dy=((1,0),(0,1),(-1,0),(0,-1))[self.direction[i]]
            nx,ny=x+dx,y+dy
        else:
            self.direction[i],nx,ny,target=self.steps[self.path]
            self.path=(self.path+1)%len(self.steps)
            if target!=255:
                self.target=target
                self.pan=1
                self.enabled=False
        new=set(cells(nx,ny,n))
        if (new-old)&self.occupied or any(self.ground[p]==1 or
                                          (i and self.ground[p]==27) for p in new):
            if not i:
                raise AssertionError('Blocked test route')
            self.direction[i]=(self.direction[i]+1)%4
            self.blocked+=1
            return
        self.occupied.difference_update(old)
        self.occupied.update(new)
        self.pos[i]=nx,ny
        self.moves[i]+=1
        if i and not self.in_view(i):
            self.offscreen_moves+=1

    def in_view(self,i):
        x,y=self.pos[i]
        return (x*8<self.cx+256 and (x+SIZES[i])*8>self.cx and
                y*8<self.cy+144 and (y+SIZES[i])*8>self.cy)

    def projectiles(self):
        for i in range(self.effects):
            d=(self.fd[i]+(self.play%32==i))%8
            x,y=self.fx[i]+FXDX[d],self.fy[i]+FXDY[d]
            if 8<=x<=232 and 24<=y<=120:
                self.fx[i],self.fy[i]=x,y
            else:
                d=(d+4)%8
            self.fd[i]=d
        self.ids=[((self.play-1)*8+j)%self.effects for j in range(8)]
        for i in self.ids:
            self.seen[i]+=1

    def advance(self,until):
        while self.frame<until:
            self.frame+=1
            if self.pan:
                self.frozen+=1
                offset=self.pan-14
                self.pan+=1
                if offset<=0:
                    continue
                x,y=self.origin(self.anchor)
                tx,ty=self.origin(self.target)
                length=abs(tx-x)//4
                self.cx=x+(tx-x)*offset//length
                self.cy=y+(ty-y)*offset//length
                if offset==length:
                    self.anchor=self.target
                    self.pan=0
                    self.transitions+=1
                if offset<=4 or offset==length:
                    self.checkpoints.append(self.frame)
                continue
            tick=self.play%32
            self.play+=1
            self.enabled=True
            self.projectiles()
            first=1+sum(map(len,GROUPS[:tick]))
            for i in range(first,first+len(GROUPS[tick])):
                self.move(i)
            if tick%8==0:
                self.move(0)
            if self.play%64==19:
                self.marker=CENTERS[self.anchor]
            if self.play in (1,33) or self.pan:
                self.checkpoints.append(self.frame)

    def check(self,m,s):
        def expect(key,values):
            data=m.memory(s[key],len(values))
            for i,(got,want) in enumerate(zip(data,values)):
                if got!=want:
                    raise AssertionError(f'Frame {self.frame}: {key}[{i}]={got}, expected {want}')

        for key,value in [('a_play',self.play),('a_frozen',self.frozen),
                          ('a_transitions',self.transitions),('collisions',self.blocked),
                          ('step_count',self.frame),('render_count',self.frame),
                          ('hud_updates',(self.play+5)//8)]:
            expect(key,[value&255,(value>>8)&255])
        self.visible.update(i for i in range(1,101) if self.in_view(i))
        expect('a_fault',[0])
        expect('a_anchor',[self.anchor])
        expect('fine_front',[7-self.cx%8])
        expect('s_phase_front',[self.cy%8//2])
        expect('a_x',[x for x,y in self.pos])
        expect('a_y',[y for x,y in self.pos])
        expect('a_dir',self.direction)
        expect('a_size',SIZES)
        expect('a_turns',[v&255 for v in self.turns])
        expect('a_turns_hi',[v>>8 for v in self.turns])
        expect('g_fx_ticks',[self.play&255]*self.effects)
        expect('g_fx_x',self.fx)
        expect('g_fx_y',self.fy)
        expect('g_fx_dir',self.fd)
        expect('g_fx_seen_lo',[v&255 for v in self.seen])
        expect('g_fx_seen_hi',[v>>8 for v in self.seen])
        expect('g_fx_ids',self.ids)
        expect('grid_fx_enable',[255 if self.enabled else 0])
        expect('grid_fx_pointer',[64+self.fd[i] for i in self.ids])
        expect('actor_x',[(self.fx[i]+56)&255 for i in self.ids])
        expect('actor_y',[self.fy[i]+67 for i in self.ids])
        expect('grid_fx_msb',[sum(1<<j for j,i in enumerate(self.ids) if self.fx[i]>=200)])

        world=self.ground.copy()
        for i,((x,y),size) in enumerate(zip(self.pos,SIZES)):
            for p,v in zip(cells(x,y,size),self.shapes[size if i else 0]):
                world[p]=v
        actual=m.memory(0x8000,16384)
        if actual!=world:
            p=next(i for i,v in enumerate(actual) if v!=world[i])
            raise AssertionError(f'Frame {self.frame}: world mismatch at {p%128},{p//128}')
        if self.play==1:
            self.covered=actual[45*128+24]==6
        if self.play==33:
            self.restored=actual[45*128+24]==17

        # Compare pixel spans, allowing an aligned stationary cell to use
        # any pair code with the correct top half. The lower glyph matters
        # only during a pan. All 33 columns include the hidden edge cell.
        matrix=m.memory(0x4450,720)
        colors=m.memory(0xd850,720)
        phase=self.cy%8
        for row in range(18):
            for col in range(33):
                p=(self.cy//8+row)*128+self.cx//8+col
                a,b=(v if v<25 else 0 for v in (world[p],world[p+128]))
                j=row*40+3+col
                upper,lower=self.pairs[matrix[j]]
                if upper!=a or (phase and lower!=b):
                    raise AssertionError(f'Frame {self.frame}: component mismatch at {col},{row}')
                # Blank internal tiles have no visible foreground.
                tint=TINT[b if phase and not a else a]
                if (a or phase or world[p]!=25) and colors[j]&15!=tint:
                    raise AssertionError(f'Frame {self.frame}: color at {col},{row} is {colors[j]&15}, expected {tint}')

    def probe(self,m,s):
        frame=int.from_bytes(m.memory(s['step_count'],2),'little')
        self.advance(frame)
        if self.checkpoints[self.checked:self.checked+1]!=[frame]:
            raise AssertionError(f'Unexpected camera/loot checkpoint at {frame}')
        self.check(m,s)
        self.checked+=1

    def finish(self,m,s,frames,out,verify_split_pixels):
        self.advance(frames)
        self.check(m,s)
        if self.checked!=len(self.checkpoints) or not (self.covered and self.restored):
            raise AssertionError('Missing camera or treasure reveal probe')
        for base in (0x3f00,0x7800):
            if m.memory(base,256)!=bytes([165])*256:
                raise AssertionError('Anchor memory guard corrupted')
        for phase,base in enumerate((0x4800,0x5800,0x6000,0x6800)):
            expected=bytes(v for a,b in self.pairs for v in
                           (self.glyphs[a]+self.glyphs[b])[phase*2:phase*2+8])
            if m.memory(base,len(expected))!=expected:
                raise AssertionError(f'Anchor font {phase} corrupted')
        gap=m.memory(s['g_fx_maxgap'],1)[0]
        if gap>(self.effects+7)//8 or min(self.seen)==0:
            raise AssertionError('Projectile presentation starvation')
        if self.marker:
            x,y=self.marker[0]//4,self.marker[1]//4+4
            addr=0x7900+y//8*320+272+x//8*8+y%8
            if int.from_bytes(m.memory(s['map_previous'],2),'little')!=addr:
                raise AssertionError('Anchor minimap marker does not match its camera')
        if self.transitions>=4 and (min(self.moves[1:])==0 or not self.offscreen_moves):
            raise AssertionError('The tour must exercise every monster and offscreen movement')
        m.screenshot(out/'tour.png')
        m.anchor_boxes=[(self.fx[i]+32,self.fy[i]+16,24,21) for i in self.ids] if self.enabled else []
        pixels=verify_split_pixels(m,s)
        return dict(gameplay_frames=self.play,frozen_frames=self.frozen,transitions=self.transitions,
                    probes=self.checked,treasure_restored=self.restored,monsters=100,
                    size_counts=[SIZES[1:].count(i) for i in (1,2,3)],
                    monster_turn_range=[min(self.turns[1:]),max(self.turns[1:])],
                    offscreen_moves=self.offscreen_moves,distinct_monsters_at_probes=len(self.visible),
                    monsters_moved=sum(v>0 for v in self.moves[1:]),
                    successful_monster_moves=sum(self.moves[1:]),blocked_moves=self.blocked,
                    max_projectile_gap=gap,split_pixel_check=pixels,
                    peak_step=int.from_bytes(m.memory(s['c_peak_step'],2),'little'))
