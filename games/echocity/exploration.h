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

struct CityDistrict {
    std::string_view name;
    Vec3 center;
    std::string_view facility;
    Vec3 local_entrance;
};
inline constexpr std::array city_districts{
    CityDistrict{"Palewater Terrace",{-164,0,-175},"Terrace Apartments",{-25,0,13}},
    CityDistrict{"Aster Research Campus",{0,0,-175},"Aster Field Lab",{27,0,10}},
    CityDistrict{"NEXUS Quarantine",{164,0,-175},"Quarantine Security",{-25,0,15}},
    CityDistrict{"Afterlight Market",{-164,0,-1},"Afterlight Arcade",{29,0,13}},
    CityDistrict{"Relay Industrial Yards",{164,0,-1},"Relay Maintenance Depot",{27,0,16}},
    CityDistrict{"St. Vela Hospital",{-164,0,173},"St. Vela Triage Ward",{-26,0,12}},
    CityDistrict{"South Rainline Metro",{0,0,173},"South Rainline Station",{28,0,2}},
    CityDistrict{"Memorial Plaza",{164,0,173},"Memorial Civic Offices",{-27,0,14}},
};
inline constexpr float district_half_x=82.f, district_half_z=87.f;
inline constexpr Bounds city_limits{{-246,-12,-262},{246,60,260}};
int district_at(Vec3 point);
bool expansion_shelter(Vec3 point);

enum class Zone : std::uint8_t { Downtown, Metro, Works, Rooftop };
enum class Surface : std::uint8_t { Concrete, Metal };
enum class Quality : std::uint8_t { Low, Medium, High };
enum class Weather : std::uint8_t { Clear, Rain, Storm, Fog };

struct WeatherProfile { float rain, wind, range; };
constexpr WeatherProfile weather_profile(Weather weather) {
    return std::array<WeatherProfile,4>{{{0,.24f,1},{.45f,.52f,.88f},{1,.85f,.68f},{0,.34f,.52f}}}
        [static_cast<std::size_t>(weather)];
}
constexpr Weather next_weather(Weather weather) {
    return static_cast<Weather>((static_cast<unsigned>(weather)+1u)%4u);
}
constexpr const char *weather_name(Weather weather) {
    return std::array{"CLEAR","LIGHT RAIN","HEAVY RAIN","FOG"}[static_cast<std::size_t>(weather)];
}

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
    Landmark{"Terrace Apartments",{-189,0,-162},{},false,false},
    Landmark{"Aster Field Lab",{27,0,-165},{},false,false},
    Landmark{"Quarantine Security",{139,0,-160},{},false,false},
    Landmark{"Afterlight Arcade",{-135,0,12},{},false,false},
    Landmark{"Relay Maintenance Depot",{191,0,15},{},false,false},
    Landmark{"St. Vela Triage Ward",{-190,0,185},{},false,false},
    Landmark{"South Rainline Stairs",{28,0,174},{},false,false},
    Landmark{"Memorial Plaza Checkpoint",{164,0,190},{164,0,188.65f},true,false},
    Landmark{"Aster Roof Cache",{35,4,-144},{},false,true},
    Landmark{"South Rainline Shelter",{28,-4,204},{},false,true},
    Landmark{"South Rainline Exit",{28,0,234},{},false,false},
    Landmark{"Memorial Civic Offices",{137,0,187},{},false,false},
    Landmark{"Rainline Egress",{54.4f,0,48.45f},{54.4f,0,47.15f},true,false},
    Landmark{"Blackout Relay",{48,-4,65},{},false,true},
    Landmark{"Signal Heights Communications",{12.5f,0,-51},{},false,false},
    Landmark{"NEXUS Archive Loft",{19.6f,3.55f,-65.6f},{},false,true},
    Landmark{"Signal Heights Safehouse",{28.3f,0,-43.5f},{28.3f,0,-43.f},true,false},
    Landmark{"Machine Control Archive",{33.6f,0,-56.f},{},false,true},
    Landmark{"Watchline Security Annex",{-12.2f,0,-51.2f},{},false,false},
    Landmark{"Annex Power Vault",{-15.4f,0,-60.5f},{},false,true},
    Landmark{"Watchline Evac Point",{-12.7f,0,-41.6f},{-12.7f,0,-41.f},true,false},
};
inline constexpr unsigned original_landmark_count=8, required_discoveries=5;
inline constexpr unsigned plaza_checkpoint_index=15, roof_cache_index=16, shelter_index=17;
inline constexpr unsigned egress_checkpoint_index=20, blackout_site_index=21, relay_archive_index=23, machine_checkpoint_index=24, machine_archive_index=25, combat_archive_index=27, combat_checkpoint_index=28;
struct MapFocus { Vec3 center; float span; };
MapFocus map_focus(Vec3 feet,bool expanded,bool outer_city,bool underground);

struct Exploration {
    std::uint32_t discovered = 0;
    std::size_t checkpoint_index = 0;
    bool visit(Vec3 feet);
    bool known(std::size_t index) const;
    bool reveal(std::size_t index);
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
    static constexpr int dimension = 36;
    static int cell(float coordinate);
    std::array<std::vector<std::size_t>,dimension*dimension> cells_;
    std::vector<Bounds> solids_;
};

struct Door {
    Bounds closed;
    float opening = 0;
    bool open = false;
    bool automatic = false;
    void update_approach(Vec3 feet);
    Bounds collider() const;
    bool near(Vec3 feet) const;
    bool toggle(Vec3 feet);
    void step(float seconds, Vec3 feet);
};

} // namespace echo
