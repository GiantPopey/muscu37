import cairocffi as cairo, math, io
from PIL import Image
from engine import *
INK=(0x1E/255,0x1E/255,0x22/255); HIc=(0xD7/255,0x19/255,0x3F/255); HEART=(0.6,-2.5); PLATE=(0x8E/255,0x8E/255,0x96/255); HUB=(0x3A/255,0x3A/255,0x40/255)
FAR=(0x5A/255,0x5A/255,0x62/255)   # bras du fond (de profil, deux mains)
FARHI=(0x9E/255,0x3A/255,0x4C/255)   # muscle travaillé du côté du fond (rouge terne)
def hx(c): c=c.lstrip('#'); return tuple(int(c[i:i+2],16)/255 for i in (0,2,4))
HEART_STYLE="C"; BEAT=1.0; HALO=0.0; ANAT=None
def bez_heart(c,x,y,r):
    c.move_to(x,y+r*0.95)
    c.curve_to(x-r*1.25,y+r*0.15, x-r*1.05,y-r*0.95, x,y-r*0.35)
    c.curve_to(x+r*1.05,y-r*0.95, x+r*1.25,y+r*0.15, x,y+r*0.95); c.close_path()
def heart_shape(c,hc,dot):
    b=BEAT; x,y=hc
    if HEART_STYLE=="A":
        dot((x-2.6*b,y-1.5*b),3*b,HIc); dot((x+2.6*b,y-1.5*b),3*b,HIc)
        c.set_source_rgb(*HIc); c.move_to(x-5.4*b,y-0.6*b); c.line_to(x+5.4*b,y-0.6*b); c.line_to(x,y+5.6*b); c.close_path(); c.fill()
    elif HEART_STYLE=="B":
        c.set_source_rgb(*HIc); bez_heart(c,x,y,6.2*b); c.fill()
    elif HEART_STYLE=="C":
        c.set_source_rgb(1,1,1); bez_heart(c,x,y,6.2*b); c.set_line_width(3); c.stroke()
        c.set_source_rgb(*HIc); bez_heart(c,x,y,6.2*b); c.fill()
    elif HEART_STYLE=="D":
        if HALO>0:
            c.set_source_rgba(*HIc,0.55*(1-HALO)); bez_heart(c,x,y,6.2*(1+1.1*HALO)); c.set_line_width(1.6); c.stroke()
        c.set_source_rgb(*HIc); bez_heart(c,x,y,6.2*b); c.fill()
    elif HEART_STYLE=="E" and ANAT is not None:
        c.set_source_rgb(1,1,1); c.set_line_width(2.4)
        for path in (0,1):
            c.move_to(x+ANAT[0][0]*b,y+ANAT[0][1]*b)
            for px,py in ANAT[1:]: c.line_to(x+px*b,y+py*b)
            c.close_path()
            if path==0: c.stroke()
            else: c.set_source_rgb(*HIc); c.fill()
