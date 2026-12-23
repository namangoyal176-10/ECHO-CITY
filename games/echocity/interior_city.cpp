#include "city.h"
#include "showcase_assets.h"

#include <algorithm>
#include <array>

namespace echo {

void attach_action(City &city,Action action,lam::Entity model) {
    city.actions.push_back(action);
    city.action_models.push_back(model);
}

namespace {
using namespace lam::three;

constexpr Rgb concrete{95,110,129}, graphite{48,62,82}, cyan{73,229,243},
              violet{175,108,240}, amber{241,159,98}, cream{169,181,189};

class Builder {
public:
    Builder(lam::World &world,const Art &art,City &city):world_(world),art_(art),city_(city) {}

    void building(std::size_t index) {
        id_=static_cast<int>(index);
        floor_=0;
        const auto &plan=building_plans[index];
        const float left=plan.center.x-plan.width*.5f,right=plan.center.x+plan.width*.5f;
        const float front=plan.center.z-plan.depth*.5f,back=plan.center.z+plan.depth*.5f;
        const Rgb accent=index%2u==0 ? cyan:violet;
        if (plan.basement) basement(left,right,front,back);
        else slab(left,right,front,back,ground_level);

        for (unsigned level=0;level<2;++level) {
            floor_=static_cast<int>(level);
            const float y=level==0 ? ground_level:upper_level;
            if (level==1) slab(left,right,front,back,upper_level);
            for (const float z:{front,back}) {
                const bool entry=level==0;
                const float center=plan.center.x;
                if (entry) {
                    front_wall(left,center-1.42f,y,z,accent);
                    front_wall(center+1.42f,right,y,z,accent);
                    box({center,y+2.92f,z},{2.84f,.48f,.30f},{graphite},true);
                    door({center,y+1.15f,z},2.78f,false,
                         z==front ? "Main entrance":"Emergency exit",false,false,true);
                    box({center,y+2.53f,z},{3.08f,.105f,.40f},{accent,{},.92f});
                    const float outside=z==front ? -.72f:.72f;
                    box({center,y+2.82f,z+outside},{3.55f,.20f,1.45f},{graphite});
                } else front_wall(left,right,y,z,accent);
            }
            const float stair_open=front+7.15f;
            side_wall(right,front,back,y,level==1 ? stair_open:0.f,level==1 ? 1.34f:0.f,accent);
            side_wall(left,front,back,y,plan.center.z,plan.lift ? 1.33f:0.f,accent);
            for (const float side:{-1.f,1.f}) {
                const float x=plan.center.x+side*2.02f;
                const float z=plan.center.z+.85f;
                partition_x(x,front+.17f,z-1.28f,y);
                partition_x(x,z+1.28f,back-.17f,y);
                box({x,y+2.90f,z},{.24f,.42f,2.56f},{graphite},true);
                door({x,y+1.13f,z},2.50f,true,
                     index==3 && level==0 && side>0 ? "NEXUS security door" :
                     index==2 && level==0 && side>0 ? "Restricted archive":"Room door",
                     index==2 && level==0 && side>0,index==3 && level==0 && side>0);
                const float room_x=plan.basement && level==0 && side<0 ?
                    left+6.80f:plan.center.x+side*(plan.width*.5f-2.25f);
                const float fixture_z=front+3.25f+(side>0 ? .35f:0);
                furnish(index,room_x,y,fixture_z,side,level);
                const auto lamp=box({plan.center.x+side*4.85f,y+3.01f,plan.center.z+2.7f},
                                    {1.7f,.075f,.23f},{accent,{},.92f});
                city_.interior_lights[index].panels.push_back(lamp);
                ++city_.interior_rooms;
            }
            box({plan.center.x,y+3.04f,plan.center.z},{1.34f,.053f,.36f},{cyan,{},.96f});
            box({plan.center.x,y+.025f,front+1.0f},{1.9f,.024f,.08f},{amber,{},.94f});
            ++city_.interior_floors;
        }

        floor_=2;
        slab(left,right,front,back,roof_level);
        for (float z:{front,back})
            box({plan.center.x,roof_level+.46f,z},{plan.width,.92f,.20f},{concrete},true);
        box({left,roof_level+.46f,plan.center.z},{.20f,.92f,plan.depth},{concrete},true);
        const float roof_entry=front+16.8f;
        rail(right,front,roof_entry-1.34f,roof_level);
        rail(right,roof_entry+1.34f,back,roof_level);
        box({plan.center.x-2.6f,roof_level+.67f,front+4.3f},{2.2f,1.34f,2.65f},{graphite},true);
        box({plan.center.x-2.6f,roof_level+1.33f,front+4.3f},{1.8f,.10f,.18f},{accent,{},.9f});
        stairs(right+2.12f,front-2.0f,front+5.7f,ground_level,upper_level,2.7f);
        slab(right-.016f,right+3.64f,front+5.70f,front+8.50f,upper_level);
        stairs(right+2.12f,front+8.50f,front+16.20f,upper_level,roof_level,2.7f);
        slab(right-.016f,right+3.64f,front+16.20f,front+18.11f,roof_level);
        if (plan.lift) lift(left,plan.center.z,accent);

        floor_=0;
        const Vec3 sign{plan.center.x,ground_level+2.59f,front-.26f};
        box(sign,{2.55f,.42f,.09f},{{231,246,251},art_.sign,.68f});
        if (index==1 && !city_.practice) helix(plan.center,front,back);
        const auto switch_model=box({plan.center.x-1.67f,1.12f,front+.52f},{.24f,.27f,.20f},{cyan,{},.84f});
        attach_action(city_,{Use::Lights,{plan.center.x-1.66f,1.18f,front+.72f},"Lighting switch",{},index},switch_model);
        ++city_.buildings;
    }

private:
    lam::Entity box(Vec3 center,Vec3 size,lam::three::Material material,bool solid=false,bool detail=false,MeshId mesh={}) {
        const auto entity=world_.create();
        world_.add<Transform3D>(entity,Transform3D{center,{},size});
        world_.add<MeshInstance>(entity,MeshInstance{mesh.value ? mesh:art_.box,material,true,detail && !solid,false,id_,floor_});
        if (solid) city_.solids.push_back({center-size*.5f,center+size*.5f});
        ++city_.meshes;
        return entity;
    }

