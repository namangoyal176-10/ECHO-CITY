#pragma once

#include "city.h"
#include "security.h"
#include "soundscape.h"

namespace echo {

class SecurityCrew {
public:
    static constexpr std::size_t population=12;
    static constexpr std::size_t annex_first=10;
    void create(lam::World &world,const City &city,const Art &art,bool models,lam::three::Renderer *renderer=nullptr);
    float step(const City &city,PlayerContact player,float seconds,Soundscape &audio,float relay_jam=0.f,float machine_jam=0.f);
    void pose(lam::World &world,Vec3 player,double time);
    void reset();
    void noise(Vec3 position,NoiseKind kind) { noises_.emit(position,kind); }
    void echo_noise(Vec3 position,float radius) { noises_.emit(position,NoiseKind::Echo,radius); }
    Detection threat() const { return threat_; }
    std::size_t active() const { return active_; }
    std::span<const Robot> roster() const { return robots_; }
    std::size_t nearby(Vec3 point,float radius,std::span<std::size_t> indices) const;
    void highlight(std::size_t id,float seconds);
    void clear_highlights();
    std::size_t targets(std::span<Target> result) const;
    RobotHit strike(const Hit &hit,Vec3 attacker);
    void restore_annex(unsigned defeated);
private:
    struct RobotSurface { lam::three::MeshId mesh; lam::three::Material material; };
    using RobotFrame=std::vector<RobotSurface>;
    struct RobotKit {
        std::array<std::vector<RobotFrame>,4> motion;
        Vec3 scale{};
        float base=0;
    };
    void load_models(lam::three::Renderer &renderer);
    std::array<RobotKit,4> visual_kits_;
    struct Model {
        std::array<lam::Entity,40> parts{};
        std::size_t count=0;
        int last_distant_pose=-1;
        bool visible=false;
    };
    std::array<Bounds,population> areas_{};
    std::array<Robot,population> robots_{};
    std::array<Navigation,population> nav_{};
    std::array<CollisionGrid::Query,population> travel_queries_{},sensor_queries_{};
    std::array<int,2> player_cell_{9999,9999};
    std::uint32_t active_regions_=0;
    std::array<Model,population> models_{};
    std::array<std::vector<std::size_t>,population> regional_doors_,regional_lifts_;
    std::vector<Bounds> moving_solids_;
    NoiseField noises_;
    Detection threat_=Detection::Hidden;
    std::size_t active_=0;
    std::size_t first_post_=0,last_post_=population;
    bool have_models_=false,contact_=false;
};

} // namespace echo
