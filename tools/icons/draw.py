"""The 24x24 character icons, drawn in code. Heads only: no necks, collars or
shoulders. Stilts is the one exception, Isaac asked for his boots on the stilts.

Every icon has to sit inside a circle (the fielding screen draws them on round
plates), so all the art, outline included, stays within RADIUS of the middle.
export.py refuses to write an icon that pokes out. The widest a row can be
filled (y: x0..x1, leaving room for the outline):
  1: 9..14   2: 6..17   3: 5..18   4: 4..19   5: 3..20   6-7: 2..21
  8-15: 1..22   and the same again upside down (16 like 7, 22 like 1).

Caps that take the team colours on the model are drawn chalk white, the same
as on the select screen headshots."""
from PIL import Image, ImageDraw
S = 24
RADIUS = 12.1   # from the middle of the icon to the middle of the outermost pixel
OUT = (24, 18, 28, 255)


def C(h):
    h = h.lstrip('#'); return (int(h[0:2],16), int(h[2:4],16), int(h[4:6],16), 255)


class Ic:
    def __init__(s):
        s.im = Image.new('RGBA', (S, S), (0,0,0,0)); s.d = ImageDraw.Draw(s.im)
    def r(s, x0, y0, x1, y1, c): s.d.rectangle([x0, y0, x1, y1], fill=C(c))
    def p(s, pts, c): s.d.polygon(pts, fill=C(c))
    def e(s, x0, y0, x1, y1, c): s.d.ellipse([x0, y0, x1, y1], fill=C(c))
    def px(s, x, y, c): s.im.putpixel((x, y), C(c))
    def pts(s, c, *xy):
        for k in range(0, len(xy), 2): s.px(xy[k], xy[k+1], c)
    def rows(s, y0, spans, light, dark, split=12):
        """One (x0, x1) span per row from y0 down: lit left of split, shaded right of it."""
        for k, (x0, x1) in enumerate(spans):
            for x in range(x0, x1 + 1):
                s.px(x, y0 + k, light if x < split else dark)
    def done(s):
        im = s.im; o = im.copy()
        for y in range(S):
            for x in range(S):
                if im.getpixel((x, y))[3] == 0:
                    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                        X, Y = x+dx, y+dy
                        if 0 <= X < S and 0 <= Y < S and im.getpixel((X, Y))[3] > 0:
                            o.putpixel((x, y), OUT); break
        return o


def outside(im):
    """Pixels that poke out of the circle."""
    m = (S - 1) / 2
    return [(x, y) for y in range(S) for x in range(S)
            if im.getpixel((x, y))[3] and (x - m) ** 2 + (y - m) ** 2 > RADIUS ** 2]


def stilts():
    """His feet up on the stilts: striped socks, boots, wooden poles."""
    i = Ic()
    for x0, toe in ((5, 4), (14, 19)):                                   # x0 = left edge of the leg
        i.r(x0,3,x0+4,3,'c8ccc0')                                        # pant cuff
        for k, c in enumerate(('3c5a86','f0ecdc','3c5a86','f0ecdc')):    # striped socks
            i.r(x0+1,4+k,x0+4,4+k,c)
        i.r(x0,8,x0+4,11,'6a3e28'); i.r(x0+3,8,x0+4,11,'4e2c1c'); i.r(x0,8,x0+2,8,'8a5a42')  # boot
        i.r(toe,10,toe,11,'6a3e28' if toe < 12 else '4e2c1c')            # toe
        i.r(min(x0,toe),12,max(x0+4,toe),13,'c08a4e'); i.r(x0+3,12,max(x0+4,toe),13,'a06c38')  # foot block
        i.r(x0+1,14,x0+4,20,'b07c44'); i.r(x0+3,14,x0+4,20,'8a5a30'); i.r(x0+1,14,x0+1,20,'cc965c')  # pole
        i.r(x0+1,16,x0+4,16,'5a3a24')                                    # strap
    return i.done()


