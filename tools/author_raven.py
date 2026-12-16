"""Author Raven's original game-ready GLB. Run with Python 3.10 or Blender's Python.

Optionally run with Blender --background --python tools/author_raven.py to create
the same GLB and inspect the exported armature and keyframes in a Blender scene.
"""
import json
import math
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "games/echocity/assets/characters/raven.glb"
TAU = 2 * math.pi

bones = []
def bone(name, parent, x, y, z):
    bones.append((name, parent, (x, y, z)))

bone("pelvis", None, 0, .965, 0)
bone("spine", "pelvis", 0, 1.12, .012)
bone("chest", "spine", 0, 1.33, .025)
bone("neck", "chest", 0, 1.58, .024)
bone("head", "neck", 0, 1.65, .015)
for side, s in (("L", -1), ("R", 1)):
    bone(f"arm.{side}", "chest", .237*s, 1.477, .009)
    bone(f"forearm.{side}", f"arm.{side}", .291*s, 1.246, .029)
    bone(f"hand.{side}", f"forearm.{side}", .327*s, 1.03, .014)
    bone(f"thigh.{side}", "pelvis", .113*s, .962, .013)
    bone(f"shin.{side}", f"thigh.{side}", .122*s, .542, -.018)
    bone(f"foot.{side}", f"shin.{side}", .126*s, .129, .029)

ids = {item[0]: i for i, item in enumerate(bones)}
centers = {item[0]: item[2] for item in bones}

def sub(a, b):
    return tuple(x-y for x, y in zip(a, b))

def unit(a):
    magnitude = math.sqrt(sum(v*v for v in a))
    return tuple(v/magnitude for v in a) if magnitude else (0, 1, 0)

def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])

materials = [
    ("Woven Ballistic Fabric", (.085, .111, .143), .10, .88, (0, 0, 0)),
    ("Graphite Ceramic Plating", (.21, .258, .316), .54, .41, (0, 0, 0)),
    ("Brushed Titanium Edge", (.38, .48, .57), .66, .32, (0, 0, 0)),
    ("Cyan Signal Lights", (.10, .84, .96), .15, .29, (.10, .77, .88)),
    ("Visor Optical Glass", (.14, .56, .70), .42, .20, (.11, .48, .61)),
    ("Helmet - Survey Crown", (.24, .32, .39), .61, .43, (0, 0, 0)),
    ("Helmet - Field Crown", (.22, .28, .34), .55, .48, (0, 0, 0)),
]
geometry = [[] for _ in materials]

def weights(primary, secondary=None, amount=0):
    return ((ids[primary], ids[secondary] if secondary else 0, 0, 0), (1-amount, amount, 0, 0))

def add_surface(material, vertices, faces, joints):
    normals = [[0., 0., 0.] for _ in vertices]
    for a, b, c in faces:
        n = cross(sub(vertices[b], vertices[a]), sub(vertices[c], vertices[a]))
        for vertex in (a, b, c):
            normals[vertex] = [x+y for x, y in zip(normals[vertex], n)]
    geometry[material].append((vertices, [unit(n) for n in normals], faces, joints))

def loft(material, joint, rings, sides=12, blend=None, exponent=1.0):
    """Cross sections from bottom to top, with skinned overlap around joints."""
    points, influence, faces = [], [], []
    for y, x, z, width, depth in rings:
        for j in range(sides):
            angle = TAU * j/sides
            c, s = math.cos(angle), math.sin(angle)
            points.append((x+width*math.copysign(abs(c)**exponent,c), y,
                           z+depth*math.copysign(abs(s)**exponent,s)))
            hint = blend(y) if blend else None
            influence.append(weights(joint,*hint) if hint else weights(joint))
    for row in range(len(rings)-1):
        for j in range(sides):
            a, b = row*sides+j, row*sides+(j+1)%sides
            faces.extend(((a,a+sides,b+sides),(a,b+sides,b)))
    top = (len(rings)-1)*sides
    faces.extend((0,i,i+1) for i in range(1,sides-1))
    faces.extend((top,top+i+1,top+i) for i in range(1,sides-1))
    add_surface(material,points,faces,influence)

