#pragma once
#include <array>
#include <cstdint>
#include <span>
#include <string_view>
#include <vector>

#include <lam/three/scene.h>

namespace echo {
using lam::three::Bounds;
using lam::three::Vec3;

inline constexpr Bounds district_limits{{-81,-12,-87},{81,40,85}};
inline constexpr float step1d_area = 81.f * 86.f;
inline constexpr float surface_area = 162.f * 172.f;

enum class Zone : std::uint8_t { Downtown, Metro, Works, Rooftop };
enum class Surface : std::uint8_t { Concrete, Metal };
enum class Quality : std::uint8_t { Low, Medium, High };

struct Landmark {
    std::string_view name;
    Vec3 location;
    Vec3 respawn;
    bool checkpoint;
    bool secret;
};

inline constexpr std::array landmarks{
    Landmark{"Meridian Gate",{0,0,10},{0,0,10},true,false},
    Landmark{"Signal Spire",{0,0,-65},{0,0,-65},true,false},
    Landmark{"Glass Exchange",{-61,0,10},{-61,0,10},true,false},
    Landmark{"Relay Works",{57,0,-25},{57,0,-25},true,false},
    Landmark{"Metro Concourse",{18,-4,59},{18,-4,59},true,false},
    Landmark{"Skydeck",{54,5.04f,13},{54,5.04f,13},true,false},
    Landmark{"Service Vault",{-70,0,18},{-70,0,18},false,true},
    Landmark{"Floodgate Tunnel",{43,-4,66},{43,-4,66},false,true},
};
inline constexpr unsigned required_discoveries = 5;

struct Exploration {
    std::uint32_t discovered = 0;
    std::size_t checkpoint_index = 0;
    bool visit(Vec3 feet);
    bool known(std::size_t index) const;
    unsigned count() const;
    bool complete() const { return count() >= required_discoveries; }
    Vec3 respawn() const { return landmarks[checkpoint_index].respawn; }
};

std::string_view location_name(Vec3 feet);
Zone audio_zone(Vec3 feet);
Surface surface_at(Vec3 feet);
std::string_view compass(float yaw);
std::string_view quality_name(Quality quality);

// Static collision partition indexed in X/Z. Multi-storey cells deliberately retain all floors.
class CollisionGrid {
public:
    void build(std::span<const Bounds> solids);
    struct Query {
        std::vector<Bounds> nearby;
        std::array<int,4> cells{-1,-1,-1,-1};
    };
    std::span<const Bounds> query(Vec3 feet, float radius, Query &cache) const;
private:
    static constexpr int dimension = 12;
    static int cell(float coordinate);
    std::array<std::vector<std::size_t>,dimension*dimension> cells_;
    std::vector<Bounds> solids_;
};

struct Door {
    Bounds closed;
    float opening = 0;
    bool open = false;
    Bounds collider() const;
    bool near(Vec3 feet) const;
    bool toggle(Vec3 feet);
    void step(float seconds, Vec3 feet);
};

} // namespace echo
