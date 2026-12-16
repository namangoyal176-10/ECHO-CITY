#pragma once

#include "art.h"
#include "combat.h"
#include "exploration.h"

namespace echo {
class WeaponView {
public:
    void create(lam::World &world,const Art &art);
    void pose(lam::World &world,Weapon weapon,Vec3 grip,float yaw,float pitch,bool visible,bool finish,float energy=.94f);
    void flash(Vec3 point,Weapon weapon,bool energized,bool muzzle=false);
    void tick(float dt);
    void effects(const Combat &combat,const lam::three::PerspectiveView &view,Quality quality) const;
private:
    struct Part {
        lam::Entity entity;
        Vec3 offset,scale,angle;
        lam::three::Rgb tint;
        bool light;
    };
    struct Impact { Vec3 point; float time=0; Weapon weapon=Weapon::Pulse; bool energized=false,muzzle=false; };
    std::array<std::vector<Part>,weapon_count> models_;
    std::array<Impact,22> impacts_{};
    std::size_t next_fx_=0;
};
}