def pod(material, joint, x,y,z, w,h,d, sides=10, exponent=.78):
    loft(material,joint,[(y-h,x,z,w*.53,d*.54),(y-.59*h,x,z,w*.94,d*.96),
        (y+.29*h,x,z,w,d),(y+h,x,z,w*.56,d*.60)],min(sides,9),exponent=exponent)

def ribbon(material,joint,points,thickness):
    # Front-facing inset seam following the shell's contour.
    verts = [(x,y+offset,z) for x,y,z in points for offset in (-thickness,thickness)]
    faces = [(a,b,c) for i in range(len(points)-1)
             for a,b,c in [(2*i,2*i+1,2*i+2),(2*i+2,2*i+1,2*i+3)]]
    add_surface(material,verts,faces,[weights(joint)]*len(verts))

# Flexible inner suit crosses every major articulation, with hard shells layered above it.
loft(0,"spine",[(.8,0,.013,.158,.113),(.96,0,.012,.186,.123),
    (1.12,0,0,.156,.113),(1.31,0,.005,.202,.143),(1.48,0,.016,.218,.139),
    (1.552,0,.018,.135,.084)],16,
    lambda y: ("pelvis",.55) if y<1 else ("chest",.6) if y>1.29 else None,.83)
pod(1,"pelvis",0,.968,-.015,.198,.126,.14,14)
for y,w,z in [(1.08,.161,-.10),(1.137,.162,-.116),(1.194,.176,-.132)]:
    pod(1,"spine",0,y,z,w,.032,.05,12)
loft(1,"chest",[(1.2,0,-.095,.135,.056),(1.27,0,-.103,.182,.077),
    (1.401,0,-.094,.217,.078),(1.49,0,-.060,.174,.069),(1.55,0,-.036,.111,.046)],14,exponent=.58)
for s in (-1,1):
    pod(2,"chest",s*.126,1.398,-.153,.063,.061,.032)
    ribbon(3,"chest",[(s*.035,1.375,-.181),(s*.105,1.407,-.184),(s*.169,1.415,-.153)],.006)
    pod(1,"pelvis",s*.16,.95,-.011,.051,.081,.088)
pod(2,"pelvis",0,1.0,-.145,.069,.035,.022)
pod(3,"pelvis",0,1.003,-.168,.039,.008,.008)
pod(0,"neck",0,1.587,.012,.092,.076,.084)
loft(1,"head",[(1.594,0,-.029,.079,.081),(1.628,0,-.026,.104,.127),
    (1.694,0,.009,.135,.151),(1.773,0,.017,.141,.143),
    (1.831,0,.032,.121,.12),(1.876,0,.032,.077,.085),(1.884,0,.029,.048,.055)],18,exponent=.87)
visor=[(-.122,1.713,-.053),(-.105,1.728,-.105),(-.063,1.738,-.137),
       (0,1.736,-.151),(.063,1.738,-.137),(.105,1.728,-.105),(.122,1.713,-.053)]
ribbon(4,"head",visor,.018)
ribbon(3,"head",[(x,y+.012,z-.003) for x,y,z in visor],.004)
pod(2,"head",0,1.648,-.127,.061,.027,.027,10)
for s in (-1,1):
    pod(0,"head",s*.119,1.729,.022,.038,.056,.064)
    pod(2,"head",s*.147,1.72,.029,.014,.036,.037)
    pod(3,"head",s*.159,1.715,.011,.005,.015,.014)
pod(5,"head",0,1.833,-.079,.116,.034,.097,14,.67)
pod(6,"head",0,1.814,-.071,.132,.028,.100,14,.56)
pod(1,"chest",0,1.398,.197,.172,.168,.106,14,.58)
pod(2,"chest",0,1.420,.287,.091,.106,.026,10,.55)
for s in (-1,1):
    pod(1,"chest",s*.124,1.404,.266,.063,.133,.048,10)
    pod(3,"chest",s*.122,1.411,.314,.013,.074,.010,8)
