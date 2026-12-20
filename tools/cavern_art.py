"""Interactive bank artwork. Keep the original tour fonts byte-identical."""
from random import Random
from composite_art import definition

# Front ledge, up/down stairs, shaded rock face and alternate cap.
STONE = bytes.fromhex('3c7efbdf42993400')
EXTRA = [bytes.fromhex(s) for s in ('183c183c7e665a3c', '03030f0c3c30ffc0',
                                    'c0c0f0303c0cff03', 'db6d652428100000',
                                    '0c3f76edb7180200')]


def prepare(out, ground, single):
    glyphs,_,pairs=definition()
    assert len(pairs)==235
    glyphs[1]=STONE
    world=bytearray((out/'anchor-world.bin').read_bytes())
    rng=Random(1351)
    for p,v in enumerate(ground):
        if v!=1:
            continue
        if p+128<len(ground) and ground[p+128]!=1:
            world[p]=30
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
        font.extend(bytes(128))
        assert len(font)==2048
        (out/f'cavern-{shift}.bin').write_bytes(font)

    # One bit per world cell, in VIC character order. Mark the wall rim
    # next to passable cells and stipple the rock behind it. The paused
    # map uses this immutable plan, so no actor can hide an exit.
    plan=bytearray(2048)
    for p,tile in enumerate(ground):
        y,x=divmod(p,128)
        if tile!=1:
            continue
        rim=any(ground[ny*128+nx]!=1 for nx,ny in ((x+1,y),(x-1,y),(x,y-1),(x,y+1))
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
            terrain[4*y+x]=hud[offset]
            hud[offset]=0
    (out/'terrain.bin').write_bytes(terrain)
    for y in range(10):
        for x in range(7,25):
            hud[y//8*320+x*8+y%8]=0
    (out/'anchor-hud.bin').write_bytes(hud)
    return single[:27]+list(range(235,240))
