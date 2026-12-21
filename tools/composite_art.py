"""Small hand-drawn monochrome pictures, split into C64 character tiles."""
from pathlib import Path


def picture(rows):
    width=len(rows[0])
    assert all(len(row)==width for row in rows) and width==len(rows)
    return tuple(tuple(sum((ch!='.') << (7-bit) for bit,ch in enumerate(row[x:x+8]))
                       for row in rows[y:y+8])
                 for y in range(0,width,8) for x in range(0,width,8))


KNIGHT=picture((
    '.....######.....','....########....','....##.##.##....','....########....',
    '.....######.....','...##########...','..###.####.###..','..##..####..##..',
    '.####.####..##..','.####.####..##..','..##..####..##..','......####......',
    '.....##..##.....','.....##..##.....','....###..###....','....###..###....'))
GOBLIN=picture(('#......#','.##..##.','.######.','##.##.##','########','..####..','.##..##.','##....##'))
SKULL=picture((
    '....########....','...##########...','...##..##..##...','...##..##..##...',
    '...##########...','....##.##.##....','..############..','..##..####..##..',
    '.####.####..##..','.####.####..##..','..##..####..##..','......####......',
    '.....##..##.....','.....##..##.....','....###..###....','....###..###....'))
DRAGON=picture((
    '#........##..##........#','.##......######......##.','..##....##.##.##....##..',
    '..###...########...###..','...###...######...###...','...####...####...####...',
    '....#####.####.#####....','....################....','...##################...',
    '..#####.########.#####..','.#####..########..#####.','#####...########...#####',
    '###.....########.....###','##......########......##','#.......########.......#',
    '.........######.........','........########........','.......##########.......',
    '......###......###......','.....###........###.....','....###..........###....',
    '...###............###...','..####............####..','..####............####..'))
# The space between the dragon's hind legs is a blank component tile.
DRAGON=DRAGON[:7]+((0,)*8,)+DRAGON[8:]
GOLD=picture(('........','...##...','..####..','.######.','.######.','..####..','...##...','........'))
POTION=picture(('...##...','..####..','...##...','..####..','.######.','.##..##.','.######.','..####..'))
SWORD=picture((
    '..............##','.............###','............###.','...........###..',
    '..........###...','.........###....','........###.....','........##......',
    '......##........','.....###........','....###.........','.#.###..........',
    '..###...........','..####..........','.##..##.........','##....#.........'))
SHIELD=picture((
    '..############..','.##############.','.##..........##.','.##....##....##.',
    '.##....##....##.','.##....##....##.','.##############.','.##############.',
    '..##...##...##..','..##...##...##..','...##..##..##...','...##..##..##...',
    '....##.##.##....','.....######.....','......####......','.......##.......'))


def artwork():
    # Build legal vertical adjacencies from layer geometry, not from one
    # scripted run's observed movements. Two nonoverlapping actor rectangles
    # can touch, and an actor can cover ground-item cells. Item-on-item
    # stacking is intentionally outside this initial atlas's geometry.
    assert len(set(KNIGHT))==4 and len(set(SHIELD))==4
    assert len(set(DRAGON))>=7
    glyphs=[(0,)*8,(255,129,129,129,255,24,24,24)]
    maps=[]
    for tiles in (KNIGHT,GOBLIN,SKULL,DRAGON,GOLD,SHIELD,POTION,SWORD):
        ids=[]
        for tile in tiles:
            if tile not in glyphs:
                glyphs.append(tile)
            ids.append(glyphs.index(tile))
        n=int(len(ids)**.5)
        maps.append(tuple(tuple(ids[y*n:(y+1)*n]) for y in range(n)))
    return glyphs,maps


