from own import *
a,b=({(s,i):v for s,i,v in json.load(open(f'raidpool_{m}.json'))} for m in('raid','dungeon'))
keep=set(); S={s for s,_ in a}
for s in S:
    for d in (a,b): keep|=set(sorted([k for k in d if k[0]==s],key=lambda k:-d[k])[:7])
json.dump(sorted(keep),open('raidkeep.json','w')); print(len(keep))
for k in sorted(keep): print(k,bis.I[k[1]]['name'],round(a.get(k,-99),1),round(b.get(k,-99),1),'' if bis.I[k[1]].get('sources') else 'OHNE QUELLE')