def gremlin():
    """Round purple imp: horns, bat ears, huge amber eyes, tongue out."""
    i = Ic()
    i.p([(1,8),(6,9),(5,15),(3,13)], '8a5cc8'); i.pts('e0b4e4', 2,9, 3,10, 3,11)   # ears
    i.p([(22,8),(17,9),(18,15),(20,13)], '7448b0'); i.pts('cc9cd4', 21,9, 20,10, 20,11)
    i.p([(6,7),(7,2),(10,6)], 'ece0b0'); i.p([(17,7),(16,2),(13,6)], 'd0c290')   # horns
    i.rows(6, [(8,15),(6,17),(5,18),(4,19),(4,19),(4,19),(4,19),(4,19),(4,19),(4,19),
               (4,19),(4,19),(5,18),(6,17),(8,15)], '8c5ccc', '7a4cb8')
    i.r(7,7,10,7,'a47ce0'); i.r(6,8,8,8,'a47ce0')
    for x0 in (5, 13):
        i.r(x0+1,8,x0+4,13,'f6f2e8'); i.r(x0,9,x0+5,12,'f6f2e8')
        i.r(x0+1,9,x0+4,12,'e8a020'); i.r(x0+2,10,x0+3,11,'2a1a20'); i.px(x0+1,9,'ffffff')
    i.pts('e888b0', 4,14, 5,14); i.pts('d878a4', 18,14, 19,14)
    i.r(8,15,15,17,'c8b4ec'); i.r(8,15,15,15,'3a1a3a')                   # muzzle, mouth
    i.r(10,16,13,19,'e86a8a'); i.r(11,16,11,18,'c04a6a'); i.r(11,20,12,20,'e86a8a')
    return i.done()


def sonnet():
    """Blue hedgehog head on: tall ears, joined green eyes under a scowl, tan muzzle, smirk."""
    i = Ic()
    B, Bd, Bl = '2a62f0', '1c46c4', '5a8eff'
    i.p([(5,8),(5,3),(9,6)], B); i.p([(18,8),(18,3),(14,6)], Bd)         # ears
    i.pts('f0c49c', 6,5, 6,6, 7,6); i.pts('d8a880', 17,5, 17,6, 16,6)
    i.p([(4,12),(1,14),(4,16)], Bd); i.p([(4,15),(3,18),(7,18)], Bd)     # quills behind
    i.p([(19,12),(22,14),(19,16)], Bd); i.p([(19,15),(20,18),(16,18)], Bd)
    i.rows(4, [(9,14),(8,15),(6,17),(5,18),(4,19),(4,19),(3,20),(3,20),(3,20),(3,20),(3,20),(4,19),
               (4,19),(5,18),(6,17)], B, Bd, 14)
    i.r(9,5,12,5,Bl); i.r(8,6,10,6,Bl)
    i.r(6,8,17,13,'ffffff'); i.r(5,9,18,12,'ffffff')                     # eyes
    i.pts(Bd, 10,8, 11,8, 12,8, 13,8, 11,9, 12,9, 9,7, 14,7)             # scowl
    i.r(11,10,12,10,'dfe6f4')
    for x in (8, 13):
        i.r(x,9,x+2,13,'28b048'); i.r(x+1,10,x+1,12,'0c2414'); i.px(x,9,'a8f0b8')   # green eyes
    i.rows(14, [(6,17),(5,18),(5,18),(6,17),(7,16),(9,14)], 'f4cca4', 'e4b48c')     # muzzle
    i.r(10,13,13,14,'141418'); i.px(11,13,'6a6a76')                      # nose
    i.pts('6a2a20', 11,17, 12,17, 13,17, 14,16)
    return i.done()


def triple_t():
    """The log: bulging eyes, eye black, one brow up, smirk."""
    i = Ic()
    i.rows(2, [(7,16)] + [(6,17)] * 18 + [(7,16)], '7a4422', '6a3a1c')
    i.r(16,3,17,20,'54290f'); i.r(6,3,7,20,'8f5630')
    i.r(8,2,15,2,'b07440'); i.r(7,3,16,3,'9a6034')
    for x, y in ((9,18),(12,20),(15,19),(8,5),(13,4),(10,20)): i.px(x, y, '4a2810')
    i.r(7,7,10,7,'140a04'); i.r(13,6,14,6,'140a04'); i.r(14,5,16,5,'140a04')
    for x0 in (6, 12):
        i.r(x0+1,8,x0+4,12,'f8f8f4'); i.r(x0,9,x0+5,11,'f8f8f4')
        i.r(x0+2,9,x0+3,11,'101010'); i.px(x0+2,9,'f8f8f4')
    i.r(7,14,10,14,'1a0e08'); i.r(13,14,16,14,'1a0e08')
    i.pts('1a0e08', 9,17, 10,17, 11,17, 12,17, 13,17, 14,16, 15,16)
    return i.done()


