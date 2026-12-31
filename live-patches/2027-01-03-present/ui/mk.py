import re,json,hashlib,base64,os,glob
rd=lambda f:open(f,encoding='utf8',newline='').read(); h=lambda x:hashlib.sha256(x.encode()).hexdigest()
src=rd('base.html'); R=[]
def r(a,b): assert src.count(a)==1,(src.count(a),a[:90]); R.append([a,b])
UI=''.join(rd(x) for x in sorted(glob.glob('ui9*.js')))
exec(rd('ed9.py'))
r('رفيق السرد=Recitation partner|','|'.join(rd('en9.txt').strip().split('\n'))+'|رفيق السرد=Recitation partner|')
inl=lambda t:' '.join(dict.fromkeys("'sha256-"+base64.b64encode(hashlib.sha256(x.encode()).digest()).decode()+"'" for x in re.findall(r'<script>([\s\S]*?)</script>',t)))
q=src; v=re.search(r"var V='(\d{14})'",src).group(0); r(v,"var V='%s'"%os.environ.get('VV','20270101030000'))
for a,b in R: assert q.count(a)==1,(q.count(a),a[:80]); q=q.replace(a,b)
c=inl(src); assert q.count(c)==1; q=q.replace(c,inl(q))
open('new.html','w',encoding='utf8',newline='').write(q); json.dump({'index.html':{'base':h(src),'fin':h(q),'r':R}},open('patch.json','w'),ensure_ascii=False,indent=1); print(h(src)[:12],h(q)[:12],len(q)-len(src))
