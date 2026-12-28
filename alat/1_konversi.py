import struct,zlib,io,json,numpy as np
from PIL import Image
U=lambda f,b,o:struct.unpack_from('<'+f,b,o)
def size(f):
    s=sum(((f>>a)&m)<<i for i,(a,m) in enumerate([(27,1),(26,1),(25,1),(24,1),(17,127),(11,63),(7,15),(5,3),(4,1)]))
    return (0x200<<(f&15))*s
class R:
    def __init__(s,p):
        d=open(p,'rb').read(); _,s.ver,sf,gf=U('IIII',d,0)
        x=zlib.decompress(d[16:],-15); n=size(sf); s.s=x[:n]; s.g=x[n:]
    def at(s,p):
        if p>>28==5: return s.s,p&0xfffffff
        if p>>28==6: return s.g,p&0xfffffff
        raise ValueError(hex(p))
    def u(s,f,p): b,o=s.at(p); return U(f,b,o)
    def q(s,p): return s.u('Q',p)[0]
    def raw(s,p,n): b,o=s.at(p); assert o+n<=len(b); return b[o:o+n]
    def str(s,p):
        if not p: return ''
        b,o=s.at(p); return b[o:b.index(b'\0',o)].decode('latin1')
def jk(t):
    h=0
    for c in t.lower().encode():
        h=(h+c)&0xffffffff; h=(h+(h<<10))&0xffffffff; h^=h>>6
    h=(h+(h<<3))&0xffffffff; h^=h>>11; return (h+(h<<15))&0xffffffff
DIFF=jk('diffusesampler'); BUMP=jk('bumpsampler')
def decode(w,h,fmt,r,p):
    cc={0x31545844:(b'DXT1',8),0x33545844:(b'DXT3',16),0x35545844:(b'DXT5',16),0x31495441:(b'ATI1',8),0x32495441:(b'ATI2',16),0x20374342:(b'DX10',16)}
    head=lambda pf,extra=b'':b'DDS '+struct.pack('<7I44x',124,0x1007,h,w,0,0,1)+pf+struct.pack('<5I',0x1000,0,0,0,0)+extra
    if fmt in cc:
        f,bs=cc[fmt]; n=max(1,(w+3)//4)*max(1,(h+3)//4)*bs
        ex=struct.pack('<5I',98,3,0,1,0) if f==b'DX10' else b''
        return Image.open(io.BytesIO(head(struct.pack('<2I4s5I',32,4,f,0,0,0,0,0),ex)+r.raw(p,n))).convert('RGBA')
    if fmt in (21,32): return Image.frombytes('RGBA',(w,h),r.raw(p,w*h*4),'raw','BGRA' if fmt==21 else 'RGBA')
    if fmt==50: return Image.frombytes('L',(w,h),r.raw(p,w*h)).convert('RGBA')
    if fmt==28:
        a=Image.frombytes('L',(w,h),r.raw(p,w*h)); i=Image.new('RGBA',(w,h),'white'); i.putalpha(a); return i
    raise ValueError('format %x'%fmt)
def texdict(r,p,out):
    if not p: return
    arr,n=r.q(p+0x30),r.u('H',p+0x38)[0]
    for i in range(n):
        t=r.q(arr+8*i); name=r.str(r.q(t+0x28)); w,h=r.u('HH',t+0x50); fmt=r.u('I',t+0x58)[0]
        out[name.lower()]=(name,decode(w,h,fmt,r,r.q(t+0x70)))
class GLB:
    def __init__(s):
        s.bin=bytearray(); s.j={'asset':{'version':'2.0'},'accessors':[],'bufferViews':[],'meshes':[],'nodes':[],'materials':[],'images':[],'textures':[],'scenes':[],'scene':0}
        s.tex={}; s.mat={}
    def view(s,b,target=None):
        while len(s.bin)%4: s.bin.append(0)
        v={'buffer':0,'byteOffset':len(s.bin),'byteLength':len(b)}
        if target: v['target']=target
        s.bin+=b; s.j['bufferViews'].append(v); return len(s.j['bufferViews'])-1
    def acc(s,a,norm=False,minmax=False,target=34962):
        ct={'f':5126,'u1':5121,'u2':5123}['f' if a.dtype.kind=='f' else 'u%d'%a.dtype.itemsize]
        d={'bufferView':s.view(a.tobytes(),target),'componentType':ct,'count':len(a),'type':'SCALAR' if a.ndim==1 else 'VEC%d'%a.shape[1]}
        if norm: d['normalized']=True
        if minmax: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
        s.j['accessors'].append(d); return len(s.j['accessors'])-1
    def texture(s,key,T):
        if key not in s.tex:
            name,im=T[key]; b=io.BytesIO(); im.save(b,'PNG')
            s.j['images'].append({'name':name,'mimeType':'image/png','bufferView':s.view(b.getvalue())})
            s.j['textures'].append({'name':name,'source':len(s.j['images'])-1}); s.tex[key]=len(s.j['textures'])-1
        return s.tex[key]
    def node(s,**k):
        s.j['nodes'].append(k); return len(s.j['nodes'])-1
    def child(s,p,c): s.j['nodes'][p].setdefault('children',[]).append(c)
def materials(g,r,sg,T,missing):
    out=[]
    if not sg: return out
    arr,n=r.q(sg+0x10),r.u('H',sg+0x18)[0]
    for i in range(n):
        sh=r.q(arr+8*i); pp=r.q(sh); name=r.u('I',sh+8)[0]; cnt=r.u('B',sh+0x10)[0]; bucket=r.u('B',sh+0x11)[0]
        types=[r.u('B',pp+16*k)[0] for k in range(cnt)]
        hp=pp+16*cnt+16*sum(types)
        tex={}
        for k in range(cnt):
            if types[k]==0:
                dp=r.q(pp+16*k+8)
                if dp: tex[r.u('I',hp+4*k)[0]]=r.str(r.q(dp+0x28))
        key=(name,bucket,tuple(sorted(tex.items())))
        if key not in g.mat:
            d=tex.get(DIFF,''); m={'name':d or 'shader_%08x'%name,'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':0.6},'extras':{'shaderHash':'%08x'%name,'textures':{'%08x'%h:v for h,v in tex.items()}}}
            for h,v in tex.items():
                if h in (DIFF,BUMP):
                    if v.lower() in T:
                        ref={'index':g.texture(v.lower(),T)}
                        if h==DIFF: m['pbrMetallicRoughness']['baseColorTexture']=ref
                        else: m['normalTexture']=ref
                    else: missing.add(v)
            if bucket==1: m['alphaMode']='BLEND'
            elif bucket==3: m['alphaMode']='MASK'
            g.j['materials'].append(m); g.mat[key]=len(g.j['materials'])-1
        out.append(g.mat[key])
    return out
