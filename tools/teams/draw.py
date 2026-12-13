"""16x16 pixel logos for the two clubs: Larch County Surveyors (a surveyor's level on its tripod) and
Eastvale Night Shift (a crescent moon over a street lamp). Run export.py to write assets/teams/<short>.png."""
from PIL import Image, ImageDraw
S=16
def C(h):
    h=h.lstrip('#'); return (int(h[0:2],16),int(h[2:4],16),int(h[4:6],16),255)
OUT=(20,16,22,255)
class L:
    def __init__(s): s.im=Image.new('RGBA',(S,S),(0,0,0,0)); s.d=ImageDraw.Draw(s.im)
    def r(s,x0,y0,x1,y1,c): s.d.rectangle([x0,y0,x1,y1],fill=C(c))
    def e(s,x0,y0,x1,y1,c): s.d.ellipse([x0,y0,x1,y1],fill=C(c))
    def p(s,pts,c): s.d.polygon(pts,fill=C(c))
    def px(s,x,y,c): s.im.putpixel((x,y),C(c))
    def line(s,pts,c,w=1): s.d.line(pts,fill=C(c),width=w)
    def done(s):
        im=s.im;o=im.copy()
        for y in range(S):
            for x in range(S):
                if im.getpixel((x,y))[3]==0:
                    for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
                        X,Y=x+dx,y+dy
                        if 0<=X<S and 0<=Y<S and im.getpixel((X,Y))[3]>0: o.putpixel((x,y),OUT);break
        return o

def surveyors(): # tripod + scope
    i=L(); i.r(4,2,11,5,'c8a24a'); i.r(1,3,3,4,'c8a24a'); i.r(12,3,14,4,'1e6a6e'); i.r(6,6,9,7,'1e6a6e')
    i.line([(7,8),(3,15)],'c8a24a'); i.line([(8,8),(12,15)],'c8a24a'); i.line([(7,8),(7,15)],'1e6a6e')
    return i.done()
def nightshift(): # moon over a street lamp
    i=L(); i.e(1,1,9,9,'f0b54a'); i.e(4,0,11,7,(0,0,0,0) and '000000')
    im=i.im
    for y in range(0,9):
        for x in range(1,12):
            if (x-7.8)**2+(y-3.6)**2<=12.5: im.putpixel((x,y),(0,0,0,0))
    i.r(11,5,12,15,'7a8088'); i.r(9,4,14,5,'7a8088'); i.r(10,6,13,7,'f0b54a'); i.r(9,15,14,15,'7a8088')
    return i.done()
# short name (lower case) -> drawing
LOGOS={'lcs':surveyors,'ens':nightshift}
