"""Interactive bank artwork. Keep the original tour fonts byte-identical."""
from random import Random
from composite_art import definition, picture

# Front ledge, up/down stairs, shaded rock face and alternate cap.
STONE = bytes.fromhex('3c7efbdf42993400')
EXTRA = [bytes.fromhex(s) for s in ('183c183c7e665a3c', '03030f0c3c30ffc0',
                                    'c0c0f0303c0cff03', 'db6d652428100000',
                                    '0c3f76edb7180200')]


# The 16 spare glyphs in the stationary font hold a lunging goblin,
# two complete skeleton poses, and the changing parts of each dragon.
GOBLIN_STRIKE=picture(('#......#','.##..##.','########','.#.##.#.','..####..','#..##..#','.######.','.#....#.'))
SKULL_STRIKE=picture((
    '....########...#','...##########.##','...##..##..##.##','...##..##..##.##',
    '...##########.##','....##.##.##..##','..##############','..##..####..###.',
    '.####.####...##.','.####.####......','..##..####......','......####......',
    '.....##..###....','....###...##....','...###....###...','..####....####..'))
SKULL_SHOT=picture((
    '....########....','...##########...','...##..##..##...','...##..##..##...',
    '...##########...','....##.##.##....','..##........##..','..##...##...##..',
    '..############..','...#...##...#...','....#..##..#....','.....######.....',
    '.....#####......','.....####.#.....','....###..###....','...####..####...'))
CLAW=bytes.fromhex('80c0e0703c1f0f07')
MIRROR=bytes(int(f'{v:08b}'[::-1],2) for v in CLAW)
# A snapping jaw and two reaching claws, or a bright vertical plume.
ATTACKS=(GOBLIN_STRIKE+SKULL_STRIKE+SKULL_SHOT+
         (bytes.fromhex('66ffdbff818142ff'),CLAW,MIRROR,
          bytes.fromhex('66ffdbff81423c18'),bytes.fromhex('183c5a7e3c6efeff'),
          bytes.fromhex('ff7e3c5a18180800'),bytes.fromhex('02061e3c78f0c080')) )
assert len(ATTACKS)==16


def attack_tables(single,tints):
    # Bits 5 and 6 in a publication select melee and ranged variants.
    codes=single*3
    colors=tints*3
    for i,tile in enumerate((6,7,8,4,5,7,8,4,5,10,12,14,10,13,25)):
        offset=32 if i<5 or 9<=i<12 else 64
        codes[offset+tile]=240+i
    codes[32+25]=255
    colors[32+25]=1
    colors[64+13]=8
    colors[64+25]=7
    return codes,colors


def prepare(out, ground, single):
    glyphs,_,pairs=definition()
    assert len(pairs)==235
    glyphs[1]=STONE
    world=bytearray((out/'anchor-world.bin').read_bytes())
    rng=Random(1351)
    solid=bytearray(ground)
    for p,v in enumerate(ground):
        if v!=1:
            continue
        # Shaded toes can be walked over. Retain a solid wall behind each
        # toe, including thin partitions and the outside boundary.
        if 128<=p<len(ground)-128 and ground[p+128]!=1 and ground[p-128]==1:
            world[p]=30
            solid[p]=0
        elif rng.randrange(3)==0:
            world[p]=31
    (out/'anchor-world.bin').write_bytes(world)

    # Keep the stationary upper glyph exact. During vertical half-steps
    # simplify the incoming halves of extra tiles to fit one 256-code font.
    base=bytearray((out/'anchor-pairs.bin').read_bytes())
    for a in range(32):
        for b in range(32):
            if a>=27:
                c=235+a-27
            else:
                lower=b if b<27 else (1 if b>=30 else 0)
                c=base[a*32+lower]
                if c==255:
                    c=single[a]
            base[a*32+b]=c
    (out/'anchor-pairs.bin').write_bytes(base)
    colors=(out/'anchor-colors.bin').read_bytes()+bytes((14,14,6,11,12))
    (out/'anchor-colors.bin').write_bytes(colors)
    for shift in (0,2,4,6):
        font=bytearray()
        for a,b in pairs:
            font.extend((bytes(glyphs[a])+bytes(glyphs[b]))[shift:shift+8])
        for i,glyph in enumerate(EXTRA):
            font.extend((glyph+(STONE if i==4 else bytes(8)))[shift:shift+8])
        for tile in ATTACKS:
            font.extend(tile)
        assert len(font)==2048
        (out/f'cavern-{shift}.bin').write_bytes(font)

    # One bit per world cell, in VIC character order. Mark the wall rim
    # next to passable cells and stipple the rock behind it. The paused
    # map uses this immutable plan, so no actor can hide an exit.
    plan=bytearray(2048)
    for p,tile in enumerate(solid):
        y,x=divmod(p,128)
        if tile!=1:
            continue
        rim=any(solid[ny*128+nx]!=1 for nx,ny in ((x+1,y),(x-1,y),(x,y-1),(x,y+1))
                if 0<=nx<128 and 0<=ny<128)
        if rim or (x+y*3)%7==0:
            plan[(y//8)*128+(x//8)*8+y%8]|=128>>(x%8)
    for tile,art in ((28,EXTRA[1]),(29,EXTRA[2])):
        y,x=divmod(ground.index(tile),128)
        base=(y//8)*128+(x//8)*8
        plan[base:base+8]=art
    (out/'cavern-plan.bin').write_bytes(plan)

    hud=bytearray((out/'anchor-hud.bin').read_bytes())
    terrain=bytearray(128)
    for y in range(32):
        for x in range(4):
            offset=(y+4)//8*320+272+x*8+(y+4)%8
            for bit in range(8):
                col=x*32+bit*4
                walls=sum(solid[r*128+col+c]==1 for r in range(y*4,y*4+4) for c in range(4))
                if walls>=8:
                    terrain[4*y+x]|=128>>bit
            hud[offset]=0
    (out/'terrain.bin').write_bytes(terrain)
    for y in range(10):
        for x in range(7,25):
            hud[y//8*320+x*8+y%8]=0
    (out/'anchor-hud.bin').write_bytes(hud)
    return single[:27]+list(range(235,240))