pod(2,"chest",0,1.548,.214,.054,.040,.027,10)

for side, s in (("L",-1),("R",1)):
    arm, fore, hand, thigh, shin, foot = [f"{part}.{side}" for part in
        ("arm","forearm","hand","thigh","shin","foot")]
    loft(0,arm,[(1.207,.29*s,.029,.061,.062),(1.245,.29*s,.027,.074,.073),
        (1.369,.265*s,.016,.081,.082),(1.49,.231*s,.01,.093,.100),
        (1.558,.224*s,.008,.067,.074)],12,
        lambda y: (fore,.48) if y<1.25 else ("chest",.22) if y>1.5 else None)
    pod(1,arm,.270*s,1.477,.012,.110,.100,.132,14,.60)
    pod(2,arm,.309*s,1.495,.015,.072,.064,.103,12,.67)
    ribbon(3,arm,[(s*.244,1.48,-.115),(s*.288,1.467,-.120),(s*.337,1.446,-.095)],.006)
    loft(0,fore,[(1.004,.328*s,.015,.044,.051),(1.086,.319*s,.013,.056,.060),
        (1.178,.304*s,.022,.077,.076),(1.246,.289*s,.027,.069,.071),
        (1.278,.284*s,.026,.06,.059)],12,
        lambda y: (arm,.43) if y>1.225 else (hand,.32) if y<1.055 else None)
    pod(1,fore,.326*s,1.138,.018,.068,.101,.085,12,.68)
    pod(2,fore,.349*s,1.126,-.040,.049,.077,.045,10)
    pod(3,fore,.347*s,1.152,-.082,.026,.023,.007,8)
    pod(0,hand,.326*s,.984,.002,.050,.067,.053)
    pod(2,hand,.343*s,.984,-.036,.046,.047,.022)
    # Three articulated-looking finger channels and an opposable thumb.
    for i in range(3):
        pod(0,hand,(.305+i*.020)*s,.930+i*.003,-.009,.011,.028,.022,6)
    pod(1,hand,.291*s,.973,-.028,.019,.034,.022,8)
    loft(0,thigh,[(.506,.123*s,-.016,.072,.067),(.569,.122*s,-.019,.080,.078),
        (.745,.117*s,-.012,.099,.109),(.93,.111*s,.008,.102,.106),
        (1.012,.108*s,.010,.081,.093)],12,
        lambda y: (shin,.47) if y<.571 else ("pelvis",.31) if y>.93 else None)
    pod(1,thigh,.128*s,.759,-.070,.086,.153,.061,12,.70)
    pod(2,thigh,.154*s,.771,-.117,.040,.091,.022,10)
    pod(1,shin,.124*s,.547,-.081,.083,.074,.057,12,.71)
    pod(3,shin,.125*s,.549,-.135,.029,.009,.008,8)
    loft(0,shin,[(.10,.126*s,.029,.056,.059),(.195,.125*s,.027,.060,.069),
        (.347,.123*s,.033,.082,.085),(.51,.122*s,.002,.077,.074),
        (.58,.121*s,-.019,.063,.06)],12,
        lambda y: (thigh,.38) if y>.51 else (foot,.4) if y<.17 else None)
    pod(1,shin,.127*s,.339,-.031,.074,.147,.063,12,.71)
    pod(2,shin,.128*s,.347,-.085,.038,.103,.021,10)
    pod(1,foot,.125*s,.089,-.036,.080,.087,.147,14,.68)
    pod(0,foot,.125*s,.037,-.044,.086,.034,.154,12,.67)
    pod(2,foot,.123*s,.077,-.142,.072,.035,.056,10,.70)
    pod(3,foot,.123*s,.079,-.194,.045,.007,.011,8)

