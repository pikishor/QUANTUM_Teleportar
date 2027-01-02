"""Draws the HERO POWERS icon atlas (own work): white shapes on transparent, 8 columns of 128 px. Order = ICONS in godot/scripts/ui/power_catalog.gd.
   python3 make_icons.py <out.png>"""
import math, sys
from PIL import Image, ImageDraw
C, S, COL = 128, 4, 8
N = C * S
W = 9
class P:
    def __init__(s):
        s.im = Image.new('L', (N, N), 0); s.d = ImageDraw.Draw(s.im)
    def pt(s, p): return ((p[0] * .5 + .5) * N * .92 + N * .04, (p[1] * .5 + .5) * N * .92 + N * .04)
    def line(s, pts, w=W, a=255, close=False):
        q = [s.pt(p) for p in pts]
        if close: q.append(q[0])
        s.d.line(q, fill=a, width=int(w * S), joint='curve')
        for p in q:
            r = w * S / 2; s.d.ellipse([p[0]-r, p[1]-r, p[0]+r, p[1]+r], fill=a)
    def dot(s, p, r, a=255):
        x, y = s.pt(p); r = r * N * .46; s.d.ellipse([x-r, y-r, x+r, y+r], fill=a)
    def ring(s, p, r, w=W, a0=0, a1=360, a=255):
        n = max(8, int(abs(a1-a0)/8)); s.line([(p[0]+r*math.cos(math.radians(a0+(a1-a0)*i/n)), p[1]+r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)], w, a)
    def poly(s, pts, a=255): s.d.polygon([s.pt(p) for p in pts], fill=a)
    def arrow(s, a, b, w=W, h=.24, al=255):
        s.line([a, b], w, al); d = math.atan2(b[1]-a[1], b[0]-a[0])
        s.poly([(b[0]+h*.9*math.cos(d), b[1]+h*.9*math.sin(d)), (b[0]+h*math.cos(d+2.2), b[1]+h*math.sin(d+2.2)), (b[0]+h*math.cos(d-2.2), b[1]+h*math.sin(d-2.2))], al)
    def man(s, head, neck, hip, hands, feet, w=10, a=255, elbows=None, knees=None):
        s.dot(head, .15, a); s.line([neck, hip], w*1.5, a)
        for i, h in enumerate(hands): s.line([neck] + ([elbows[i]] if elbows else []) + [h], w, a)
        for i, f in enumerate(feet): s.line([hip] + ([knees[i]] if knees else []) + [f], w, a)
    def snake(s, pts, w=11, a=255):
        out = []
        for i in range(len(pts)-1):
            p0 = pts[max(i-1,0)]; p1 = pts[i]; p2 = pts[i+1]; p3 = pts[min(i+2, len(pts)-1)]
            for k in range(10):
                t = k/10
                out.append(tuple(.5*((2*p1[j])+(-p0[j]+p2[j])*t+(2*p0[j]-5*p1[j]+4*p2[j]-p3[j])*t*t+(-p0[j]+3*p1[j]-3*p2[j]+p3[j])*t**3) for j in (0,1)))
        out.append(pts[-1]); s.line(out, w, a); s.dot(pts[-1], .17, a)
RUN = dict(head=(.1,-.72), neck=(.05,-.5), hip=(-.1,.05), hands=[(.5,-.2),(-.5,-.25)], feet=[(.45,.75),(-.65,.55)], elbows=[(.35,-.35),(-.3,-.15)], knees=[(.35,.25),(-.15,.45)])
def shift(k, dx, dy, z=1.0):
    f = lambda p: (p[0]*z+dx, p[1]*z+dy); return {n: (f(v) if isinstance(v, tuple) else [f(q) for q in v]) for n, v in k.items()}
FLYP = dict(head=(.68,-.5), neck=(.45,-.35), hip=(-.1,.05), hands=[(.95,-.75),(.15,-.05)], feet=[(-.7,.4),(-.6,.6)])
def i_teleport(p):
    p.man(**shift(RUN, -.52, .05, .62), w=5, a=95); p.man(**shift(RUN, .42, .0, .9), w=8); p.line([(-.95,-.55),(-.35,-.55)],6,170); p.line([(-.98,0),(-.45,0)],6,170); p.line([(-.9,.9),(-.3,.9)],6,170)
