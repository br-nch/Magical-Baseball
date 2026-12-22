from PIL import Image, ImageDraw
S = 24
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

def stilts():
    """His feet up on the stilts: striped socks, boots, wooden poles."""
    i = Ic()
    for x0 in (2, 15):
        i.r(x0+1,0,x0+5,1,'b8bcb0'); i.r(x0+4,0,x0+5,1,'a0a498')        # pant cuffs
        for k, c in enumerate(('3c5a86','e8e4d4','3c5a86','e8e4d4')):  # striped socks
            i.r(x0+1,2+k,x0+5,2+k,c)
        i.r(x0,6,x0+6,9,'4a2c1c'); i.r(x0+4,6,x0+6,9,'3a2014'); i.r(x0,6,x0+2,6,'6a4430')  # boot
        i.r(x0-1,10,x0+7,11,'b07c44'); i.r(x0+4,10,x0+7,11,'946232')    # foot block
        i.r(x0+1,12,x0+4,23,'b07c44'); i.r(x0+3,12,x0+4,23,'946232'); i.r(x0+1,12,x0+1,23,'c8925a')  # pole
        i.r(x0,15,x0+5,16,'5a3a24')                                    # strap
        for y in (19, 22): i.px(x0+2, y, '8a5a30')
    return i.done()

def gremlin():
    i = Ic()
    i.p([(0,6),(7,8),(6,13)], '8a5cc8'); i.p([(2,7),(6,8),(6,11)], 'c4a6ec')
    i.p([(23,6),(16,8),(17,13)], '7448b0'); i.p([(21,7),(17,8),(17,11)], 'b294e0')
    i.p([(7,6),(8,0),(10,5)], 'ece0b0'); i.p([(13,5),(15,0),(16,6)], 'ece0b0')
    i.e(3,4,20,22,'8c5ccc')
    i.p([(12,4),(20,10),(20,17),(15,22),(12,22)], '7a4cb8')
    i.e(5,5,10,9,'9c70d8')
    i.p([(7,20),(16,20),(14,22),(9,22)], 'c8b4ec')
    for x0 in (5, 13):
        i.e(x0,9,x0+5,14,'f6f2e8'); i.e(x0+1,10,x0+4,13,'e8a020')
        i.r(x0+2,11,x0+3,12,'2a1a20'); i.px(x0+2,11,'ffffff')
    i.px(4,15,'f08aa8'); i.px(19,15,'e07898')
    i.r(9,16,14,16,'3a1a3a')
    i.p([(10,17),(13,17),(13,21),(12,22),(10,21)], 'e86a8a'); i.r(11,18,11,20,'c04a6a')
    return i.done()

def sonnet():
    i = Ic()
    B, Bd, Bl = '2a5ce8', '1c44c0', '4a7cff'
    i.p([(10,6),(23,3),(17,9)], Bd); i.p([(11,11),(23,11),(17,14)], Bd); i.p([(11,16),(22,19),(16,19)], Bd)
    i.p([(12,4),(20,0),(16,7)], B)
    i.e(1,3,18,22, B); i.e(2,4,9,9, Bl)
    i.p([(2,5),(3,0),(7,4)], B); i.p([(4,4),(4,2),(6,4)], 'f0c49c')
    i.p([(11,4),(15,0),(16,6)], Bd)
    i.e(2,14,14,23,'f4cca4'); i.e(3,15,7,18,'ffe0c0')
    i.e(2,8,8,15,'ffffff'); i.e(7,8,13,15,'ffffff')
    i.r(3,7,12,7, Bd); i.pts(Bd, 7,8, 8,8)
    i.r(5,10,5,12,'28b048'); i.r(9,10,9,12,'28b048')
    i.r(5,11,5,12,'10301a'); i.r(9,11,9,12,'10301a')
    i.r(7,15,8,16,'141418')
    i.pts('6a2a20', 4,18,5,19,6,19,7,19,8,19,9,19,10,18,11,17)
    return i.done()