def clip(name,length,loop,frame_pose):
    frames=9 if loop or name=="hack" else 5
    times=[length*i/(frames-1) for i in range(frames)]
    return name, times, [frame_pose(i/(frames-1)) for i in range(frames)]

def idle(t):
    wave=math.sin(TAU*t)
    return {"pelvis": (0,0,.02*wave,0,.011*wave,0), "chest": (.03*wave,0,-.024*wave),
            "head": (-.021*wave,.044*math.sin(TAU*t),0), "arm.L": (0,0,-.068),
            "arm.R": (0,0,.068), "forearm.L": (-.12,0,0), "forearm.R": (-.12,0,0)}

def gait(t,strength,direction=1,sideways=0,crouch=False):
    phase=TAU*t
    swing=math.sin(phase)*strength
    base=-.145 if crouch else -.012 if strength<.75 else -.025
    pose={"pelvis": (0,.075*math.sin(phase),-.06*sideways,0,base+.022*abs(math.cos(phase)),0),
          "spine": (-.24 if crouch else -.12*strength,0,.06*sideways),
          "chest": (-.06*strength,-.104*math.sin(phase),0),
          "head": (.15 if crouch else .06*strength,.036*sideways,0)}
    for side, s in (("L",-1),("R",1)):
        offset=s*swing
        pose[f"thigh.{side}"]=((.59 if crouch else .02)-offset*direction,0,sideways*(.18*s+offset*.64))
        pose[f"shin.{side}"]=((-.90 if crouch else -.13)-max(0,offset)*(.75 if crouch else 1.0),0,0)
        pose[f"foot.{side}"]=((.27 if crouch else .08)+max(0,offset)*.40,0,sideways*.09)
        pose[f"arm.{side}"]=(offset*.72*direction+(.38 if crouch else -.05),0,s*(.1+.045*strength))
        pose[f"forearm.{side}"]=(.48 if crouch else .22+strength*.58,0,0)
    return pose

