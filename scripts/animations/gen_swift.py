# Génère Muscu37/AnimData.swift depuis spec.py (source unique, aussi lue par les contrôles Python)
from spec import S
def num(x): return f"{float(x):g}" if float(x)!=int(x) else f"{int(x)}"
def pt(p): return f"CGPoint(x: {num(p[0])}, y: {num(p[1])})"
def rng(v): return f"({num(v[0])}, {num(v[1])})" if isinstance(v,(list,tuple)) else f"({num(v)}, {num(v)})"
def ikp(t):
    if not t: return "nil"
    return f'IKPath(fr: {pt(t["fr"])}, to: {pt(t["to"])}, abs: {str(bool(t.get("abs"))).lower()}, at: {"nil" if not t.get("at") else chr(34)+t["at"]+chr(34)})'
def prop(p):
    k=p[0]
    if k=="line": return f'.line({pt(p[1])}, {pt(p[2])}, {num(p[3])}, 0x{p[4].lstrip("#")})'
    if k=="cable": return f'.cable({pt(p[1])}, "{p[2]}")'
    if k in ("weight","bar","handle","plate"): return f'.{k}("{p[1]}")'
    if k=="pad": return f'.pad("{p[1]}", {pt(p[2])}, {num(p[3])})'
    if k=="dumbbell": return f'.dumbbell("{p[1]}")'
    if k=="lever": return f'.lever({pt(p[1])}, "{p[2]}", {pt(p[3])}, {num(p[4])}, 0x{p[5].lstrip("#")})'
    if k=="jline": return f'.jline("{p[1]}", {pt(p[2])}, {pt(p[3])}, {num(p[4])}, 0x{p[5].lstrip("#")})'
    raise ValueError(k)
out=["// Généré par scripts/animations/gen_swift.py depuis scripts/animations/spec.py : ne pas modifier à la main.","import CoreGraphics","","extension AnimSpec {","    static let all: [String: AnimSpec] = ["]
for ex,s in S.items():
    a=s.get("a",{})
    angs=", ".join(f'"{k}": {rng(v)}' for k,v in a.items() if v is not None)
    fields=[f'down: {str(s["tempo"]=="down").lower()}',
            f'view: .{s.get("view","side")}',
            f'root: "{s.get("root","")}"',
            f'pos: {pt(s.get("pos",[0,0]))}',
            f'a: [{angs or ":"}]',
            f'armIK: {ikp(s.get("armIK"))}', f'legIK: {ikp(s.get("legIK"))}', f'shIK: {ikp(s.get("shIK"))}',
            f'hipAt: {pt(s["hipAt"]) if s.get("hipAt") else "nil"}',
            f'armRel: {str(bool(s.get("armRel"))).lower()}', f'elbowUp: {str(bool(s.get("elbowUp"))).lower()}', f'both: {str(bool(s.get("both"))).lower()}',
            f'foreScale: {num(s.get("foreScale",1))}',
            f'plate: {num(s["plate"]) if s.get("plate") is not None else "nil"}',
            f'pedal: {("(c: "+pt(s["pedal"]["c"])+", r: "+num(s["pedal"]["r"])+", tours: "+num(s["pedal"]["tours"])+")") if s.get("pedal") else "nil"}',
            f'railThrough: {chr(34)+s["railThrough"]+chr(34) if s.get("railThrough") else "nil"}',
            f'props: [{", ".join(prop(p) for p in s.get("props",[]))}]',
            f'hi: [{", ".join(chr(34)+h+chr(34) for h in s["hi"])}]',
            f'fixed: [{", ".join(chr(34)+h+chr(34) for h in s.get("fixed",[]))}]',
            f'rail: {chr(34)+s["rail"]+chr(34) if s.get("rail") else "nil"}',
            f'vertical: {chr(34)+s["vertical"]+chr(34) if s.get("vertical") else "nil"}',
            f'arm: "{s.get("arm","sagittal")}"', f'minAmp: {num(s.get("minAmp",15))}']
    out.append(f'        "{ex}": AnimSpec(' + ",\n            ".join(fields) + "),")
out += ["    ]","}",""]
open(__import__('os').path.join(__import__('os').path.dirname(__file__), '../../Muscu37/AnimData.swift'),'w').write("\n".join(out))
