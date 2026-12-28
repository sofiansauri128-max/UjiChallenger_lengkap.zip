import json,struct,copy,os,io,numpy as np
from PIL import Image
CT={5126:'<f4',5121:'u1',5123:'<u2'};NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def jk(t):
    h=0
    for c in t.encode():
        h=(h+c)&0xffffffff; h=(h+(h<<10))&0xffffffff; h^=h>>6
    h=(h+(h<<3))&0xffffffff; h^=h>>11; return (h+(h<<15))&0xffffffff
SPEC='%08x'%jk('specsampler')
os.makedirs('../peta',exist_ok=True); used=set()
for f in ['16challenger_hi','16challenger']:
    d=open('_glb/%s.glb'%f,'rb').read(); n=struct.unpack_from('<I',d,12)[0]
    j=json.loads(d[20:20+n]); B=bytearray(d[28+n:]); N=j['nodes']
    def A(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; c=NC[a['type']]
        x=np.frombuffer(bytes(B[v['byteOffset']:v['byteOffset']+v['byteLength']]),CT[a['componentType']],a['count']*c)
        return x.reshape(a['count'],c) if c>1 else x
    def acc(x,like,target):
        while len(B)%4: B.append(0)
        j['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':x.nbytes,**({'target':target} if target else {})}); B.extend(x.tobytes())
        a={k:v for k,v in like.items() if k not in('bufferView','min','max')}; a.update(bufferView=len(j['bufferViews'])-1,count=len(x))
        if 'min' in like: a['min']=x.min(0).reshape(-1).tolist(); a['max']=x.max(0).reshape(-1).tolist()
        j['accessors'].append(a); return len(j['accessors'])-1
    def mat(nd):
        x,y,z,w=nd.get('rotation',[0,0,0,1]); M=np.eye(4)
        M[:3,:3]=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*nd.get('scale',[1,1,1])
        M[:3,3]=nd.get('translation',[0,0,0]); return M
    root=j['scenes'][0]['nodes'][0]; glob={root:np.eye(4)}; par={}
    def walk(i):
        for c in N[i].get('children',[]): par[c]=i; glob[c]=glob[i]@mat(N[c]); walk(c)
    walk(root)
    bones=[i for i,x in enumerate(N) if 'mesh' not in x and i!=root]
    body=[i for i,x in enumerate(N) if x.get('name','').startswith('body_')][0]
    groups={}
    for p in j['meshes'][N[body]['mesh']]['primitives']:
        bi=A(p['attributes']['_BLENDINDICES'])[:,2]; idx=A(p['indices']).reshape(-1,3); tb=bi[idx[:,0]]
        for b in np.unique(tb):
            t=idx[tb==b]; use,inv=np.unique(t,return_inverse=True)
            q={'material':p['material'],'indices':acc(inv.astype('<u2').reshape(-1),j['accessors'][p['indices']],34963),
               'attributes':{k:acc(A(i)[use],j['accessors'][i],34962) for k,i in p['attributes'].items()}}
            groups.setdefault(int(b),[]).append(q)
    for b,prims in groups.items():
        bn=bones[b]; j['meshes'].append({'name':'bagian_'+N[bn]['name'],'primitives':prims})
        M=np.linalg.inv(glob[bn]); 
        R=M[:3,:3]; w=np.sqrt(max(0,1+np.trace(R)))/2; assert w>0.1
        q=[(R[2,1]-R[1,2])/(4*w),(R[0,2]-R[2,0])/(4*w),(R[1,0]-R[0,1])/(4*w),w]
        N.append({'name':'bagian_'+N[bn]['name'],'mesh':len(j['meshes'])-1,'translation':M[:3,3].tolist(),'rotation':[float(v) for v in q]})
        N[bn].setdefault('children',[]).append(len(N)-1)
    N[root]['children'].remove(body) if body in N[root]['children'] else [x.get('children',[]).remove(body) for x in N if body in x.get('children',[])]
    del N[body]['mesh']   # node kosong
    byname={x['name']:i for i,x in enumerate(N)}
    j['animations']=[]
    for name,bone,axis,deg in [('pintu_kiri','door_dside_f',(0,0,1),-65),('pintu_kanan','door_pside_f',(0,0,1),65),('kap','bonnet',(1,0,0),50),('bagasi','boot',(1,0,0),-65)]:
        t=np.linspace(0,1,13).astype('<f4'); s=t*t*(3-2*t); h=np.radians(deg)*s/2
        q=np.column_stack([np.outer(np.sin(h),axis),np.cos(h)]).astype('<f4')
        ti=acc(t,{'componentType':5126,'type':'SCALAR','min':0,'max':0},None); qi=acc(q,{'componentType':5126,'type':'VEC4'},None)
        j['animations'].append({'name':name,'samplers':[{'input':ti,'output':qi}],'channels':[{'sampler':0,'target':{'node':byname[bone],'path':'rotation'}}]})
    print(f,'bagian',len(groups),{N[bones[b]]['name']:N[par[bones[b]]]['name'] for b in groups if any(k in N[bones[b]]['name'] for k in ('door','window','handle','bonnet','boot','steer'))})
    print(' rot setir',N[byname['steeringwheel']]['rotation'])
    # peta kekasaran dari specular
    for m in j['materials']:
        s=m['extras']['textures'].get(SPEC)
        if not s or s in used: continue
        im=[i for i in j['images'] if i['name'].lower()==s.lower()]
        if not im: continue
        v=j['bufferViews'][im[0]['bufferView']]
        g=Image.open(io.BytesIO(bytes(B[v['byteOffset']:v['byteOffset']+v['byteLength']]))).convert('RGB').split()[1]
        g.point(lambda x:int(255-0.75*x)).save('../peta/%s.png'%s.lower()); used.add(s)
    while len(B)%4: B.append(0)
    j['buffers']=[{'byteLength':len(B)}]
    # buang data lama yang tidak dipakai lagi
    live={p['indices'] for m in j['meshes'] if 1 for p in m['primitives']}
    old=[m for m in j['meshes'] if m['name'].startswith('body_')][0]; j['meshes'].remove(old)
    oi=j['meshes']
    for nd in N:
        if 'mesh' in nd: nd['mesh']=[i for i,m in enumerate(oi) if m['name']==nd['name']][0]
    ua=sorted({x for m in oi for p in m['primitives'] for x in [p['indices'],*p['attributes'].values()]}|{x for a in j['animations'] for s in a['samplers'] for x in s.values()})
    am={o:i for i,o in enumerate(ua)}; j['accessors']=[j['accessors'][o] for o in ua]
    for m in oi:
        for p in m['primitives']: p['indices']=am[p['indices']]; p['attributes']={k:am[v] for k,v in p['attributes'].items()}
    for a in j['animations']:
        for s in a['samplers']: s['input']=am[s['input']]; s['output']=am[s['output']]
    uv=sorted({a['bufferView'] for a in j['accessors']}|{i['bufferView'] for i in j['images']}); vm={}; C=bytearray(); vs=[]
    for o in uv:
        v=dict(j['bufferViews'][o])
        while len(C)%4: C.append(0)
        x=B[v['byteOffset']:v['byteOffset']+v['byteLength']]; v['byteOffset']=len(C); C.extend(x); vm[o]=len(vs); vs.append(v)
    for a in j['accessors']+j['images']: a['bufferView']=vm[a['bufferView']]
    while len(C)%4: C.append(0)
    j['bufferViews']=vs; j['buffers']=[{'byteLength':len(C)}]
    js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
    open('../model/%s_anim.glb'%f,'wb').write(struct.pack('<III',0x46546c67,2,28+len(js)+len(C))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(C),0x004e4942)+C)
print('peta',len(used))
