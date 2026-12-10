import json, math
CM=(16.0,-2.0); A=-0.4
eu=(math.cos(A), math.sin(A)); ev=(-math.sin(A), math.cos(A))
def W(u,v,y):
    return [round(CM[0]+u*eu[0]+v*ev[0],2), y, round(CM[1]+u*eu[1]+v*ev[1],2)]
def ell(rx,rz,h,e): return {"c":list(CM),"r":[rx,rz],"rot":A,"h":h,"edge":e}
P={"blobs":[
  {"c":list(CM),"r":[41,29],"rot":A},
  {"c":[-34,12],"r":[22,14],"rot":-0.3},
  {"c":[-54,6],"r":[8,6],"rot":0.5},
 ],
 "plateaus":[ell(31,18,5,0.03),ell(22,12.5,5,0.045),ell(14,7.5,5,0.07),ell(5.5,3.5,5,0.12)],
 "routes":[], "marks":[], "chasms":[],
 "bays":[{"c":[-9,32],"r":[14,9.5],"rot":0.12}]}
S=[-50,0,8]
B1=[-21,0,12]; C1=W(14,22.5,0); P0=W(28,15,0); P1=W(18,11.5,5)
E1=W(-24,-8,5); Q1=W(-10,14,5); F=W(-3,9.7,10); L1=W(-16,-3,10); L2=W(-15,4,10)
R=W(20,1.5,10); X2=W(9.5,-14.6,5); X1=W(0.5,-14.8,5); U2=W(11,2,15); H=W(-10.5,0,15); V1=W(-3,0,20); G=W(2,0,20)
R_=P["routes"]
B=[-26,0,19.3]; PL=[5.5,0,24.8]; M=[12,0,22.2]
R_.append({"pts":[S,[-43,0,14],[-36,0,10],[-30,0,15],B]})
R_.append({"pts":[B,[-22,0.9,27.8],[-10,0.9,30.6],[0,0.9,30.2],[5,0.9,28.6],PL],"pier":True})
R_.append({"pts":[PL,M],"spacing":99})
R_.append({"pts":[B,[-19.5,0,17.2],[-13,0,19.4],[-7,0,18.6],[-1,0,20.6],[5,0,21.4],M]})
R_.append({"pts":[M,[21,0,20.6],[30,0,17.2],[37.7,0,13.3],[43.1,0,8.2],P0]})
R_.append({"pts":[P0,P1],"spacing":99})
R_.append({"pts":[P1,W(25,7,5),W(28,0,5),W(25,-6,5),W(17,-11.5,5),X2]})
R_.append({"pts":[X2,X1],"spacing":99})
R_.append({"pts":[X1,W(-6,-14.8,5),W(-17,-11.5,5),E1]})
R_.append({"pts":[E1,W(-27.5,0,5),W(-24.5,7,5),W(-19,11.5,5),Q1]})
R_.append({"pts":[Q1,F],"spacing":99})
R_.append({"pts":[E1,L1],"spacing":99})
R_.append({"pts":[L1,L2],"spacing":99})
R_.append({"pts":[L2,F],"spacing":99,"bridge":True})
R_.append({"pts":[F,W(6,9.6,10),W(14,7,10),R]})
R_.append({"pts":[R,U2],"spacing":99})
R_.append({"pts":[U2,W(8,-3.8,15),W(2,-5.3,15),W(-5,-4.5,15),H]})
R_.append({"pts":[H,V1],"spacing":99})
R_.append({"pts":[V1,G],"spacing":99})
mid=[(L2[0]+F[0])/2,(L2[2]+F[2])/2]
P["chasms"]=[{"c":mid,"r":[4.5,4.0],"depth":12}]
P["marks"]=[mid]
RV=[W(5,-9.8,10),W(5,-11.5,10),W(5,-13.5,5),W(5,-16.2,5),W(5.5,-19,0),W(6.5,-23,0),W(8,-27,0),W(9,-33,0)]
P["rivers"]=[{"pts":[[p[0],p[2]] for p in RV],"w":2.4}]
json.dump(P,open('plan2.json','w'),indent=1)
json.dump({"S":S,"B1":B1,"C1":C1,"P0":P0,"P1":P1,"E1":E1,"Q1":Q1,"F":F,"L1":L1,"L2":L2,"R":R,"U2":U2,"H":H,"V1":V1,"G":G,"chasm":mid},open('pts.json','w'))

# ── GDScript 로 내보내기 ──
def v3(p): return "Vector3(%g, %g, %g)" % (p[0], p[1], p[2])
lines=[]
for r in R_:
    extra=""
    if r.get("pier"): extra+=', "pier": true'
    if r.get("bridge"): extra+=', "bridge": true'
    if r.get("spacing"): extra+=', "spacing": 99.0'
    lines.append('\t\t\t{"pts": [%s]%s},' % (", ".join(v3(p) for p in r["pts"]), extra))
open('routes.gd.txt','w').write("\n".join(lines))
def sp(u,v): p=W(u,v,0); return "Vector2(%g, %g)"%(p[0],p[2])
open('helpers.txt','w').write(json.dumps({"rv":P["rivers"],"chasm":P["chasms"],"blobs":P["blobs"],"plateaus":P["plateaus"]}))