def definition():
    glyphs,maps=artwork()
    def top(shapes): return {a for shape in shapes for a in shape[0]}
    def bottom(shapes): return {a for shape in shapes for a in shape[-1]}
    def ids(shapes): return {a for shape in shapes for row in shape for a in row}
    def internal(shapes):
        return {(shape[y][x],shape[y+1][x]) for shape in shapes
                for y in range(len(shape)-1) for x in range(len(shape))}
    actors=maps[:4];items=maps[4:];terrain={0,1};ground=terrain|ids(items)
    pairs={(a,b) for a in terrain for b in terrain}|internal(actors)|internal(items)
    pairs|={(a,b) for a in bottom(items) for b in top(items)}
    pairs|={(a,b) for a in bottom(items) for b in terrain}|{(a,b) for a in terrain for b in top(items)}
    pairs|={(a,b) for a in bottom(actors) for b in top(actors)}
    pairs|={(a,b) for a in bottom(actors) for b in ground}|{(a,b) for a in ground for b in top(actors)}
    initial=[(0,0),(0,1),(1,0),(1,1)]
    pairs=initial+sorted(pairs-set(initial))
    assert len(glyphs)<=32 and len(pairs)<=240, (len(glyphs),len(pairs))
    return glyphs,maps,pairs


def generate(out: Path,effects):
    glyphs,maps,pairs=definition()
    lookup=bytearray([255]*1024)
    for code,(a,b) in enumerate(pairs): lookup[a*32+b]=code
    (out/'composite-lookup.bin').write_bytes(lookup)
    (out/'composite-art.bin').write_bytes(bytes(v for g in glyphs for v in g))
    (out/'composite-upper.bin').write_bytes(bytes(a for a,b in pairs)+bytes(256-len(pairs)))
    (out/'composite-lower.bin').write_bytes(bytes(b for a,b in pairs)+bytes(256-len(pairs)))
    (out/'composite-shapes.bin').write_bytes(bytes(shape[y][x] if y<len(shape) and x<len(shape) else 0
                                               for shape in maps for y in range(3) for x in range(3)))
    (out/'composite-count.asm').write_text(f'COMPOSITE_PAIRS = {len(pairs)}\n')
    bank=bytearray(16384)
    low=bytearray(4096)
    font_bases=(0x4800,0x5000,0xd000,0xd800,0xe000,0xe800,0xf000,0xf800)
    for phase,base in enumerate(font_bases):
        # The VIC selects a resident pixel-phase font; it does not need the
        # CPU to shift hundreds of character bitmaps during every frame.
        for code,(a,b) in enumerate(pairs):
            pixels=bytes((glyphs[a]+glyphs[b])[phase:phase+8])
            if base<0xc000:
                low[base-0x4800+code*8:base-0x4800+code*8+8]=pixels
            else:
                off=base-0xc000+code*8
                bank[off:off+8]=pixels
    sprite_offsets=(0x1780,0x17c0,0x1f80,0x1fc0,0x2780,0x27c0,0x2f80,0x2fc0)
    for i,off in enumerate(sprite_offsets): bank[off:off+64]=effects[i*64:i*64+64]
    (out/'composite-bank.bin').write_bytes(bank)
    (out/'composite-high-fonts.bin').write_bytes(bank[4096:])
    (out/'composite-low-fonts.bin').write_bytes(low)
    def wall(x,y):
        return int(((x//2)&7)==0 and ((y//2)&7) not in (4,5) or ((y//2)&7)==0 and ((x//2)&7) not in (4,5))
    (out/'composite-cache.bin').write_bytes(bytes(lookup[wall(x,y)*32+wall(x,(y+1)&127)] for y in range(128) for x in range(128)))
    kernels=[]
    for i in range(16):
        if i in (0,8,15): kernels.append(f'* = ${ {0:0x3100,8:0xca00,15:0xc800}[i]:04x}')
        kernels.append(f'c_copy_{i}:')
        bank_index,page=divmod(i,8)
        for col in range(33):
            kernels+=['    lda (srcptr),y',f'    sta ${(0x4000 if bank_index==0 else 0xc000)+page*256+col:04x},x']
            if col<32:kernels+=['    iny']
        kernels+=['    rts']
    (out/'composite-copy.asm').write_text('\n'.join(kernels)+'\n')
    # Immutable HUD storage: a tiny LZ stream frees two 512-byte color caches.
    # Decode only during scenario reset, never in the timed video-frame loop.
    hud=(out/'hud.bin').read_bytes()
    packed=bytearray();literal=bytearray();pos=0
    def flush():
        if literal:
            packed.append(len(literal));packed.extend(literal);literal.clear()
    while pos<len(hud):
        match=-1;length=0
        for n in range(min(130,len(hud)-pos),3,-1):
            match=hud.rfind(hud[pos:pos+n],0,pos+n-1)
            if match>=0:
                length=n;break
        if length:
            flush();packed.append(128+length-3)
            packed.extend((pos-match).to_bytes(2,'little'));pos+=length
        else:
            literal.append(hud[pos]);pos+=1
            if len(literal)==127:flush()
    flush();packed.append(0)
    assert len(packed)<=512, len(packed)
    (out/'composite-hud-lz.bin').write_bytes(packed)


def color_templates(out,creatures,items):
    """Generate an IRQ program with one conditional branch per object and row.

    CLV keeps BVS inactive and BVC unconditional. Carry is clear only for
    aligned artwork, so BCC skips the upper fringe at phase zero. All the
    instructions here preserve both flags. Branch distances stay constant
    when a cached program moves to another page.
    """
    sizes=[1 if i%4 in (0,2) else 2 for i in reversed(range(items))]
    sizes += [2 if i==0 else 1+(i-1)%3 for i in reversed(range(creatures+1))]
    code=bytearray()
    entries=[]
    offsets=[]
    for size in sizes:
        entry=len(code)
        entries.append(entry)
        offsets.extend(entry+field for field in (0,3,7,11))
        code+=bytes((0x50,0))  # Hidden until the record has been compiled.
        code+=bytes((0xa9,0,0x85,0xd2,0xa9,0,0x85,0xd3,0xa9,12,0x25,0xd4,0x05,0xd5))
        for y in range(size+1):
            offsets.append(len(code))
            code+=bytes((0x50,4*size))
            for x in range(size):
                code+=bytes((0xa0,y*40+x,0x91,0xd2))
        distance=len(code)-entry-2
        assert distance<=127
        code[entry+1]=distance
    code.append(0x60)
    assert len(code)<=512
    (out/'composite-colors.bin').write_bytes(code+bytes(512-len(code)))
    # Keep the previous conservative IRQ allowance including dispatch and
    # badline slack. A taken skip always costs less than executing the row.
    bound=2*(len(sizes)*21+sum(n*(n+1) for n in sizes)*8+sum(n+1 for n in sizes)*3)+192
    lines=[f'COMPOSITE_COLOR_CYCLES = {bound}']
    for name,values in [('c_entry_lo',[v&255 for v in entries]),('c_entry_hi',[v>>8 for v in entries])]:
        lines.append(name+': !byte '+','.join(map(str,values)))
    (out/'composite-color-tables.asm').write_text('\n'.join(lines)+'\n')
    clone=['c_clone_fields:']
    tables=[]
    for page in sorted({v//256 for v in offsets}):
        values=[v&255 for v in offsets if v//256==page]
        name=f'c_clone_fields_{page}'
        if page:
            clone+=['    inc srcptr+1','    inc dstptr+1']
        clone+=[f'    ldx #{len(values)-1}',name+':',f'    ldy {name}_offsets,x',
                '    lda (srcptr),y','    sta (dstptr),y','    dex',f'    bpl {name}']
        tables.append(name+'_offsets: !byte '+','.join(map(str,values)))
    clone+=['    rts']+tables
    (out/'composite-clone.asm').write_text('\n'.join(clone)+'\n')