def triple_t():
    i = Ic()
    i.p([(5,2),(7,0),(16,0),(18,2),(18,23),(5,23)], '7a4422')
    i.p([(14,0),(16,0),(18,2),(18,23),(14,23)], '5e3218')
    i.r(5,2,6,23,'8a5028'); i.r(7,0,15,1,'9a6034'); i.r(8,0,13,0,'b07440')
    for x, y in ((8,20),(11,22),(16,21),(9,4),(17,5),(6,17)): i.px(x, y, '4a2810')
    i.r(6,6,10,6,'140a04'); i.r(7,5,9,5,'140a04')
    i.r(13,4,17,4,'140a04'); i.r(14,3,16,3,'140a04')
    for x0 in (5, 12):
        i.e(x0,7,x0+6,13,'f8f8f4'); i.r(x0+4,12,x0+5,12,'c8ccd4')
        i.r(x0+2,9,x0+3,10,'101010')
    i.r(6,14,9,14,'1a0e08'); i.r(13,14,16,14,'1a0e08')
    i.pts('1a0e08', 9,18,10,18,11,18,12,18,13,17,14,16)
    return i.done()

def entity():
    i = Ic()
    i.p([(6,2),(9,0),(15,0),(18,2),(19,12),(17,21),(7,21),(5,12)], 'eeece2')
    i.p([(12,0),(15,0),(18,2),(19,12),(17,21),(12,21)], 'd2d0c4')
    i.p([(5,12),(7,21),(9,21),(7,13)], 'c8c6b8')
    i.r(7,7,10,10,'141014'); i.r(14,7,17,10,'141014')
    i.r(8,8,9,9,'ff3028'); i.r(15,8,16,9,'ff3028'); i.px(8,8,'ffb0a0'); i.px(15,8,'ffb0a0')
    i.r(9,15,15,15,'141014'); i.px(8,14,'141014'); i.px(16,14,'141014')
    return i.done()

def butterfingers():
    """Purple page boy cap, ginger hair, big nose, huge curled mustache."""
    i = Ic()
    i.r(3,7,5,13,'c8581c'); i.r(18,7,20,13,'a8481a')                 # hair sides
    i.r(2,10,3,12,'d49a7a'); i.r(20,10,21,12,'c08466')              # ears
    i.p([(5,6),(12,6),(12,22),(8,22),(5,18)], 'eab08c')             # face
    i.p([(12,6),(18,6),(18,18),(15,22),(12,22)], 'd49a7a')
    i.r(7,9,10,11,'f8f4ea'); i.r(14,9,17,11,'f8f4ea')               # eyes
    i.r(8,10,9,11,'1a1010'); i.r(14,10,15,11,'1a1010')
    i.r(6,8,10,8,'b04c18'); i.r(14,8,17,8,'a8481a')                 # brows
    i.r(10,11,13,14,'f0b898'); i.r(12,12,13,14,'d89a7a')            # big nose
    # mustache: thick bar, droops, ends curl up
    i.r(6,14,11,16,'e06a24'); i.r(12,14,17,16,'c85a1c')
    i.r(3,15,5,17,'e06a24'); i.r(18,15,20,17,'c85a1c')
    i.r(1,13,2,16,'e06a24'); i.r(21,13,22,16,'c85a1c')
    i.px(1,12,'e06a24'); i.px(22,12,'c85a1c')
    i.r(10,14,13,14,'f0802c')
    i.pts('a8481a', 5,17,8,16,15,16,18,17)
    i.r(11,18,12,19,'3a1410')                                       # open mouth
    # puffy cap, button on top, short brim
    i.p([(2,6),(3,3),(7,1),(16,1),(20,3),(21,6),(19,7),(4,7)], '7a40c8')
    i.p([(12,1),(16,1),(20,3),(21,6),(19,7),(12,7)], '6430b0')
    i.r(5,2,8,3,'9058dc')
    i.r(11,0,12,0,'5a2aa0')
    i.r(4,7,19,8,'5426a0')
    return i.done()

