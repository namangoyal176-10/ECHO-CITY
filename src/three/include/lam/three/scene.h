#pragma once

#include <array>
#include <cstdint>
#include <span>

namespace lam::three {

struct Vec3 {
    float x = 0;
    float y = 0;
    float z = 0;
    constexpr Vec3 operator+(Vec3 other) const { return {x + other.x, y + other.y, z + other.z}; }
    constexpr Vec3 operator-(Vec3 other) const { return {x - other.x, y - other.y, z - other.z}; }
    constexpr Vec3 operator*(float scalar) const { return {x * scalar, y * scalar, z * scalar}; }
};

constexpr float dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
Vec3 normalized(Vec3 vector);
Vec3 rotate(Vec3 vector, Vec3 radians);

// Right-handed, +Y up, -Z forward at zero yaw. Distances are metres, angles are radians.
struct Transform3D {
    Vec3 position;
    Vec3 rotation;
    Vec3 scale{1, 1, 1};
};

struct Bounds {
    Vec3 min;
    Vec3 max;
};

struct Vertex {
    Vec3 position;
    Vec3 normal;
    float u;
    float v;
};

// Counter-clockwise triangles, outward normals and UVs on each face.
std::array<Vertex, 36> unit_box();

struct CharacterInput {
    float right = 0;
    float forward = 0;
    bool jump = false;
    bool sprint = false;
    bool crouch = false;
};

struct CharacterBody {
    Vec3 feet{};
    Vec3 velocity{};
    bool grounded = false;
    bool crouched = false;
};

struct CharacterSettings {
    float radius = 0.32f;
    float standing_height = 1.75f;
    float crouch_height = 1.10f;
    float walk_speed = 4.2f;
    float sprint_speed = 7.0f;
    float crouch_speed = 2.2f;
    float gravity = 21.0f;
    float jump_speed = 7.3f;
    float acceleration = 0; // zero preserves immediate velocity changes
    float braking = 0;
    float step_height = 0;
};

float body_height(const CharacterBody &body, const CharacterSettings &settings);
bool overlaps(Bounds a, Bounds b);
Vec3 sweep_character_box(Vec3 feet,float radius,float height,Vec3 movement,std::span<const Bounds> solids);
void step_character(CharacterBody &body, const CharacterSettings &settings, CharacterInput input,
                    float yaw, float seconds, std::span<const Bounds> solids);

enum class ViewMode { FirstPerson, ThirdPerson };
struct CameraRig {
    ViewMode mode = ViewMode::ThirdPerson;
    float yaw = 0;
    float pitch = -0.18f;
    float boom = 4.25f;
    float rotation_rate = 20.f;
    bool adaptive_shoulder = false;
    void look(float delta_yaw, float delta_pitch);
};

struct PerspectiveView {
    Vec3 eye;
    Vec3 target;
    float vertical_fov = 65.0f; // degrees, as used by the native camera
};

struct CameraFollow {
    float fraction = 1;
    float height = 0;
    float yaw = 0;
    float pitch = 0;
    bool initialized = false;
    float shoulder = 1;
};

PerspectiveView follow_camera(const CameraRig &rig, Vec3 feet, float eye_height, std::span<const Bounds> solids,
                              CameraFollow &follow, float frame_seconds);

PerspectiveView camera_view(const CameraRig &rig, Vec3 eye, std::span<const Bounds> solids);

} // namespace lam::three
