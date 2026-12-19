import os
from own import *
A='/c/'; R=os.path.expanduser('~/Projects/WoW Addons/StormScore/StormScore/')
L=[]; slot=None
for f in('BisData.lua','BisExtra.lua'):
    for l in open(R+f,encoding='utf8'):
        m=re.search(r'key = "(\w+)"',l)
        if m: slot=m[1]
        m=re.search(r'\{ "(\w+)", \{ id = (\d+), dps = ([-\d.]+), aoe = ([-\d.]+)',l)
        if m: L.append((m[1],int(m[2]),float(m[3]),float(m[4]))); continue
        m=re.search(r'\{ id = (\d+), dps = ([-\d.]+), aoe = ([-\d.]+)',l)
        if m: L.append((slot,int(m[1]),float(m[2]),float(m[3])))
def cd(i):
    c=[e['onUse'].get('cooldownMs',0)/1000 for e in bis.I[i].get('itemEffects') or [] if 'onUse' in e]
    return max(c) if c else 0
U=[x for x in L if cd(x[1])]
if __name__=='__main__':
    S0=bis.S; S1=S0.replace('  autocast_other_cooldowns\n',''); assert S1!=S0
    out={}
    SL={'finger':'finger2','trinket':'trinket2'}
    for name,s in(('on',S0),('off',S1)):
        bis.S=s
        for k,v,e in par([('b',NOW,T,40000)]+[(i,{**NOW,SL.get(sl,sl):i},T,15000) for sl,i,_,_ in U]): out[name,k]=v if v else e
    res={}
    for sl,i,r,a in U:
        try: d=(out['on',i]-out['on','b'])-(out['off',i]-out['off','b'])
        except TypeError: d=None; print(out['on',i],out['off',i])
        res[i]=d; print(bis.MODE,sl,i,bis.I[i]['name'],'CD',cd(i),'Liste',r,a,'Anteil Benutzen',d and round(d,1))
    json.dump(res,open(f'onuse_{bis.MODE}.json','w'))