def tratchuar():
    """Old wizard: tall blue hat with a gold band and star, white brows, big beard."""
    i = Ic()
    i.r(4,10,5,14,'e0e0d8'); i.r(18,10,19,14,'c8c8c0')             # hair sides
    i.p([(6,10),(12,10),(12,17),(6,15)], 'eab08c')                 # face
    i.p([(12,10),(17,10),(17,15),(12,17)], 'd49a7a')
    i.r(6,11,10,11,'f8f8f2'); i.r(13,11,17,11,'e6e6de')            # bushy brows
    i.r(7,12,7,12,'f4f0e6'); i.r(8,12,9,12,'3a5ec0')               # eyes
    i.r(14,12,15,12,'3a5ec0'); i.r(16,12,16,12,'f4f0e6')
    i.r(6,13,7,14,'e89a84'); i.r(16,13,17,14,'cc8670')             # rosy cheeks
    i.p([(11,12),(13,12),(13,15),(11,14)], 'e09474')               # pointy nose
    i.p([(3,16),(12,15),(21,16),(19,17),(5,17)], 'f2f2ec')         # mustache
    i.p([(5,17),(19,17),(16,21),(12,23),(8,21)], 'f2f2ec')         # beard
    i.p([(12,16),(21,16),(19,17),(16,21),(12,23)], 'd8d8d0')
    i.pts('c0c0b8', 12,16, 9,19, 14,20, 11,22)
    # hat: tall cone with the tip flopping right, gold band, gold star, brim
    i.p([(6,7),(9,2),(13,0),(18,0),(15,2),(17,7)], '3c50c8')
    i.p([(13,0),(18,0),(15,2),(17,7),(12,7)], '2e40a8')
    i.pts('f2c030', 10,3, 9,4,10,4,11,4, 10,5)
    i.r(5,6,18,8,'e0a828'); i.r(12,6,18,8,'c08c1c')
    i.p([(0,10),(4,8),(19,8),(23,10),(21,10),(2,10)], '2c3c9c'); i.r(1,9,22,9,'2c3c9c')
    return i.done()

def seamus():
    """Freckled grinning ginger in a blue LA cap."""
    i = Ic()
    i.r(1,10,3,15,'e0a07c'); i.r(20,10,22,15,'c8886a')             # ears
    i.r(3,9,4,14,'c8581c'); i.r(19,9,20,14,'a8481a')               # ginger sideburns
    i.p([(4,8),(12,8),(12,22),(7,22),(4,18)], 'f0bc98')            # face
    i.p([(12,8),(19,8),(19,18),(16,22),(12,22)], 'dca684')
    i.r(6,11,9,11,'c8581c'); i.r(14,11,17,11,'b04c18')             # ginger brows
    i.r(6,13,9,13,'f4f0e6'); i.r(14,13,17,13,'f4f0e6')             # eyes, a bit squinty
    i.r(7,13,8,13,'2a9a4a'); i.r(15,13,16,13,'2a9a4a')
    i.pts('d08a6a', 5,15, 7,16, 6,17, 9,16,  14,16, 16,15, 17,17, 18,16)  # freckles
    i.r(5,16,6,16,'ec9a88'); i.r(17,16,18,16,'d8887a')             # rosy cheeks
    i.p([(11,13),(10,16),(13,16)], 'd48a68')                       # nose
    i.r(9,18,14,18,'f8f8f0'); i.pts('5a2a20', 8,18, 15,18, 7,17, 16,17)  # grin
    i.r(9,19,14,19,'b05a48')
    # cap with side-by-side LA
    i.p([(3,9),(3,5),(6,2),(11,1),(16,2),(20,5),(20,9)], '2a60c8')
    i.p([(11,1),(16,2),(20,5),(20,9),(11,9)], '204eac')
    i.p([(1,9),(22,9),(20,11),(3,11)], '1a3e8c')
    W = 'f4f4ee'
    i.r(7,3,7,7,W); i.r(8,7,9,7,W)                                 # L
    i.r(12,4,12,7,W); i.r(15,4,15,7,W); i.r(13,3,14,3,W); i.r(13,5,14,5,W)  # A
    return i.done()

