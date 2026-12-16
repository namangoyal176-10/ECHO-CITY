import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

root, output=map(Path,sys.argv[1:])
output.mkdir(parents=True,exist_ok=True)
size=(940,710)
def norm(a):
    return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)

def document(name):
    data=(root/name).read_bytes()
    n=struct.unpack_from("<I",data,12)[0]
    return json.loads(data[20:20+n]),data[28+n:]

def orient(q):
    x,y,z,w=q
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
                     [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
                     [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])

def load(name, location=(0,0,0), scale=1., angle=0.):
    d,b=document(name)
    def array(i):
        a=d['accessors'][i]; v=d['bufferViews'][a['bufferView']]
        dtype=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']])
        count={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        return np.ndarray((a['count'],count),dtype,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),
                          strides=(v.get('byteStride',dtype.itemsize*count),dtype.itemsize)).copy()
    world={}
    def node(i,parent):
        n=d['nodes'][i]
        transform=np.eye(4)
        if 'matrix' in n:
            transform=np.array(n['matrix']).reshape(4,4).T
        else:
            transform[:3,:3]=orient(n.get('rotation',[0,0,0,1]))*n.get('scale',[1,1,1])
            transform[:3,3]=n.get('translation',[0,0,0])
        world[i]=parent@transform
        for child in n.get('children',[]):
            node(child,world[i])
    for i in d['scenes'][d.get('scene',0)]['nodes']:
        node(i,np.eye(4))
    tex=[]
    for image in d.get('images',[]):
        v=d['bufferViews'][image['bufferView']]
        offset=v.get('byteOffset',0)
        tex.append(np.asarray(Image.open(io.BytesIO(b[offset:offset+v['byteLength']])).convert('RGB'))/255)
    out=[]
    rotation=orient((0,np.sin(angle/2),0,np.cos(angle/2)))
    for i,mat in world.items():
        n=d['nodes'][i]
        if 'mesh' not in n: continue
        for p in d['meshes'][n['mesh']]['primitives']:
            a=p['attributes']; verts=array(a['POSITION']); normals=array(a['NORMAL'])
            if 'skin' in n:
                skin=d['skins'][n['skin']]
                bind=array(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
                mats=np.stack([world[j]@m for j,m in zip(skin['joints'],bind)])
                j=array(a['JOINTS_0']); w=array(a['WEIGHTS_0'])
                skin_matrix=np.einsum('ijkm,ij->ikm',mats[j],w)
                verts=np.einsum('ijk,ik->ij',skin_matrix[:,:3,:3],verts)+skin_matrix[:,:3,3]
                normals=np.einsum('ijk,ik->ij',skin_matrix[:,:3,:3],normals)
            else:
                verts=verts@mat[:3,:3].T+mat[:3,3]
                normals=normals@np.linalg.inv(mat[:3,:3])
            verts=(verts*scale)@rotation.T+location; normals=norm(normals@rotation.T)
            m=d['materials'][p.get('material',0)]; pbr=m.get('pbrMetallicRoughness',{})
            uv=array(a['TEXCOORD_0']) if 'TEXCOORD_0' in a else np.zeros((len(verts),2))
            color=np.array(pbr.get('baseColorFactor',[1,1,1,1])[:3])
            emissive=np.array(m.get('emissiveFactor',[0,0,0]))
            if m.get('name')=='Helmet - Field Crown': continue
            if m.get('name') in ('Visor Optical Glass','Cyan Signal Lights'):
                color=np.array([.27,.86,1.]); emissive=color*.84
            texture=tex[d['textures'][pbr['baseColorTexture']['index']]['source']] if 'baseColorTexture' in pbr else None
            out.append((verts,normals,uv,array(p['indices']).reshape(-1,3),color,emissive,texture))
    return out

def make_quad(vertices, tint, texture=None, emission=0., repeat=(1.,1.)):
    v=np.array(vertices); n=norm(np.cross(v[1]-v[0],v[2]-v[0]))
    uv=np.array([(0,0),(1,0),(1,1),(0,1)])*repeat
    return (v,np.broadcast_to(n,v.shape),uv,np.array([(0,1,2),(0,2,3)]),np.array(tint),np.array(tint)*emission,texture)

def horizontal(x1,x2,y,z1,z2,tint,texture=None,repeat=(1.,1.)):
    return make_quad([(x1,y,z1),(x1,y,z2),(x2,y,z2),(x2,y,z1)],tint,texture,repeat=repeat)

def box(at,dim,tint,texture=None,emission=0.,repeat=(1.,1.)):
    x,y,z=at; a,b,c=np.array(dim)/2
    v=[(x+dx*a,y+dy*b,z+dz*c) for dx,dy,dz in
       [(-1,1,1),(1,1,1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,-1,-1),(-1,-1,-1)]]
    return [make_quad([v[i] for i in face],tint,texture,emission,repeat) for face in
            [(0,3,2,1),(5,6,7,4),(4,7,3,0),(1,2,6,5),(4,0,1,5),(3,7,6,2)]]

def image(name):
    return np.asarray(Image.open(root/name).convert('RGB'))/255.

def render(name, objects, camera, target, focal, fog=None, ortho=False):
    w,h=size
    y,x=np.indices((h,w),dtype=float)
    eye=np.array(camera); aim=np.array(target)
    forward=norm(aim-eye); right=norm(np.cross(forward,(0,1,0))); up=np.cross(right,forward)
    gradient=np.clip(y/h,0,1)
    color=np.stack([np.clip((.10+.13*gradient)*c,0,1) for c in (.48,.65,1.)],axis=2)
    glow=np.zeros_like(color)
    depth=np.full((h,w),np.inf)
    key=norm(np.array([-.40,.82,.39])); rim=norm(np.array([.62,.48,-.60]))
    warm=norm(np.array([.33,.32,.89]))
    for v,n,uv,faces,tint,emit,tex in objects:
        z=(v-eye)@forward
        value=focal if ortho else focal/np.maximum(.045,z)
        screen=np.column_stack((w*.5+((v-eye)@right)*value,h*.52-((v-eye)@up)*value,z))
        for face in faces:
            a,b,c=screen[face]
            if min(a[2],b[2],c[2])<=.045: continue
            lo=np.maximum(0,np.floor(np.min((a,b,c),axis=0)[:2])).astype(int)
            hi=np.minimum((w-1,h-1),np.ceil(np.max((a,b,c),axis=0)[:2])).astype(int)
            if np.any(lo>hi): continue
            left,top=lo; rr,bb=hi
            sl=np.s_[top:bb+1,left:rr+1]
            den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
            if abs(den)<1.e-8: continue
            px=x[sl]+.5; py=y[sl]+.5
            l=((b[1]-c[1])*(px-c[0])+(c[0]-b[0])*(py-c[1]))/den
            m=((c[1]-a[1])*(px-c[0])+(a[0]-c[0])*(py-c[1]))/den
            mask=(l>=0)&(m>=0)&(1-l-m>=0)
            if not np.any(mask): continue
            coeff=np.column_stack((l[mask],m[mask],1-l[mask]-m[mask]))
            if not ortho:
                coeff=coeff/screen[face,2]
                zz=1/coeff.sum(axis=1)
                coeff*=zz[:,None]
            else:
                zz=coeff@screen[face,2]
            iy,ix=np.nonzero(mask); visible=zz<depth[sl][iy,ix]
            if not np.any(visible): continue
            iy=iy[visible]+top; ix=ix[visible]+left; zz=zz[visible]; coeff=coeff[visible]
            depth[iy,ix]=zz
            vn=norm(coeff@n[face])
            direct=np.maximum(0,vn@key)[:,None]; fill=np.maximum(0,vn@rim)[:,None]
            shade=.35+direct*np.array([.72,.78,.86])+fill*np.array([.18,.38,.47])
            shade+=np.maximum(0,vn@warm)[:,None]*np.array([.32,.20,.12])
            base=tint
            if tex is not None:
                uv0=np.mod(coeff@uv[face],1.)
                row=np.minimum(tex.shape[0]-1,(uv0[:,1]*tex.shape[0]).astype(int))
                col=np.minimum(tex.shape[1]-1,(uv0[:,0]*tex.shape[1]).astype(int))
                base=np.maximum(.002,tex[row,col])**1.17*tint
            rgb=base*shade+emit*.66
            if fog is not None:
                blend=(1-np.exp(-np.maximum(0,zz-4)*.023))[:,None]
                rgb=rgb*(1-blend)+np.array(fog)*blend
            color[iy,ix]=rgb
            glow[iy,ix]=emit*.80
    blur=np.asarray(Image.fromarray(np.uint8(np.clip(glow,0,1)*255)).filter(ImageFilter.GaussianBlur(8)))/255.
    color=np.clip(color+blur*.31,0,None)
    Image.fromarray(np.uint8(np.clip(color**.70,0,1)*255)).save(output/name,optimize=True)

def hero():
    assets=load('hero.glb')
    v=np.concatenate([p[0] for p in assets])
    low,high=v.min(axis=0),v.max(axis=0)
    target=(low+high)/2
    ground=low[1]-.01
    assets.append(horizontal(-3,3,ground,-3,3,(.031,.047,.064)))
    return assets,target,high[1]-low[1]

def street():
    art=[]
    metal=image('metal_plate_Diffuse.jpg')
    wall=image('plastered_wall_Diffuse.jpg')
    road=image('asphalt_floor_Diffuse.jpg')
    paving=image('worn_concrete_floor_Diffuse.jpg')
    amber=(.95,.46,.12); cyan=(.10,.61,.74)
    art.append(horizontal(-4.7,4.7,.025,-34,12.65,(.53,.59,.65),road,(5,29)))
    for side in (-1,1):
        art.append(horizontal(*sorted([side*4.7,side*8.2]),.04,-35,12.65,(.54,.59,.61),paving,(2,24)))
        for z in [-25,-16,-7,2,12,22]:
            tall=6+(int(z*3+99)%13)
            art+=box((side*12,tall/2,z),(8,tall,8),(.51,.56,.65),wall,repeat=(3,3))
            for r in range(1,int(tall/2)):
                for dz in (-2,0,2):
                    tint=(.15,.30,.39) if (r+dz+z)%5 else amber
                    art+=box((side*7.98,r*1.97,z+dz),(.07,1.01,1.01),tint,emission=.18 if tint!=amber else .47)
        for z in (-8.6,1.8,16.5):
            accent=amber if side<0 else cyan
            x=side*7.66
            art+=box((x,2.12,z),(.38,4.23,4.63),(.65,.67,.69),wall)
            art+=box((x-side*.225,1.51,z+.32),(.08,2.56,2.03),(.66,.74,.78),metal)
            art+=box((x-side*.70,3.12,z),(1.63,.23,4.88),(.42,.52,.62),metal)
            art+=box((x-side*1.51,3.04,z),(.07,.085,4.62),accent,emission=.88)
        for z in (-14,-5,4,13):
            art+=box((side*5.8,1.74,z),(.17,3.48,.17),(.30,.37,.43),metal)
            art+=box((side*5.34,3.53,z),(1.06,.13,.36),cyan if side>0 else amber,emission=.91)
        for z in range(-27,16,3):
            art+=box((side*3.1,.048,z),(.08,.014,1.36),(.52,.52,.48))
    art+=load('spacetruck.glb',(-3.25,.32,-9.1),3.8,.08)
    art+=load('cargo_A_packed.glb',(5.95,.028,10.2),1.44,.36)
    art+=load('containers_C.glb',(-6.56,.028,-5.6),1.06,.38)
    art+=load('structure_low.glb',(7.77,0,-5.1),1.35,-1.57)
    art+=box((4.42,4.55,-13.8),(5.90,3.52,.32),(.21,.31,.37),metal)
    art.append(make_quad([(1.625,6.14,-13.62),(7.215,6.14,-13.62),
                          (7.215,2.96,-13.62),(1.625,2.96,-13.62)],(1,.88,.74),image('meridian.jpg'),.09))
    for bx in (2.1,6.7):
        art+=box((bx,1.38,-13.8),(.24,2.76,.27),(.24,.33,.38),metal)
    art+=box((4.42,6.34,-13.58),(5.98,.067,.09),amber,emission=1)
    art+=box((4.42,2.75,-13.58),(5.98,.042,.08),cyan,emission=1)
    art+=box((0,.55,4),(1.7,1.1,1.3),(.31,.41,.46),metal)
    art+=box((0,.91,4),(1.76,.12,1.37),cyan,emission=.63)
    return art

assets,center,height=hero()
render('ECHO-CITY-7F-Raven-offline.png',assets,center+np.array([.94,.12,-3.9]),center,600/height,ortho=True)
render('ECHO-CITY-7F-Meridian-offline.png',street(),(2.2,3.3,13.8),(0,3.55,-14),770,(.045,.065,.092))
