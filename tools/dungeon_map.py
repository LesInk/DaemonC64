"""Export the actual dungeon fixture and the player's route as a zoomable diagram."""
from pathlib import Path
from xml.etree import ElementTree as ET

from composite_art import definition
from dungeon_level import ORDER, ROOMS, ROOM_ID, SIZES, WAYPOINTS, fixture, passages


def export(path):
    ground, shapes, positions, _ = fixture()
    glyphs, _, _ = definition()
    root = ET.Element('svg', xmlns='http://www.w3.org/2000/svg',
                      viewBox='0 0 1120 1200', width='1120', height='1200')
    ET.SubElement(root, 'title').text='Full dungeon / spawn positions and camera tour'
    ET.SubElement(root,'rect',width='1120',height='1200',fill='#10151e')
    def label(x,y,text,color,size):
        ET.SubElement(root,'text',x=str(x),y=str(y),fill=color,
                      style=f'font: bold {size}px monospace').text=text
    label(48,50,'DUNGEON   /   64 x 64', '#f4efe7',26)
    label(584,49,f'{len(ROOMS)} ROOMS   {len(passages())} PASSAGES   {len(SIZES)-1} MONSTERS','#a6bacf',19)
    world=ET.SubElement(root,'g',transform='translate(48 80)')
    ET.SubElement(world,'rect',width='1024',height='1024',fill='#354152')
    # Combine horizontal runs. All coordinates are native playfield pixels.
    runs=[]
    for y in range(128):
        x=0
        while x<128:
            if ground[y*128+x]==1:
                x+=1
                continue
            start=x
            while x<128 and ground[y*128+x]!=1:
                x+=1
            runs.append(f'M{start*8} {y*8}h{8*(x-start)}v8H{start*8}Z')
    ET.SubElement(world,'path',d=''.join(runs),fill='#111721')
    route=' '.join(f'{x*8},{y*8}' for x,y in WAYPOINTS+[WAYPOINTS[0]])
    ET.SubElement(world,'polyline',points=route,fill='none',stroke='#43c6d9',
                  style='stroke-width:2;stroke-dasharray:5 4')
    for i,(x,y) in enumerate(WAYPOINTS):
        number=ROOM_ID[i]+1
        room=ROOMS[number-1]
        node=ET.SubElement(world,'circle',cx=str(x*8),cy=str(y*8),r='3',fill='#43c6d9')
        ET.SubElement(node,'title').text=f'Room {number:03} / {room.width}x{room.height} / waypoint {i+1}'
    # The shapes below come from the same exact 8x8 components as the PRG.
    paths={}
    def tile(x,y,code,color):
        if code>=len(glyphs):
            return
        parts=paths.setdefault(color,[])
        for j,bits in enumerate(glyphs[code]):
            for i in range(8):
                if bits & (128>>i):
                    parts.append(f'M{x*8+i} {y*8+j}h1v1h-1Z')
    for p,code in enumerate(ground):
        if 17<=code<=24:
            tile(p%128,p//128,code,'#ffa55d')
    colors=('#ffffff','#f2dc70','#b6c9fa','#6dde8a')
    for i,((x,y),n) in enumerate(zip(positions,SIZES)):
        kind=n if i else 0
        for j,code in enumerate(shapes[kind]):
            tile(x+j%n,y+j//n,code,colors[kind])
    for color,parts in paths.items():
        ET.SubElement(world,'path',d=''.join(parts),fill=color)
    label(48,1154,'KNIGHT',colors[0],17)
    label(158,1154,'TOUR','#43c6d9',17)
    label(250,1154,'TREASURE','#ffa55d',17)
    for n,name,x in ((1,'GOBLINS',423),(2,'SKELETONS',630),(3,'DRAGONS',882)):
        label(x,1154,f'{SIZES[1:].count(n)} {name}',colors[n],17)
    path.parent.mkdir(parents=True,exist_ok=True)
    ET.ElementTree(root).write(path,encoding='utf-8',xml_declaration=True)


def export_plan(path):
    """Draw the logical room grid, with a white tick for each real door."""
    root = ET.Element('svg', xmlns='http://www.w3.org/2000/svg',
                      viewBox='0 0 1040 1120', width='1040', height='1120')
    ET.SubElement(root, 'title').text = 'Dungeon room sizes and doors'
    ET.SubElement(root, 'rect', width='1040', height='1120', fill='#10151e')

    def label(x, y, text, color, size, align='middle'):
        ET.SubElement(root, 'text', x=str(x), y=str(y), fill=color,
                      style=f'font: bold {size}px monospace;text-anchor:{align}').text = text

    label(40, 55, 'DUNGEON   /   ROOM PLAN', '#f4efe7', 26, 'start')
    label(1000, 54, f'{len(ROOMS)} ROOMS   {len(WAYPOINTS)} CAMERA POSITIONS',
          '#a6bacf', 18, 'end')
    # Color by area so that rotated versions of a shape are easy to find.
    colors = {1:'#2c4056', 2:'#155560', 3:'#395689', 4:'#564983', 6:'#834354', 9:'#895324'}
    for number, (col, row, w, h) in enumerate(ROOMS, 1):
        x, y = 40+80*col, 90+80*row
        ET.SubElement(root, 'rect', x=str(x+3), y=str(y+3), rx='7',
                      width=str(80*w-6), height=str(80*h-6), fill=colors[w*h])
        label(x+40*w, y+40*h-7, f'#{number:03}', '#d3deed', 14)
        label(x+40*w, y+40*h+17, f'{w}\u00d7{h}', '#ffffff', 21)
    for a, b in passages():
        ax, ay = ORDER[a]
        bx, by = ORDER[b]
        x, y = 80+40*(ax+bx), 130+40*(ay+by)
        dx, dy = (7, 2) if ay == by else (2, 7)
        ET.SubElement(root, 'rect', x=str(x-dx), y=str(y-dy), width=str(2*dx),
                      height=str(2*dy), fill='#f4efe7')
    label(40, 1090, 'WIDTH x HEIGHT IN ORIGINAL ROOM UNITS', '#a6bacf', 17, 'start')
    label(1000, 1090, f'WHITE MARKS   /   {len(passages())} DOORS', '#f4efe7', 17, 'end')
    path.parent.mkdir(parents=True, exist_ok=True)
    ET.indent(root)
    ET.ElementTree(root).write(path, encoding='utf-8', xml_declaration=True)


if __name__=='__main__':
    output = Path(__file__).resolve().parents[1]/'build/stress'
    export(output/'dungeon.svg')
    export_plan(output/'room-plan.svg')