def i_far(p):
    p.ring((.35,.62),.42,7); p.dot((.35,.62),.12); p.arrow((-.75,-.1),(.05,-.55),8); p.line([(.35,-.65),(.35,.2)],8); p.man((-.7,-.1+.15),(-.7,.25),(-.7,.55),[(-.95,.45),(-.45,.3)],[(-.9,.9),(-.5,.9)],6)
def i_marker(p):
    p.line([(0,.45),(-.42,-.2)],10); p.line([(0,.45),(.42,-.2)],10); p.ring((0,-.38),.44,11,160,380); p.dot((0,-.38),.17); p.ring((0,.7),.5,6,0,360,150)
def i_run(p): p.man(**RUN, w=11); p.line([(-.95,-.5),(-.6,-.5)],6,150); p.line([(-.98,.0),(-.7,.0)],6,150)
def i_jump(p): p.man((0,-.55),(0,-.32),(0,.1),[(-.5,-.7),(.5,-.7)],[(-.35,.45),(.35,.45)],11); p.arrow((-.72,.85),(-.72,.2),8,.2); p.arrow((.72,.85),(.72,.2),8,.2)
def i_djump(p): p.man((0,-.72),(0,-.5),(0,-.12),[(-.45,-.85),(.45,-.85)],[(-.3,.2),(.3,.2)],10); p.line([(-.45,.62),(0,.35),(.45,.62)],11); p.line([(-.45,.92),(0,.65),(.45,.92)],11)
def i_superjump(p): p.man((0,-.72),(0,-.5),(0,-.08),[(-.2,-.95),(.2,-.95)],[(-.1,.35),(.1,.35)],11); p.ring((0,1.0),.75,8,200,340); p.ring((0,1.0),.45,8,200,340); p.line([(-.6,.1),(-.6,-.5)],6,160); p.line([(.6,.1),(.6,-.5)],6,160)
def i_glide(p): p.man((0,-.5),(0,-.3),(0,.15),[(-.9,-.15),(.9,-.15)],[(-.25,.7),(.25,.7)],9); p.poly([(-.9,-.15),(0,-.3),(.9,-.15),(.3,.45),(-.3,.45)],120)
def i_burst(p): p.man(**shift(FLYP,.05,.0), w=10); p.line([(-.95,-.3),(-.35,-.3)],7,170); p.line([(-.98,-.02),(-.55,-.02)],7,170)
def i_swing(p):
    p.line([(-.75,-.95),(.12,-.1)],7); p.dot((-.75,-.9),.12); p.man((.2,.02),(.3,.2),(.45,.5),[(.12,-.1),(.05,.45)],[(.9,.55),(.85,.85)],9); p.ring((-.75,-.9),1.75,5,30,75,130)