def gesture(t,name):
    rise=math.sin(math.pi*t)
    if name=="weapon_holster":
        pose=gesture(1-t,"weapon_equip")
        pose["arm.R"]=(1.09-1.05*t,0,.17+.13*t)
        return pose
    if name in ("weapon_hold","weapon_aim","weapon_equip","weapon_pulse","weapon_plasma","weapon_emp","weapon_reload","plasma_reload"):
        hold={"chest":(-.08,-.12,0),"arm.R":(1.04,0,.16),"forearm.R":(.38,0,-.22),
              "arm.L":(1.19,-.22,-.11),"forearm.L":(.58,.15,.35),"hand.R":(-.19,0,.05),"hand.L":(.12,0,0)}
        if name=="weapon_aim":
            hold.update({"arm.R":(1.34,0,.11),"forearm.R":(.12,0,-.16),
                         "arm.L":(1.40,-.23,-.10),"forearm.L":(.35,.12,.40)})
        if name=="weapon_equip":
            raise_arm=min(1,t*1.7)
            hold.update({"arm.R":(.42+raise_arm*.65,0,.35-.18*raise_arm),"forearm.R":(.31+raise_arm*.09,0,-.19)})
        if name in ("weapon_pulse","weapon_plasma","weapon_emp"):
            recoil={"weapon_pulse":.16,"weapon_plasma":.37,"weapon_emp":.24}[name]*rise
            hold.update({"arm.R":(1.13+recoil,0,.15),"forearm.R":(.29+recoil*.65,0,-.20),
                         "arm.L":(1.23+recoil*.5,-.18,-.11),"chest":(-.09+recoil*.42,-.13,0)})
        if name in ("weapon_reload","plasma_reload"):
            hold.update({"arm.R":(1.04-.34*rise,0,.17+.14*rise),"forearm.R":(.37+.38*rise,0,-.23),
                         "arm.L":(1.12-.62*rise,-.29,-.25),"forearm.L":(.55+.44*rise,.13,.35),
                         "chest":(-.11,-.17*rise,0)})
            if name=="plasma_reload":
                hold["hand.L"]=(.52*rise,-.38*rise,0)
        return hold
    if name in ("climb","ledge"):
        wave=math.sin(TAU*t)
        pose={"pelvis": (0,0,0,0,.024*wave,0),"spine":(-.17,0,0),"head":(.21,0,0)}
        for side, sign in (("L",-1),("R",1)):
            stride=sign*wave if name=="climb" else .07*sign*wave
            pose[f"arm.{side}"]=(2.11+.36*stride,0,sign*.23)
            pose[f"forearm.{side}"]=(.48-.40*stride,0,0)
            pose[f"thigh.{side}"]=(.46+.39*stride,0,sign*.10)
            pose[f"shin.{side}"]=(-.51-.43*max(0,stride),0,0)
        return pose
    if name in ("vault","slide","dodge","roof_land"):
        depth={"vault":.23,"slide":.39,"dodge":.20,"roof_land":.27}[name]
        lean={"vault":.77,"slide":.47,"dodge":.51,"roof_land":.40}[name]
        return {"pelvis": (0,0,.28*rise if name=="dodge" else 0,0,-depth*rise,0),
                "spine": (-lean*rise,0,0),"head":(.20*rise,0,0),
                "thigh.L": (1.24*rise,0,0),"thigh.R":(.6*rise,0,0),
                "shin.L":(-1.43*rise,0,0),"shin.R":(-.97*rise,0,0),
                "foot.L":(.28*rise,0,0),"foot.R":(.43*rise,0,0),
                "arm.L":(1.63*rise,0,-.32*rise),"arm.R":(.94*rise,0,.30*rise)}
    if name=="hack":
        return {"head":(-.23*rise,0,0),"chest":(-.26*rise,-.1*rise,0),
                "arm.L":(.91*rise,0,-.21*rise),"forearm.L":(.78*rise,0,0),
                "arm.R":(1.21*rise,0,.24*rise),"forearm.R":(.67*rise,0,0),
                "hand.R":(.28*math.sin(TAU*2*t)*rise,0,0)}
    if name=="shield":
        return {"chest":(.12*rise,0,0),"arm.L":(1.16*rise,0,-.46*rise),
                "arm.R":(1.07*rise,0,.42*rise),"forearm.L":(.91*rise,0,0),
                "forearm.R":(.85*rise,0,0)}
    if name=="jump":
        return {"pelvis": (0,0,0,0,-.075*rise,0), "spine": (-.24*rise,0,0),
                "thigh.L": (.75*rise,0,0),"thigh.R": (.36*rise,0,0),
                "shin.L": (-.92*rise,0,0),"shin.R": (-.63*rise,0,0),
                "arm.L": (.58*rise,0,-.22*rise),"arm.R":(.37*rise,0,.20*rise)}
    if name=="land":
        return {"pelvis": (0,0,0,0,-.19*rise,0),"spine":(-.34*rise,0,0),
                "thigh.L":(.58*rise,0,0),"thigh.R":(.58*rise,0,0),
                "shin.L":(-.92*rise,0,0),"shin.R":(-.92*rise,0,0),
                "foot.L":(.36*rise,0,0),"foot.R":(.36*rise,0,0)}
    if name=="turn":
        return {"pelvis": (0,.28*rise,0),"chest":(0,.27*rise,0),"head":(0,.38*rise,0),
                "foot.L":(.14*rise,.28*rise,0),"foot.R":(.11*rise,.16*rise,0)}
    if name=="defeat":
        return {"pelvis": (-.70*t,0,-.55*t,0,-.55*t,-.12*t),"spine":(-.54*t,0,0),
                "head":(-.46*t,0,0),"thigh.L":(.75*t,0,0),"thigh.R":(.92*t,0,0),
                "shin.L":(-1.32*t,0,0),"shin.R":(-1.14*t,0,0),
                "arm.L":(.55*t,0,-.84*t),"arm.R":(.52*t,0,.65*t)}
    if name=="recover":
        return gesture((1-t)**1.5,"defeat")
    if name=="damage":
        return {"spine": (.37*rise,-.31*rise,.21*rise),"head":(.37*rise,-.39*rise,0),
                "arm.L":(.28*rise,0,-.28*rise),"arm.R":(.37*rise,0,.28*rise)}
    if name=="pickup":
        return {"spine":(-.53*rise,0,.12*rise),"head":(-.22*rise,0,0),
                "arm.R":(.55*rise,0,-.08*rise),"forearm.R":(.2*rise,0,0),"hand.R":(.34*rise,0,0)}
    if name=="door":
        return {"chest":(-.12*rise,-.26*rise,0),"arm.R":(1.23*rise,0,.13*rise),
                "forearm.R":(.38*rise,0,-.11*rise),"hand.R":(-.26*rise,0,0)}
    return {"head":(0,-.31*rise,0),"chest":(0,-.26*rise,0),
            "arm.L":(1.17*rise,0,-.37*rise),"forearm.L":(.87*rise,0,.4*rise),
            "hand.L":(.37*rise,0,0)}

