import json,subprocess,re,html
from concurrent.futures import ThreadPoolExecutor
W=json.load(open('wh.json')); ids=[i for s,i in json.load(open('raidkeep.json'))]
def get(i):
    r=subprocess.run(['curl','-s','-m','15',f'https://nether.wowhead.com/forever/tooltip/item/{i}'],capture_output=True,text=True,encoding='utf8').stdout
    try: return json.loads(r)
    except Exception: return None
L=[i for i in ids if str(i) not in W]
with ThreadPoolExecutor(3) as ex:
    for i,d in zip(L,ex.map(get,L)):
        if d and d.get('tooltip'): W[str(i)]=d
json.dump(W,open('wh.json','w')); print('fehlt',[i for i in ids if str(i) not in W])
from own import bis
for i in ids:
    t=html.unescape(re.sub(r'<[^>]+>','|',W.get(str(i),{}).get('tooltip',''))); t=re.sub(r'\|+','|',t)
    by=re.search(r'Dropped by: ?\|?([^|]+)',t); ch=re.search(r'Drop Chance: ?\|?([^|]+)',t)
    so=bis.I[i].get('sources'); extra='' if by else t[-160:]
    if not by or not so: print(i,bis.I[i]['name'],by and by[1],ch and ch[1],bool(so),extra)
print(sum(1 for i in ids if 'Drop Chance' in W[str(i)]['tooltip']))
