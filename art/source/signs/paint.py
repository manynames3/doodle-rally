"""Bake opaque race graphics with HarfBuzz hb-vector and librsvg rsvg-convert.
Run with python3 art/source/signs/paint.py. The game only loads the PNGs.
"""
from pathlib import Path
import subprocess
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]
FONT = ROOT / 'game/assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf'
DEST = ROOT / 'game/assets/signs'
INK, PAPER, RED, GOLD = '#122343', '#fff6d9', '#ff493a', '#ffbd24'


def paint(name, w, h, body):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" stroke-linejoin="round" stroke-linecap="round">{body}</svg>'
    subprocess.run(['rsvg-convert', '-o', DEST / (name + '.png')], input=svg.encode(), check=True)


def path(d, fill, stroke='none', sw=0):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'


def rect(x, y, w, h, c, r=0):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c}"/>'


def circle(x, y, r, c):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>'


def at(x, y, scale, art, angle=0):
    return f'<g transform="translate({x} {y}) rotate({angle}) scale({scale})">{art}</g>'


def lettering(title, x, y, w, h, color, keyline=INK, edge=PAPER):
    # Convert the game's actual type into paths so the baked print is portable.
    glyphs = ET.fromstring(subprocess.check_output(['hb-vector', FONT, title, '--font-size=100', '--margin=0']))
    width = float(glyphs.get('width'))
    d = ' '.join(p.get('d') for p in glyphs.iter('{http://www.w3.org/2000/svg}path'))
    outlines = path(d, edge, edge, 18) + path(d, keyline, keyline, 11) if edge else ''
    return f'<g transform="translate({x-w/2} {y+h/2}) scale({w/width} {-h/70})">{outlines}{path(d,color)}</g>'


def spark(x, y, s, c=PAPER):
    return at(x, y, s, path('M0 -24 Q3 -3 19 0 Q3 3 0 24 Q-3 3 -19 0 Q-3 -3 0 -24', c))


def checks(x, y, size, cols, rows, c):
    return at(x, y, size, ''.join(rect(i,j,1,1,c) for i in range(cols) for j in range(rows) if (i+j)%2==0))


def paw(c):
    return (path('M-39 25 C-35 12 -18 -12 0 -12 S35 12 39 25 C46 52 17 42 0 40 S-47 53 -39 25', c)
            + ''.join(f'<ellipse cx="{x}" cy="{y}" rx="12" ry="16" fill="{c}" transform="rotate({a} {x} {y})"/>'
                      for x,y,a in [(-43,-11,-27),(-16,-34,-10),(16,-34,10),(43,-11,27)]))


def zizi():
    # Two soft ears, lemon eyes, white bib and a single wink at the driver.
    head = ('M-161 -18 Q-180 -87 -159 -157 Q-151 -179 -126 -165 L-65 -122 '
            'Q-20 -136 11 -127 L-4 -145 Q32 -143 57 -119 L129 -167 Q154 -183 160 -154 '
            'Q179 -77 160 -18 C222 93 98 136 0 136 S-222 93 -161 -18Z')
    a = path(head, INK, PAPER, 21) + path(head, '#19223b', INK, 7)
    for side in (-1,1):
        a += f'<g transform="scale({side} 1)">'
        a += path('M90 -105 L142 -145 Q153 -107 143 -55Z', '#ff8a87')
        a += path('M90 -105 L142 -145 L124 -114 L135 -110 L119 -96 L127 -89Z', '#ffbf9a')
        a += path('M94 41 Q141 19 196 19 M103 58 L190 72', 'none', PAPER, 7)
        a += path('M52 49 l-5 10 m21 -12 l-5 10', 'none', '#fc9085', 6)
        a += '</g>'
    a += path('M-117 -63 Q-67 -139 26 -103 Q-58 -116 -117 -63', '#494c65')
    a += path('M-120 85 Q-93 93 -57 60 Q-14 20 0 -4 Q15 30 57 60 Q87 93 120 85 Q32 170 -120 85', PAPER)
    a += circle(-71,-11,47,'#090f26') + circle(-71,-11,40,'#ffda4e') + circle(-68,-17,33,'#080e23')
    a += circle(-82,-31,12,'white') + circle(-54,-8,5,'white')
    a += path('M39 -1 Q64 -36 106 -28 Q77 -22 52 0 L93 1', 'none', PAPER, 12)
    a += path('M-24 53 Q0 42 24 53 C22 109 -22 109 -24 53', RED, INK, 7)
    a += path('M-39 46 Q-19 65 0 42 Q18 65 39 46 M0 43 V30', 'none', INK, 7)
    return a + path('M-13 27 Q-17 20 0 20 T13 27 L0 38Z', '#ef7264', INK, 4)


def club():
    a = rect(0,0,1024,552,'#008da6')
    for i in range(16):
        a += at(512,258,1,path('M0 0 L-77 -650 H77Z','#14b7bd'),22.5*i)
    a += circle(512,264,235,INK) + circle(512,264,223,PAPER) + circle(512,264,211,GOLD)
    for y,w in [(206,1024),(254,960),(302,910)]:
        a += rect(512-w/2,y,w,27,'#f08527',12)
    a += checks(-12,206,41,26,3,INK)
    a += at(512,224,1,zizi(),-6)
    for x,y,s in [(174,127,1.5),(229,80,.72),(841,136,1.8),(878,72,.64),(70,438,1),(951,424,1.1)]:
        a += spark(x,y,s)
    a += path('M154 483 L896 433 L880 472 L219 519Z',RED,INK,9)
    a += at(512,412,1,lettering('DOODLE',-151,0,445,105,PAPER) + lettering('CLUB',226,0,286,105,GOLD),-4)
    for x in [292,732]:
        a += at(x,338,.82,path('M-46 0 C-41 -65 41 -65 46 0 Q44 30 0 29 T-46 0',PAPER,INK,7)
                + path('M-18 22 L-16 1 M14 23 L16 1','none','#c78b6d',5),-4)
    paint('club',1024,552,a)


