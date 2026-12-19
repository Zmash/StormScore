from final import *
R=json.load(open('sets.json'))
NE={**ENC,'head':1509,'legs':1509,'wrist':7665,'hands':2563,'feet':8492,'main_hand':7662,'shoulder':0}
def r(n,g,enc=ENC): print(n,{t:round(dps(g,t,15000,enc),1) for t in TAL},'hit',sum(st(i).get('17',0) for i in g.values() if not isinstance(i,(tuple,list))),flush=True)
q=dict(R['quick'],main_hand=13285); r('quick+Slicer',q)
r('quick+Slicer, neue VZ',q,NE)
b=dict(q,head=252605,chest=252483,waist=18405,legs=252486); r('quick + 4 Crafts',b)
b2=dict(b,neck=12103); r('  + Star of Mystaria',b2); r('  neue VZ',b2,NE)
r('alles AH neue VZ',dict(R['quick+buy'],main_hand=13285),NE)
r('jetzt',CUR); r('A Wowhead',A); r('B Wowhead',B)
for s,e in (('head',2543),('head',1509),('head',1506),('hands',931),('hands',2563)):
    print(s,e,round(bonus(q,'hit_rating=20',it=15000,enc={**ENC,s:e})-bonus(q,'hit_rating=20',it=15000,enc={k:v for k,v in ENC.items() if k!=s}),1))
for m in (13285,18538,280018,280056,18420): r(NAME[m],dict(q,main_hand=m))
json.dump(cache,open('cache.json','w'))
