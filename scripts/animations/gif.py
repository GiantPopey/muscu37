from render import draw
from engine import S, phase, CYCLE, TOP
from PIL import Image, ImageDraw, ImageFont
FONT=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',13)
import sys
names={"pouHaut":"Poulie haut du dos","devMach":"Développé machine","rowing":"Rowing haut du dos","poulPecs":"Poulie pecs","triceps":"Triceps",
"poulAbdos":"Poulie abdos","releves":"Relevés de jambes","machAbdos":"Machine abdos","legExt":"Leg extension","legCurl":"Leg curl",
"poulFess":"Poulie fessiers","mollets":"Mollets","basDos":"Bas du dos","devEp":"Développé épaules","rdl":"Soulevé de terre roumain",
"presse":"Presse à cuisses","hipThrust":"Hip thrust","shrugs":"Shrugs","avantBras":"Avant-bras","facePull":"Face pull",
"elevLat":"Élévation latérale","machEp":"Machine épaules"}
exs=list(S); cols=4; tw,th=240,220+TOP+22; rows=(len(exs)+cols-1)//cols
fps=12; frames=[]
for i in range(int(CYCLE*fps)):
    t=i/fps; im=Image.new('RGB',(cols*tw,rows*th),'white'); d=ImageDraw.Draw(im)
    for n,ex in enumerate(exs):
        k=phase(t,S[ex]["tempo"]=="down"); x=(n%cols)*tw; y=(n//cols)*th
        im.paste(draw(ex,k,1),(x,y+22)); d.text((x+8,y+4),names[ex],fill=(30,30,34),font=FONT)
    frames.append(im.convert('P',palette=Image.ADAPTIVE,colors=64))
frames[0].save(sys.argv[1],save_all=True,append_images=frames[1:],duration=int(1000/fps),loop=0)
frames[int(0.3*fps)].convert('RGB').save('/tmp/f_start.png'); frames[int(2.4*fps)].convert('RGB').save('/tmp/f_end.png')
