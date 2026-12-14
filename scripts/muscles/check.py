import cv2,numpy as np
from PIL import Image
from groups import G,EX
A="/home/claude/muscu37/Muscu37/Assets.xcassets"; bad=0
for sex,src in [("h","homme"),("f","femme")]:
    g=cv2.cvtColor(cv2.imread(f"{src}_clean.png"),cv2.COLOR_BGR2GRAY); ws=np.load(f"{src}_ws.npy")
    white=(g>=246).astype(np.uint8); n,cc=cv2.connectedComponents(white,connectivity=4)
    bg=np.isin(cc,np.unique(np.concatenate([cc[0],cc[-1],cc[:,0],cc[:,-1]])))&(white>0)
    for ex,(p,s) in EX.items():
        o=np.array(Image.open(f"{A}/anat_{sex}_{ex}.imageset/anat_{sex}_{ex}.png"))
        col=o[...,3]>0
        ids=sum((G[src][k] for k in (p+" "+s).split()),[])
        allowed=np.isin(ws,ids)
        e1=(col&~allowed).sum()          # couleur hors du muscle prévu
        e2=(col&(g<=206)).sum()          # couleur sur un trait ou zone grise
        e3=(col&bg).sum()                # couleur sur le fond
        e4=(allowed&(g>=228)&~bg&~col).sum()  # trou dans un muscle prévu
        if e1+e2+e3+e4: bad+=1; print(sex,ex,e1,e2,e3,e4)
print("calques en défaut:",bad)