def i_zip(p): p.line([(-.95,.9),(.75,-.8)],6,170); p.poly([(.95,-.98),(.55,-.85),(.82,-.55)]); p.man((-.02,-.05),(-.12,.1),(-.4,.35),[(.25,-.3),(.1,-.15)],[(-.85,.35),(-.7,.65)],9)
def i_wallrun(p): p.poly([(.62,-1),(.95,-1),(.95,1),(.62,1)],110); p.line([(.62,-1),(.62,1)],6); p.man((-.35,-.62),(-.2,-.45),(.05,-.02),[(.35,-.5),(-.55,-.15)],[(.58,.0),(.55,.55)],10,255,None,[(.3,-.25),(.15,.4)]); p.arrow((-.7,.9),(-.7,.25),7,.2)
def i_climb(p): p.poly([(.55,-1),(.95,-1),(.95,1),(.55,1)],110); p.line([(.55,-1),(.55,1)],6); p.man((-.05,-.5),(0,-.28),(-.02,.15),[(.5,-.7),(.5,-.1)],[(.5,.35),(.45,.85)],10,255,[(.25,-.6),(.25,.0)],[(.25,.1),(-.05,.55)]); p.arrow((-.65,.6),(-.65,-.4),7,.2)
def i_fly(p): p.man(**FLYP, w=10); p.snake([(.2,-.2),(-.15,-.65),(-.6,-.7),(-.9,-.95)],8); p.snake([(.1,-.05),(.3,.45),(.05,.8),(.3,.97)],8)
def i_slam(p): p.man((0,-.1),(0,-.35),(-.05,-.75),[(-.4,-.05),(.4,-.05)],[(-.4,-.95),(.3,-.98)],10); p.line([(-.95,.6),(.95,.6)],9); [p.line([(x*.25,.55),(x*.95,.2+.08*abs(x))],6,190) for x in (-.9,-.45,.45,.9)]; p.line([(-.3,.62),(-.45,.95)],6); p.line([(.25,.62),(.5,.95)],6)
def i_slide(p): p.man((-.35,-.25),(-.2,-.05),(.1,.45),[(-.65,.35),(.35,.1)],[(.85,.6),(.5,.25)],11); p.line([(-.95,.8),(.95,.8)],8); p.line([(-.95,.35),(-.75,.35)],6,150)
def i_vault(p): p.poly([(-.3,.2),(.3,.2),(.3,1),(-.3,1)],140); p.man((.15,-.65),(.0,-.5),(-.35,-.3),[(.1,.15),(.35,-.3)],[(-.85,-.1),(-.9,-.45)],10); p.ring((0,.35),.95,5,215,325,150)
def i_dodge(p): p.man(**shift(RUN,.2,0,.95), w=10); p.ring((.1,0),.95,6,110,250,170)
def i_grab(p): p.poly([(.2,-.9),(.9,-.9),(.9,-.25),(.2,-.25)],150); p.line([(.2,-.9),(.9,-.9),(.9,-.25),(.2,-.25)],7,255,True); p.man((-.5,-.15),(-.5,.08),(-.5,.5),[(.05,-.2),(-.1,.15)],[(-.75,.95),(-.25,.95)],10); p.ring((.55,-.55),.62,5,80,190,170)
def i_punch(p): p.man((-.3,-.6),(-.25,-.38),(-.35,.15),[(.55,-.4),(-.05,-.05)],[(-.75,.85),(.15,.85)],11); [p.line([(.72+.0*k,-.4),(.72+.24*math.cos(k),-.4+.24*math.sin(k))],6) for k in (-1.2,-.4,.4,1.2)]
def i_blast(p): p.snake([(-.9,.75),(-.55,.35),(-.25,.6),(.0,.15)],12); p.dot((.42,-.28),.33); [p.line([(.42+.48*math.cos(k),-.28+.48*math.sin(k)),(.42+.72*math.cos(k),-.28+.72*math.sin(k))],8) for k in [j*math.pi/4 for j in range(8)]]
def i_web(p):
    for k in range(8): p.line([(0,0),(.92*math.cos(k*math.pi/4),.92*math.sin(k*math.pi/4))],5)
    for r in (.34,.62,.88): p.line([(r*math.cos(k*math.pi/4),r*math.sin(k*math.pi/4)) for k in range(8)],6,255,True)