    void helix(Vec3 center,float front,float back) {
        if (!art_.showcase) return;
        const auto &bank=*art_.showcase;
        const float y=ground_level;
        auto floor=bank.pavement;
        floor.uv_repeat=2.8f;
        box({center.x,y+.013f,center.z},{3.70f,1,back-front-.50f},floor,false,false,art_.plane);
        auto metal=bank.panel;
        metal.uv_repeat=1.5f;
        for (float side:{-1.f,1.f}) {
            const float wall=center.x+side*1.84f;
            for (float z:{front+2.42f,front+5.54f,back-3.16f}) {
                box({wall,y+1.44f,z},{.045f,2.60f,1.19f},bank.wall);
                box({wall-side*.038f,y+.42f,z},{.05f,.11f,1.19f},metal);
            }
            box({center.x+side*1.56f,y+2.96f,center.z},{.06f,.10f,back-front-.96f},metal);
            for (float z:{front+1.85f,center.z,back-2.22f}) {
                const auto lamp=box({center.x+side*1.54f,y+2.89f,z},{.089f,.041f,2.13f},
                                    {side<0 ? amber:cyan,{},.94f});
                city_.interior_lights[1].panels.push_back(lamp);
            }
            for (float z:{front+2.4f,front+4.8f,back-3.3f})
                box({center.x+side*1.41f,y+.021f,z},{.045f,.025f,1.77f},
                    {amber,{},.53f},false,true);
        }
        const Vec3 equipment{center.x+4.64f,y,back-2.35f};
        for (const auto &part:bank.props[static_cast<std::size_t>(StreetProp::Cargo)]) {
            const auto e=box(equipment,{1.35f,1.35f,1.35f},part.material,false,true,part.mesh);
            world_.get<Transform3D>(e).rotation.y=.58f;
        }
        city_.solids.push_back({equipment+Vec3{-.45f,0,-.44f},equipment+Vec3{.45f,.66f,.44f}});
        box(equipment+Vec3{0,1.34f,-.65f},{1.65f,1.82f,.13f},metal);
        for (float offset:{-.57f,-.30f,-.03f,.24f})
            box(equipment+Vec3{offset,1.73f,-.56f},{.13f,.54f,.065f},{cyan,{},.75f},false,true);
        const Vec3 item=equipment+Vec3{-.42f,.86f,.01f};
        const auto cell=box(item,{.19f,.11f,.28f},{cyan,{},.81f},false,false,art_.armor);
        attach_action(city_,{Use::Energy,item,"Salvage Helix reserve cell",{},1,19},cell);
    }

