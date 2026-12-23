#include <lam/three/scene.h>

#include <algorithm>
#include <cmath>
#include <numbers>

namespace lam::three {
namespace {

Bounds body_bounds(Vec3 feet, float radius, float height) {
    return {feet + Vec3{-radius, 0, -radius}, feet + Vec3{radius, height, radius}};
}

std::array<float, 3> coordinates(Vec3 v) { return {v.x, v.y, v.z}; }

float sweep(Bounds body, int axis, float distance, std::span<const Bounds> solids) {
    if (distance == 0) return 0;
    const auto from = coordinates(body.min);
    const auto to = coordinates(body.max);
    const int transverse_a = (axis + 1) % 3;
    const int transverse_b = (axis + 2) % 3;
    for (const Bounds solid : solids) {
        const auto low = coordinates(solid.min);
        const auto high = coordinates(solid.max);
        constexpr float slop = 0.0001f;
        // Shared stair and floor edges can differ by a few floating-point units.
        if (to[transverse_a] <= low[transverse_a]+slop || from[transverse_a] >= high[transverse_a]-slop ||
            to[transverse_b] <= low[transverse_b]+slop || from[transverse_b] >= high[transverse_b]-slop) continue;
        if (distance > 0 && to[axis] <= low[axis] + slop)
            distance = std::min(distance, std::max(0.0f, low[axis] - to[axis]));
        if (distance < 0 && from[axis] >= high[axis] - slop)
            distance = std::max(distance, std::min(0.0f, high[axis] - from[axis]));
    }
    return distance;
}

// Segment/slab intersection. A value of 1 means no obstruction before the endpoint.
float camera_fraction(Vec3 start, Vec3 offset, Bounds bounds) {
    const auto origin = coordinates(start);
    const auto direction = coordinates(offset);
    const auto faces_min=coordinates(bounds.min), faces_max=coordinates(bounds.max);
    const auto low = coordinates(bounds.min - Vec3{0.12f, 0.12f, 0.12f});
    const auto high = coordinates(bounds.max + Vec3{0.12f, 0.12f, 0.12f});
    float near = 0;
    float far = 1;
    for (int axis = 0; axis < 3; ++axis) {
        if (std::abs(direction[axis]) < 0.00001f) {
            if (origin[axis] < low[axis] || origin[axis] > high[axis]) return 1;
            continue;
        }
        const float a = (low[axis] - origin[axis]) / direction[axis];
        const float b = (high[axis] - origin[axis]) / direction[axis];
        near = std::max(near, std::min(a, b));
        far = std::min(far, std::max(a, b));
        if (near > far) return 1;
    }
    if (near==0.f) {
        // A shoulder can start inside the padding next to a jamb or wall.
        // Let it move away from the solid while retaining the buffered hit on entry.
        for (int axis=0;axis<3;++axis) {
            if ((origin[axis]<faces_min[axis] && direction[axis]<=0.f) ||
                (origin[axis]>faces_max[axis] && direction[axis]>=0.f)) return 1.f;
        }
    }
    return near;
}

} // namespace

Vec3 normalized(Vec3 vector) {
    const float length_squared = dot(vector, vector);
    return length_squared > 0 ? vector * (1.0f / std::sqrt(length_squared)) : Vec3{};
}

Vec3 rotate(Vec3 v, Vec3 radians) {
    const float sx = std::sin(radians.x), cx = std::cos(radians.x);
    const float sy = std::sin(radians.y), cy = std::cos(radians.y);
    const float sz = std::sin(radians.z), cz = std::cos(radians.z);
    const Vec3 x{v.x, cx * v.y - sx * v.z, sx * v.y + cx * v.z};
    const Vec3 y{cy * x.x + sy * x.z, x.y, -sy * x.x + cy * x.z};
    return {cz * y.x - sz * y.y, sz * y.x + cz * y.y, y.z};
}

std::array<Vertex, 36> unit_box() {
    struct Face { Vec3 normal, right, up; };
    constexpr Face faces[] = {
        {{ 1, 0, 0}, {0, 0,-1}, {0, 1, 0}}, {{-1, 0, 0}, {0, 0, 1}, {0, 1, 0}},
        {{ 0, 1, 0}, {1, 0, 0}, {0, 0,-1}}, {{ 0,-1, 0}, {1, 0, 0}, {0, 0, 1}},
        {{ 0, 0, 1}, {1, 0, 0}, {0, 1, 0}}, {{ 0, 0,-1}, {-1,0, 0}, {0, 1, 0}},
    };
    constexpr int corners[] = {0, 1, 2, 0, 2, 3};
    constexpr float u[] = {0, 1, 1, 0}, v[] = {1, 1, 0, 0};
    std::array<Vertex, 36> result{};
    auto it = result.begin();
    for (const auto &face : faces) {
        for (const int corner : corners) {
            const Vec3 point = face.normal * 0.5f + face.right * (u[corner] - 0.5f)
                               + face.up * (0.5f - v[corner]);
            *it++ = {point, face.normal, u[corner], v[corner]};
        }
    }
    return result;
}

float body_height(const CharacterBody &body, const CharacterSettings &settings) {
    return body.crouched ? settings.crouch_height : settings.standing_height;
}

bool overlaps(Bounds a, Bounds b) {
    return a.min.x < b.max.x && a.max.x > b.min.x && a.min.y < b.max.y && a.max.y > b.min.y &&
           a.min.z < b.max.z && a.max.z > b.min.z;
}

Vec3 sweep_character_box(Vec3 feet,float radius,float height,Vec3 movement,std::span<const Bounds> solids) {
    // Sweep the entire translating volume against expanded bounds. A ground plane
    // merely touching the feet must not block lateral movement.
    float allowed=1.f;
    for (const auto box:solids) {
        const auto low=coordinates(box.min-Vec3{radius,height,radius});
        const auto high=coordinates(box.max+Vec3{radius,0,radius});
        const auto origin=coordinates(feet), delta=coordinates(movement);
        float entry=0,exit=1;
        for (std::size_t axis=0;axis<3;++axis) {
            if (std::abs(delta[axis])<.000001f) {
                if (origin[axis]<=low[axis]+.0001f || origin[axis]>=high[axis]-.0001f) { exit=-1; break; }
                continue;
            }
            const float a=(low[axis]-origin[axis])/delta[axis], b=(high[axis]-origin[axis])/delta[axis];
            entry=std::max(entry,std::min(a,b));
            exit=std::min(exit,std::max(a,b));
            if (entry>=exit) break;
        }
        if (entry<exit) allowed=std::min(allowed,std::max(0.f,entry-.0001f));
    }
    return movement*allowed;
}

void step_character(CharacterBody &body, const CharacterSettings &settings, CharacterInput input,
                    float yaw, float seconds, std::span<const Bounds> solids) {
    if (seconds <= 0) return;
    const Bounds standing = body_bounds(body.feet, settings.radius, settings.standing_height);
    body.crouched = input.crouch || (body.crouched && std::any_of(solids.begin(), solids.end(),
                                      [standing](Bounds solid) { return overlaps(standing, solid); }));
    const float height = body_height(body, settings);
    const Vec3 wish{input.right, 0, -input.forward};
    const float wish_length_squared=dot(wish,wish);
    const Vec3 direction=wish_length_squared>0 ?
        (Vec3{std::cos(yaw)*wish.x+std::sin(yaw)*wish.z,0,
              std::cos(yaw)*wish.z-std::sin(yaw)*wish.x} *
         (wish_length_squared>1.f ? 1.f/std::sqrt(wish_length_squared):1.f)):Vec3{};
    float speed = settings.walk_speed;
    if (body.crouched) speed = settings.crouch_speed;
    else if (input.sprint) speed = settings.sprint_speed;
    const Vec3 desired = direction * speed;
    const Vec3 current{body.velocity.x, 0, body.velocity.z};
    const Vec3 change = desired - current;
    const float rate=dot(desired,desired)<dot(current,current) ? settings.braking:settings.acceleration;
    const float limit=rate*seconds;
    const float change_squared=dot(change,change);
    const Vec3 lateral=rate>0 && change_squared>limit*limit ?
        current+change*(limit/std::sqrt(change_squared)):desired;
    if (input.jump && body.grounded && !body.crouched) body.velocity.y = settings.jump_speed;
    body.velocity.y -= settings.gravity * seconds;

    const Vec3 requested{lateral.x * seconds, 0, lateral.z * seconds};
    const auto slide = [&](Vec3 feet) {
        const float x = sweep(body_bounds(feet, settings.radius, height), 0, requested.x, solids);
        feet.x += x;
        return Vec3{x, 0, sweep(body_bounds(feet, settings.radius, height), 2, requested.z, solids)};
    };
    Vec3 horizontal = slide(body.feet);
    const float lost = dot(requested-horizontal, requested-horizontal);
    if (body.grounded && body.velocity.y <= 0 && settings.step_height > 0 && lost > 0.000001f) {
        const float lift = sweep(body_bounds(body.feet, settings.radius, height), 1, settings.step_height, solids);
        const Vec3 raised = body.feet + Vec3{0, lift, 0};
        const Vec3 candidate = slide(raised);
        if (lift > 0.001f && dot(requested-candidate, requested-candidate) + 0.000001f < lost) {
            const float drop = sweep(body_bounds(raised+candidate, settings.radius, height), 1, -lift, solids);
            if (lift + drop > 0.001f) {
                body.feet.y += lift + drop;
                horizontal = candidate;
            }
        }
    }
    const float x = horizontal.x, z = horizontal.z;
    body.feet = body.feet + horizontal;
    const float goal_y = body.velocity.y * seconds;
    const float y = sweep(body_bounds(body.feet, settings.radius, height), 1, goal_y, solids);
    body.feet.y += y;
    body.grounded = goal_y < 0 && y > goal_y;
    body.velocity = {x / seconds, y == goal_y ? body.velocity.y : 0.0f, z / seconds};
}

void CameraRig::look(float delta_yaw, float delta_pitch) {
    yaw = std::remainder(yaw + delta_yaw, 2.0f * std::numbers::pi_v<float>);
    pitch = std::clamp(pitch + delta_pitch, -1.40f, 1.40f);
}

PerspectiveView follow_camera(const CameraRig &rig, Vec3 feet, float eye_height, std::span<const Bounds> solids,
                              CameraFollow &follow, float frame_seconds) {
    if (rig.mode == ViewMode::FirstPerson) {
        follow = {};
        const Vec3 eye = feet + Vec3{0, eye_height, 0};
        return {eye, eye + rotate({0,0,-1}, {rig.pitch, rig.yaw, 0}), 72};
    }
    const float seconds = std::clamp(frame_seconds, 0.0f, 0.1f);
    if (!follow.initialized) {
        follow.height = eye_height;
        follow.yaw = rig.yaw;
        follow.pitch = rig.pitch;
    }
    const float smoothing = 1.0f - std::exp(-11.0f * seconds);
    follow.height = std::lerp(follow.height, eye_height, smoothing);
    // Lower the pivot immediately under a ceiling. Let the standing transition ease upward.
    follow.height = std::min(follow.height, eye_height);
    const Vec3 eye = feet + Vec3{0, follow.height, 0};
    constexpr float turn = 2.f * std::numbers::pi_v<float>;
    const float rotation_smoothing = 1.0f - std::exp(-rig.rotation_rate * seconds);
    follow.yaw = std::remainder(follow.yaw + std::remainder(rig.yaw - follow.yaw, turn) * rotation_smoothing, turn);
    follow.pitch = std::lerp(follow.pitch, rig.pitch, rotation_smoothing);
    const Vec3 forward = rotate({0, 0, -1}, {follow.pitch, follow.yaw, 0});
    const Vec3 right = rotate({1, 0, 0}, {0, follow.yaw, 0});
    const float clearance=std::clamp(rig.boom/4.25f,.35f,1.f);
    const Vec3 back=forward*-std::max(.45f,rig.boom)+Vec3{0,(rig.adaptive_shoulder ? .74f:.85f)*clearance,0};
    const Vec3 lateral=right*((rig.adaptive_shoulder ? .87f:.78f)*clearance);
    const auto room=[&](Vec3 offset) {
        float fraction=1.f;
        for (const auto solid:solids) fraction=std::min(fraction,camera_fraction(eye,offset,solid));
        return fraction;
    };
    Vec3 offset=back+lateral*(rig.adaptive_shoulder ? follow.shoulder:1.f);
    float allowed=room(offset);
    if (rig.adaptive_shoulder) {
        float preferred=follow.shoulder;
        if (allowed<.82f) {
            const float opposite=follow.shoulder>=0 ? -1.f:1.f;
            const float other=room(back+lateral*opposite);
            const float center=room(back);
            if (other>allowed+.16f && other>center+.08f) preferred=opposite;
            else if (center>allowed+.13f) preferred=0.f;
        } else if (follow.shoulder<.99f && room(back+lateral)>.94f) preferred=1.f;
        if (preferred!=follow.shoulder) {
            follow.shoulder=follow.initialized ? std::lerp(follow.shoulder,preferred,1.f-std::exp(-9.f*seconds)):preferred;
            offset=back+lateral*follow.shoulder;
            allowed=room(offset);
        }
    }
    const float desired = allowed < 1.0f ? std::max(0.0f, allowed - 0.025f) : 1.0f;
    if (!follow.initialized || desired <= follow.fraction) follow.fraction = desired;
    else follow.fraction = std::lerp(follow.fraction, desired, smoothing);
    follow.initialized = true;
    if (follow.fraction < 0.08f) return {eye, eye + forward, 65};
    return {eye + offset * follow.fraction, eye + forward * 4.0f, 65};
}

PerspectiveView camera_view(const CameraRig &rig, Vec3 eye, std::span<const Bounds> solids) {
    CameraFollow follow;
    return follow_camera(rig, eye, 0, solids, follow, 0);
}

} // namespace lam::three