def i_pull(p): p.dot((.68,-.45),.2); p.snake([(-.85,.6),(-.35,.2),(.05,.25),(.42,-.25)],10); p.arrow((.55,.45),(-.1,.8),9)
def i_net(p): p.poly([(0,-.85),(.9,.35),(-.9,.35)],70); [p.line([(0,-.85),(x,.35)],6) for x in (-.9,-.45,0,.45,.9)]; p.line([(-.45,-.25),(.45,-.25)],6); p.line([(-.68,.05),(.68,.05)],6); p.line([(-.9,.35),(.9,.35)],8); [p.dot((x,.5),.11) for x in (-.9,-.45,0,.45,.9)]
def i_sshield(p): p.man((0,-.35),(0,-.15),(0,.2),[(-.22,.15),(.22,.15)],[(-.18,.6),(.18,.6)],8); [p.ring((0,0),.85,9,a,a+80) for a in (0,120,240)]; [p.dot((.85*math.cos(math.radians(a)),.85*math.sin(math.radians(a))),.14) for a in (80,200,320)]
def i_powers(p): p.snake([(-.75,.7),(-.1,.85),(.35,.45),(-.2,.1),(-.45,-.3),(.05,-.6),(.5,-.4)],14); p.line([(.62,-.42),(.9,-.3)],5); p.line([(.62,-.38),(.85,-.55)],5)
def i_bombs(p): p.dot((-.1,.25),.55); p.line([(.25,-.2),(.45,-.45)],14); p.snake([(.45,-.45),(.6,-.75),(.85,-.6)],6); p.dot((-.3,.05),.1,0)
def i_superpose(p): p.man((-.3,-.6),(-.3,-.38),(-.3,.1),[(-.65,.0),(.0,-.02)],[(-.55,.8),(-.08,.8)],10); p.man((.38,-.6),(.38,-.38),(.38,.1),[(.05,.0),(.72,-.02)],[(.14,.8),(.6,.8)],7,120); p.line([(-.95,.95),(.95,.95)],5,120)
def i_entangle(p): p.ring((-.5,0),.34,10); p.ring((.5,0),.34,10); p.line([(-.16+.32*t/20, .16*math.sin(t/20*4*math.pi)) for t in range(21)],8); p.dot((-.5,0),.12); p.dot((.5,0),.12)
def i_collapse(p): [p.arrow((.95*math.cos(a),.95*math.sin(a)),(.5*math.cos(a),.5*math.sin(a)),8,.17) for a in [j*math.pi/3 for j in range(6)]]; p.dot((0,0),.2)
def i_shield(p): p.line([(0,-.9),(.7,-.6),(.6,.25),(0,.9),(-.6,.25),(-.7,-.6)],11,255,True); p.poly([(0,-.6),(.42,-.42),(.36,.15),(0,.55)],150)
def i_slip(p): p.ring((0,0),.78,10); p.line([(0,0),(0,-.5)],10); p.line([(0,0),(.35,.2)],10); p.line([(-.95,-.95),(-.7,-.7)],7); p.ring((0,0),.95,5,100,170,150)
def i_arc(p): p.line([(-.9,-.55),(-.3,-.15),(-.45,.1),(.2,.0),(.05,.3),(.85,.65)],11); p.dot((-.9,-.55),.15); p.dot((.85,.65),.15); p.dot((.1,-.65),.13); p.line([(-.0,-.0),(.1,-.65)],6,180)
def i_pulse(p): p.dot((0,0),.16); [p.ring((0,0),r,w,0,360,a) for r,w,a in ((.4,10,255),(.66,8,200),(.92,6,140))]
def i_phase(p): p.poly([(-.12,-1),(.2,-1),(.2,1),(-.12,1)],110); p.man(**shift(RUN,.05,.05,.95), w=9); p.line([(-.95,-.2),(-.6,-.2)],6,150)
def i_ult(p): p.poly([(math.cos(a)*(.95 if k%2==0 else .42), math.sin(a)*(.95 if k%2==0 else .42)) for k,a in [(k,-math.pi/2+k*math.pi/5) for k in range(10)]]); p.dot((0,0),.16,0)
def i_crouch(p): p.man((.05,-.2),(.0,.02),(-.2,.4),[(.45,.2),(.3,.35)],[(.25,.85),(-.35,.85)],12,255,None,[(.3,.45),(-.5,.5)]); p.line([(-.9,.97),(.9,.97)],6,150)
def i_takedown(p): p.man((-.35,-.55),(-.3,-.33),(-.4,.2),[(.3,-.35),(.25,-.1)],[(-.7,.85),(-.1,.85)],10); p.man((.42,-.42),(.42,-.2),(.5,.3),[(.2,.1),(.75,.1)],[(.35,.85),(.7,.85)],8,140); p.line([(.05,-.8),(.65,-.15)],5)
def i_wheel(p): p.ring((0,0),.3,8); [p.dot((.74*math.cos(a),.74*math.sin(a)),.17) for a in [j*math.pi/4 for j in range(8)]]
def i_throw(p): p.dot((.5,-.45),.24); p.man((-.45,-.45),(-.42,-.22),(-.4,.25),[(.1,-.55),(-.75,.15)],[(-.75,.9),(-.1,.9)],10); p.ring((-.1,.15),.95,5,-85,-10,150)
def i_gadget(p): p.ring((0,0),.48,13); [p.line([(.5*math.cos(a),.5*math.sin(a)),(.86*math.cos(a),.86*math.sin(a))],15) for a in [j*math.pi/4 for j in range(8)]]; p.dot((0,0),.13)
def i_aim(p): p.ring((0,0),.62,8); [p.line([(a*.45,b*.45),(a*.95,b*.95)],8) for a,b in ((1,0),(-1,0),(0,1),(0,-1))]; p.dot((0,0),.1)
def _bomb(p, r=.5, c=(0,.18)):
    p.dot(c, r); p.line([(c[0]+r*.62,c[1]-r*.66),(c[0]+r*.9,c[1]-r*.98)],13); p.ring((c[0]+r*1.1,c[1]-r*1.25),.12,6)