def occasius():
    """Blackened great helm: setting sun over the visor slit, breathing holes, rivets."""
    i = Ic()
    i.p([(3,4),(6,1),(17,1),(20,4),(20,21),(17,23),(6,23),(3,21)], '3a3c4a')   # helm
    i.p([(12,1),(17,1),(20,4),(20,21),(17,23),(12,23)], '2a2c38')
    i.r(4,4,6,20,'4a4c5c'); i.r(7,2,11,3,'4e4a62')                             # sheen
    i.r(6,3,9,3,'5a5272')
    i.r(12,1,12,23,'22232e')                                                   # centre ridge
    # setting sun glowing above the slit, with a faint horizon
    i.e(8,6,15,14,'f0a030'); i.e(9,8,14,14,'ffd060'); i.r(11,10,12,11,'fff0b0')
    i.r(5,11,18,11,'c8642a')
    i.r(4,12,19,13,'0e0e14')                                                   # visor slit
    i.r(4,12,19,12,'1a1a24')
    for y in (16, 18):                                                         # breathing holes
        for x in (6, 8, 15, 17):
            i.px(x, y, '101018')
    i.px(7,20,'101018'); i.px(16,20,'101018')
    for x, y in ((4,6),(19,6),(4,19),(19,19)):                                 # rivets
        i.px(x, y, '8a8c9c')
    return i.done()

def ghost():
    """Gaunt spectral-blue face: hollow glowing eyes, waxed handlebar, striped pillbox tipped back."""
    i = Ic()
    i.r(2,11,4,15,'a8c8ec'); i.r(19,11,21,15,'8cb0dc')                 # jug ears
    i.p([(5,8),(12,8),(12,23),(9,23),(5,17)], 'c4e2fa')                 # long gaunt face
    i.p([(12,8),(18,8),(18,17),(15,23),(12,23)], 'a6c8ec')
    i.r(6,15,8,18,'98bce4'); i.r(16,15,17,18,'86acd8')                  # hollow cheeks
    i.r(6,10,10,13,'3c5a96'); i.r(13,10,17,13,'34508a')                 # sunken sockets
    i.r(7,11,9,12,'101c3c'); i.r(14,11,16,12,'101c3c')
    i.px(8,11,'e8ffff'); i.px(15,11,'e8ffff'); i.px(8,12,'96e6ff'); i.px(15,12,'96e6ff')
    i.r(6,9,10,9,'1c2c58'); i.r(13,8,17,8,'1c2c58')                      # mismatched brows
    i.r(11,12,12,15,'90b4e0')                                           # nose
    # waxed handlebar mustache, curled up at the ends
    i.r(7,16,16,17,'182448'); i.r(5,15,6,16,'182448'); i.r(17,15,18,16,'182448')
    i.px(4,14,'182448'); i.px(19,14,'182448'); i.px(4,13,'182448'); i.px(19,13,'182448')
    i.r(8,19,15,19,'182448'); i.r(9,18,14,18,'f0ffff')                  # grin, one tooth gone
    i.px(11,18,'182448')
    # striped pillbox, tipped back and to one side, short brim
    i.p([(4,7),(4,2),(19,1),(20,6)], '2c4278')
    for x in (6, 10, 14, 18):
        i.r(x,2,x+1,6,'c8e6ff')
    i.p([(4,2),(19,1),(19,0),(4,1)], '22346a')
    i.p([(3,7),(20,6),(19,8),(4,9)], '1c2c58')                          # brim
    return i.done()

def grok():
    """Putty box head, dark face screen with two amber lamp eyes, a red cap and the antenna through it."""
    i = Ic()
    i.r(2,12,3,17,'4a4c54'); i.r(20,12,21,17,'3c3e46')                 # bolt ears
    i.r(4,8,12,22,'d6ccb2'); i.r(12,8,19,22,'bcb298')                   # box head
    i.r(5,11,18,20,'3a3c42')                                            # bezel
    i.r(6,12,17,19,'1e2a26')                                            # screen
    for y in (13, 15, 17): i.r(6,y,17,y,'26342f')                       # scanlines
    for x0 in (7, 13):
        i.r(x0,13,x0+3,16,'ffa828'); i.r(x0+1,14,x0+2,15,'fff0c8')      # lamp eyes
    for x in (8, 10, 12, 14): i.px(x,18,'f08c28')                       # LED mouth
    i.r(4,4,19,8,'c43a2a'); i.r(12,4,19,8,'a82e22')                      # cap crown
    i.r(6,3,17,3,'c43a2a')
    i.p([(2,8),(16,8),(15,10),(3,10)], '8c2418')                         # brim
    i.r(15,0,15,3,'4a4c54'); i.px(15,0,'ffb030'); i.px(16,0,'ffb030')     # antenna