    void slab(float l,float r,float f,float b,float top) {
        if (r-l<.01f || b-f<.01f) return;
        box({(l+r)*.5f,top-.16f,(f+b)*.5f},{r-l,.32f,b-f},{concrete,art_.paving,0,3},true);
    }

    void front_wall(float l,float r,float y,float z,Rgb accent) {
        if (r-l<.06f) return;
        const float mid=(l+r)*.5f,span=r-l;
        box({mid,y+.42f,z},{span,.84f,.27f},{graphite},true);
        box({mid,y+2.83f,z},{span,.81f,.27f},{concrete},true);
        // Open frame geometry gives a clear view while the glazing remains a character barrier.
        city_.solids.push_back({{l,y+.83f,z-.10f},{r,y+2.43f,z+.10f}});
        box({mid,y+.87f,z},{span,.09f,.30f},{concrete});
        box({mid,y+2.40f,z},{span,.085f,.30f},{graphite});
        for (int i=0;i<=4;++i) {
            const float x=l+span*static_cast<float>(i)/4.f;
            box({x,y+1.63f,z},{.083f,1.61f,.28f},{i%2==0 ? graphite:accent,{},.31f});
        }
    }

    void partition_x(float x,float f,float b,float y) {
        if (b<=f) return;
        box({x,y+1.61f,(f+b)*.5f},{.24f,3.22f,b-f},{graphite},true);
    }

    void side_wall(float x,float f,float b,float y,float opening,float half,Rgb accent) {
        if (half==0) partition_x(x,f,b,y);
        else {
            partition_x(x,f,opening-half,y);
            partition_x(x,opening+half,b,y);
            box({x,y+2.92f,opening},{.27f,.58f,half*2},{graphite},true);
        }
        box({x,y+2.64f,f+.19f},{.32f,.12f,.41f},{accent,{},.84f});
    }

    void rail(float x,float f,float b,float y) {
        if (b<=f) return;
        box({x,y+.46f,(f+b)*.5f},{.2f,.92f,b-f},{concrete},true);
    }

    void door(Vec3 at,float width,bool along_z,std::string_view name,bool locked=false,bool nexus=false,bool automatic=false) {
        const Vec3 size=along_z ? Vec3{.24f,2.26f,width}:Vec3{width,2.26f,.24f};
        const auto model=box(at,size,{{86,124,143},art_.industrial_facade,.31f});
        const auto index=city_.doors.size();
        city_.doors.push_back({Door{.closed={at-size*.5f,at+size*.5f},.automatic=automatic},model});
        attach_action(city_,{Use::Door,at,name,{},index,0,locked,nexus});
    }

    void stairs(float x,float start,float end,float from,float to,float width) {
        constexpr int steps=15;
        const float base=std::min(from,to)-.25f;
        for (int i=0;i<steps;++i) {
            const float a=static_cast<float>(i)/steps,b=static_cast<float>(i+1)/steps;
            const float z0=std::lerp(start,end,a),z1=std::lerp(start,end,b),top=std::lerp(from,to,b);
            box({x,(top+base)*.5f,(z0+z1)*.5f},{width,top-base,z1-z0},{concrete},true);
        }
        box({x-width*.47f,std::min(from,to)+.37f,(start+end)*.5f},
            {.1f,.74f,end-start},{graphite},true);
        city_.stair_markers.push_back({x,from,start});
        city_.stair_markers.push_back({x,to,end});
        ++city_.interior_stairs;
    }

