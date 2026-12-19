import re
t=open('D:/WoW/World of Warcraft/_forever_/Interface/AddOns/Midas/Prices.lua',encoding='utf8').read()
print(re.findall(r'market = "[^"]*", ts = \d+, day0 = \d+',t))
i=t.index('forever/EU/pve/horde'); j=t.find('market = "',i); t=t[i:j if j>0 else None]
P={int(a):[tuple(map(int,x.split(':'))) for x in b.split(';')] for a,b in re.findall(r'\[(\d+)\] = "([\d:;]+)"',t)}
last=max(x[-1][0] for x in P.values())
def price(i): # median of the last 5 days it was seen, today last
    if i not in P: return None
    v=sorted(p for d,p,n in P[i][-5:]); return v[len(v)//2],P[i][-1][1],last-P[i][-1][0],P[i][-1][2]
if __name__=='__main__':
    R={}
    for a,n,r in re.findall(r'\[(\d+)\] = \{ \d+, "([^"]+)", \{ ([\d, ]+) \}',open('D:/WoW/World of Warcraft/_forever_/Interface/AddOns/ProfessionTooltip/Data/Enchanting.lua',encoding='utf8').read()):
        v=list(map(int,r.split(','))); R[int(a)]=(n,list(zip(v[::2],v[1::2])))
    for s in [1219587,13882,20028,20025,13917,13941,13663,1220624,1248661,20008,20010,13822,13939,1248640,13948,1248645,20013,13887,20023,13935,1219580,1248607,20034,13898,1248805,1248668,23804]:
        n,r=R[s]; c=[(i,q,price(i)) for i,q in r]; print(s,n,'%.1fg'%(sum(q*(p[0] if p else 0) for i,q,p in c)/1e4),[(i,q,p and (p[0]/1e4,p[1]/1e4,p[2],p[3])) for i,q,p in c])
    for k,l in {'Rapidity':[(18332,1),(18335,1),(14344,2),(12938,2)],'Focus':[(18333,1),(18335,1),(14344,4),(12753,2)],'Voracity':[(11754,1),(11737,1),(11951,4),(11563,4)],'kits':[(252487,1),(252488,1),(252462,1),(252463,1),(6043,1),(252452,1)],'BiS':[(252605,1),(252604,1),(252483,1),(252484,1),(18405,1),(252486,1),(252606,1),(252603,1),(273934,1),(273933,1),(273935,1),(1263,1),(23199,1),(14558,1),(1443,1),(19050,1),(12632,1),(15063,1),(15062,1),(252561,1),(279256,1),(16714,1),(12546,1)]}.items():
        print(k,[(i,q,price(i) and (price(i)[0]/1e4,price(i)[1]/1e4,price(i)[2],price(i)[3])) for i,q in l])