def draw(ex,k,scale=2):
    s=S[ex]; J=joints(ex,k)
    surf=cairo.ImageSurface(cairo.FORMAT_RGB24,240*scale,(220+TOP)*scale); c=cairo.Context(surf); c.scale(scale,scale); c.translate(0,TOP)
    c.set_source_rgb(1,1,1); c.paint()
    def line(a,b,w,col,ol=False):
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        if ol: c.set_source_rgb(1,1,1); c.set_line_width(w+4); c.move_to(*a); c.line_to(*b); c.stroke()
        c.set_source_rgb(*col); c.set_line_width(w); c.move_to(*a); c.line_to(*b); c.stroke()
    def dot(p,r,col): c.set_source_rgb(*col); c.arc(p[0],p[1],r,0,2*math.pi); c.fill()
    def weight(p): dot(p,18,(1,1,1)); dot(p,16,PLATE); dot(p,4.5,HUB)
    def dumbbell(p):   # haltère tenu à la verticale (prise neutre)
        line((p[0],p[1]-15),(p[0],p[1]+15),5,HUB)
        for y in (-15,15): dot((p[0],p[1]+y),9,(1,1,1)); dot((p[0],p[1]+y),7.5,PLATE)
    line((20,G+1),(220,G+1),3,hx('#D8D8DC'))
    hi=set(s["hi"])
    for pr in s.get("props",[]):
        if pr[0]=="line": line(pr[1],pr[2],pr[3],hx(pr[4]))
        if pr[0]=="cable": line(pr[1],J[pr[2]],2,hx('#8E8E96')); dot(pr[1],5,HUB)
        if pr[0]=="lever": q=J[pr[2]]; e=(q[0]+pr[3][0],q[1]+pr[3][1]); line(pr[1],e,pr[4],hx(pr[5])); dot(pr[1],6,hx('#9A9AA2'))
        if pr[0]=="jline": q=J[pr[1]]; line((q[0]+pr[2][0],q[1]+pr[2][1]),(q[0]+pr[3][0],q[1]+pr[3][1]),pr[4],hx(pr[5]))
    col=lambda seg: HIc if seg in hi else INK
    if s.get("view")=="front":
        if "kneeS" in J:
            th=HIc if "thigh" in hi else INK
            for kn,hp,an,dx in ((J["kneeSL"],(112,J["hip"][1]),J["ankleL"],-14),(J["kneeS"],(128,J["hip"][1]),J["ankle"],14)):
                line(kn,an,12,INK); line(an,(an[0]+dx*0.6,an[1]+2),9,INK); line(hp,kn,18,th,"thigh" in hi)
        else:
            line(J["ankleL"],J["hip"],14,INK)
        line(J["hip"],((J["sh"][0]+J["shL"][0])/2,J["sh"][1]),24,INK)
        if "abs" in hi: line((J["hip"][0],J["hip"][1]-4),(J["hip"][0],J["hip"][1]-28),20,HIc)
        if "kneeS" not in J: line(J["ankle"],J["hip"],14,HIc if "thigh" in hi else INK,"thigh" in hi)
        line(J["shL"],J["sh"],14,INK); dot(J["head"],13,INK)
        if "handL" not in J: line(J["shL"],(J["shL"][0]-4,J["shL"][1]+60),10,INK,True)
        if "chest" in hi: line((112,J["sh"][1]+10),(128,J["sh"][1]+10),12,HIc)
        if "handL" in J: line(J["shL"],J["elbowL"],10,INK,True); line(J["elbowL"],J["handL"],9,INK,True)
        line(J["sh"],J["elbow"],10,INK,True); line(J["elbow"],J["hand"],9,INK,True)
        if "shoulder" in hi:
            dot(J["sh"],8,HIc)
            if "handL" in J: dot(J["shL"],8,HIc)
    else:
        if "elbowL" in J: line(J["shL"],J["elbowL"],10,FAR,True); line(J["elbowL"],J["handL"],9,FAR,True)
        if "ankle2" in J:
            fc = FAR if "pedal" in s else INK   # pédalage : jambe du fond en gris, pour lire les deux jambes
            # les deux cuisses travaillent : celle du fond en rouge terne (profondeur)
            tc = FARHI if ("pedal" in s and "thigh" in hi) else fc
            line(J["hip"],J["knee2"],15,tc,True); line(J["knee2"],J["ankle2"],12,fc,True)
            if "pedal" in s: line(J["ankle2"],(J["ankle2"][0]+18,J["ankle2"][1]+5),9,fc)
        toe = J.get("toe", (J["ankle"][0]+18, J["ankle"][1]+5) if S[ex].get("view")!="prone" else None)
        if toe: line(J["ankle"],toe,9,INK)
        line(J["knee"],J["ankle"],13,col("shin"))
        line(J["hip"],J["knee"],16,col("thigh"),True)
        line(J["hip"],J["sh"],22,INK)
        d=sub(J["sh"],J["hip"]); n=math.hypot(*d); u=(d[0]/n,d[1]/n); fwd=(-u[1],u[0]) if True else None
        # avant du buste = rotation horaire de l'axe hanche→épaule
        fwd=(-u[1], u[0])
        def mark(f0,f1,side):
            a=(J["hip"][0]+d[0]*f0+fwd[0]*6*side, J["hip"][1]+d[1]*f0+fwd[1]*6*side)
            b=(J["hip"][0]+d[0]*f1+fwd[0]*6*side, J["hip"][1]+d[1]*f1+fwd[1]*6*side)
            line(a,b,10,HIc)
        if "torsoFront" in hi: mark(0.55,0.95,1)
        if "abs" in hi: mark(0.1,0.5,1)
        if "torsoBack" in hi: mark(0.2,0.9,-1)
        if "traps" in hi: mark(0.85,1.05,-1)
        if "glute" in hi: dot((J["hip"][0]-fwd[0]*6,J["hip"][1]-fwd[1]*6),10,HIc)
        if "heart" in hi:
            hc=(J["hip"][0]+d[0]*HEART[0]+fwd[0]*HEART[1], J["hip"][1]+d[1]*HEART[0]+fwd[1]*HEART[1])
            heart_shape(c,hc,dot)
        if "shoulder" in hi: dot(J["sh"],8,HIc)
        if "shoulderBack" in hi: dot((J["sh"][0]-fwd[0]*4,J["sh"][1]-fwd[1]*4),8,HIc)
        dot(J["head"],13,INK)
        line(J["sh"],J["elbow"],10,col("upper"),True); line(J["elbow"],J["hand"],9,col("fore"),True)
        if "handEnd" in J: line(J["hand"],J["handEnd"],8,INK,True)
    if "plateC" in J:
        u=pol((0,0),1,s["plate"]); v=(-u[1],u[0]); c0=J["plateC"]
        line((c0[0]-v[0]*24,c0[1]-v[1]*24),(c0[0]+v[0]*24,c0[1]+v[1]*24),8,hx('#9A9AA2'))
        line((c0[0]+u[0]*4,c0[1]+u[1]*4),(c0[0]+u[0]*4+v[0]*0,c0[1]+u[1]*4),1,hx('#9A9AA2'))
    for pr in s.get("props",[]):
        if pr[0]=="weight": weight(J[pr[1]])
        if pr[0]=="dumbbell": dumbbell(J[pr[1]])
        if pr[0]=="bar": line((J[pr[1]][0]-14,J[pr[1]][1]),(J[pr[1]][0]+14,J[pr[1]][1]),5,HUB)
        if pr[0]=="handle": dot(J[pr[1]],5,HUB)
        if pr[0]=="plate":
            p=J[pr[1]]; line((p[0]-14,p[1]+14),(p[0]+16,p[1]-16),8,hx('#9A9AA2'))
        if pr[0]=="pad": p=J[pr[1]]; dot((p[0]+pr[2][0],p[1]+pr[2][1]),pr[3],hx('#B5B5BC'))
    buf=io.BytesIO(); surf.write_to_png(buf); return Image.open(buf).convert('RGB')
def sheet(exs,name,scale=1):
    W=240*scale*3+20; H=((220+TOP)*scale+30)
    from PIL import ImageDraw
    cols=2
    out=Image.new('RGB',(cols*W,((len(exs)+1)//2)*H),'white'); d=ImageDraw.Draw(out)
    for i,ex in enumerate(exs):
        x0=(i%cols)*W; y0=(i//cols)*H
        for j,k in enumerate((0,0.5,1)):
            out.paste(draw(ex,k,scale),(x0+j*240*scale,y0+24))
        e=check(ex)
        d.text((x0+4,y0+4),ex+('  OK' if not e else '  '+'; '.join(e))[:110],fill=(0,140,0) if not e else (200,0,0))
    out.save(name)
if __name__=="__main__":
    import sys
    exs=sys.argv[1:] or list(S)
    sheet(exs,'/tmp/sheet.png')