def pierrot():
    """White greasepaint, sad arched brows, one black tear, skullcap under a ballcap, ruff."""
    i = Ic()
    i.r(2,9,4,17,'1c1c22'); i.r(19,9,21,17,'141418')                   # skullcap down over the ears
    i.p([(4,8),(12,8),(12,21),(8,21),(4,17)], 'f6f4f0')                 # white face
    i.p([(12,8),(19,8),(19,17),(16,21),(12,21)], 'dedcdc')
    i.r(4,8,19,8,'1c1c22')                                               # skullcap edge
    i.pts('22222c', 5,13, 6,12, 7,11, 8,11, 9,12,  14,12, 15,11, 16,11, 17,12, 18,13)  # sad arched brows
    i.r(6,14,9,14,'22222c'); i.r(14,14,17,14,'22222c')                 # heavy-lidded eyes
    i.px(8,15,'22222c'); i.px(15,15,'22222c')
    i.r(11,14,12,17,'c8c6c6')                                           # nose
    i.px(16,16,'22222c'); i.r(15,17,17,18,'22222c'); i.px(16,19,'22222c')               # the tear
    i.r(10,20,13,20,'8a1622'); i.px(9,21,'8a1622'); i.px(14,21,'8a1622')  # downturned mouth
    i.p([(3,22),(20,22),(18,23),(5,23)], 'fafaf6'); i.pts('c8c8c8', 6,23, 10,23, 14,23)  # ruff
    i.p([(3,8),(3,5),(6,2),(11,1),(16,2),(20,5),(20,8)], 'b8452f')     # ballcap (team colour)
    i.p([(11,1),(16,2),(20,5),(20,8),(11,8)], 'a03a26')
    i.p([(1,8),(22,8),(20,10),(3,10)], '8c3020')
    i.pts('d6ad52', 11,3, 10,4, 11,4, 12,4, 11,5)                        # sparkle
    return i.done()

DIG = {'0':['111','101','101','101','111'],'1':['010','110','010','010','111'],'2':['111','001','111','100','111'],
'3':['111','001','111','001','111'],'4':['101','101','111','001','001'],'5':['111','100','111','001','111'],
'6':['111','100','111','101','111'],'7':['111','001','001','010','010'],'8':['111','101','111','101','111'],'9':['111','101','111','001','111']}
def placeholder(num=None):
    i = Ic()
    i.r(1,10,3,15,'7a828e'); i.r(20,10,22,15,'6a727e')
    i.p([(3,7),(12,7),(12,22),(6,22),(3,18)], '8a929e')
    i.p([(12,7),(20,7),(20,18),(17,22),(12,22)], '7a828e')
    i.p([(3,8),(3,4),(6,1),(11,0),(16,1),(20,4),(20,8)], '6a727e')
    i.p([(11,0),(16,1),(20,4),(20,8),(11,8)], '5c6470')
    i.p([(1,8),(22,8),(20,10),(3,10)], '4e5662')
    if num is not None:
        s = str(num); w = len(s)*4-1; x0 = 12 - (w+1)//2
        for k, ch in enumerate(s):
            for yy, row in enumerate(DIG[ch]):
                for xx, b in enumerate(row):
                    if b == '1': i.px(x0+k*4+xx, 13+yy, 'e8ecf0')
    return i.done()

REAL = {'stilts': stilts, 'gremlin': gremlin, 'sonnet': sonnet, 'triple_t': triple_t,
        'entity': entity, 'butterfingers': butterfingers, 'tratchuar': tratchuar, 'seamus': seamus, 'occasius': occasius, 'ghost': ghost, 'barge': barge}
        'entity': entity, 'butterfingers': butterfingers, 'tratchuar': tratchuar, 'seamus': seamus, 'occasius': occasius, 'ghost': ghost,
        'pierrot': pierrot, 'grok': grok}
