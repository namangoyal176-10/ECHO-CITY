"""Bake the pinned Step 7F source meshes into the game's portable GLB subset."""
import argparse
import base64
import io
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image


def read_glb(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + size]), bytearray(data[28 + size:])


class Document:
    def __init__(self, path):
        self.json = json.loads(path.read_bytes())
        uri = self.json["buffers"][0]["uri"]
        self.data = bytearray(base64.b64decode(uri.split(",", 1)[1]) if uri.startswith("data:")
                              else (path.parent / uri).read_bytes())
        for image in self.json.get("images", []):
            if "uri" in image:
                src = path.parent / image.pop("uri")
                image.update(bufferView=self.append(src.read_bytes()), mimeType="image/png")

    def append(self, value):
        self.data.extend(b"\0" * (-len(self.data) % 4))
        offset = len(self.data)
        self.data.extend(value)
        views = self.json.setdefault("bufferViews", [])
        views.append(dict(buffer=0, byteOffset=offset, byteLength=len(value)))
        return len(views)-1

    @staticmethod
    def read(doc, data, index):
        a = doc["accessors"][index]
        v = doc["bufferViews"][a["bufferView"]]
        names = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
        size = names[a["type"]]
        dtype = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        stride = np.dtype(dtype).itemsize
        return np.ndarray((a["count"], size),dtype,buffer=data,
                          offset=v.get("byteOffset", 0)+a.get("byteOffset", 0),
                          strides=(v.get("byteStride", stride*size),stride)).copy()

    def accessor(self, points, name, bounds=False):
        array = np.asarray(points,dtype="<f4")
        acc = self.json["accessors"]
        fields = dict(bufferView=self.append(array.tobytes()), componentType=5126,
                      count=len(array), type=name)
        if bounds:
            fields.update(min=array.min(axis=0).reshape(-1).tolist(),max=array.max(axis=0).reshape(-1).tolist())
        acc.append(fields)
        return len(acc)-1

    def unsigned_accessor(self, values, kind):
        array=np.asarray(values,dtype="<u2")
        accessors=self.json["accessors"]
        accessors.append(dict(bufferView=self.append(array.tobytes()),componentType=5123,count=len(array),type=kind))
        return len(accessors)-1

    def image(self, path, role):
        with Image.open(path) as picture:
            picture.thumbnail((512,512),Image.Resampling.LANCZOS)
            data=io.BytesIO()
            picture.convert("RGB").save(data,"JPEG",quality=83,optimize=True)
        images=self.json.setdefault("images",[])
        images.append(dict(name=role,bufferView=self.append(data.getvalue()),mimeType="image/jpeg"))
        textures=self.json.setdefault("textures",[])
        textures.append(dict(source=len(images)-1))
        return {"index":len(textures)-1}

    def write(self,path):
        d=self.json
        # Retain only referenced payloads after clip filtering and look development.
        access=set()
        for mesh in d["meshes"]:
            for part in mesh["primitives"]:
                access.update(part["attributes"].values())
                if "indices" in part:
                    access.add(part["indices"])
        for skin in d.get("skins",[]):
            access.add(skin["inverseBindMatrices"])
        for clip in d.get("animations",[]):
            for sampler in clip["samplers"]:
                access.update((sampler["input"],sampler["output"]))
        accessors=d["accessors"]
        ids={a:i for i,a in enumerate(sorted(access))}
        d["accessors"]=[accessors[i] for i in sorted(access)]
        for mesh in d["meshes"]:
            for part in mesh["primitives"]:
                part["attributes"]={k:ids[v] for k,v in part["attributes"].items()}
                if "indices" in part:
                    part["indices"]=ids[part["indices"]]
        for skin in d.get("skins",[]):
            skin["inverseBindMatrices"]=ids[skin["inverseBindMatrices"]]
        for clip in d.get("animations",[]):
            for sampler in clip["samplers"]:
                sampler.update(input=ids[sampler["input"]],output=ids[sampler["output"]])
        views=d["bufferViews"]
        owners=d["accessors"]+d.get("images",[])
        binary=bytearray()
        packed={}
        for entry in owners:
            index=entry["bufferView"]
            if index not in packed:
                view=views[index].copy()
                start=view.get("byteOffset",0)
                binary.extend(b"\0"*(-len(binary)%4))
                view["byteOffset"]=len(binary)
                binary.extend(self.data[start:start+view["byteLength"]])
                packed[index]=(len(packed),view)
            entry["bufferView"]=packed[index][0]
        d["bufferViews"]=[pair[1] for pair in packed.values()]
        d["buffers"]=[{"byteLength":len(binary)}]
        d["asset"]["generator"]="ECHOCITY showcase asset packer"
        encoded=json.dumps(d,separators=(",",":")).encode()
        encoded+=b" "*(-len(encoded)%4)
        binary.extend(b"\0"*(-len(binary)%4))
        path.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(encoded)+len(binary))+
                         struct.pack("<I4s",len(encoded),b"JSON")+encoded+
                         struct.pack("<I4s",len(binary),b"BIN\0")+binary)


