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
DAEMON = picture(tuple(row+row[::-1] for row in (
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

STAIRS=(114,115,116,117,119,120,122,136)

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
    # Steps are four neighboring cells. Keep 124/125 for atlas markers.
    for q in range(4):
        tile=28 if not q else 30+2*q
        codes[tile:tile+2]=STAIRS[q*2:q*2+2]
        colors[tile:tile+2]=[14,6]
    codes.extend([0]*128)
    colors.extend([0]*128)
    codes[41:44]=[137,138,139]
    colors[41:44]=[7]*3
    codes[44:65]=BOSS_CODES+[238,168,169,170,171]
    colors[44:65]=[2]*16+[8]+[3]*4
    # A left item half takes its ink from the right. Its unused tint
    # entries $80..$c0 can therefore describe world IDs 0..64. Bits
    # 0..4 select the HUD message. Bits 7/6 mean solid/player only.
    # Bit 5 on a solid cell means an unambiguous enemy (legs 4/5
    # still need a coordinate check because the knight shares them).
    labels = [0,0,11,11,13,13,12,13,13] + [14]*8
    labels += [15,0,0,0,0,17,0,0,14,0,20,21,22,0,0]
    labels += [21,22,21,22,21,22,0,0,0] + [15]*3 + [14]*16 + [27] + [28]*4
    assert len(labels) == 65
    for tile, label in enumerate(labels):
        if tile in (1, 31) or 2 <= tile <= 5:
            label |= 0x80
        elif 6 <= tile <= 16 or tile == 25 or 44 <= tile < 60:
            label |= 0xa0
        elif tile in (28, 32, 34, 36) or 60 <= tile <= 64:
            label |= 0x40
        colors[128+tile] = label
    # Each pair on the ground shares its type (left) and rarity (right).
    # The renderer takes the complete 16x16 art from the inventory font.
    for kind in range(10):
        for base, quadrant in ((128, 0), (168, 2)):
            start = base + kind * 4
            codes[start:start+4] = [196 + 4*kind + quadrant] * 4
    for rank, ink in enumerate((12, 1, 6, 7, 8, 4, 9)):
        for base in (208, 224):
            start = base + rank * 2
            colors[start:start+2] = [ink, ink]
    return codes,colors


def prepare(out):
    # VIC fine scroll moves ordinary glyphs. Panels keep codes 0..83,
    # and the floor uses glyph zero even with the alphabet installed.
    glyphs,_=artwork()
    glyphs[1]=STONE
    # 25 and 26 are blank cells inside the dragon and sword footprints.
    tiles=[bytes(g) for g in glyphs]+[bytes(8)]*2+EXTRA
    assert len(tiles)==32
    tiles.extend([bytes(8)]*9)
    font=bytearray(2048)
    font[96*8:137*8]=b''.join(tiles)
    # Four amounts of gold, from one short pile to a full hoard.
    font[113*8:114*8]=bytes.fromhex('000000003c423c7e')
    font[137*8:140*8]=bytes.fromhex('00003c423c7e427e 003c423c7e427e7e 1e211e3f7de3bdff')
    # Small glyphs supply templates for the enlarged inventory art.
    icons=['c03008fc0830c000','183c244242241800','424224183c3c1800',
           '66ffbd3c3c7e7e00','3c7effdb81810000','7e7e666666666600',
           '0000ffa5ff000000','00666666ffff0000']
    # The former one-cell gear markers are now arms and gauntlets.
    for i,shape in enumerate(('0000030f38303060','6060606060607070',
                              '3838383838383838','3c6662663c180000')):
        left=bytes.fromhex(shape)
        right=bytes(int(f'{b:08b}'[::-1],2) for b in left)
        font[(128+2*i)*8:(130+2*i)*8]=left+right
    # Stone stair thresholds with bright arrowheads. The map retains
    # the compact 8x8 symbols rather than consuming a second map cell.
    arrow=('...##...','..####..','.######.','##.##.##','...##...','...##...')
    steps=('..############..','..#..........#..',
           '.##############.','.#............#.','################',
           '#..............#','################','................')
    for down in (0,1):
        head=tuple('....'+row+'....' for row in (arrow[::-1] if down else arrow))
        for code,tile in zip(STAIRS[down::2],picture(('.'*16,*head,'.'*16,*steps))):
            font[code*8:code*8+8]=bytes(tile)
    # Glyphs 140..167 are unused. The last two rows of a long vertical
    # camera sweep can use this space without altering any visible tile.
    # Three ring frames occupy spare glyphs. The VIC reads the live
    # frame from 168..171, shared by all four quarters of the gate.
    for i,radius in enumerate((7,6,3)):
        ring = picture(tuple(''.join(
            '#' if radius-1.4 < ((x-7.5)**2+(y-7.5)**2)**.5 < radius+.4
            or (i<2 and 2 < ((x-7.5)**2+(y-7.5)**2)**.5 < 4
                and ((x<8) ^ (y<8) ^ i)) else '.'
            for x in range(16)) for y in range(16)))
        start=(172+4*i)*8
        font[start:start+32]=b''.join(map(bytes,ring))
    # Mirrored contour around head, shoulders, waist, legs and feet.
    for i,side in enumerate(('0003070e0c0c0c0c','0c0c0e070303070f',
                             '1f78e0c086868686','0606060606060606','06061e38303f0000')):
        left=bytes.fromhex(side)
        right=bytes(int(f'{b:08b}'[::-1],2) for b in left)
        font[(184+2*i)*8:(186+2*i)*8]=left+right
    font[194*8:195*8]=bytes.fromhex('0000200000000200')
    # The equipment and bag panels share these 16x16 silhouettes.
    for i,icon in enumerate(['0103064c38304880',*icons[:4],'7e5a7e5a5a3c1800',*icons[4:]]):
        rows=[int(''.join(bit*2 for bit in f'{v:08b}'),2).to_bytes(2,'big')
              for v in bytes.fromhex(icon) for _ in range(2)]
        for q in range(4):
            g=(196+4*i+q)*8
            font[g:g+8]=bytes(row[q&1] for row in rows[(q//2)*8:(q//2+1)*8])
    font[240*8:]=b''.join(map(bytes,ATTACKS))
    for code,tile in zip(BOSS_CODES,DAEMON):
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
