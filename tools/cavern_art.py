"""Interactive bank artwork. Keep the original tour fonts byte-identical."""
from composite_art import artwork, picture

# Front ledge, up/down stairs, shaded rock face and alternate cap.
STONE = bytes.fromhex('3c7efbdf42993400')
EXTRA = [bytes.fromhex(s) for s in ('183c183c7e665a3c', '03030f0c3c30ffc0',
                                    'c0c0f0303c0cff03', 'db6d652428100000',
                                    '0c3f76edb7180200')]


# The last 16 glyphs in the game font hold a lunging goblin,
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


# A furnace demon with crescent horns, a ribbed chest and massive forearms.
# Only the left half is drawn here. Mirror it around the center of the face.
CINDERMAW = picture(tuple(row+row[::-1] for row in (
    '.....#..........','....##....#.....','....##....##..#.', '....###...#####.',
    '....####.#######','.....###########','..#...###..#####', '..##...######..#',
    '..####..##...###','...####.####..##','.#..####.#.#####', '.#######.##.#.#.',
    '..#######.##....','...##.####.#####','..###..####....#', '.######.########',
    '.##.###..###...#','.######..#.#####','##...###.##....#', '###.####..######',
    '########..#..###','###.##.#.####..#','#.#.#..#.#######', '#...#...###..###',
    '........########','.......#####.##.','......#####..#..', '......####......',
    '......#####.....','.....######.....','....###.###.....', '...###.###......',
)))
BOSS_CODES = [*range(84,97),195,236,237]

def attack_tables(single,tints):
    # Bits 5 and 6 distinguish ground gear, ranged and melee variants.
    codes=single*4
    colors=tints*4
    for i,tile in enumerate((6,7,8,4,5,7,8,4,5,10,12,14,10,13,25)):
        offset=96 if i<5 or 9<=i<12 else 64
        codes[offset+tile]=240+i
    codes[64+6]=240
    codes[96+25]=255
    colors[96+25]=1
    colors[64+13]=8
    colors[64+25]=7
    codes[32:41]=list(range(128,137))
    colors[32:41]=[9,7,14,12,15,11,8,9,12]
    # High world IDs encode a rarity and one of sixteen ground tiles.
    # Use a separate glyph per color so the LAX pan kernel stays unchanged.
    codes.extend([0]*128)
    colors.extend([0]*128)
    codes[41:44]=[137,138,139]
    colors[41:44]=[7]*3
    codes[44:62]=BOSS_CODES+[238,239]
    colors[44:62]=[2]*16+[8,3]
    for tile in (18,19,20,21,23,24,26,*range(32,41)):
        colors[tile]=12
    for rank,ink in enumerate((1,6,7,8,4,9)):
        start=160+rank*16
        codes[start:start+16]=[140+rank*9+min(8,i) for i in range(16)]
        colors[start:start+16]=[ink]*16
    return codes,colors


def prepare(out):
    # VIC fine scroll moves ordinary glyphs. Panels keep codes 0..83,
    # and the floor uses glyph zero even with the alphabet installed.
    glyphs,_=artwork()
    glyphs[1]=STONE
    # 25 and 26 are blank cells inside the dragon and sword footprints.
    tiles=[bytes(g) for g in glyphs]+[bytes(8)]*2+EXTRA
    assert len(tiles)==32
    # One code per gear color so a LAX can address both the matrix and
    # its palette during a pan. No dependency on any neighboring tile.
    tiles.extend([tiles[17]]*8+[tiles[26]])
    font=bytearray(2048)
    font[96*8:137*8]=b''.join(tiles)
    # Four amounts of gold, from one short pile to a full hoard.
    font[113*8:114*8]=bytes.fromhex('000000003c423c7e')
    font[137*8:140*8]=bytes.fromhex('00003c423c7e427e 003c423c7e427e7e 1e211e3f7de3bdff')
    # Recognizable markers for small common equipment. Colored satchels
    # share one glyph per tier. Weapons and shields keep their 2x2 art.
    icons=['c03008fc0830c000','183c244242241800','424224183c3c1800',
           '66ffbd3c3c7e7e00','3c7effdb81810000','7e7e666666666600',
           '0000ffa5ff000000','00666666ffff0000']
    font[128*8:136*8]=bytes.fromhex(''.join(icons))
    pack=b''.join(tiles[i] for i in (18,19,20,21,26,23,24,40))+bytes.fromhex('24183c7effbd7e00')
    font[140*8:194*8]=pack*6
    font[194*8:195*8]=bytes.fromhex('0000200000000200')
    # The equipment and bag panels share these 16x16 silhouettes.
    for i,icon in enumerate(['0103064c38304880',*icons[:4],'7e5a7e5a5a3c1800',*icons[4:]]):
        rows=[int(''.join(bit*2 for bit in f'{v:08b}'),2).to_bytes(2,'big')
              for v in bytes.fromhex(icon) for _ in range(2)]
        for q in range(4):
            g=(196+4*i+q)*8
            font[g:g+8]=bytes(row[q&1] for row in rows[(q//2)*8:(q//2+1)*8])
    font[240*8:]=b''.join(map(bytes,ATTACKS))
    for code,tile in zip(BOSS_CODES,CINDERMAW):
        font[code*8:code*8+8]=bytes(tile)
    assert len(font)==2048
    (out/'cavern.bin').write_bytes(font)

    hud=bytearray((out/'hud.bin').read_bytes())
    for y in range(32):
        for x in range(4):
            hud[(y+4)//8*320+272+x*8+(y+4)%8]=0
    for y in range(10):
        for x in range(7,25):
            hud[y//8*320+x*8+y%8]=0
    (out/'anchor-hud.bin').write_bytes(hud)
    return [0]+list(range(97,128))
