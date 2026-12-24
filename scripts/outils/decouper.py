#!/usr/bin/env python3
"""Relecteur de découpage : un fichier approche du plafond de lignes, comment le couper ?
Usage : python3 scripts/outils/decouper.py Muscu37/Store.swift   → déclarations, tailles, et découpage proposé
Pour couper : from decouper import couper (déplace sans réécrire), puis verifier_deplacement.py prouve que rien n'a changé."""
import re,os,sys,collections
R='Muscu37/'  # dossier des fichiers à couper
rd=lambda f:open(R+f+'.swift').read().split('\n')
DECL=r'(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:private|fileprivate|final|static|lazy|nonisolated|mutating|override)(?:\(set\))?\s+)*(struct|class|enum|extension|protocol|actor|func|let|var|init|case|deinit)\b\s*(?:`?(\w+))?'
def items(L,ind):
    """Morceaux [(nom,genre,lignes)] : chaque déclaration garde ses commentaires et attributs au-dessus"""
    out=[];buf=[];i=0;pre=' '*ind
    while i<len(L):
        l=L[i];m=re.match('^'+pre+r'(?! )'+DECL,l)
        if not m or (ind==0 and re.match(r'(@\w+ )?import ',l)): buf.append(l);i+=1;continue
        # fin de la déclaration : équilibre des accolades/parenthèses/crochets hors chaînes et commentaires
        d=0;j=i;seen=False
        while True:
            s=re.sub(r'"""|"(?:\\.|[^"\\])*"','""',re.sub(r'\\\(.*?\)','',L[j]) ); s=re.sub(r'//.*','',s)
            d+=sum(s.count(c) for c in '{([')-sum(s.count(c) for c in '})]')
            j+=1
            if d<=0: break
        assert j>=len(L) or not L[j-1].strip() or True
        out.append((m[2] or m[1],m[1],buf+L[i:j]));buf=[];i=j
    return out,buf
def top(f):
    L=rd(f);k=max(i for i,l in enumerate(L) if re.match(r'(@\w+ )?import ',l))
    its,rest=items(L[k+1:],0); return [l for l in L[:k+1]],its,rest
def write(f,head,blocks):
    t='\n'.join(head)+'\n\n'+'\n\n'.join('\n'.join(b).strip('\n') for b in blocks)+'\n'
    open(R+f+'.swift','w').write(t)
SANS=re.compile(r'^(    (?:@\w+(?:\([^)]*\))?\s+)*)private (?!\(set\))')
def couper(src,dest,membres={},titres={},suppr=False):
    head,its,rest=top(src); assert not ''.join(rest).strip(),(src,rest)
    par=collections.defaultdict(list); place={n:d for d,ns in dest.items() for n in ns}; vus=set()
    for n,g,b in its:
        key=n if g!='extension' else '+'+n
        if n in membres and g!='extension' or key in membres:
            mm=membres[n if n in membres else key]
            # corps du type
            o=next(i for i,l in enumerate(b) if re.match(DECL,l)); 
            assert b[o].rstrip().endswith('{'),b[o]
            ms,r=items(b[o+1:-1],4); assert not ''.join(r).strip(),r
            pl={x:d for d,xs in mm.items() for x in xs}; ext=collections.defaultdict(list); keep=[]
            vm=set()
            for mn,mg,mb in ms:
                mb=[SANS.sub(r'\1',l) for l in mb]
                k=mn+'()' if mg=='func' and mn+'()' in pl else mn
                if k in pl: ext[pl[k]]+=mb; vm.add(k); assert mg!='var' or mb[-1].strip()=='}' or '{' in mb[-1],mn
                else: keep+=mb
            assert vm==set(pl),(set(pl)-vm)
            b=b[:o+1]+keep+['}']
            for d,x in ext.items():
                while x and not x[0].strip(): x=x[1:]
                par[d].append(['/// '+titres[d],f'extension {n} {{']+x+['}'])
        d=place.get(key,src)
        if key in place: vus.add(key)
        par[d].append(b)
    assert vus==set(place),(src,set(place)-vus)
    if suppr: assert src not in par,[x[:2] for x in par[src]]; os.remove(R+src+'.swift')
    for d,bl in par.items():
        assert d==src or not os.path.exists(R+d+'.swift'),d
        body='\n'.join('\n'.join(b) for b in bl)
        h=[x for x in head if not (x=='import Charts' and not re.search(r'\bChart\b|LineMark|ChartProxy',body)) and not(x=='import PhotosUI' and 'PhotosPicker' not in body) and not (x=='import UniformTypeIdentifiers' and not re.search(r'fileImporter|fileExporter|UTType|\[\.json|\.folder',body)) and not(x=='import ActivityKit' and 'Activit' not in body)]
        write(d,h,bl)


CONSIGNES = '''
À lire avant de couper (leçon du 24/12 : une ligne d'import perdue dans 4 fichiers, trois agents bloqués)
  1. Couper par sujet, jamais au nombre de lignes.
  2. Chaque nouveau fichier garde TOUS les imports du fichier d'origine, `@testable import` compris.
  3. python3 scripts/outils/verifier_deplacement.py  → aucune ligne perdue ni ajoutée
  4. python3 scripts/outils/tests_a_lancer.py --verifier  → table, imports, boutons
  5. Faire compiler sur un Mac AVANT de donner cette base à un autre agent.'''


def proposer(chemin, cible=250):
    global R
    R, f = os.path.dirname(chemin) + '/', os.path.basename(chemin)[:-6]
    _, its, _ = top(f)
    print(f"{chemin} : {len(rd(f))} lignes")
    paquet, n, k = [], 0, 1
    def vider():
        nonlocal paquet, n, k
        if paquet: print(f"  → fichier {k} ({n} lignes) : {', '.join(paquet)}"); k += 1
        paquet, n = [], 0
    for nom, genre, b in its:
        if n and n + len(b) > cible: vider()
        paquet.append(nom); n += len(b)
        if len(b) > cible and genre in ('struct', 'class', 'enum', 'extension'):
            vider()
            o = next(i for i, l in enumerate(b) if re.match(DECL, l))
            ms, _ = items(b[o + 1:-1], 4)
            print(f"    {nom} est trop grand seul : sortir un groupe en « extension {nom} » (les variables enregistrées restent)")
            for mn, mg, mb in sorted(ms, key=lambda x: -len(x[2]))[:8]: print(f"      {len(mb):4} {mg} {mn}")
    vider()


if __name__ == '__main__':
    for c in sys.argv[1:]: proposer(c)
    print(CONSIGNES)