clips=[clip("idle",3.2,True,idle),clip("walk_forward",.9,True,lambda t:gait(t,.49)),
       clip("walk_backward",1,True,lambda t:gait(t,.44,-1)),
       clip("strafe_left",.95,True,lambda t:gait(t,.34,.29,-1)),
       clip("strafe_right",.95,True,lambda t:gait(t,.34,.29,1)),
       clip("run",.70,True,lambda t:gait(t,.71)),clip("sprint",.58,True,lambda t:gait(t,.94)),
       clip("crouch",1.7,True,lambda t:gait(t,0,1,0,True)),
       clip("crouch_walk",1.18,True,lambda t:gait(t,.31,1,0,True))]
clips += [clip(name,length,False,lambda t,n=name:gesture(t,n)) for name,length in
          [("jump",.78),("land",.28),("turn",.38),("door",.64),("pickup",.69),
           ("echo",.75),("damage",.43),("defeat",.75),("recover",.70),
           ("vault",.52),("slide",.56),("dodge",.24),("hack",1.05),("shield",.66),("roof_land",.40)]]
clips += [clip(name,length,True,lambda t,n=name:gesture(t,n))
          for name,length in [("climb",.87),("ledge",1.4)]]

clips += [clip(name,length,False,lambda t,n=name:gesture(t,n)) for name,length in
          [("weapon_hold",1.0),("weapon_aim",1.0),("weapon_equip",.42),("weapon_pulse",.18),
           ("weapon_plasma",.55),("weapon_emp",.70),("weapon_reload",1.15),("plasma_reload",1.48),("weapon_holster",.36)]]

def quat(euler):
    cx,cy,cz = (math.cos(v/2) for v in euler)
    sx,sy,sz = (math.sin(v/2) for v in euler)
    return (sx*cy*cz-cx*sy*sz, cx*sy*cz+sx*cy*sz,
            cx*cy*sz-sx*sy*cz, cx*cy*cz+sx*sy*sz)