def entity():
    """Long bone-white skull of a face: black sockets, red eyes, thin wide smile."""
    i = Ic()
    i.rows(1, [(9,14),(7,16),(6,17),(5,18),(5,18),(5,18),(5,18),(5,18),(5,18),(5,18),(5,18),(6,17),
               (6,17),(6,17),(6,17),(6,17),(7,16),(7,16),(8,15),(8,15),(9,14)], 'eceade', 'd2d0c2')
    i.r(8,3,10,4,'f8f7ee')
    i.pts('b4b2a2', 6,13, 6,14, 6,15, 7,16, 17,13, 17,14, 17,15, 16,16)   # sunken cheeks
    for x0 in (6, 13):
        i.r(x0,9,x0+4,12,'141014'); i.r(x0+1,10,x0+2,11,'ff3028'); i.px(x0+1,10,'ffb0a0')
    i.r(8,17,15,17,'141014'); i.px(7,16,'141014'); i.px(16,16,'141014')
    i.r(9,20,14,20,'bcbaaa')
    return i.done()


def butterfingers():
    """Purple page boy cap, ginger hair, big nose, huge curled mustache."""
    i = Ic()
    i.r(4,8,5,12,'d8662a'); i.r(18,8,19,12,'a8481a')                     # hair
    i.r(3,10,3,12,'d49a7a'); i.r(20,10,20,12,'c08466')                   # ears
    i.rows(8, [(6,17)] * 11 + [(7,16),(8,15),(9,14)], 'eab08c', 'd49a7a')  # face
    i.r(7,9,10,12,'f8f4ea'); i.r(13,9,16,12,'f8f4ea')                    # eyes
    i.r(9,10,10,12,'1a1010'); i.r(13,10,14,12,'1a1010')
    i.r(7,8,10,8,'b04c18'); i.r(13,8,16,8,'a8481a')                      # brows
    i.r(10,12,13,14,'f6c0a2'); i.r(12,12,13,14,'e0a284')                 # big nose
    i.rows(14, [(6,9),(4,11),(3,11),(2,8)], 'e06a24', 'e06a24')          # mustache, ends curled up
    i.rows(14, [(14,17),(12,19),(12,20),(15,21)], 'c4581a', 'c4581a')
    i.pts('e06a24', 1,13, 1,14, 2,14, 1,15, 2,15, 2,16, 3,15); i.pts('c4581a', 22,13, 22,14, 21,14, 22,15, 21,15, 21,16, 20,15)
    i.pts('a8481a', 5,17, 6,17, 7,17, 8,16, 15,16, 16,17, 17,17, 18,17)
    i.r(11,18,12,19,'3a1410')                                            # open mouth
    i.rows(2, [(7,16),(5,18),(4,19),(4,19),(5,18)], '7a40c8', '6430b0')  # cap
    i.r(7,3,10,3,'9a66e4'); i.r(6,4,7,4,'9a66e4')
    i.r(11,1,12,1,'5426a0'); i.r(5,7,18,7,'48208c')
    return i.done()


def tratchuar():
    """Old wizard: floppy blue hat with a gold band and star, white brows, big beard."""
    i = Ic()
    i.r(5,11,6,14,'e0e0d8'); i.r(17,11,18,14,'c8c8c0')                   # hair
    i.rows(11, [(7,16)] * 5, 'eab08c', 'd49a7a')                         # face
    i.r(7,11,10,11,'f8f8f2'); i.r(13,11,16,11,'e6e6de')                  # bushy brows
    i.r(8,12,9,12,'3a5ec0'); i.r(14,12,15,12,'3a5ec0')                   # eyes
    i.r(7,13,8,14,'e88a74'); i.r(15,13,16,14,'d07864')                   # rosy cheeks
    i.r(11,12,12,14,'e09474'); i.px(12,14,'c87858')                      # nose
    i.rows(15, [(4,19),(5,18),(6,17),(6,17),(7,16),(8,15),(9,14),(10,13)], 'f4f4ee', 'd8d8d0')  # beard
    i.pts('d8d8d0', 3,14); i.pts('f4f4ee', 3,14, 4,14); i.pts('d8d8d0', 19,14, 20,14)      # mustache tips
    i.pts('8a4a40', 11,15, 12,15)
    i.pts('bcbcb4', 9,18, 13,17, 11,20, 14,19)
    i.rows(1, [(11,14),(10,16),(9,14),(8,14),(8,15),(7,16)], '4a5cd0', '3444ac')           # hat
    i.pts('3444ac', 17,3, 16,3)
    i.pts('f2c030', 10,4, 9,5, 10,5, 11,5, 10,6)
    i.r(6,7,17,8,'e0a828'); i.r(12,7,17,8,'c08c1c')
    i.r(3,9,20,9,'3444ac'); i.r(1,10,22,10,'2c3c9c')
    return i.done()