SEM=['POSITION','_BLENDWEIGHTS','_BLENDINDICES','NORMAL','_COLOR0','_COLOR1']+['TEXCOORD_%d'%i for i in range(8)]+['TANGENT','_BINORMAL']
FMT={1:('<f2',2),2:('<f4',1),3:('<f2',4),5:('<f4',2),6:('<f4',3),7:('<f4',4),8:('u1',4),9:('u1',4),10:('i1',4)}
def geometry(g,r,p,stat):
    vb,ib=r.q(p+0x18),r.q(p+0x38)
    stride=r.u('H',vb+8)[0]; data=r.q(vb+0x10); nv=r.u('I',vb+0x18)[0]; info=r.q(vb+0x30)
    flags,st,_,_,types=r.u('IHBBQ',info)
    V=np.frombuffer(r.raw(data,nv*stride),'u1').reshape(nv,stride)
    off=0; att={}
    for i in range(16):
        if not flags>>i&1: continue
        t=(types>>(4*i))&15; dt,c=FMT[t]; nb=np.dtype(dt).itemsize*c
        a=V[:,off:off+nb].copy().view(dt).reshape(nv,c); off+=nb
        if dt=='<f2' or dt=='<f4': a=a.astype('<f4')
        if t==10: a=np.maximum(a.astype('<f4')/127,-1)
        if c==1: a=a[:,0]
        k=SEM[i]
        if k in('NORMAL','TANGENT'):
            a=np.nan_to_num(a); v=a[:,:3]; l=np.linalg.norm(v,axis=1,keepdims=True)
            bad=l[:,0]<1e-6; v=np.where(bad[:,None],[1,0,0],v/np.where(l<1e-6,1,l)).astype('<f4')
            a=v if k=='NORMAL' else np.column_stack([v,np.where(a[:,3]<0,-1,1).astype('<f4')])
        norm=dt=='u1' and k!='_BLENDINDICES'
        att[k]=g.acc(np.ascontiguousarray(a),norm,k=='POSITION')
    assert off==stride,(off,stride)
    ni=r.u('I',ib+8)[0]; idx=np.frombuffer(r.raw(r.q(ib+0x10),ni*2),'<u2')
    assert idx.max()<nv
    stat[0]+=nv; stat[1]+=ni//3
    return {'attributes':att,'indices':g.acc(idx.copy(),target=34963)}