def multiply(a,b):
    va,vb=a[:3],b[:3]
    return np.r_[a[3]*vb+b[3]*va+np.cross(va,vb),a[3]*b[3]-np.dot(va,vb)]


def inverse(a):
    return a*np.array([-1,-1,-1,1])


def joint_world(nodes, rotations):
    parents={child:i for i,node in enumerate(nodes) for child in node.get("children",[])}
    def world(i):
        local=rotations[i]
        return multiply(world(parents[i]),local) if i in parents else local
    return [world(i) for i in range(len(nodes))]


def select_native(clip, name, joints, nodes, upper=False):
    result={"name":name,"channels":[],"samplers":[]}
    for ch in clip["channels"]:
        index=ch["target"]["node"]
        n=nodes[index]["name"]
        if index not in joints or (upper and (n.startswith(("LowerLeg","UpperLeg","Foot","PT")) or n in {"Root","Body","Hips"})):
            continue
        if n=="Root" and ch["target"]["path"]=="translation":
            continue
        result["channels"].append(dict(target=ch["target"].copy(),sampler=len(result["samplers"])))
        result["samplers"].append(clip["samplers"][ch["sampler"]].copy())
    return result


def detach_wrapper(d, remove=()):
    wrapper=next(n for n in d["nodes"] if n["name"]=="CharacterArmature")
    children=wrapper.pop("children")
    visible=[i for i in children if d["nodes"][i]["name"] not in remove]
    d["scenes"]=[dict(nodes=visible)]
    keep=[]
    for i in visible:
        node=d["nodes"][i]
        if "mesh" in node:
            keep.append(d["meshes"][node["mesh"]])
            node["mesh"]=len(keep)-1
    for i in children:
        if i not in visible:
            d["nodes"][i].pop("mesh",None)
            d["nodes"][i].pop("skin",None)
    d["meshes"]=keep