    void basement(float l,float r,float f,float b) {
        const float x=l+3.05f,start=f+2.05f,end=f+11.75f;
        slab(l,x-1.71f,f,b,ground_level);
        slab(x+1.71f,r,f,b,ground_level);
        slab(x-1.71f,x+1.71f,f,start,ground_level);
        slab(x-1.71f,x+1.71f,end,b,ground_level);
        box({x+1.66f,.57f,(start+end)*.5f},{.13f,.98f,end-start},{concrete},true);
        stairs(x,start,end,ground_level,basement_level,3.4f);
        floor_=-1;
        slab(l,r,f,b,basement_level);
        for (float wall:{l,r})
            box({wall,-1.65f,(f+b)*.5f},{.34f,3.35f,b-f},{graphite},true);
        for (float wall:{f,b})
            box({(l+r)*.5f,-1.65f,wall},{r-l,3.35f,.34f},{graphite},true);
        const float mid=(l+r)*.5f,gap=f+12;
        partition_x(mid,f+.17f,gap-1.15f,basement_level);
        partition_x(mid,gap+1.15f,b-.17f,basement_level);
        door({mid,basement_level+1.13f,gap},2.26f,true,"Concealed service panel");
        for (float side:{-1.f,1.f})
            box({mid+side*4,-.53f,f+10},{1.6f,.09f,.19f},{violet,{},.97f});
        const Vec3 cache{r-3,basement_level+.47f,f+13.6f};
        const auto model=box(cache,{.57f,.42f,.53f},{amber,{},.88f});
        attach_action(city_,{Use::Cache,cache,"Sealed maintenance cache",
                             "Recovered a hidden service token.",0,6},model);
        box({l+7,basement_level+.59f,b-2.3f},{2.3f,1.2f,1.7f},{graphite},true);
        city_.interior_rooms+=2;
        ++city_.interior_floors;
        floor_=0;
    }

    void lift(float wall,float z,Rgb accent) {
        const Bounds shaft{{wall-3.12f,0,z-1.30f},{wall+.030f,upper_level+2.75f,z+1.30f}};
        box({wall-3.25f,2.85f,z},{.25f,5.8f,2.96f},{graphite},true);
        for (float side:{-1.f,1.f})
            box({wall-1.52f,2.85f,z+side*1.39f},{3.52f,5.8f,.19f},{concrete},true);
        box({wall-1.56f,6.34f,z},{3.45f,.20f,3.08f},{graphite},true);
        const auto deck=box({wall-1.56f,ground_level-.095f,z},{3.15f,.19f,2.6f},{cyan,{},.66f});
        const auto ground_gate=box({wall,ground_level+1.37f,z},{.21f,2.74f,2.60f},{graphite});
        const auto upper_gate=box({wall,upper_level+1.37f,z},{.21f,2.74f,2.60f},{graphite});
        world_.get<MeshInstance>(ground_gate).visible=false;
        const auto index=city_.lifts.size();
        city_.lifts.push_back({Lift{shaft},deck,{ground_gate,upper_gate}});
        for (unsigned level=0;level<2;++level) {
            const float y=level==0 ? ground_level:upper_level;
            box({wall+.17f,y+1.24f,z+1.48f},{.15f,.26f,.16f},{accent,{},1});
            attach_action(city_,{Use::CallLift,{wall+.53f,y+1.23f,z+1.10f},"Call elevator",{},index,level});
            attach_action(city_,{Use::RideLift,{wall-1.75f,y+1.24f,z},"Operate elevator",{},index,level});
        }
    }