def cap(i, light, dark, brim, shine=None):
    """A ballcap from the front, crown rows 2 to 7 and the brim under it."""
    i.rows(2, [(7,16),(5,18),(4,19),(4,19),(4,19),(4,19)], light, dark)
    if shine: i.r(7,3,9,3,shine); i.r(5,4,6,4,shine)
    i.r(3,8,20,8,brim); i.r(4,9,19,9,brim)


def seamus():
    """Freckled grinning ginger in a blue LA cap."""
    i = Ic()
    i.r(2,11,3,14,'e0a07c'); i.r(20,11,21,14,'c8886a')                   # ears
    i.rows(9, [(4,19)] * 8 + [(5,18),(5,18),(6,17),(7,16),(8,15)], 'f0bc98', 'dca684')
    i.r(4,9,4,13,'d8662a'); i.r(19,9,19,13,'a8481a')                     # ginger sideburns
    i.r(6,11,9,11,'c8581c'); i.r(14,11,17,11,'b04c18')                   # ginger brows
    i.r(6,12,9,13,'f4f0e6'); i.r(14,12,17,13,'f4f0e6')                   # green eyes
    i.r(7,12,8,13,'2a9a4a'); i.r(15,12,16,13,'2a9a4a')
    i.r(5,15,7,16,'ec9a88'); i.r(16,15,18,16,'d8887a')                   # rosy, freckled cheeks
    i.pts('b8684a', 5,15, 7,15, 6,16, 8,16, 16,15, 18,15, 17,16, 15,16)
    i.r(11,13,12,15,'d48a68')                                            # nose
    i.r(9,18,14,18,'f8f8f0'); i.pts('5a2a20', 8,18, 15,18, 7,17, 16,17); i.r(9,19,14,19,'b05a48')  # grin
    cap(i, '2a60c8', '204eac', '1a3e8c')
    W = 'f4f4ee'
    i.r(7,3,7,7,W); i.r(8,7,10,7,W)                                      # L
    i.r(12,4,12,7,W); i.r(15,4,15,7,W); i.r(13,3,14,3,W); i.r(13,5,14,5,W)  # A
    return i.done()


def occasius():
    """Blackened great helm: setting sun over the visor slit, breathing holes, rivets."""
    i = Ic()
    i.rows(2, [(8,15),(6,17),(5,18)] + [(4,19)] * 14 + [(5,18),(6,17),(7,16)], '444658', '30323f')
    i.r(4,6,5,17,'565a70'); i.r(8,2,11,2,'5e6078'); i.r(6,4,8,4,'5e6078')  # sheen
    i.r(6,8,17,9,'5a3a5c'); i.r(7,6,16,7,'4a3458'); i.r(9,5,14,5,'3c2e4c')   # dusk around the sun
    i.r(8,8,15,9,'d8602a'); i.r(9,7,14,9,'e87828'); i.r(10,6,13,6,'d8602a'); i.r(10,8,13,9,'ffc040'); i.r(11,7,12,9,'ffc040'); i.r(11,9,12,9,'fff0b0')
    i.r(5,10,18,11,'0a0a10')                                             # visor slit
    i.r(5,12,18,12,'5c5e72')
    for y in (14, 16):                                                   # breathing holes
        for x in (6, 8, 10, 13, 15, 17):
            i.px(x, y, '0e0e16')
    for x, y in ((6,19),(17,19),(9,19),(14,19)):                         # rivets
        i.px(x, y, 'a0a2b4')
    return i.done()


