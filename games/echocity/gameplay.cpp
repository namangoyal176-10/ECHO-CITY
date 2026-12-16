#include "gameplay.h"

#include <algorithm>
#include <cmath>
#include <numbers>

namespace echo {
using namespace lam::three;

float movement_facing(float facing,Vec3 velocity,float seconds) {
    if (velocity.x*velocity.x+velocity.z*velocity.z<.045f) return facing;
    constexpr float turn=2.f*std::numbers::pi_v<float>;
    const float desired=std::atan2(-velocity.x,-velocity.z);
    const float max_turn=std::max(0.f,seconds)*11.f;
    return std::remainder(facing+std::clamp(std::remainder(desired-facing,turn),-max_turn,max_turn),turn);
}

bool apply_damage(OperatorState &state,Damage damage) {
    if (!std::isfinite(damage.amount) || damage.amount<=0 || state.health<=0) return false;
    state.health=std::max(0.f,state.health-damage.amount);
    return true;
}

MovementEvents update_operator(OperatorState &raven, CharacterBody &body, const CharacterSettings &settings,
                               CharacterInput input, float yaw, float dt, std::span<const Bounds> solids, Vec3 respawn, float landing_damage_scale) {
    if (dt <= 0) return {};
    raven.jump_buffer = input.jump ? .12f : std::max(0.0f, raven.jump_buffer - dt);
    raven.recovery = std::max(0.0f, raven.recovery - dt);
    raven.landing = std::max(0.0f, raven.landing - dt * 3.8f);
    const Vec3 previous = body.feet;
    const bool was_grounded = body.grounded;
    const float fall_speed = std::max(0.0f, -body.velocity.y) + settings.gravity * dt;
    input.jump = raven.jump_buffer > 0 && was_grounded && !input.crouch;
    input.sprint = input.sprint && was_grounded && !input.crouch && !raven.exhausted && raven.energy > 0;
    step_character(body, settings, input, yaw, dt, solids);

    MovementEvents events;
    events.jumped = input.jump && body.velocity.y > 0;
    if (events.jumped) raven.jump_buffer = 0;
    const Vec3 moved = body.feet - previous;
    const float distance=moved.x==0 && moved.z==0 ? 0.f:std::hypot(moved.x,moved.z);
    raven.sprinting = input.sprint && !body.crouched && body.grounded && distance > 0.01f;
    if (raven.sprinting) {
        raven.energy = std::max(0.0f, raven.energy - 24.f * dt);
        if (raven.energy == 0) raven.exhausted = true;
        raven.recovery = .65f;
    } else if (raven.recovery == 0) {
        raven.energy = std::min(100.f, raven.energy + 19.f * dt);
        if (raven.energy >= 25) raven.exhausted = false;
    }

    if (was_grounded && body.grounded && distance > .0001f) {
        const float spacing = body.crouched ? .49f : raven.sprinting ? 1.02f : .78f;
        raven.stride = std::fmod(raven.stride + distance * std::numbers::pi_v<float> / spacing,
                                 2.f * std::numbers::pi_v<float>);
        raven.step_distance += distance;
        if (raven.step_distance >= spacing) {
            raven.step_distance = std::fmod(raven.step_distance, spacing);
            events.footstep = true;
        }
    } else if (!body.grounded) raven.step_distance = 0;

    if (!was_grounded && body.grounded && fall_speed > 2.4f) {
        events.landed = true;
        events.impact = fall_speed;
        raven.landing = std::clamp(fall_speed * .075f, 0.f, 1.f);
        const float control=input.crouch ? .55f:1.f;
        apply_damage(raven,{std::max(0.f,fall_speed-8.8f)*7.f*control*landing_damage_scale});
    }
    if (body.feet.y < -12.f || raven.health == 0) {
        body = {respawn};
        raven = {};
        events.respawned = true;
    }
    return events;
}

} // namespace echo