def checkpoint():
    for name,base,rim,accent in [('write','#ffe9aa','#006772',RED),('drift',INK,'#017c8a',GOLD)]:
        a = rect(0,0,1024,256,rim) + rect(7,7,1010,242,PAPER,16) + rect(15,15,994,226,base,12)
        a += path('M845 240 L923 16 H1008 V240Z',accent)
        a += path('M867 240 L942 16 H1008 V240Z',rim)
        a += checks(934,16,37,2,6,PAPER)
        a += circle(129,128,102,PAPER)+circle(129,128,94,INK)+circle(129,128,86,accent)
        if name=='write':
            pencil = path('M-17 -64 H17 V41 L0 81 L-17 41Z',GOLD,INK,8)
            pencil += rect(-14,-64,28,19,'#ffb9a7')+rect(-17,-48,34,12,PAPER)
            pencil += path('M-15 41 H15 L0 75Z',PAPER)+path('M-8 58 H8 L0 78Z',INK)
            pencil += rect(-11,-32,6,69,'#fff373')
            a += at(129,128,1,pencil,39)+spark(81,98,.76)+spark(175,156,.58)
        else:
            a += at(129,128,1.18,paw(INK),-15)
        paint(name,1024,256,a)


def arch():
    a = rect(0,0,1280,200,INK)
    a += rect(0,5,1280,190,GOLD,16) + rect(7,12,1266,176,INK,10)
    for side in [-1,1]:
        a += f'<g transform="translate(640 100) scale({side} 1)">'
        for i,c in enumerate([RED,GOLD,PAPER]):
            x = 435 + i*39
            a += path(f'M{x} -88 h29 l-66 176 h-29Z',c)
        a += '</g>'
        a += at(640+side*553,100,.96,paw(PAPER),side*15)
    a += lettering('DOODLE',465,95,390,107,PAPER,edge=None)
    a += lettering('RALLY',849,95,320,107,GOLD,edge=None)
    a += path('M254 177 L1013 155 L1002 177Z', RED)
    paint('rally',1280,200,a)
    a = rect(0,0,1024,128,INK) + rect(5,5,1014,118,RED,15)
    a += lettering('SMALL CATS. BIG ADVENTURES.',512,64,822,71,PAPER,edge=None)
    paint('motto',1024,128,a + spark(55,64,1.2)+spark(969,64,1.2))


def boards():
    # Leave the centre clear for live type. These motifs survive mip reduction.
    for name,bg,accent in [('desk','#ffedbe',RED),('trail','#174944','#f69b39'),
                           ('neon','#151439','#27f5ff'),('coast','#00477a','#2cd7ca')]:
        a = rect(0,0,512,320,INK)+rect(6,6,500,308,PAPER,17)+rect(11,11,490,298,bg,14)
        a += '<clipPath id="inside"><rect x="11" y="11" width="490" height="298" rx="14"/></clipPath><g clip-path="url(#inside)">'
        if name=='desk':
            for y in range(44,307,33):
                a += rect(12,y,488,2,'#c9d8cb')
            a += rect(42,12,3,296,'#ff9385')
            a += path('M425 309 L501 241 V309Z',accent)+path('M420 302 V236 H495Z',GOLD)
            a += at(65,14,1,rect(-53,-10,106,31,'#f69469'),-12)
        if name=='trail':
            a += circle(367,258,42,accent)
            for x,y in [(12,309),(200,321),(124,309),(285,302)]:
                a += at(x,y,1,path('M0 0 L116 -71 L212 0Z','#397160')+path('M78 -48 L116 -71 L151 -45 L119 -53 L111 -45 L102 -54Z',PAPER))
            for x in [53,92,443,470]:
                a += at(x,303,1 if x%2 else .65,path('M0 -87 L24 -41 H14 L34 0 H-34 L-14 -41 H-24Z',INK))
        if name=='neon':
            for i in range(-5,6):
                a += path(f'M{256+i*49} 245 l{i*26} 60','none','#a92ffe',4)
            for y in [244,259,279,303]:
                a += rect(12,y,488,3,'#ce44fd')
            a += path('M14 102 V14 H178 l-30 22 H36Z',accent)+path('M498 102 V14 H322 l30 22 H476Z','#ff5fa8')
        if name=='coast':
            a += circle(364,255,38,'#ff964e')
            for y,c in [(247,accent),(269,'#047299'),(293,'#1bb1c0')]:
                a += path(f'M12 {y} '+('q30 -22 61 0 t61 0 '*4)+'V309 H12Z',c)
        paint(name,512,320,a+'</g>')
    a = rect(0,0,768,160,'#091831') + rect(4,4,760,152,'#30f7ff',26)+rect(12,12,744,136,'#160f38',20)
    for x in [40,75,728,693]:
        a += at(x,80,'1 1' if x<384 else '-1 1',path('M0 -42 H27 L62 0 L27 42 H0 L35 0Z','#ff55ae'))
    paint('portal',768,160,a)


if __name__ == '__main__':
    DEST.mkdir(exist_ok=True)
    club()
    checkpoint()
    arch()
    boards()
