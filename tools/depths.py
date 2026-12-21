"""Build eight 256-byte art pages and the sixteen resident floor combinations.

Each column is selected independently. Only the current trio and their
attack poses are copied into the active VIC font. All art here is 1bpp.
"""
from cavern_art import STONE, ATTACKS
from composite_art import artwork

# Name, ink and combat routine by size. Routine numbers match tactics.asm.
# The 2x2 shapes share the knight's two leg tiles in the collision map.
FAMILIES = (
    (('goblin',7,0), ('skeleton',1,1), ('dragon',5,2)),
    (('bat',3,3), ('warden',15,4), ('beholder',10,5)),
    (('spider',8,6), ('warlock',4,7), ('golem',12,8)),
    (('imp',10,9), ('raider',8,0), ('chimera',7,10)),
    (('wisp',14,11), ('specter',3,3), ('hydra',13,12)),
    (('rat',9,8), ('hunter',7,5), ('crusher',8,13)),
    (('wasp',7,14), ('shaman',13,12), ('phoenix',10,7)),
    (('leech',13,15), ('sentinel',14,10), ('lich',4,4)),
)
# One byte per row, leftmost pixel in bit 7.
SMALL = (
    '810024ff7e5a8100', '81245a3c7edb7e81', '18997e3c7e189924',
    '00183c7eff7e3c18', '00003c7efbb60c72', '663c80f75edc3000',
    '0c1e333c786cf800',
)
# Helmets, eyes, hoods and shoulders in the upper half of a humanoid.
HEADS = (
    '2424 3ffc 399c 3ffc 324c 3ffc 7ffe e427',
    '0180 03c0 07e0 0ff0 1a58 1818 3c3c 7e7e',
    '8001 c3c3 67e6 3ffc 1a58 1ff8 37ec e427',
    '07e0 1ff8 3ffc 324c 2244 381c 5a5a 8181',
    '0010 03f0 0fe0 7ffe 1248 0ff0 3ffc 63c6',
    '1188 5bda 3ffc 17e8 0a50 0ff0 66e6 fd3f',
    '03c0 0ff0 1ff8 7ffe 1008 17e8 1ff8 799e',
)
# Large creatures are mirrored about the center. Each three-digit hex
# number paints the left twelve pixels of one row. Leave the middle of
# the last row of tiles transparent, as for the original dragon.
GIANTS = (
    # Floating eye, tendrils
    '102 084 0c8 079 0ff 1ff 3ff 7f0 7c3 f8f f9f f9f f8f 7c3 7f0 3ff 1f0 0f0 1b0 330 630 060 0c0 100',
    # Stone golem
    '000 00f 01f 01b 01f 01c 3ff 7ef fef fef 76f 7ff 7ef fef fef 64f 070 0f0 0f0 0d0 0f0 1f0 3f0 3f0',
    # Winged lion
    '803 c06 f0f f9f 7ff 7f7 3f9 1ff 1fc 3ff 7ef cef 8ff 0ff 1ff 3e7 660 460 060 0c0 0c0 1c0 3c0 000',
    # Three headed serpent
    '000 087 1cf 3ee 2af 3e7 1c7 087 08f 0cf 06f 03f 01f 03f 07f 0fd 1e0 3c0 780 700 7e0 3f0 0f0 000',
    # Twin hammers and a horned body
    '0c0 0e0 077 03f 79f ffd fff fff 38c 19f 19f 1ff 0df 0ff 07f 07f 070 0f0 0f0 0d0 1f0 3f0 7f0 000',
    # Flame wings
    '001 803 40b 61f b1d dcf 7ef 3ff 9ff cff 67f 37f 1bf 0df 02f 01f 060 0e0 1c0 180 300 200 400 000',
    # Crown and raised staff
    '011 81b 43f 63f fdf 6f3 4f3 47f 42d 47f 4ff 7df 79f 63f 47f 47f 4f0 4f0 5f0 5b0 730 660 440 400',
)
ROCK = (
    STONE, *[bytes.fromhex(v) for v in (
    'fe82827f2828fe00','187edbffdb7e1800','e79d7ebddbbd6600',
    'ff81183c3c1881ff','aa55ff44bb77aa00','183c7eff7e3c1800',
    'ff993c66663c99ff')]
)
STONE_INK = (12,15,8,9,14,12,7,11)


def giant(half):
    rows=[]
    for code in half.split():
        left=f'{int(code,16):012b}'
        rows.append(int(left+left[::-1],2).to_bytes(3,'big'))
    assert len(rows)==24
    return [bytes(row[x] for row in rows[y:y+8])
            for y in (0,8,16) for x in range(3) if (y,x)!=(16,1)]


def art_page(n):
    if n==0:
        tiles=[bytes(g) for g in artwork()[0][6:17]]
        attacks=list(map(bytes,ATTACKS))
    else:
        head=bytes.fromhex(HEADS[n-1])
        tiles=[bytes.fromhex(SMALL[n-1]),head[::2],head[1::2],*giant(GIANTS[n-1])]
        attacks=list(map(bytes,ATTACKS))
        # Keep the species silhouette. Spread the wings, bring the helmet
        # forward or draw a bright projectile between the shoulders.
        attacks[0]=bytes(v|mask for v,mask in zip(tiles[0],(0,129,66,60,255,66,129,0)))
        for side in (0,1):
            attacks[1+side]=bytes(1)+tiles[1+side][:-1]
            attacks[5+side]=tiles[1+side][:6]+bytes((0xff,0x7e))
        attacks[9]=tiles[4][:5]+bytes((0xff,0x81,0xff))
        attacks[12]=tiles[4][:5]+bytes((0x18,0x3c,0x7e))
    if n==6:
        # Side-on wings, striped abdomen and a trailing stinger.
        attacks[0]=bytes.fromhex('c3663cff5edc3000')
    names=b''.join(bytes(ord(c)-96 if c!=' ' else 32 for c in name.ljust(8))
                   for name,_,_ in FAMILIES[n])
    data=(b''.join(tiles+attacks)+names+ROCK[n]+bytes(f[1] for f in FAMILIES[n])
          +bytes(f[2] for f in FAMILIES[n])+bytes((STONE_INK[n],0)))
    assert len(data)==256
    return data


def roster(index):
    # Eight chapter permutations. Every group of eight floors uses all
    # species of each size. The first two columns uniquely identify a floor.
    chapter,slot=divmod(index,8)
    return slot,(slot+chapter)%8,(slot+3*chapter)%8


def generate(out):
    trios=[roster(i) for i in range(16)]
    assert len(set(trios))==16
    patterns={tuple(FAMILIES[f][size][2] for size,f in enumerate(trio)) for trio in trios}
    assert len(patterns)==16
    (out/'depth-art.bin').write_bytes(b''.join(art_page(n) for n in range(8)))