def drawable(g,r,d,mats,bones,parent,lod,label,stat):
    hp=r.q(d+0x50+8*lod)
    if not hp: return 0
    arr,n=r.q(hp),r.u('H',hp+8)[0]; done=0
    for i in range(n):
        m=r.q(arr+8*i); ga,gn=r.q(m+8),r.u('H',m+0x10)[0]; sm=r.q(m+0x20); bind=r.u('I',m+0x28)[0]
        prims=[]
        for k in range(gn):
            pr=geometry(g,r,r.q(ga+8*k),stat)
            si=r.u('H',sm+2*k)[0]
            if si<len(mats): pr['material']=mats[si]
            prims.append(pr)
        if not prims: continue
        bi=bind>>24; skin=(bind>>8)&255
        at=parent
        if at is None: at=bones['root'] if skin or bi>=len(bones['list']) else bones['list'][bi]
        name='%s_%s_%d'%(label,bones['names'].get(at,'mesh'),i)
        g.j['meshes'].append({'name':name,'primitives':prims})
        g.child(at,g.node(name=name,mesh=len(g.j['meshes'])-1)); done+=1
    return done
def skeleton(g,r,sk,rootname):
    root=g.node(name=rootname,rotation=[-0.7071067811865476,0,0,0.7071067811865476])
    B={'root':root,'list':[],'names':{},'tags':{}}
    bp,n=r.q(sk+0x20),r.u('H',sk+0x5e)[0]; par=[]
    for i in range(n):
        b=bp+0x50*i; q=np.array(r.u('4f',b)); q=(q/np.linalg.norm(q)).tolist()
        name=r.str(r.q(b+0x38)); nd=g.node(name=name,rotation=q,translation=list(r.u('3f',b+0x10)),scale=list(r.u('3f',b+0x20)))
        B['list'].append(nd); B['names'][nd]=name; B['tags'][r.u('H',b+0x44)[0]]=nd; par.append(r.u('h',b+0x32)[0])
    for i,p in enumerate(par): g.child(B['list'][p] if p>=0 else root,B['list'][i])
    return B
T0={}
yt=R('16challenger.ytd'); texdict(yt,0x50000000,T0)
for f in ['16challenger','16challenger_hi']:
    r=R(f+'.yft'); base=0x50000000
    main=r.q(base+0x30); sg=r.q(main+0x10); T=dict(T0)
    if sg: texdict(r,r.q(sg+8),T)
    g=GLB(); missing=set(); stat=[0,0]
    for k in T: g.texture(k,T)
    mats=materials(g,r,sg,T,missing)
    others=[('extra%d'%i,r.q(r.q(base+0x38)+8*i)) for i in range(r.u('I',base+0x48)[0])]
    if r.q(base+0xf8): others.append(('cloth',r.q(base+0xf8)))
    kids=[]; lg=r.q(base+0xf0)
    if lg:
        lod1=r.q(lg+0x10); ca=r.q(lod1+0xd0); cn=r.u('B',lod1+0x11d)[0]
        for i in range(cn):
            c=r.q(ca+8*i); tag=r.u('H',c+0x12)[0]
            for k,o in (('child',0xa0),('damaged',0xa8)):
                if r.q(c+o): kids.append(('%s%d'%(k,i),r.q(c+o),tag,k))
    for lod,ln in enumerate(['High','Med','Low','VLow']):
        for dmg in (False,True):
            B=skeleton(g,r,r.q(main+0x18),'%s_%s%s'%(f,ln,'_damaged' if dmg else ''))
            count=0
            if not dmg:
                count+=drawable(g,r,main,mats,B,None,lod,'body',stat)
                for label,d in others:
                    s2=r.q(d+0x10); count+=drawable(g,r,d,materials(g,r,s2,T,missing) if s2 else mats,B,None,lod,label,stat)
            for label,d,tag,k in kids:
                if (k=='damaged')!=dmg: continue
                s2=r.q(d+0x10); m2=materials(g,r,s2,T,missing) if s2 and r.u('H',s2+0x18)[0] else mats
                count+=drawable(g,r,d,m2,B,B['tags'].get(tag,B['root']),lod,label,stat)
            if count: g.j['scenes'].append({'name':ln+('_damaged' if dmg else ''),'nodes':[B['root']]})
    # drop unused skeleton copies
    keep=[]; 
    def walk(i):
        keep.append(i)
        for c in g.j['nodes'][i].get('children',[]): walk(c)
    for s in g.j['scenes']: walk(s['nodes'][0])
    mp={o:n for n,o in enumerate(keep)}
    g.j['nodes']=[g.j['nodes'][o] for o in keep]
    for nd in g.j['nodes']:
        if 'children' in nd: nd['children']=[mp[c] for c in nd['children']]
    for s in g.j['scenes']: s['nodes']=[mp[i] for i in s['nodes']]
    while len(g.bin)%4: g.bin.append(0)
    g.j['buffers']=[{'byteLength':len(g.bin)}]
    js=json.dumps(g.j,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
    out='_glb/%s.glb'%f
    open(out,'wb').write(struct.pack('<III',0x46546c67,2,28+len(js)+len(g.bin))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(g.bin),0x004e4942)+g.bin)
    print(f,[s['name'] for s in g.j['scenes']],'v,t',stat,'tex',len(T),'mat',len(g.j['materials']),'missing',missing)
