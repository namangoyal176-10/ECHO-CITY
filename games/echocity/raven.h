#pragma once

#include "art.h"
#include "character_style.h"
#include "operations.h"
#include "exploration.h"
#include "skeleton.h"

namespace echo {

enum class SuitClip : std::uint8_t { Idle, Walk, Backward, Left, Right, Run, Sprint, Crouch, CrouchWalk,
                                    Jump, Land, Turn, Door, Pickup, Echo, Damage, Defeat, Recover, Climb, Vault, Slide, Dodge, Hack, Shield, Ledge, RoofLand, WeaponHold, WeaponAim, WeaponEquip, WeaponPulse, WeaponPlasma, WeaponEmp, WeaponReload, PlasmaReload, WeaponHolster, Count };

inline constexpr std::array<const char *,static_cast<std::size_t>(SuitClip::Count)> suit_clip_names{
    "idle","walk_forward","walk_backward","strafe_left","strafe_right","run","sprint","crouch","crouch_walk",
    "jump","land","turn","door","pickup","echo","damage","defeat","recover","climb","vault","slide","dodge","hack","shield","ledge","roof_land","weapon_hold","weapon_aim","weapon_equip","weapon_pulse","weapon_plasma","weapon_emp","weapon_reload","plasma_reload","weapon_holster"};

struct LocomotionPose {
    lam::three::Vec3 local_velocity;
    bool grounded=false, crouched=false, sprinting=false;
    float turn_speed=0;
    Traversal traversal=Traversal::Ground;
    bool armed=false,aim=false;
};

SuitClip locomotion_clip(LocomotionPose motion);
float character_heading(float current,float view_yaw,lam::three::Vec3 velocity,float seconds);

class CharacterAnimator {
public:
    bool bind(const SkeletalAsset &asset);
    void signal(SuitClip clip);
    const SkeletonPose &advance(const SkeletalAsset &asset,LocomotionPose motion,float stride,float dt);
    SuitClip locomotion() const { return current_; }
    std::optional<SuitClip> active_gesture() const { return gesture_; }
    void reset();

private:
    std::array<std::size_t,suit_clip_names.size()> clips_{};
    SkeletonPose base_{},source_{},result_{},sample_{};
    float time_=0,blend_=0,gesture_time_=0,weapon_blend_=0;
    SuitClip current_=SuitClip::Idle;
    std::optional<SuitClip> gesture_;
    bool initialized_=false;
};

struct RavenPose {
    lam::three::Vec3 feet;
    float yaw;
    const lam::three::CharacterBody &body;
    const OperatorState &state;
    float dt;
    bool visible;
    float ground;
    Quality quality;
    Traversal traversal=Traversal::Ground;
    bool armed=false,aim=false;
    float distance=0;
};

class Raven {
public:
    bool create(lam::World &world,lam::three::Renderer &renderer,const Art &art);
    void pose(lam::World &world,lam::three::Renderer &renderer,const RavenPose &frame);
    void preview(lam::World &world,lam::three::Renderer &renderer,float yaw,float dt);
    void set_style(CharacterStyle style) { style_=style; }
    void cue(SuitClip clip) { animator_.signal(clip); }
    void reset() { animator_.reset(); }
    void release(lam::World &world,lam::three::Renderer &renderer);
    std::optional<lam::three::Vec3> grip() const { return grip_; }
    bool ready() const { return asset_.has_value(); }
    static constexpr lam::three::Vec3 preview_origin{500,0,500};

private:
    struct Surface {
        lam::Entity entity{};
        lam::three::MeshId mesh{};
        lam::three::Material material;
        std::vector<lam::three::Vertex> indexed;
    };
    void update(lam::World &world,lam::three::Renderer &renderer,const RavenPose &frame,bool preview);

    std::optional<SkeletalAsset> asset_;
    std::vector<Surface> surfaces_;
    CharacterAnimator animator_,preview_animator_;
    CharacterStyle style_{},applied_style_{};
    std::array<Matrix,max_character_joints> matrices_{};
    lam::Entity shadow_{};
    std::optional<std::size_t> hand_;
    std::optional<lam::three::Vec3> grip_;
    float pending_time_=0, previous_yaw_=0, crouch_scale_=1;
    bool skinned_=false, previous_preview_=false, imported_=false;
};

} // namespace echo
