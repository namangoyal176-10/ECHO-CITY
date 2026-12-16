#pragma once

#include <lam/three/renderer.h>
#include <raymath.h>

#include <array>
#include <optional>
#include <span>
#include <string>
#include <vector>

namespace echo {

inline constexpr std::size_t max_character_joints=64;

struct JointPose {
    Vector3 translation{};
    Quaternion rotation{0,0,0,1};
    Vector3 scale{1,1,1};
};

using SkeletonPose=std::array<JointPose,max_character_joints>;

struct SkeletonJoint {
    std::string name;
    int parent=-1;
    JointPose bind;
    Matrix inverse_bind;
};

enum class JointChannel { Translation, Rotation, Scale };

struct AnimationChannel {
    std::size_t joint=0;
    JointChannel property=JointChannel::Rotation;
    std::vector<float> times;
    std::vector<Vector4> values;
    bool stepped=false;
};

struct AnimationClip {
    std::string name;
    float length=0;
    std::vector<AnimationChannel> channels;
};

struct WeightedVertex {
    lam::three::Vertex bind;
    std::array<unsigned,4> joints;
    std::array<float,4> weights;
};

struct SkinnedGeometry {
    std::string material_name;
    lam::three::Material material;
    std::vector<WeightedVertex> vertices;
    std::vector<std::size_t> indices;
};

struct SkeletalAsset {
    std::vector<SkeletonJoint> joints;
    std::vector<SkinnedGeometry> surfaces;
    std::vector<AnimationClip> clips;
    SkeletonPose bind_pose;
};

std::span<const unsigned char> raven_glb();
std::optional<SkeletalAsset> load_skinned_glb(std::span<const unsigned char> bytes);
void sample_clip(const SkeletalAsset &asset,std::size_t clip,float time,SkeletonPose &pose);
JointPose blend_joint(const JointPose &a,const JointPose &b,float mix);
void skin_character(const SkeletalAsset &asset,const SkeletonPose &pose,std::span<Matrix> matrices);
void deform_surface(const SkinnedGeometry &surface,std::span<const Matrix> matrices,
                    std::span<lam::three::Vertex> indexed,std::span<lam::three::Vertex> triangles);

} // namespace echo