def ghost():
    """Dead Ball Dooley: spectral blue, hollow glowing eyes, handlebar, striped pillbox tipped to one side."""
    i = Ic()
    i.r(3,11,4,14,'a8c8ec'); i.r(19,11,20,14,'8cb0dc')                   # jug ears
    i.rows(8, [(5,18)] * 10 + [(6,17),(7,16),(8,15),(9,14)], 'c4e2fa', 'a6c8ec')
    for x0 in (6, 13):
        i.r(x0,10,x0+4,12,'34508a'); i.r(x0+1,13,x0+3,13,'7c9ccc'); i.r(x0+1,10,x0+3,12,'46b4f0'); i.r(x0+2,10,x0+2,12,'ffffff'); i.px(x0+1,11,'ffffff'); i.px(x0+3,11,'ffffff')
    i.r(7,8,9,8,'1c2c58'); i.r(14,8,16,8,'1c2c58')                        # arched brows
    i.r(11,12,12,14,'90b4e0')                                            # nose
    i.r(6,16,17,16,'182c5c'); i.r(8,15,15,15,'182c5c'); i.r(5,15,5,16,'182c5c'); i.r(18,15,18,16,'182c5c')   # waxed handlebar
    i.px(4,14,'182c5c'); i.px(19,14,'182c5c'); i.px(4,15,'182c5c'); i.px(19,15,'182c5c')
    i.r(9,18,14,18,'f0ffff'); i.px(11,18,'182448')                       # grin, one tooth gone
    for k, y in enumerate(range(2, 7)):                                  # pillbox, hoops round it
        i.r(6 if y == 2 else 5, y, 17 if y == 2 else 18, y, 'd8eeff' if k % 2 else '34508a')
    i.r(5,7,18,7,'1c2c58')
    return i.done()


