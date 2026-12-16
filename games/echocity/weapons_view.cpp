#include "weapons_view.h"
#include "showcase_assets.h"

#include <raylib.h>
#include <rlgl.h>
#include <algorithm>
#include <cmath>
#include <numbers>

namespace echo {
using namespace lam::three;
namespace {
constexpr std::array glows{Rgb{66,233,255},Rgb{255,139,47},Rgb{103,148,255}};
constexpr std::array finishes{Rgb{110,200,160},Rgb{214,153,228},Rgb{239,190,113}};
constexpr std::array shells{Rgb{67,94,111},Rgb{114,67,53},Rgb{62,67,123}};
constexpr Rgb steel{141,156,171}, insert{31,43,57};
void line(Vec3 a,Vec3 b,Rgb color, unsigned char alpha) {
    rlColor4ub(color.r,color.g,color.b,alpha);
    rlVertex3f(a.x,a.y,a.z);
    rlVertex3f(b.x,b.y,b.z);
}
}

void WeaponView::create(lam::World &world,const Art &art) {
    for (unsigned i=0;i<weapon_count;++i) {
        const auto add=[&](MeshId mesh,Vec3 at,Vec3 size,Rgb tint,bool light=false,Vec3 angle={}) {
            const auto id=world.create();
            world.add<Transform3D>(id);
            lam::three::Material finish{tint,{},light ? .88f:.0f};
            if (!light && art.showcase && mesh.value!=art.duct.value) {
                finish=art.showcase->panel;
                finish.tint=tint.r==insert.r ? tint:Rgb{188,205,218};
                finish.uv_repeat=1.35f;
            }
            world.add<MeshInstance>(id,MeshInstance{mesh,finish}).visible=false;
            models_[i].push_back({id,at,size,angle,tint,light});
        };
        const float length=i==0 ? .69f:i==1 ? .49f:.63f;
        const float width=i==1 ? .235f:.174f;
        const auto glow=glows[i];
        add(art.slope,{0,.12f,-length*.33f},{width,.195f,length},shells[i]);
        add(art.armor,{0,.02f,.049f},{.112f,.214f,.14f},insert,false,{-.29f,0,0});
        add(art.slope,{0,.127f,.19f},{width*.89f,.165f,.27f},steel);
        add(art.armor,{0,.242f,-.09f},{.115f,.075f,.19f},insert);
        add(art.armor,{0,.281f,-.10f},{.065f,.028f,.075f},glow,true);
        const float half=i==1 ? .095f:.076f;
        for (float side:{-1.f,1.f}) {
            add(art.slope,{side*half,.109f,-.22f},{.072f,.162f,length*.69f},steel,false,{0,side*.03f,side*.20f});
            add(art.armor,{side*(half+.023f),.135f,-.27f},{.014f,.042f,length*.50f},glow,true);
        }
        for (float z:{-.18f,-.09f,.0f})
            add(art.armor,{0,.219f,z},{width*.74f,.031f,.036f},insert);
        add(art.slope,{0,.098f,.26f},{width*.75f,.098f,.16f},shells[i],false,{.09f,0,0});
        if (i==0) {
            add(art.actuator,{0,.14f,-.59f},{.106f,.32f,.106f},insert,false,{1.57f,0,0});
            add(art.duct,{0,.14f,-.726f},{.16f,.064f,.16f},glow,true,{1.57f,0,0});
            add(art.armor,{0,.015f,-.25f},{.107f,.126f,.24f},glow,true);
        } else if (i==1) {
            for (float x:{-.081f,.081f}) {
                add(art.actuator,{x,.12f,-.421f},{.142f,.23f,.142f},shells[i],false,{1.57f,0,0});
                add(art.duct,{x,.12f,-.538f},{.16f,.074f,.16f},glow,true,{1.57f,0,0});
            }
            add(art.duct,{0,.021f,-.176f},{.191f,.093f,.18f},glow,true);
        } else {
            for (float z:{-.35f,-.45f,-.59f})
                add(art.duct,{0,.124f,z},{.244f,.06f,.231f},glow,true,{1.57f,0,0});
            for (float x:{-.112f,.112f})
                add(art.slope,{x,.124f,-.53f},{.047f,.123f,.31f},steel,false,{-.12f,x,0});
        }
    }
}

void WeaponView::pose(lam::World &world,Weapon weapon,Vec3 grip,float yaw,float pitch,bool visible,bool finish,float energy) {
    const unsigned selected=weapon_index(weapon);
    for (unsigned i=0;i<weapon_count;++i) for (const auto &part:models_[i]) {
        auto &instance=world.get<MeshInstance>(part.entity);
        instance.visible=visible && i==selected;
        if (!instance.visible) continue;
        const Vec3 angle{pitch,yaw,0};
        world.get<Transform3D>(part.entity)={grip+rotate(part.offset,angle),angle+part.angle,part.scale};
        if (part.light) instance.material.emission=energy;
        instance.material.tint=finish && (part.light || part.tint.r==shells[i].r) ? finishes[i]:
            instance.material.texture.value && part.tint.r!=insert.r ?
                Rgb{static_cast<unsigned char>(104+part.tint.r/2),static_cast<unsigned char>(111+part.tint.g/2),
                    static_cast<unsigned char>(123+part.tint.b/2)}:part.tint;
    }
}

void WeaponView::flash(Vec3 point,Weapon weapon,bool energized,bool muzzle) {
    impacts_[next_fx_++%impacts_.size()]={point,muzzle ? .09f:energized ? .28f:.18f,weapon,energized,muzzle};
}

void WeaponView::tick(float dt) {
    for (auto &fx:impacts_) fx.time=std::max(0.f,fx.time-dt);
}

void WeaponView::effects(const Combat &combat,const PerspectiveView &view,Quality quality) const {
    if (std::ranges::none_of(combat.bolts,[](const Bolt &bolt){return bolt.ttl>0;}) &&
        std::ranges::none_of(impacts_,[](const Impact &fx){return fx.time>0;})) return;
    BeginMode3D({{view.eye.x,view.eye.y,view.eye.z},{view.target.x,view.target.y,view.target.z},
                 {0,1,0},view.vertical_fov,CAMERA_PERSPECTIVE});
    rlCheckRenderBatchLimit(940);
    rlBegin(RL_LINES);
    for (const auto &bolt:combat.bolts) if (bolt.ttl>0) {
        const auto tint=glows[weapon_index(bolt.weapon)];
        const auto tail=bolt.point-normalized(bolt.velocity)*(bolt.weapon==Weapon::Plasma ? .38f:.78f);
        line(tail,bolt.point,tint,226);
        if (quality!=Quality::Low)
            line(tail+Vec3{0,.026f,0},bolt.point+Vec3{0,.026f,0},tint,148);
    }
    const unsigned rays=quality==Quality::Low ? 3u:8u;
    for (const auto &fx:impacts_) if (fx.time>0) {
        const float life=fx.muzzle ? .09f:fx.energized ? .28f:.18f;
        const float t=fx.time/life;
        const float extent=(1.14f-t)*(fx.energized ? .67f:fx.muzzle ? .21f:.28f);
        const auto tint=glows[weapon_index(fx.weapon)];
        for (unsigned i=0;i<rays;++i) {
            const float angle=2.f*std::numbers::pi_v<float>*static_cast<float>(i)/static_cast<float>(rays);
            const Vec3 v{std::cos(angle)*extent,(i%2 ? .38f:.74f)*extent,std::sin(angle)*extent};
            line(fx.point+v*.34f,fx.point+v,tint,static_cast<unsigned char>(198*t));
        }
    }
    rlEnd();
    EndMode3D();
}
}