def _cut(p, f):
    q = P(); f(q); p.im.paste(0, mask=q.im)
def i_sv_grab(p): p.dot((.3,-.55),.16); p.line([(.3,-.3),(.3,.1)],14); p.line([(.05,-.15),(.55,-.15)],9); p.snake([(-.9,.9),(-.5,.5),(-.1,.55),(.0,.15),(.55,.28),(.62,-.02),(.1,.02)],9)
def i_sv_disarm(p): p.line([(.1,-.5),(.85,-.5)],15); p.line([(.25,-.45),(.2,-.1)],13); p.snake([(-.9,.85),(-.6,.3),(-.2,.45),(.05,-.02)],10); p.arrow((.75,.1),(.35,.55),7,.2)
def i_sv_yank(p): p.poly([(-.05,-.65),(.75,-.65),(.95,-.2),(.95,.1),(-.25,.1),(-.25,-.2)]); p.dot((.05,.15),.17); p.dot((.7,.15),.17); p.snake([(-.95,.9),(-.6,.55),(-.4,.7),(-.1,.45)],9); p.arrow((.7,.8),(.1,.85),7,.2)
def i_sv_lash(p): p.snake([(-.85,.85),(-.5,.1),(.0,.25),(.25,-.35),(.75,-.45)],12); [p.line([(.75+.2*math.cos(k),-.45+.2*math.sin(k)),(.75+.42*math.cos(k),-.45+.42*math.sin(k))],7) for k in (-2.2,-1.4,-.6,.2)]; p.ring((-.3,.3),.9,5,-60,0,140)
def i_sv_decoy(p): p.man((.0,-.6),(0,-.38),(0,.1),[(-.35,.05),(.35,.05)],[(-.25,.8),(.25,.8)],9,150); p.ring((0,.35),.55,9,150,390); p.snake([(-.5,.1),(-.1,.35),(.45,.05)],9)
def i_sv_trap(p): p.ring((0,.35),.75,9); p.ring((0,.35),.42,8); [p.poly([(.75*math.cos(a)-.09,.35+.75*math.sin(a)),(.75*math.cos(a)+.09,.35+.75*math.sin(a)),(.5*math.cos(a),.35+.5*math.sin(a))]) for a in [j*math.pi/4 for j in range(8)]]; p.dot((0,.35),.12); p.arrow((0,-.95),(0,-.55),9,.22)
def i_sv_guard(p): p.snake([(-.85,.9),(-.6,.3),(-.85,-.1),(-.55,-.5)],10); p.snake([(0,.9),(.25,.3),(-.15,-.2),(.05,-.7)],11); p.snake([(.85,.9),(.6,.3),(.85,-.1),(.55,-.5)],10)
def i_sb_coil(p): _bomb(p); _cut(p, lambda q: q.line([(.42*(.15+k/40)*math.cos(k*.42),.18+.42*(.15+k/40)*math.sin(k*.42)) for k in range(33)],7))
def i_sb_swarm(p): [p.snake([(-.9+.1*k,-.6+.4*k),(-.45+.1*k,-.75+.4*k),(-.05+.1*k,-.5+.4*k),(.45+.1*k,-.65+.4*k)],8) for k in range(4)]
def i_sb_flare(p): p.dot((0,0),.3); [p.line([(.42*math.cos(a),.42*math.sin(a)),((.92 if j%2==0 else .68)*math.cos(a),(.92 if j%2==0 else .68)*math.sin(a))],9) for j,a in [(j,j*math.pi/6) for j in range(12)]]
def i_sb_freeze(p):
    for a in [j*math.pi/3 for j in range(6)]:
        u=(math.cos(a),math.sin(a)); v=(-u[1],u[0]); p.line([(0,0),(.92*u[0],.92*u[1])],9); p.line([(.55*u[0]+.2*v[0]+.18*u[0],.55*u[1]+.2*v[1]+.18*u[1]),(.5*u[0],.5*u[1]),(.55*u[0]-.2*v[0]+.18*u[0],.55*u[1]-.2*v[1]+.18*u[1])],8)