def hero(source, legacy, output):
    doc=Document(source/"Character.gltf")
    d=doc.json
    detach_wrapper(d,("Sword",))
    old, buffer=read_glb(legacy)
    nodes=d["nodes"]
    joints=d["skins"][0]["joints"]
    clips={a["name"]:a for a in d["animations"]}
    neutral=clips["Idle_Neutral"]
    # Clean the kit's viewport pose. Native motion tracks still supply the full pose per frame.
    for channel in neutral["channels"]:
        target=channel["target"]
        index=target["node"]
        if index in joints and nodes[index]["name"]!="Root":
            sampler=neutral["samplers"][channel["sampler"]]
            nodes[index][target["path"]]=doc.read(d,doc.data,sampler["output"])[0].tolist()
    old_rot=[np.array(n.get("rotation",[0,0,0,1])) for n in old["nodes"]]
    old_world=joint_world(old["nodes"],old_rot)
    native_rot=[np.array(n.get("rotation",[0,0,0,1])) for n in nodes]
    native_world=joint_world(nodes,native_rot)
    facing=np.array([0.,1.,0.,0.])
    mapping={"pelvis":"Body","spine":"Abdomen","chest":"Chest","neck":"Neck","head":"Head"}
    for side in ("L","R"):
        for basic,source_name in (("arm","UpperArm"),("forearm","LowerArm"),("hand","Hand"),
                                  ("thigh","UpperLeg"),("shin","LowerLeg"),("foot","Foot")):
            mapping[f"{basic}.{side}"]=f"{source_name}.{side}"
    lookup={n["name"]:i for i,n in enumerate(nodes)}
    native={"idle":"Idle_Neutral","walk_forward":"Walk","walk_backward":"Run_Back","strafe_left":"Run_Left",
            "strafe_right":"Run_Right","run":"Run","sprint":"Run","door":"Interact","pickup":"Interact",
            "damage":"HitRecieve","defeat":"Death","weapon_hold":"Idle_Gun_Pointing",
            "weapon_aim":"Idle_Gun_Pointing","weapon_pulse":"Gun_Shoot","weapon_plasma":"Gun_Shoot",
            "weapon_emp":"Gun_Shoot","dodge":"Roll"}
    upper={"door","pickup","damage","weapon_hold","weapon_aim","weapon_pulse","weapon_plasma","weapon_emp"}
    result=[]
    for clip in old["animations"]:
        name=clip["name"]
        if name in native:
            result.append(select_native(clips[native[name]],name,joints,nodes,name in upper))
            continue
        adapted={"name":name,"samplers":[],"channels":[]}
        for channel in clip["channels"]:
            old_id=channel["target"]["node"]
            src=old["nodes"][old_id]["name"]
            if src not in mapping:
                continue
            target=lookup[mapping[src]]
            path=channel["target"]["path"]
            if path!="rotation" and not (path=="translation" and src=="pelvis"):
                continue
            sampler=clip["samplers"][channel["sampler"]]
            times=doc.accessor(doc.read(old,buffer,sampler["input"]),"SCALAR",True)
            values=doc.read(old,buffer,sampler["output"])
            if path=="rotation":
                bone_axes=multiply(inverse(native_world[target]),multiply(facing,old_world[old_id]))
                result_values=[multiply(native_rot[target],multiply(bone_axes,
                               multiply(multiply(inverse(old_rot[old_id]),q),inverse(bone_axes)))) for q in values]
            else:
                base=np.array(nodes[target]["translation"])
                delta=values-np.array(old["nodes"][old_id].get("translation",[0.,0.,0.]))
                result_values=base+delta*np.array([-.71,.71,-.71])
            adapted["channels"].append(dict(target=dict(node=target,path=path),sampler=len(adapted["samplers"])))
            adapted["samplers"].append(dict(input=times,output=doc.accessor(result_values,"VEC4" if path=="rotation" else "VEC3"),
                                             interpolation="LINEAR"))
        result.append(adapted)
    d["animations"]=result
    armor=doc.image(source/"metal_plate_Diffuse.jpg","Worn armor albedo")
    normals=doc.image(source/"metal_plate_nor_gl.jpg","Worn armor normal")
    for index,m in enumerate(d["materials"]):
        lookup_color=((.13,.27,.32),(.17,.30,.37),(.36,.44,.53),(.31,.38,.46),(.10,.15,.20))
        if index>=len(lookup_color):
            continue
        m["name"]=["Signal Collar","Chest Laminate","Graphite Ceramic Plating","Sleeve Laminate","Joint Polymer"][index]
        m["pbrMetallicRoughness"]=dict(baseColorFactor=[*lookup_color[index],1.0], metallicFactor=.54 if index<4 else .21,
                                       roughnessFactor=.48 if index<4 else .72)
        if index in (2,3):
            m["pbrMetallicRoughness"]["baseColorTexture"]=armor
            m["normalTexture"]=normals
        if index==0:
            m["emissiveFactor"]=[.018,.10,.14]
    for mesh in d["meshes"]:
        for part in mesh["primitives"]:
            if part["material"] not in (2,3):
                continue
            attributes=part["attributes"]
            coords=doc.read(d,doc.data,attributes["POSITION"])
            normals_=doc.read(d,doc.data,attributes["NORMAL"])
            brightest=np.argmax(np.abs(normals_),axis=1)
            uv=np.asarray([point[[j for j in range(3) if j!=axis]]*3.7 for point,axis in zip(coords,brightest)])
            attributes["TEXCOORD_0"]=doc.accessor(uv,"VEC2")
    # The former Raven's visor, armor-panel seams and boots are fitted onto the
    # imported head and feet. The Quaternius limbs and core silhouette stay intact.
    target_mesh=d["meshes"][-1]
    inverse_bind=doc.read(d,doc.data,d["skins"][0]["inverseBindMatrices"]).reshape(-1,4,4)
    rest=np.linalg.inv(inverse_bind.transpose(0,2,1))
    def accessory(part, faces, transform, bone, material):
        if not len(faces):
            return
        keep,indices=np.unique(faces.reshape(-1),return_inverse=True)
        previous=part["attributes"]
        points=transform(doc.read(old,buffer,previous["POSITION"])[keep])
        directions=doc.read(old,buffer,previous["NORMAL"])[keep]
        directions=directions/np.maximum(np.linalg.norm(directions,axis=1,keepdims=True),1e-9)
        bone_ids=np.zeros((len(keep),4),dtype="<u2")
        bone_ids[:,0]=joints.index(lookup[bone])
        weights=np.zeros((len(keep),4))
        weights[:,0]=1
        attributes={"POSITION":doc.accessor(points,"VEC3",True),"NORMAL":doc.accessor(directions,"VEC3"),
                    "JOINTS_0":doc.unsigned_accessor(bone_ids,"VEC4"),"WEIGHTS_0":doc.accessor(weights,"VEC4"),
                    "TEXCOORD_0":doc.accessor(points[:,[0,1]]*4,"VEC2")}
        target_mesh["primitives"].append(dict(attributes=attributes,indices=doc.unsigned_accessor(indices,"SCALAR"),
                                             material=material,mode=4))
    for part in old["meshes"][0]["primitives"]:
        role=old["materials"][part["material"]]["name"]
        faces=doc.read(old,buffer,part["indices"]).reshape(-1,3)
        if role=="Visor Optical Glass":
            material=len(d["materials"])
            optic=old["materials"][part["material"]].copy()
            optic["emissiveFactor"]=[.08,.72,.94]
            d["materials"].append(optic)
            accessory(part,faces,lambda p:p*np.array([.66,.54,.45])+[0,.404,.003],"Head",material)
        elif role in {"Graphite Ceramic Plating","Brushed Titanium Edge","Cyan Signal Lights"}:
            p=doc.read(old,buffer,part["attributes"]["POSITION"])
            for side,sign in (("L",1),("R",-1)):
                bone=f"Foot.{side}"
                anchor=rest[joints.index(lookup[bone]),:3,3]
                keep=(p[faces,1].max(axis=1)<.23)&(sign*p[faces,0].mean(axis=1)>.045)
                boot_material=2 if role=="Graphite Ceramic Plating" else 3 if role=="Brushed Titanium Edge" else 0
                accessory(part,faces[keep],lambda p: (p-[sign*.150,0,0])*[.66,.59,.60]+[anchor[0],.004,anchor[2]],
                          bone,boot_material)
    doc.write(output)