def barge():
    """Yellow face, big round eyes, and a blue beehive taller than the face."""
    i = Ic()
    i.rows(1, [(9,14),(7,16)] + [(6,17)] * 9, '4c64dc', '3a4cb8')        # beehive
    for y in range(3, 11, 2):                                            # curls
        for x in range(7 + (y // 2) % 2, 17, 2): i.px(x, y, '6c84f0' if x < 12 else '4c64dc')
    i.r(5,9,6,13,'4c64dc'); i.r(17,9,18,13,'3a4cb8')
    i.r(5,14,6,15,'f0bc10'); i.r(17,14,18,15,'d8a010')                   # ears
    i.rows(11, [(7,16)] * 8 + [(8,15),(8,15),(9,14)], 'ffd21e', 'f0bc10')
    i.r(7,11,10,14,'ffffff'); i.r(13,11,16,14,'ffffff'); i.r(6,12,11,13,'ffffff'); i.r(12,12,17,13,'ffffff')
    i.px(9,12,'101014'); i.px(9,13,'101014'); i.px(14,12,'101014'); i.px(14,13,'101014')
    i.pts('1a1a30', 7,10, 9,10, 14,10, 16,10)                            # lashes
    i.r(11,14,12,16,'e0a810')                                            # nose
    i.r(8,18,15,18,'b06a10'); i.px(7,17,'b06a10'); i.px(16,17,'b06a10')  # flat smile
    return i.done()


def pierrot():
    """White face in a snug black skullcap: sad arched brows, heavy lids, one black tear."""
    i = Ic()
    i.rows(2, [(8,15),(6,17),(5,18),(4,19),(4,19),(3,20)] + [(3,20)] * 8 + [(4,19),(4,19)], '3c3c48', '2c2c36')
    i.r(8,3,10,3,'5c5c6c'); i.r(6,4,7,4,'5c5c6c')                        # skullcap sheen
    i.rows(7, [(7,16),(6,17)] + [(5,18)] * 9 + [(6,17),(6,17),(7,16),(9,14)], 'f8f6f2', 'dedcde')
    i.pts('22222c', 6,11, 7,10, 8,9, 9,9, 10,10, 13,10, 14,9, 15,9, 16,10, 17,11)  # sad brows
    i.r(7,12,9,12,'b0aebc'); i.r(14,12,16,12,'a09eae')                   # heavy lids
    i.r(6,13,9,13,'22222c'); i.r(14,13,17,13,'22222c'); i.px(8,14,'22222c'); i.px(15,14,'22222c')
    i.r(11,13,12,15,'c4c2c8')                                            # nose
    i.px(16,15,'16161c'); i.r(15,16,16,17,'16161c')                      # the tear
    i.pts('f0c4c4', 6,16, 7,16)
    i.r(10,18,13,18,'8a1622'); i.px(9,19,'8a1622'); i.px(14,19,'8a1622')  # downturned mouth
    return i.done()


def grok():
    """Putty box head with a winking face on a mint LCD, chalk cap, antenna."""
    i = Ic()
    i.px(15,2,'ffd23c'); i.px(14,2,'ffd23c'); i.r(15,3,15,3,'54565e')     # antenna
    i.r(2,12,3,15,'44464e'); i.r(20,12,21,15,'34363e'); i.px(2,13,'ffd23c'); i.px(21,13,'ffd23c')  # ear bolts
    i.rows(8, [(4,19)] * 11 + [(5,18),(6,17)], 'ded2b4', 'c4b898')        # box head
    i.r(5,9,18,18,'30343a')                                              # bezel
    i.r(6,10,17,17,'7ce8c4'); i.r(6,10,17,10,'a4f8dc')                    # screen
    K = '12382e'
    i.r(6,10,8,10,K); i.pts(K, 6,11, 10,10, 11,10, 14,10, 15,10, 17,10, 17,11)   # fringe
    i.r(7,12,9,14,K); i.px(8,13,'e8fff6')                                 # open eye
    i.pts(K, 13,13, 14,12, 15,12, 16,13)                                 # wink
    i.r(10,16,13,16,K); i.px(9,15,K); i.px(14,15,K)                      # smile
    i.rows(4, [(6,17),(5,18),(4,19)], 'f0eee6', 'd4d2ca')                # cap
    i.r(3,7,20,8,'b4b2ac'); i.r(3,7,20,7,'f8f6f0')
    i.px(15,3,'54565e')
    return i.done()


def home_run():
    """Tall yellow dome with two hairs, bulging eyes, tan muzzle, mouth hanging open."""
    i = Ic()
    i.r(9,1,9,2,'5a4418'); i.r(13,1,13,2,'5a4418')                       # two wisps of hair
    i.r(4,12,4,14,'f0bc10'); i.r(19,12,19,14,'d09c08')                   # ears
    i.rows(3, [(8,15),(6,17),(6,17)] + [(5,18)] * 13 + [(6,17),(6,17),(7,16),(9,14)], 'ffd21e', 'eab40c')
    i.r(8,4,10,5,'ffe668')
    i.r(6,8,10,8,'3a2c10'); i.r(13,7,17,7,'3a2c10')                      # brows
    for x0 in (6, 12):
        i.r(x0+1,9,x0+4,13,'ffffff'); i.r(x0,10,x0+5,12,'ffffff')
    i.r(9,10,10,12,'2a1c14'); i.r(13,10,14,12,'2a1c14')
    i.rows(15, [(7,16),(6,17),(6,17),(6,17),(7,16),(7,16),(8,15)], 'd4a468', 'bc8c52')   # muzzle
    i.r(10,13,13,15,'ffdc48'); i.r(12,14,13,15,'d8a008')                 # nose
    i.r(8,17,15,19,'5a1e18'); i.r(9,17,14,17,'f8f6ee')                   # open mouth
    return i.done()


def wilbur():
    """Sallow goblin face: chalk cap, drooping pointed ears, yellow eyes, long nose, purple lips."""
    i = Ic()
    i.p([(4,11),(1,13),(1,15),(5,14)], 'd4c088'); i.p([(19,11),(22,13),(22,15),(18,14)], 'b0a068')  # ears
    i.pts('8a7848', 2,14, 3,13, 21,14, 20,13)
    i.r(3,10,4,10,'2a2622'); i.r(19,10,20,10,'2a2622')                   # black tufts
    i.rows(9, [(5,18)] * 9 + [(6,17),(7,16),(8,15),(9,14)], 'dcc88c', 'c0ac70')
    i.pts('3a3024', 6,10, 7,10, 8,11, 9,11, 14,11, 15,11, 16,10, 17,10)  # scowl
    for x0 in (6, 14):
        i.r(x0,12,x0+3,13,'ffc420'); i.r(x0+1,12,x0+2,13,'1c1410')       # yellow eyes
        i.r(x0,14,x0+3,14,'a88c5c')
    i.r(11,11,12,14,'b89c60'); i.r(10,15,13,16,'b89c60'); i.r(11,11,11,15,'ecd8a0')      # long nose
    i.r(7,18,16,18,'7a3c50'); i.r(8,19,15,19,'9a5668')                   # purple lips
    i.r(11,21,12,22,'2a2622')                                            # chin tuft
    cap(i, 'f0eee6', 'd4d2ca', '4c525c')
    return i.done()


def blobber():
    """See-through green slime with a round white smiley mask."""
    i = Ic()
    i.rows(2, [(9,14),(7,16),(6,17),(5,18),(4,19),(4,19),(3,20),(3,20),(2,21),(2,21),(2,21),(2,21),
               (2,21),(2,21),(2,21),(3,20),(3,20),(4,19)], '6cd868', '50b850')
    i.r(8,3,10,3,'b4f4a8'); i.r(6,5,7,6,'b4f4a8')                        # wet shine
    i.e(6,6,17,17,'ffffff'); i.r(16,9,17,14,'dcdce0'); i.r(14,16,15,16,'dcdce0')
    i.r(9,9,10,12,'141418'); i.r(13,9,14,12,'141418')
    i.pts('141418', 8,13, 9,14, 10,15, 11,15, 12,15, 13,15, 14,14, 15,13)
    i.r(3,14,4,15,'e8f0b0'); i.px(4,15,'c84040')                         # swallowed baseball
    i.pts('e8f0b0', 19,12, 19,13, 19,14, 18,16, 19,16)                    # and a bone
    i.r(6,19,8,19,'50b850')
    return i.done()


def goose():
    """Canada goose facing left: black head, white chinstrap, chalk cap."""
    i = Ic()
    K, Kd = '4a4a56', '363640'
    i.rows(9, [(6,18)] * 5 + [(7,18),(9,18),(10,18),(11,18),(11,18),(11,18),(11,17),(11,16)], K, Kd, 15)  # head, neck
    i.rows(11, [(3,6),(1,6),(1,6),(3,6)], '62626e', '62626e'); i.r(2,13,6,13,'26262e')      # bill
    i.r(12,12,15,15,'f4f2ec'); i.r(11,14,14,16,'f4f2ec'); i.px(15,15,'d8d6d0')              # chinstrap
    i.r(9,10,10,11,'f4f2ec'); i.px(9,11,'0e0e14'); i.px(10,11,'0e0e14')                    # beady eye
    i.pts('22222a', 8,9, 9,9, 10,10)                                     # furious brow
    i.rows(3, [(9,15),(7,17),(6,18),(6,19),(6,19)], 'f0eee6', 'd4d2ca', 14)                # cap
    i.r(2,8,19,8,'4c525c'); i.r(3,7,6,7,'f0eee6'); i.r(12,2,13,2,'4c525c')
    return i.done()


def sterling():
    """Butler: slick black hair, grey temples, one brow raised, heavy lids, thin mustache."""
    i = Ic()
    i.r(3,11,3,14,'e8b496'); i.r(20,11,20,14,'c89478')                   # ears
    i.rows(7, [(4,19)] * 10 + [(5,18),(5,18),(6,17),(7,16),(8,15)], 'f4ceb4', 'e0b498')
    i.rows(2, [(7,16),(5,18),(4,19),(4,19),(4,19),(4,19)], '3c3c46', '2c2c34')              # hair
    i.r(7,3,10,3,'62626e'); i.r(5,4,6,4,'62626e'); i.r(8,5,8,7,'1c1c24')
    i.r(4,8,4,11,'8c909a'); i.r(19,8,19,11,'787c86')                     # grey temples
    i.r(6,11,9,11,'3a3a42'); i.r(14,9,17,9,'3a3a42'); i.px(18,10,'3a3a42')     # one flat brow, one raised
    i.r(6,12,9,12,'d8a08c'); i.r(14,12,17,12,'cc9480')                   # heavy lids
    i.r(6,13,9,13,'f4f0e6'); i.r(14,13,17,13,'f4f0e6'); i.r(7,13,8,13,'3c5a80'); i.r(15,13,16,13,'3c5a80')
    i.r(11,12,12,15,'d09c80'); i.px(12,15,'b88468')                      # nose
    i.r(8,17,10,17,'3a3a42'); i.r(13,17,15,17,'3a3a42')                  # pencil mustache
    i.r(9,19,14,19,'a8604e')
    return i.done()


ICONS = {f.__name__: f for f in (
    barge, blobber, butterfingers, entity, ghost, goose, gremlin, grok, home_run,
    occasius, pierrot, seamus, sonnet, sterling, stilts, tratchuar, triple_t, wilbur)}