    void furnish(std::size_t index,float x,float y,float z,float side,unsigned level) {
        const bool right=side>0;
        if (index==0) {
            box({x,y+.32f,z},{1.39f,.60f,2.12f},{graphite},true,true);
            box({x,y+.65f,z},{1.31f,.16f,1.99f},{cream},false,true);
            box({x,y+.77f,z-.63f},{.72f,.12f,.51f},{violet},false,true);
            box({x-side*1.7f,y+.32f,z+2.93f},{1.43f,.57f,.77f},{graphite},true,true);
            box({x-side*1.7f,y+.56f,z+3.25f},{1.43f,.62f,.19f},{violet},false,true);
        } else if (index==3) {
            box({x,y+.96f,z},{1.58f,1.90f,2.2f},{graphite,art_.industrial_facade},true,true);
            box({x,y+1.95f,z},{1.25f,.14f,1.68f},{amber,{},.85f},false,true);
            for (float dz:{2.5f,3.25f}) box({x,y+.38f,z+dz},{.83f,.76f,.69f},{concrete},true,true);
        } else {
            box({x,y+.81f,z},{1.57f,.19f,.83f},{concrete},true,true);
            box({x-side*.62f,y+.38f,z},{.17f,.77f,.70f},{graphite},true,true);
            box({x+side*.62f,y+.38f,z},{.17f,.77f,.70f},{graphite},true,true);
            box({x,y+1.11f,z-.13f},{.66f,.41f,.15f},{index==2 ? cyan:violet,{},.9f},false,true);
            box({x,y+.94f,z+.13f},{.48f,.064f,.24f},{graphite},false,true);
            box({x-side*.66f,y+.43f,z+1.47f},{.55f,.62f,.56f},{graphite},true,true);
            if (index==2) {
                for (float delta:{-.51f,.51f})
                    box({x+delta,y+1.09f,z+.17f},{.12f,.30f,.13f},{cyan,{},.73f},false,true,art_.armor);
            }
            if (index==4)
                box({x-side*.37f,y+.53f,z+2.95f},{1.55f,1.05f,.76f},{violet,{},.17f},true,true);
        }
        box({x,y+1.04f,z+4.43f},{.65f,2.08f,.74f},{graphite,art_.industrial_facade},true,true);
        box({x-side*.82f,y+.10f,z+3.6f},{.36f,.19f,.31f},{cream},false,true,art_.armor);
        if (level==0 && right) {
            const auto fallen=box({x-side*1.03f,y+.20f,z+1.86f},{.46f,.64f,.21f},{graphite},false,true);
            world_.get<Transform3D>(fallen).rotation={1.30f,.47f,.03f};
        }
        if (!right && level==0) {
            constexpr std::array<std::string_view,5> stories{
                "RESIDENT LOG: We left the kettle warm. If you return, use the roof stair.",
                "HELIX MEMO: Staff abandoned the upper offices after the lights went out.",
                "ASTER LOG: The clearance card is beside the west bench. The archive is across the hall.",
                "FREIGHT LOG: NEXUS is across the hall. The bay interlock releases when surveillance loses contact.",
                "GALLERIA NOTICE: The east exit is open. Leave the shutters closed after dark."};
            const Vec3 terminal{x-side*.91f,y+1.1f,z+.14f};
            box(terminal,{.23f,.34f,.37f},{cyan,{},.94f},false,true);
            attach_action(city_,{Use::Terminal,terminal,"Read abandoned terminal",stories[index]});
        }
        if (index==2 && level==0) {
            const Vec3 point{x-side*.97f,y+.32f,z+2.20f};
            const auto pickup=box(point,{.31f,.17f,.42f},{right ? violet:amber,{},.98f});
            attach_action(city_,{right ? Use::Data:Use::Card,point,right ? "Recover data module":"Take Aster access card",
                                 {},0,right ? 1u:0u},pickup);
        } else if (index==3 && level==0 && right) {
            const Vec3 point{x-side*1.6f,y+.43f,z+2.7f};
            const auto pickup=box(point,{.44f,.29f,.42f},{cyan,{},.99f},false,false,art_.armor);
            attach_action(city_,{Use::Nexus,point,"Recover classified NEXUS module",{},0,2u},pickup);
        } else if (level==1 && right) {
            const Vec3 point{x-side*1.17f,y+.38f,z+2.86f};
            const auto pickup=box(point,{.37f,.36f,.34f},{index%2==0 ? amber:cyan,{},.86f},false,false,art_.armor);
            attach_action(city_,{index%2==0 ? Use::Health:Use::Energy,point,index%2==0 ? "Take medkit":"Take energy cell",
                                  {},0,static_cast<unsigned>(index)+8u},pickup);
        }
    }

    lam::World &world_;
    const Art &art_;
    City &city_;
    int id_=0,floor_=0;
};

} // namespace

void install_interiors(lam::World &world,const Art &art,City &city) {
    Builder builder(world,art,city);
    if (city.practice) builder.building(1);
    else for (std::size_t i=0;i<building_plans.size();++i) builder.building(i);
    for (std::size_t i=0;i<landmarks.size();++i) {
        if (!landmarks[i].checkpoint || (city.practice && i!=0)) continue;
        const Vec3 base=city.practice ? practice_checkpoint:landmarks[i].respawn;
        const Vec3 point=base+Vec3{.85f,.98f,.32f};
        const auto e=world.create();
        world.add<Transform3D>(e,Transform3D{point,{}, {.32f,.39f,.24f}});
        world.add<MeshInstance>(e,MeshInstance{art.armor,{{79,237,211},{},.88f}});
        attach_action(city,{Use::Checkpoint,point,"Activate checkpoint",{},i},e);
    }
}

} // namespace echo