def i_sb_seeker(p): p.snake([(-.95,.75),(-.6,.45),(-.25,.7),(.08,.28)],11); p.ring((.42,-.3),.38,8); [p.line([(.42+a*.25,-.3+b*.25),(.42+a*.62,-.3+b*.62)],8) for a,b in ((1,0),(-1,0),(0,1),(0,-1))]
def i_sb_chain(p): pts=[(-.75,.55),(-.25,-.35),(.25,.45),(.75,-.5)]; p.line(pts,8); [p.dot(q,.2) for q in pts]
def i_sb_cluster(p): [p.dot((.62*math.cos(a),.62*math.sin(a)),.25) for a in [-math.pi/2+j*2*math.pi/5 for j in range(5)]]; p.dot((0,0),.16)
def i_sb_constrict(p): p.ring((0,.1),.7,9,0,360); p.poly([(-.45,.35),(-.3,-.05),(.3,-.05),(.45,.35)]); p.line([(-.6,.38),(.6,.38)],10); p.dot((0,-.12),.13); p.arrow((0,-.98),(0,-.6),8,.2)
def i_sb_burrow(p): p.line([(-.95,.05),(-.3,.05)],9); p.line([(.35,.05),(.95,.05)],9); p.snake([(-.85,.7),(-.35,.85),(.1,.5),(.05,-.1),(.05,-.55)],12); p.line([(-.3,.0),(-.5,-.3)],6); p.line([(.38,.0),(.6,-.3)],6)
def i_sb_gravity(p): [p.line([((.15+.8*k/30)*math.cos(k*.3+o),(.15+.8*k/30)*math.sin(k*.3+o)) for k in range(31)],9) for o in (0,2.09,4.19)]; p.dot((0,0),.16)
def i_sb_storm(p): p.poly([(.1,-.98),(-.5,.15),(-.05,.15),(-.25,.98),(.55,-.2),(.08,-.2),(.45,-.98)])
def i_sb_mega(p): p.snake([(-.85,.9),(.3,.95),(.75,.55),(-.1,.3),(-.6,-.15),(-.05,-.6),(.5,-.35)],20); _cut(p, lambda q: q.dot((.55,-.4),.05)); p.line([(.66,-.3),(.95,-.15)],6)
ICONS = "teleport far marker run jump djump superjump glide burst swing zip wallrun climb fly slam slide vault dodge grab punch blast web pull net sshield powers bombs superpose entangle collapse shield slip arc pulse phase ult crouch takedown wheel throw gadget aim sv_grab sv_disarm sv_yank sv_lash sv_decoy sv_trap sv_guard sb_coil sb_swarm sb_flare sb_freeze sb_seeker sb_chain sb_cluster sb_constrict sb_burrow sb_gravity sb_storm sb_mega".split()
rows = (len(ICONS) + COL - 1)//COL
out = Image.new('RGBA', (C*COL, C*rows), (255,255,255,0))
for k, n in enumerate(ICONS):
    p = P(); globals()['i_'+n](p); a = p.im.resize((C, C), Image.LANCZOS)
    cell = Image.merge('RGBA', [Image.new('L',(C,C),255)]*3 + [a]); out.paste(cell, (k%COL*C, k//COL*C))
out.save(sys.argv[1], optimize=True); print(len(ICONS), rows, ' '.join(ICONS))
