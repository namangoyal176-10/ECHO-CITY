#include "raven.h"
#include "showcase_assets.h"

#include <algorithm>
#include <cmath>
#include <numbers>

namespace echo {
namespace {
using namespace lam::three;
constexpr float turn=2.f*std::numbers::pi_v<float>;

constexpr bool uses_stride(SuitClip clip) {
    return (clip>=SuitClip::Walk && clip<=SuitClip::Sprint) || clip==SuitClip::CrouchWalk;
}

constexpr int gesture_priority(SuitClip clip) {
    if (clip==SuitClip::Defeat || clip==SuitClip::Recover) return 4;
    if (clip==SuitClip::Damage) return 3;
    if (clip==SuitClip::Echo || clip==SuitClip::Hack || clip==SuitClip::Shield) return 2;
    if (clip>=SuitClip::WeaponEquip && clip<SuitClip::Count) return 1;
    if (clip==SuitClip::Door || clip==SuitClip::Pickup || clip==SuitClip::Land || clip==SuitClip::RoofLand) return 1;
    return 0;
}

constexpr std::size_t index(SuitClip clip) { return static_cast<std::size_t>(clip); }

lam::three::Material suit_material(const SkinnedGeometry &surface,lam::three::Material material,CharacterStyle style,bool imported) {
    constexpr std::array accent{Rgb{87,231,250},Rgb{213,129,255},Rgb{255,181,72}};
    constexpr std::array panels{Rgb{54,66,81},Rgb{91,114,132},Rgb{141,113,88}};
    if (surface.material_name=="Cyan Signal Lights" || surface.material_name=="Visor Optical Glass")
        material.tint=accent[style.visor];
    if (imported && surface.material_name=="Visor Optical Glass" && style.helmet==1) {
        material.emission=.49f;
        material.roughness=.27f;
        material.tint=style.visor==0 ? Rgb{202,241,255}:accent[style.visor];
    }
    else if (surface.material_name=="Graphite Ceramic Plating" || surface.material_name.starts_with("Helmet"))
        material.tint=imported ? std::array{Rgb{154,179,201},Rgb{193,225,238},Rgb{237,191,142}}[style.armor]:panels[style.armor];
    return material;
}

bool helmet_visible(std::string_view material,CharacterStyle style) {
    return (material!="Helmet - Survey Crown" || style.helmet==0) &&
           (material!="Helmet - Field Crown" || style.helmet==1);
}
}

SuitClip locomotion_clip(LocomotionPose m) {
    switch (m.traversal) {
        case Traversal::Ladder: return SuitClip::Climb;
        case Traversal::Hang: return SuitClip::Ledge;
        case Traversal::Mantle: case Traversal::Vault: return SuitClip::Vault;
        case Traversal::Slide: return SuitClip::Slide;
        case Traversal::Dodge: return SuitClip::Dodge;
        case Traversal::Ground: break;
    }
    if (!m.grounded) return SuitClip::Jump;
    const float speed2=m.local_velocity.x*m.local_velocity.x+m.local_velocity.z*m.local_velocity.z;
    if (m.crouched) return speed2>.12f ? SuitClip::CrouchWalk:SuitClip::Crouch;
    if (speed2<.12f) return std::abs(m.turn_speed)>1.05f ? SuitClip::Turn:SuitClip::Idle;
    if (m.sprinting && speed2>4.6f*4.6f) return SuitClip::Sprint;
    if (m.local_velocity.z>.24f && m.local_velocity.z>std::abs(m.local_velocity.x)*.78f)
        return SuitClip::Backward;
    if (std::abs(m.local_velocity.x)>-m.local_velocity.z*.96f)
        return m.local_velocity.x<0 ? SuitClip::Left:SuitClip::Right;
    return speed2>3.4f*3.4f ? SuitClip::Run:SuitClip::Walk;
}

float character_heading(float current,float view_yaw,Vec3 velocity,float seconds) {
    seconds=std::clamp(seconds,0.f,.10f);
    const float speed2=velocity.x*velocity.x+velocity.z*velocity.z;
    if (speed2<.045f)
        return std::remainder(current+std::clamp(std::remainder(view_yaw-current,turn),-5.f*seconds,5.f*seconds),turn);
    const auto local=rotate(velocity,{0,-view_yaw,0});
    const float body_yaw=std::atan2(-velocity.x,-velocity.z);
    const float facing=std::remainder(body_yaw-view_yaw,turn);
    // Keep the visor down the view when back-pedalling and allow a small lean into side travel.
    const float focus=speed2>4.7f*4.7f ? facing:local.z>0 ? 0.f:std::clamp(facing,-.43f,.43f);
    const float desired=view_yaw+focus;
    return std::remainder(current+std::clamp(std::remainder(desired-current,turn),-9.f*seconds,9.f*seconds),turn);
}

bool CharacterAnimator::bind(const SkeletalAsset &asset) {
    for (std::size_t i=0;i<suit_clip_names.size();++i) {
        const auto found=std::ranges::find(asset.clips,std::string_view(suit_clip_names[i]),&AnimationClip::name);
        if (found==asset.clips.end()) return false;
        clips_[i]=static_cast<std::size_t>(found-asset.clips.begin());
    }
    reset();
    return true;
}

void CharacterAnimator::reset() {
    initialized_=false;
    gesture_.reset();
    time_=blend_=gesture_time_=weapon_blend_=0;
}

void CharacterAnimator::signal(SuitClip clip) {
    if (!gesture_priority(clip) || (gesture_ && gesture_priority(*gesture_)>gesture_priority(clip))) return;
    gesture_=clip;
    gesture_time_=0;
}

const SkeletonPose &CharacterAnimator::advance(const SkeletalAsset &asset,LocomotionPose motion,float stride,float dt) {
    const auto desired=locomotion_clip(motion);
    dt=std::clamp(dt,0.f,.18f);
    if (!initialized_ || desired!=current_) {
        source_=base_;
        time_=0;
        blend_=initialized_ ? 0.f:1.f;
        current_=desired;
        initialized_=true;
    }
    const auto active=clips_[index(current_)];
    const float length=asset.clips[active].length;
    time_+=dt;
    const float phase=uses_stride(current_) ? std::fmod(std::max(stride,0.f),turn)/turn*length :
        current_==SuitClip::Jump ? std::min(time_,length*.63f):
        current_==SuitClip::Vault || current_==SuitClip::Slide || current_==SuitClip::Dodge ?
        std::min(time_,length):std::fmod(time_,length);
    sample_clip(asset,active,phase,base_);
    if (current_==SuitClip::Turn && motion.turn_speed<0) {
        for (std::size_t i=0;i<asset.joints.size();++i) {
            base_[i].rotation.y=-base_[i].rotation.y;
            base_[i].rotation.z=-base_[i].rotation.z;
        }
    }
    blend_=std::min(1.f,blend_+dt/(motion.traversal==Traversal::Ground ? .17f:.09f));
    if (blend_<1) {
        const float curve=blend_*blend_*(3.f-2.f*blend_);
        for (std::size_t i=0;i<asset.joints.size();++i)
            base_[i]=blend_joint(source_[i],base_[i],curve);
    }
    result_=base_;
    weapon_blend_=std::clamp(weapon_blend_+dt*(motion.armed ? 6.f:-7.f),0.f,1.f);
    if (weapon_blend_>0) {
        const auto hold=clips_[index(motion.aim ? SuitClip::WeaponAim:SuitClip::WeaponHold)];
        sample_clip(asset,hold,0.f,sample_);
        const float blend=weapon_blend_*(motion.sprinting ? .75f:1.f);
        for (const auto &channel:asset.clips[hold].channels) {
            const auto i=channel.joint;
            result_[i].rotation=QuaternionNlerp(result_[i].rotation,sample_[i].rotation,blend);
        }
    }
    if (!gesture_) return result_;
    const auto overlay=clips_[index(*gesture_)];
    const float duration=asset.clips[overlay].length;
    gesture_time_+=dt;
    if (gesture_time_>=duration) {
        gesture_.reset();
        return result_;
    }
    sample_clip(asset,overlay,gesture_time_,sample_);
    const bool full_body=*gesture_==SuitClip::Defeat || *gesture_==SuitClip::Recover || *gesture_==SuitClip::Land || *gesture_==SuitClip::RoofLand;
    const float strength=*gesture_==SuitClip::Defeat ? std::min(gesture_time_/.10f,1.f):
        *gesture_==SuitClip::Recover ? std::min((duration-gesture_time_)/.17f,1.f):
        std::min({gesture_time_/.10f,(duration-gesture_time_)/.16f,1.f});
    // Applying only the animated channels preserves stride under one-handed gestures.
    for (const auto &channel:asset.clips[overlay].channels) {
        const auto i=channel.joint;
        if (channel.property==JointChannel::Rotation) {
            const auto q=full_body || *gesture_>=SuitClip::WeaponEquip ? sample_[i].rotation :
                QuaternionMultiply(result_[i].rotation,QuaternionMultiply(
                    QuaternionInvert(asset.bind_pose[i].rotation),sample_[i].rotation));
            result_[i].rotation=QuaternionNlerp(result_[i].rotation,q,strength);
        } else if (channel.property==JointChannel::Translation) {
            result_[i].translation=Vector3Lerp(result_[i].translation,sample_[i].translation,strength);
        }
    }
    return result_;
}

bool Raven::create(lam::World &world,Renderer &renderer,const Art &art) {
    if (asset_) return true;
    asset_=load_skinned_glb(visual_blob("hero.glb"));
    imported_=asset_.has_value();
    if (!imported_) asset_=load_skinned_glb(raven_glb());
    if (!asset_ || !animator_.bind(*asset_) || !preview_animator_.bind(*asset_)) {
        asset_.reset();
        return false;
    }
    const auto textures=cache_images(renderer,imported_ ? "raven/watchline":"raven/legacy",asset_->images);
    const auto hand=std::ranges::find(asset_->joints,imported_ ? "Hand.R":"hand.R",&SkeletonJoint::name);
    if (hand!=asset_->joints.end()) hand_=static_cast<std::size_t>(hand-asset_->joints.begin());
    skin_character(*asset_,asset_->bind_pose,matrices_);
    for (const auto &skin:asset_->surfaces) {
        auto &surface=surfaces_.emplace_back();
        surface.material=bind_images(skin.material,skin.maps,textures);
        surface.indexed.resize(skin.vertices.size());
        std::vector<Vertex> triangles(skin.indices.size());
        deform_surface(skin,matrices_,surface.indexed,triangles);
        surface.mesh=renderer.add_mesh(triangles,2.46f);
        surface.entity=world.create();
        world.add<Transform3D>(surface.entity);
        world.add<MeshInstance>(surface.entity,MeshInstance{surface.mesh,suit_material(skin,surface.material,style_,imported_),false});
    }
    if (art.shadow.value) {
        shadow_=world.create();
        world.add<Transform3D>(shadow_);
        world.add<MeshInstance>(shadow_,MeshInstance{art.plane,{{255,255,255},art.shadow,1},false,true,true});
    }
    applied_style_=style_;
    return true;
}

void Raven::pose(lam::World &world,Renderer &renderer,const RavenPose &frame) {
    update(world,renderer,frame,false);
}

void Raven::preview(lam::World &world,Renderer &renderer,float yaw,float dt) {
    const CharacterBody stand{.grounded=true};
    const OperatorState player{};
    update(world,renderer,{preview_origin,yaw,stand,player,dt,true,0,Quality::High},true);
}

void Raven::update(lam::World &world,Renderer &renderer,const RavenPose &frame,bool preview) {
    if (!asset_) return;
    const bool switched=preview!=previous_preview_;
    previous_preview_=preview;
    if (!frame.visible) skinned_=false;
    pending_time_+=frame.dt;
    const float yaw_delta=std::remainder(frame.yaw-previous_yaw_,turn);
    previous_yaw_=frame.yaw;
    const auto velocity=rotate(frame.body.velocity,{0,-frame.yaw,0});
    const bool resting=frame.body.grounded && frame.traversal==Traversal::Ground &&
        dot(velocity,velocity)<.09f && std::abs(yaw_delta)<.008f && !animator_.active_gesture();
    const float rate=preview ? 30.f:resting ? 15.f:frame.distance>35 ? 12.f:frame.quality==Quality::Low ? 22.f:
        frame.quality==Quality::Medium ? 30.f:45.f;
    const bool refresh=frame.visible && (!skinned_ || switched || style_.helmet!=applied_style_.helmet || pending_time_+.0001f>=1.f/rate);
    if (refresh) {
        const auto &pose=(preview ? preview_animator_:animator_).advance(*asset_,
            {velocity,frame.body.grounded,frame.body.crouched,frame.state.sprinting,
             switched ? 0.f:yaw_delta/std::max(frame.dt,.016f),frame.traversal,frame.armed,frame.aim},frame.state.stride,pending_time_);
        skin_character(*asset_,pose,matrices_);
        pending_time_=0;
        skinned_=true;
    } else if (!frame.visible && pending_time_>=.08f) {
        animator_.advance(*asset_,{velocity,frame.body.grounded,frame.body.crouched,frame.state.sprinting,0.f,frame.traversal,frame.armed,frame.aim},
                          frame.state.stride,pending_time_);
        pending_time_=0;
    }
    const auto &animation=preview ? preview_animator_:animator_;
    const auto gesture=animation.active_gesture();
    const float flash=gesture==SuitClip::Damage ? 1.f:gesture==SuitClip::Echo ? .60f:0.f;
    const float size=imported_ ? 1.26f:.925f;
    const float mesh_yaw=frame.yaw;
    if (!preview) crouch_scale_=std::lerp(crouch_scale_,frame.body.crouched ? .76f:1.f,
                                         1.f-std::exp(-19.f*std::clamp(frame.dt,0.f,.10f)));
    const float height=preview ? size:size*crouch_scale_;
    grip_.reset();
    if (frame.visible && frame.armed && hand_ && !preview) {
        const auto hand=*hand_;
        const auto bind=MatrixInvert(asset_->joints[hand].inverse_bind);
        const auto p=Vector3Transform({bind.m12,bind.m13,bind.m14},matrices_[hand]);
        grip_=frame.feet+rotate({p.x*size,p.y*height,p.z*size},{0,mesh_yaw,0});
    }
    for (std::size_t i=0;i<surfaces_.size();++i) {
        auto &surface=surfaces_[i];
        const auto &skin=asset_->surfaces[i];
        auto &instance=world.get<MeshInstance>(surface.entity);
        instance.visible=frame.visible && helmet_visible(skin.material_name,style_);
        if (!instance.visible) continue;
        if (refresh) {
            deform_surface(skin,matrices_,surface.indexed,renderer.mesh_vertices(surface.mesh));

        }
        if (applied_style_!=style_ || refresh) {
            instance.material=suit_material(skin,surface.material,style_,imported_);
            if (skin.material.emission>.3f) {
                if (gesture==SuitClip::Damage) instance.material.tint={247,106,109};
                instance.material.emission=std::lerp(instance.material.emission,1.f,flash);
            }
        }
        world.get<Transform3D>(surface.entity)={frame.feet,{0,mesh_yaw,0},{size,height,size}};
    }
    applied_style_=style_;
    if (shadow_) {
        world.get<Transform3D>(shadow_)={{frame.feet.x,frame.ground+.052f,frame.feet.z},{},{1.14f,1,.9f}};
        world.get<MeshInstance>(shadow_).visible=!preview && frame.feet.y-frame.ground<1.8f;
    }
}

void Raven::release(lam::World &world,Renderer &renderer) {
    for (auto &surface:surfaces_) {
        world.destroy(surface.entity);
        renderer.release_mesh(surface.mesh);
    }
    if (shadow_) world.destroy(shadow_);
    shadow_={};
    surfaces_.clear();
    asset_.reset();
    skinned_=false;
}

} // namespace echo
