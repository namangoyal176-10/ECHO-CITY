#include "skeleton.h"

#define CGLTF_IMPLEMENTATION
#include <external/cgltf.h>
#undef CGLTF_IMPLEMENTATION

#include <algorithm>
#include <cmath>
#include <memory>

namespace echo {
namespace {
using namespace lam::three;

Vector3 vec(const float *value) { return {value[0],value[1],value[2]}; }
Vec3 to_scene(Vector3 value) { return {value.x,value.y,value.z}; }
Vector3 native(Vec3 value) { return {value.x,value.y,value.z}; }

Matrix matrix(const std::array<float,16> &m) {
    return {m[0],m[4],m[8],m[12],m[1],m[5],m[9],m[13],m[2],m[6],m[10],m[14],m[3],m[7],m[11],m[15]};
}

bool finite(std::span<const float> values) {
    return std::ranges::all_of(values,[](float value){return std::isfinite(value);});
}

const cgltf_accessor *attribute(const cgltf_primitive &primitive,cgltf_attribute_type type) {
    for (const auto &entry:std::span(primitive.attributes,primitive.attributes_count))
        if (entry.type==type && entry.index==0) return entry.data;
    return nullptr;
}

bool read_surface(const cgltf_primitive &primitive,std::size_t joint_count,SkinnedGeometry &surface) {
    const auto *p=attribute(primitive,cgltf_attribute_type_position);
    const auto *n=attribute(primitive,cgltf_attribute_type_normal);
    const auto *j=attribute(primitive,cgltf_attribute_type_joints);
    const auto *w=attribute(primitive,cgltf_attribute_type_weights);
    const auto *uv=attribute(primitive,cgltf_attribute_type_texcoord);
    if (primitive.type!=cgltf_primitive_type_triangles || !p || !n || !j || !w || !primitive.indices ||
        p->type!=cgltf_type_vec3 || n->type!=cgltf_type_vec3 || j->type!=cgltf_type_vec4 ||
        w->type!=cgltf_type_vec4 || n->count!=p->count || j->count!=p->count || w->count!=p->count ||
        p->count==0 || p->count>32768 || primitive.indices->count%3 || primitive.indices->count>196608)
        return false;
    if (primitive.material) {
        const auto &material=*primitive.material;
        if (material.name) surface.material_name=material.name;
        const auto color=[](float c){return static_cast<std::uint8_t>(std::clamp(c,0.f,1.f)*255.f);};
        const auto &pbr=material.pbr_metallic_roughness;
        if (!finite(pbr.base_color_factor) || !finite(material.emissive_factor) ||
            !std::isfinite(pbr.metallic_factor) || !std::isfinite(pbr.roughness_factor)) return false;
        if (material.has_pbr_metallic_roughness)
            surface.material.tint={color(pbr.base_color_factor[0]),color(pbr.base_color_factor[1]),color(pbr.base_color_factor[2])};
        surface.material.emission=std::clamp(*std::ranges::max_element(material.emissive_factor),0.f,1.f);
        surface.material.sheen=material.has_pbr_metallic_roughness ?
            std::clamp(pbr.metallic_factor*(1.f-pbr.roughness_factor)*.45f,0.f,.45f):0.f;
    }
    surface.vertices.resize(p->count);
    for (std::size_t i=0;i<p->count;++i) {
        std::array<float,3> position{},normal{};
        std::array<float,2> tex{};
        auto &vertex=surface.vertices[i];
        if (!cgltf_accessor_read_float(p,i,position.data(),position.size()) ||
            !cgltf_accessor_read_float(n,i,normal.data(),normal.size()) ||
            !cgltf_accessor_read_uint(j,i,vertex.joints.data(),vertex.joints.size()) ||
            !cgltf_accessor_read_float(w,i,vertex.weights.data(),vertex.weights.size()) ||
            (uv && !cgltf_accessor_read_float(uv,i,tex.data(),tex.size())) ||
            !finite(position) || !finite(normal) || !finite(tex)) return false;
        float total=0;
        for (std::size_t k=0;k<vertex.weights.size();++k) {
            if (vertex.joints[k]>=joint_count || !std::isfinite(vertex.weights[k]) || vertex.weights[k]<0)
                return false;
            total+=vertex.weights[k];
        }
        if (!(total>.001f && total<1.01f)) return false;
        for (auto &weight:vertex.weights) weight/=total;
        vertex.bind={to_scene(vec(position.data())),to_scene(vec(normal.data())),tex[0],tex[1]};
    }
    surface.indices.resize(primitive.indices->count);
    for (std::size_t i=0;i<surface.indices.size();++i) {
        const auto index=cgltf_accessor_read_index(primitive.indices,i);
        if (index>=surface.vertices.size()) return false;
        surface.indices[i]=index;
    }
    return !surface.indices.empty();
}

std::optional<AnimationChannel> read_channel(const cgltf_animation_channel &input,std::size_t joint) {
    const auto *sampler=input.sampler;
    if (!sampler || !sampler->input || !sampler->output || sampler->input->count!=sampler->output->count ||
        sampler->input->count==0 || sampler->input->count>4096 || sampler->interpolation==cgltf_interpolation_type_cubic_spline)
        return {};
    AnimationChannel channel{.joint=joint,.property=JointChannel::Rotation,
                             .times={},.values={},.stepped=sampler->interpolation==cgltf_interpolation_type_step};
    if (input.target_path==cgltf_animation_path_type_translation) channel.property=JointChannel::Translation;
    else if (input.target_path==cgltf_animation_path_type_scale) channel.property=JointChannel::Scale;
    else if (input.target_path!=cgltf_animation_path_type_rotation) return {};
    channel.times.resize(sampler->input->count);
    channel.values.resize(sampler->input->count);
    const std::size_t elements=channel.property==JointChannel::Rotation ? 4:3;
    for (std::size_t i=0;i<channel.times.size();++i) {
        std::array<float,4> value{};
        if (!cgltf_accessor_read_float(sampler->input,i,&channel.times[i],1) ||
            !cgltf_accessor_read_float(sampler->output,i,value.data(),elements) ||
            !finite(std::span(value).first(elements)) ||
            !std::isfinite(channel.times[i]) || channel.times[i]<0 || (i && channel.times[i]<=channel.times[i-1]))
            return {};
        if (elements==4) {
            const Vector4 q{value[0],value[1],value[2],value[3]};
            if (QuaternionLength(q)<.1f) return {};
            channel.values[i]=QuaternionNormalize(q);
        } else channel.values[i]={value[0],value[1],value[2],0};
    }
    return channel;
}
}

std::optional<SkeletalAsset> load_skinned_glb(std::span<const unsigned char> bytes) {
    if (bytes.size()<20 || bytes.size()>4*1024*1024 || bytes[0]!='g' || bytes[1]!='l' || bytes[2]!='T' || bytes[3]!='F')
        return {};
    cgltf_options options{};
    cgltf_data *raw{};
    if (cgltf_parse(&options,bytes.data(),bytes.size(),&raw)!=cgltf_result_success) return {};
    const std::unique_ptr<cgltf_data,decltype(&cgltf_free)> document(raw,cgltf_free);
    if (document->buffers_count!=1 || document->buffers[0].uri ||
        cgltf_load_buffers(&options,raw,nullptr)!=cgltf_result_success ||
        cgltf_validate(raw)!=cgltf_result_success || document->skins_count!=1 || document->meshes_count!=1)
        return {};

    SkeletalAsset result;
    const auto &skin=document->skins[0];
    const auto palette=std::span(skin.joints,skin.joints_count);
    if (palette.empty() || palette.size()>max_character_joints ||
        !skin.inverse_bind_matrices || skin.inverse_bind_matrices->count!=palette.size()) return {};
    const auto joint_id=[&](const cgltf_node *node) {
        return std::ranges::find(palette,node)-palette.begin();
    };
    for (std::size_t i=0;i<palette.size();++i) {
        const auto &node=*palette[i];
        const auto parent=node.parent ? joint_id(node.parent):-1;
        if (parent>=static_cast<std::ptrdiff_t>(i) || node.has_matrix || !node.name ||
            !finite(node.translation) || !finite(node.rotation) || !finite(node.scale)) return {};
        JointPose bind{vec(node.translation),{node.rotation[0],node.rotation[1],node.rotation[2],node.rotation[3]},vec(node.scale)};
        std::array<float,16> inverse{};
        if (!cgltf_accessor_read_float(skin.inverse_bind_matrices,i,inverse.data(),inverse.size()) || !finite(inverse))
            return {};
        result.joints.push_back({node.name,static_cast<int>(parent),bind,matrix(inverse)});
        result.bind_pose[i]=bind;
    }
    const auto &mesh=document->meshes[0];
    if (mesh.primitives_count==0 || mesh.primitives_count>16 || document->animations_count>64) return {};
    for (const auto &primitive:std::span(mesh.primitives,mesh.primitives_count)) {
        SkinnedGeometry surface;
        if (!read_surface(primitive,palette.size(),surface)) return {};
        result.surfaces.push_back(std::move(surface));
    }
    for (const auto &animation:std::span(document->animations,document->animations_count)) {
        if (!animation.name || animation.channels_count>max_character_joints*3) return {};
        AnimationClip clip{animation.name,0,{}};
        for (const auto &channel:std::span(animation.channels,animation.channels_count)) {
            const auto joint=static_cast<std::size_t>(joint_id(channel.target_node));
            if (joint>=palette.size()) return {};
            auto track=read_channel(channel,joint);
            if (!track) return {};
            clip.length=std::max(clip.length,track->times.back());
            clip.channels.push_back(std::move(*track));
        }
        if (!(clip.length>0)) return {};
        result.clips.push_back(std::move(clip));
    }
    return result;
}

JointPose blend_joint(const JointPose &a,const JointPose &b,float mix) {
    return {Vector3Lerp(a.translation,b.translation,mix),QuaternionNlerp(a.rotation,b.rotation,mix),
            Vector3Lerp(a.scale,b.scale,mix)};
}

void sample_clip(const SkeletalAsset &asset,std::size_t clip_id,float time,SkeletonPose &pose) {
    pose=asset.bind_pose;
    for (const auto &track:asset.clips[clip_id].channels) {
        const auto next=std::ranges::upper_bound(track.times,time);
        const auto b=std::min(static_cast<std::size_t>(next-track.times.begin()),track.times.size()-1);
        const auto a=next==track.times.end() || b==0 ? b:b-1;
        const float mix=track.stepped || a==b ? 0.f:std::clamp((time-track.times[a])/(track.times[b]-track.times[a]),0.f,1.f);
        auto &joint=pose[track.joint];
        const auto &x=track.values[a],&y=track.values[b];
        if (track.property==JointChannel::Rotation) joint.rotation=QuaternionNlerp(x,y,mix);
        else {
            const Vector3 value{std::lerp(x.x,y.x,mix),std::lerp(x.y,y.y,mix),std::lerp(x.z,y.z,mix)};
            if (track.property==JointChannel::Translation) joint.translation=value;
            else joint.scale=value;
        }
    }
}

void skin_character(const SkeletalAsset &asset,const SkeletonPose &pose,std::span<Matrix> matrices) {
    std::array<Matrix,max_character_joints> model{};
    for (std::size_t i=0;i<asset.joints.size();++i) {
        const auto &p=pose[i];
        const auto &joint=asset.joints[i];
        const Matrix local=MatrixMultiply(MatrixMultiply(MatrixScale(p.scale.x,p.scale.y,p.scale.z),
            QuaternionToMatrix(p.rotation)),MatrixTranslate(p.translation.x,p.translation.y,p.translation.z));
        model[i]=joint.parent<0 ? local:MatrixMultiply(local,model[static_cast<std::size_t>(joint.parent)]);
        matrices[i]=MatrixMultiply(joint.inverse_bind,model[i]);
    }
}

void deform_surface(const SkinnedGeometry &surface,std::span<const Matrix> matrices,
                    std::span<Vertex> indexed,std::span<Vertex> triangles) {
    for (std::size_t i=0;i<surface.vertices.size();++i) {
        const auto &vertex=surface.vertices[i];
        auto result=vertex.bind;
        const Vector3 source=native(result.position),normal=native(result.normal);
        Vector3 position{},direction{};
        unsigned influences=0;
        for (std::size_t j=0;j<vertex.weights.size();++j) {
            if (vertex.weights[j]==0) continue;
            const auto &m=matrices[vertex.joints[j]];
            const auto destination=Vector3Transform(source,m);
            const Vector3 rotated{normal.x*m.m0+normal.y*m.m4+normal.z*m.m8,
                                  normal.x*m.m1+normal.y*m.m5+normal.z*m.m9,
                                  normal.x*m.m2+normal.y*m.m6+normal.z*m.m10};
            position=Vector3Add(position,Vector3Scale(destination,vertex.weights[j]));
            direction=Vector3Add(direction,Vector3Scale(rotated,vertex.weights[j]));
            ++influences;
        }
        result.position=to_scene(position);
        result.normal=to_scene(influences>1 ? Vector3Normalize(direction):direction);
        indexed[i]=result;
    }
    for (std::size_t i=0;i<surface.indices.size();++i) triangles[i]=indexed[surface.indices[i]];
}

} // namespace echo
