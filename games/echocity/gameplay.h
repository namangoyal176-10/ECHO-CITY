#pragma once

#include <lam/three/scene.h>

namespace echo {

inline constexpr lam::three::Vec3 checkpoint{0, 0, 10};

struct OperatorState {
    float health = 100;
    float energy = 100;
    float recovery = 0;
    float jump_buffer = 0;
    float stride = 0;
    float step_distance = 0;
    float landing = 0;
    bool sprinting = false;
    bool exhausted = false;
};

float movement_facing(float facing,lam::three::Vec3 velocity,float seconds);

struct Damage {
    float amount=0;
};
bool apply_damage(OperatorState &state,Damage damage);

struct MovementEvents {
    bool jumped = false;
    bool footstep = false;
    bool landed = false;
    bool respawned = false;
    float impact = 0;
};

MovementEvents update_operator(OperatorState &raven, lam::three::CharacterBody &body,
                               const lam::three::CharacterSettings &settings, lam::three::CharacterInput input,
                               float yaw, float seconds, std::span<const lam::three::Bounds> solids,
                               lam::three::Vec3 respawn = checkpoint, float landing_damage_scale=1.f);

} // namespace echo
