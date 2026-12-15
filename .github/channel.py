"""Common, network-free package policy. Never execute a candidate."""
import hashlib, json, re, sys, zipfile
from pathlib import Path as P

def require(ok, why):
    if not ok: raise ValueError(why)

def load(p): return json.loads(p.read_bytes())
def encode(obj): return json.dumps(obj,ensure_ascii=False,separators=(',',':')).encode()
def digest(data): return hashlib.sha256(data).hexdigest()
def ver(s):
    require(re.fullmatch(r'(?:0|[1-9]\d{0,4})(?:\.(?:0|[1-9]\d{0,4})){2}',s,re.ASCII),'invalid version')
    v=tuple(map(int,s.split('.')))
    require(max(v)<65535,'version too high')
    return v

def index(m):
    found=set()
    entries={}
    for f in m['files']:
        k=f['path']
        require(re.fullmatch(r'Icarus/[\w ./-]+',k) and k.casefold() not in found and
                all(x and x==x.strip() and not x.endswith('.') for x in k.split('/')),k)
        found.add(k.casefold())
        entries[k]=f['sha256'].lower()
    return entries

def changes(a,b):
    # Only this audited full-installer migration includes new runtimes/settings.
    def fp(m):return digest(encode([m['files'],m['mods']]))
    migration=(a['version']=='1.5.2' and b['version']=='1.5.3' and
               fp(a)=='eb2a86c448fb6b819956104d8d9b04b23e5605963f94392faeee26e6c56dfd91' and
               fp(b)=='df26c669217682a1463acb10f38b1142a146e94f69249500fe0e11c0f320f40b')
    for k in set(a)|set(b):
        if k=='mods' and migration:continue
        if k not in ('files','version','clientRevision','modVersions','pakSha256','baseTranslationSha256'):
            require(a.get(k)==b.get(k),'manual migration required: '+k)
    x,y=index(a),index(b)
    require(x.keys()<=y.keys(),'file deletion requires migration')
    result=[]
    for k,h in y.items():
        if x.get(k)==h: continue
        require(migration or re.fullmatch(r'Icarus/(Content/Paks/[Mm]ods/[\w.-]+\.pak|Binaries/Win64/ue4ss/Mods/[\w.-]+/(?:[\w .-]+/)*[\w .-]+\.(?:lua|png|dll|js|cjs))',k,re.I)
            and not re.search('config|setting|userdata',P(k).name,re.I),'not patchable: '+k)
        result.append(dict(path=k,before=x.get(k,''),after=h))
    require(0<len(result)<=2048,'expected 1..2048 changes')
    return result

def checkzip(path,meta,content,entries):
    require(path.stat().st_size<=80000000,'archive too large')
    with zipfile.ZipFile(path) as z:
        names=z.namelist()
        require(len(names)==len(entries)+1 and set(names)=={meta}|{'payload/'+k for k in entries},'archive inventory')
        require(sum(e.file_size for e in z.infolist())<=512*1024**2 and z.getinfo(meta).file_size<1024**2,'archive limits')
        require(json.loads(z.read(meta))==content,'manifest mismatch')
        for k,h in entries.items():
            name='payload/'+k
            require(z.getinfo(name).file_size<=256*1024**2 and digest(z.read(name))==h,k)

def verify(base,d):
    history=load(base/'catalog.json')
    current=load(base/'latest.json')
    new=load(d/'catalog.json')
    meta=load(d/'latest.json')
    a,b=history[-1],new[-1]
    require((a['version'],a['clientRevision'])==(current['version'],current['revision']),'stale baseline')
    require((b['version'],b['clientRevision'],b['gameDataSha256'].lower())==(meta['version'],meta['revision'],meta['gameDataSha256']),'target')
    require(len(encode(new))<1900000,'catalog needs compaction')
    if new==history:
        require(meta==current,'unexpected feed change')
    else:
        require(new[:-1]==history and ver(b['version'])>ver(a['version']),'non-append update')
        require((meta['fromVersion'],meta['fromRevision'])==(a['version'],a['clientRevision']),'wrong source')
        require(meta['build']==current['build']+1 and b['clientRevision']=='ci-'+str(meta['build']),'wrong revision')
        delta=changes(a,b)
        p=d/('Icarus-client-%d.zip'%meta['build'])
        require(meta['sha256']==digest(p.read_bytes()),'patch hash')
        checkzip(p,'changes.json',delta,{e['path']:e['after'] for e in delta})
    full=d/('ICARUS-ClientPack-%s-161510.zip'%b['version'])
    checkzip(full,'package-manifest.json',b,index(b))
    print('PASS full package and channel',b['version'],meta['build'])

if __name__=='__main__': verify(P(sys.argv[1]),P(sys.argv[2]))