def robot(source, output, name, palette):
    doc=Document(source/(name+".gltf"))
    d=doc.json
    detach_wrapper(d)
    for i,m in enumerate(d["materials"]):
        old=m.get("pbrMetallicRoughness",{}).get("baseColorFactor",[.6,.6,.6,1])
        optic=m["name"] in ("Eye","Material") and old[0]>.6 and old[1]<.08
        color=palette[0] if old[0]>.7 and old[1]<.5 else palette[1] if old[0]>.1 else (.13,.18,.22)
        m["name"]="Optic" if optic else m["name"]
        m["pbrMetallicRoughness"]=dict(baseColorFactor=[*(palette[2] if optic else color),1.0],
                                       metallicFactor=.68,roughnessFactor=.41)
        if optic:
            m["emissiveFactor"]=list(palette[2])
    d["animations"]=[a for a in d["animations"] if a["name"] in ("Idle","Walk","Run","Attack","Death","Dead")]
    doc.write(output)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path)
    parser.add_argument("kay_glTF",type=Path)
    parser.add_argument("poster",type=Path)
    parser.add_argument("--output",type=Path,default=Path("games/echocity/assets/showcase"))
    parser.add_argument("--legacy",type=Path,default=Path("games/echocity/assets/characters/raven.glb"))
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    hero(args.source,args.legacy,args.output/"hero.glb")
    for name,palette in {
        "Watcher":((.20,.35,.43),(.55,.66,.70),(.24,.77,.91)),
        "Hunter":((.47,.25,.18),(.40,.46,.51),(1,.23,.13)),
        "Sentinel":((.32,.39,.38),(.61,.62,.64),(1,.50,.15)),
        "Stalker":((.26,.24,.39),(.50,.49,.63),(.83,.42,1.0))}.items():
        robot(args.source,args.output/(name.lower()+".glb"),name,palette)
    for name in ("spacetruck","cargo_A_packed","structure_low","basemodule_garage","windturbine_low","containers_C"):
        Document(args.kay_glTF/(name+".gltf")).write(args.output/(name+".glb"))
    for asset in ("asphalt_floor","worn_concrete_floor","metal_plate","plastered_wall"):
        for kind in ("Diffuse","nor_gl","arm"):
            src=args.source/f"{asset}_{kind}.jpg"
            if src.is_file():
                with Image.open(src) as image:
                    image.thumbnail((512,512),Image.Resampling.LANCZOS)
                    image.save(args.output/src.name,quality=84,optimize=True)
    with Image.open(args.poster) as poster:
        poster.convert("RGB").resize((768,384),Image.Resampling.LANCZOS).save(args.output/"meridian.jpg",quality=89,optimize=True)


if __name__=="__main__":
    main()
