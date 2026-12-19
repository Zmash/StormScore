import json,subprocess,time,re,html,os
from concurrent.futures import ThreadPoolExecutor
M=json.load(open('meas.json')); ids=sorted({int(i) for d in M.values() for i in d['items']})
W=json.load(open('wh.json')) if os.path.exists('wh.json') else {}
def get(i):
    for p in ('forever','classic'):
        r=subprocess.run(['curl','-s','-m','15',f'https://nether.wowhead.com/{p}/tooltip/item/{i}'],capture_output=True,text=True,encoding='utf8').stdout
        try:
            d=json.loads(r)
            if d.get('tooltip'): d['p']=p; return d
        except Exception: pass
L=[i for i in ids if str(i) not in W]
with ThreadPoolExecutor(3) as ex:
    for i,d in zip(L,ex.map(get,L)):
        if d: W[str(i)]=d
json.dump(W,open('wh.json','w')); print(len(ids),len(W),'fehlt',[i for i in ids if str(i) not in W])
for i,d in W.items():
    t=html.unescape(re.sub(r'<[^>]+>','|',d['tooltip'])); t=re.sub(r'\|+','|',t)
    b=re.search(r'Binds when (equipped|picked up|used)',t); rq=re.findall(r'Requires\s*\|?(?!Level)[^|]+(?:\|[^|]*)?',t); cl=re.search(r'Classes:\s*\|?[^|]+',t)
    d2=re.search(r'Dropped by: ?\|?([^|]+)',t); dc=re.search(r'Drop Chance: ?\|?([^|]+)',t)
    print(i,d['name'],'|',d['p'],'|',b and b[1],'|',rq,'|',cl and cl[0],'|',d2 and d2[1],dc and dc[1])
