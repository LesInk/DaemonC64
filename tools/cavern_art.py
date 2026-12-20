"""Interactive bank artwork. Keep the original tour fonts byte-identical."""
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
    # Bits 5 and 6 distinguish ground gear, ranged and melee variants.
    codes=single*4
    colors=tints*4
    for i,tile in enumerate((6,7,8,4,5,7,8,4,5,10,12,14,10,13,25)):
        offset=96 if i<5 or 9<=i<12 else 64
        codes[offset+tile]=240+i
    codes[96+25]=255
    colors[96+25]=1
    colors[64+13]=8
    colors[64+25]=7
    codes[32:41]=[single[17]]*8+[single[26]]
    colors[32:41]=[9,7,14,12,15,11,8,9,12]
    return codes,colors


def prepare(out, single):
    glyphs,_,pairs=definition()
    assert len(pairs)==235
    glyphs[1]=STONE
    # UI borrows the low 96 glyphs while paused. Move every nonblank
    # stationary character outside that range, preserving all pair codes
    # through the same permutation for the moving camera and palette.
    permutation=list(range(256))
    free=iter(i for i in range(100,235) if i not in single)
    for i in sorted(set(single[:27])):
        if 0<i<96:
            j=next(free)
            permutation[i],permutation[j]=j,i
    def permute(data,stride):
        return b''.join(data[i*stride:(i+1)*stride] for i in permutation[:len(data)//stride])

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
    (out/'anchor-pairs.bin').write_bytes(bytes(permutation[i] for i in base))
    colors=(out/'anchor-colors.bin').read_bytes()+bytes((14,14,6,11,12))
    (out/'anchor-colors.bin').write_bytes(permute(colors,1))
    for shift in (0,2,4,6):
        font=bytearray()
        for a,b in pairs:
            font.extend((bytes(glyphs[a])+bytes(glyphs[b]))[shift:shift+8])
        for i,glyph in enumerate(EXTRA):
            font.extend((glyph+(STONE if i==4 else bytes(8)))[shift:shift+8])
        for tile in ATTACKS:
            font.extend(tile)
        assert len(font)==2048
        (out/f'cavern-{shift}.bin').write_bytes(permute(font,8))

    hud=bytearray((out/'anchor-hud.bin').read_bytes())
    for y in range(32):
        for x in range(4):
            hud[(y+4)//8*320+272+x*8+(y+4)%8]=0
    for y in range(10):
        for x in range(7,25):
            hud[y//8*320+x*8+y%8]=0
    (out/'anchor-hud.bin').write_bytes(hud)
    return [permutation[i] for i in single[:27]]+list(range(235,240))