def export():
    blob=bytearray()
    views=[]
    accessors=[]
    def accessor(values,kind,code,component,target=None,limits=False):
        count=len(values)
        values=[(x,) if not isinstance(x,(list,tuple)) else x for x in values]
        while len(blob)%4:
            blob.append(0)
        offset=len(blob)
        row=struct.Struct("<"+code*len(values[0]))
        for value in values:
            blob.extend(row.pack(*value))
        view={"buffer":0,"byteOffset":offset,"byteLength":len(blob)-offset}
        if target:
            view["target"]=target
        views.append(view)
        result={"bufferView":len(views)-1,"componentType":component,"count":count,"type":kind}
        if limits:
            result.update(min=[min(v) for v in zip(*values)],max=[max(v) for v in zip(*values)])
        accessors.append(result)
        return len(accessors)-1

    nodes=[{"name":"RavenMesh","mesh":0,"skin":0}]
    matrices=[]
    for name,parent,at in bones:
        nodes.append({"name":name,"translation":sub(at,centers[parent]) if parent else at})
        x,y,z=at
        matrices.append((1,0,0,0,0,1,0,0,0,0,1,0,-x,-y,-z,1))
    for name,parent,_ in bones:
        if parent:
            nodes[ids[parent]+1].setdefault("children",[]).append(ids[name]+1)

    primitives=[]
    for material,parts in enumerate(geometry):
        pos,norm,joints,blend,indices=[],[],[],[],[]
        for points,normals,faces,influences in parts:
            indices.extend(len(pos)+a for face in faces for a in face)
            pos.extend(points)
            norm.extend(normals)
            joints.extend(i[0] for i in influences)
            blend.extend(i[1] for i in influences)
        primitives.append({"material":material,"indices":accessor(indices,"SCALAR","H",5123,34963),
            "attributes":{"POSITION":accessor(pos,"VEC3","f",5126,34962,True),
                "NORMAL":accessor(norm,"VEC3","f",5126,34962),
                "JOINTS_0":accessor(joints,"VEC4","B",5121,34962),
                "WEIGHTS_0":accessor(blend,"VEC4","f",5126,34962)}})

    animation=[]
    for name,times,poses in clips:
        track={"name":name,"samplers":[],"channels":[]}
        clock=accessor(times,"SCALAR","f",5126,limits=True)
        def channel(joint,path,output):
            track["channels"].append({"sampler":len(track["samplers"]),
                                      "target":{"node":ids[joint]+1,"path":path}})
            track["samplers"].append({"input":clock,"output":output,"interpolation":"LINEAR"})
        for joint in sorted({k for p in poses for k in p},key=ids.get):
            values=[pose.get(joint,(0,0,0)) for pose in poses]
            if any(any(v[:3]) for v in values):
                channel(joint,"rotation",accessor([quat(v[:3]) for v in values],"VEC4","f",5126))
            if any(len(v)>3 and any(v[3:]) for v in values):
                skeleton=bones[ids[joint]]
                base=sub(skeleton[2],centers[skeleton[1]]) if skeleton[1] else skeleton[2]
                points=[tuple(a+b for a,b in zip(base,v[3:])) if len(v)>3 else base for v in values]
                channel(joint,"translation",accessor(points,"VEC3","f",5126))
        animation.append(track)

    skin={"joints":list(range(1,len(nodes))),"skeleton":1,
          "inverseBindMatrices":accessor(matrices,"MAT4","f",5126)}
    gltf={"asset":{"version":"2.0","generator":"ECHO CITY original Raven authoring tool"},
        "scene":0,"scenes":[{"nodes":[0,1]}],"nodes":nodes,"skins":[skin],"meshes":[{"name":"Raven","primitives":primitives}],
        "animations":animation,"bufferViews":views,"accessors":accessors,"buffers":[{"byteLength":len(blob)}],
        "materials":[{"name":name,"emissiveFactor":emission,"pbrMetallicRoughness":{
            "baseColorFactor":[*color,1],"metallicFactor":metal,"roughnessFactor":rough}}
            for name,color,metal,rough,emission in materials]}
    data=json.dumps(gltf,separators=(",",":")).encode()
    data+=b" "*(-len(data)%4)
    blob.extend(b"\0"*(-len(blob)%4))
    length=12+8+len(data)+8+len(blob)
    OUTPUT.write_bytes(struct.pack("<III",0x46546c67,2,length)+struct.pack("<II",len(data),0x4e4f534a)+
                       data+struct.pack("<II",len(blob),0x004e4942)+blob)
    triangles=sum(len(part[2]) for group in geometry for part in group)
    print(f"{OUTPUT}: {len(bones)} joints, {triangles} triangles, {len(animation)} clips, {length} bytes")

if __name__ == "__main__":
    export()
    if "--blend" in sys.argv:
        import bpy
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(OUTPUT))
        bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT.with_suffix(".blend")))
