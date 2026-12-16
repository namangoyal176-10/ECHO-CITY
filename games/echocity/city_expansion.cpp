#include "city.h"

#include <algorithm>
#include <cmath>

namespace echo {
namespace {
using namespace lam::three;
constexpr Rgb concrete{92,103,124}, asphalt{65,78,96}, alloy{58,75,94};
constexpr Rgb cyan{76,214,239}, amber{244,177,106};
constexpr std::array district_accents{
    Rgb{94,210,179},Rgb{88,202,243},Rgb{248,106,99},Rgb{219,119,242},
    Rgb{242,170,87},Rgb{184,224,252},Rgb{103,183,239},Rgb{248,194,132}
};
constexpr std::array half_widths{10.f,13.f,11.f,15.f,14.f,13.f,3.f,11.f};
constexpr float facility_depth=24.f, facility_height=4.f;
constexpr float load_range=55.f, unload_range=67.f;
enum class Pass { Metadata, Exterior, Interior };

class ChunkWriter {
public:
    ChunkWriter(lam::World &world,City &city,std::size_t index,Pass pass)
        : art(city.expansion_art),world_(world),city_(city),index_(index),pass_(pass),
          origin_(city_districts[index].center) {}

    void box(Vec3 p,Vec3 size,Material finish,bool solid=false,bool detail=false,MeshId mesh={}) {
        p=p+origin_;
        if (pass_==Pass::Metadata) {
            if (solid) city_.solids.push_back({p-size*.5f,p+size*.5f});
            return;
        }
        if (interior_!=(pass_==Pass::Interior)) return;
        auto &chunk=city_.chunks[index_];
        auto &entities=interior_ ? chunk.interior:chunk.meshes;
        entities.push_back(entity(p,size,finish,detail,mesh));
    }

    void floor(float x0,float x1,float z0,float z1,float top=-.01f) {
        box({(x0+x1)*.5f,top-.25f,(z0+z1)*.5f},{x1-x0,.5f,z1-z0},
            {concrete,art.paving,0,18},true);
    }

    void road(float x0,float x1,float z0,float z1) {
        if (pass_==Pass::Metadata)
            city_.roads.push_back({origin_+Vec3{x0,0,z0},origin_+Vec3{x1,0,z1}});
        box({(x0+x1)*.5f,.012f,(z0+z1)*.5f},{x1-x0,.022f,z1-z0},
            {asphalt,art.asphalt,0,16});
        if (pass_==Pass::Exterior) {
            auto &chunk=city_.chunks[index_];
            chunk.road_surfaces.push_back(chunk.meshes.back());
        }
    }

    void door(Vec3 p,float width,std::string_view label,unsigned token=64,unsigned site=0) {
        if (pass_!=Pass::Metadata) return;
        p=p+origin_;
        const Vec3 size{width,2.3f,.23f};
        const auto model=entity(p,size,{alloy,art.industrial_facade,.19f},false,art.box);
        const auto index=city_.doors.size();
        city_.doors.push_back({Door{Bounds{p-size*.5f,p+size*.5f}},model});
        attach_action(city_,{Use::Door,p,label,{},index,0,false,false,0,token,site});
    }

    void pickup(Vec3 p,Use use,unsigned token,std::string_view label,std::string_view message,unsigned site=0) {
        if (pass_!=Pass::Metadata) return;
        p=p+origin_;
        const auto model=entity(p,{.47f,.38f,.42f},{use==Use::Health ? amber:cyan,{},.79f},false,art.armor);
        attach_action(city_,{use,p,label,message,0,token,false,false,0,64,site},model);
    }

    void log(Vec3 p,std::string_view title,std::string_view message) {
        if (pass_==Pass::Metadata) attach_action(city_,{Use::Terminal,p+origin_,title,message});
        box(p,{.54f,.33f,.18f},{cyan,{},.91f});
    }

    void plaza_checkpoint(Vec3 p) {
        if (pass_==Pass::Metadata) attach_action(city_,{Use::Checkpoint,p+origin_+Vec3{0,1,0},"Memorial checkpoint",{},plaza_checkpoint_index});
        box(p+Vec3{0,.58f,0},{.72f,1.16f,.54f},{alloy},true);
        box(p+Vec3{0,1.28f,0},{.67f,.26f,.23f},{cyan,{},.91f});
    }

    void decal(Vec3 p,Vec3 size,TextureId texture,Rgb color,bool wet=false) {
        if (!texture.value || pass_!=Pass::Exterior) return;
        const auto e=entity(p+origin_,size,{color,texture,1},true,art.plane);
        auto &mesh=world_.get<MeshInstance>(e);
        mesh.shadow=true;
        mesh.visible=!wet;
        auto &chunk=city_.chunks[index_];
        chunk.meshes.push_back(e);
        if (wet) chunk.reflections.push_back(e);
    }

    void inside(bool interior) { interior_=interior; }

    void lift(Vec3 p) {
        if (pass_!=Pass::Metadata) return;
        p=p+origin_;
        const Bounds shaft{p+Vec3{-3.12f,0,-1.30f},p+Vec3{.03f,6.2f,1.30f}};
        const auto deck=entity(p+Vec3{-1.56f,ground_level-.095f,0},{3.15f,.19f,2.60f},
                               {cyan,{},.49f},false,art.box);
        std::array<lam::Entity,2> gates{};
        const auto index=city_.lifts.size();
        for (unsigned level=0;level<2;++level) {
            const float y=level==0 ? ground_level:upper_level;
            gates[level]=entity(p+Vec3{0,y+1.37f,0},{.21f,2.74f,2.6f},{alloy},false,art.box);
            world_.get<MeshInstance>(gates[level]).visible=level!=0;
            attach_action(city_,{Use::CallLift,p+Vec3{.53f,y+1.23f,1.1f},"Call triage lift",{},index,level});
            attach_action(city_,{Use::RideLift,p+Vec3{-1.75f,y+1.24f,0},"Operate triage lift",{},index,level});
        }
        city_.lifts.push_back({Lift{shaft},deck,gates});
    }

    const Art &art;

private:
    lam::Entity entity(Vec3 p,Vec3 size,Material finish,bool detail,MeshId mesh) {
        const auto item=world_.create();
        world_.add<Transform3D>(item,Transform3D{p,{},size});
        world_.add<MeshInstance>(item,MeshInstance{mesh.value ? mesh:art.box,finish,true,detail});
        return item;
    }
    lam::World &world_;
    City &city_;
    std::size_t index_;
    Pass pass_;
    bool interior_=false;
    Vec3 origin_;
};

void facility(ChunkWriter &draw,std::size_t index) {
    const Vec3 entry=city_districts[index].local_entrance;
    const auto accent=district_accents[index];
    const float half=half_widths[index];
    const auto part=[&](Vec3 offset,Vec3 size,Material material,bool solid=false,bool detail=false,MeshId mesh={}) {
        draw.box(entry+offset,size,material,solid,detail,mesh);
    };
    for (float side : {-1.f,1.f}) {
        part({side*half,2,12},{.32f,4,24},{alloy},true);
        for (float z : {0.f,24.f}) {
            part({side*(half+1.5f)*.5f,2,z},{half-1.5f,4,.35f},{concrete},true);
            part({side*(half+1.5f)*.5f,2.46f,z+(z==0 ? -.19f:.19f)},
                 {half-1.95f,1.08f,.05f},{{239,248,255},index==4 ? draw.art.industrial_facade:draw.art.cyan_facade,.29f});
        }
        part({side*1.56f,1.29f,-.10f},{.13f,2.54f,.38f},{accent,{},.79f});
        draw.inside(true);
        if (index!=2 || side<0)
            part({side*half*.59f,1.52f,13},{half*.59f,3.04f,.28f},{alloy},true);
        for (float z : {5.f,18.f}) {
            const float x=side*half*.61f;
            part({x,.38f,z},{2.6f,.76f,1.24f},{index==5 ? Rgb{140,168,177}:alloy},true);
            if (index==5 || index==0)
                part({x,.8f,z},{2.18f,.13f,1.07f},{index==5 ? Rgb{117,149,162}:accent});
            else
                part({x,1.04f,z-.25f},{.92f,.49f,.12f},{accent,{},.81f});
            part({x,3.51f,z},{4.2f,.082f,.18f},{accent,{},.84f});
            if (index==0 || index==5)
                part({x,1.01f,z+.62f},{2.47f,.13f,.18f},{concrete});
            else {
                part({x,1.65f,z-.36f},{1.21f,.36f,.072f},{alloy,draw.art.district_signs[index],.46f});
                part({x+.35f,.36f,z+1.50f},{.73f,.72f,.75f},{alloy},true);
            }
        }
        draw.inside(false);
    }
    for (float z : {0.f,24.f}) part({0,3.23f,z},{3,1.54f,.35f},{alloy},true);
    part({0,2.63f,-.53f},{4.26f,.25f,1.55f},{alloy},false,false,draw.art.slope);
    part({0,2.66f,-1.31f},{3.12f,.09f,.06f},{accent,{},.93f});
    part({0,3.27f,-.20f},{2.92f,.53f,.07f},{{232,244,252},draw.art.district_signs[index],.82f});
    draw.door(entry+Vec3{0,1.15f,0},2.98f,"Entrance door");
    part({0,.014f,-1.38f},{7.2f,.049f,3.1f},{concrete,draw.art.paving,0,3});
    draw.decal(entry+Vec3{0,.048f,-1.9f},{3.8f,1,4.f},draw.art.reflection,accent,true);
    if (index==0 || index==3 || index==5) {
        for (float side : {-1.f,1.f}) {
            const float x=side*half*.55f;
            part({x,3.12f,-.53f},{half*.56f,.21f,1.15f},{alloy});
            part({x,3.62f,-1.03f},{half*.56f,.69f,.09f},{concrete},false,true);
            for (float post : {-1.f,1.f})
                part({x+post*half*.25f,3.64f,-1.04f},{.11f,.73f,.15f},{accent,{},.61f},false,true);
        }
    }
    if (index==2) {
        part({7,1.44f,20.3f},{6,2.88f,.3f},{alloy},true);
        for (float x : {4.f,10.f}) part({x,1.44f,17},{.23f,2.88f,6.6f},{alloy},true);
        part({5.05f,1.44f,13.7f},{2.15f,2.88f,.26f},{alloy},true);
        part({8.95f,1.44f,13.7f},{2.15f,2.88f,.26f},{alloy},true);
        part({7,2.61f,13.7f},{1.76f,.58f,.27f},{alloy},true);
        draw.door(entry+Vec3{7,1.15f,13.7f},1.75f,"Quarantine records door",quarantine_card);
        draw.pickup(entry+Vec3{7,.56f,18.7f},Use::Cache,44,"Recover sealed quarantine log",
                    "NEXUS quarantine record recovered.");
    }
    part({0,3.83f,12},{2*half+.46f,.34f,24.35f},{alloy},true);
    part({0,4.46f,0},{2*half,.92f,.20f},{concrete},true);
    part({0,4.46f,24},{2*half,.92f,.20f},{concrete},true);
    if (index==5) {
        part({-half,4.46f,4.7f},{.20f,.92f,9.4f},{concrete},true);
        part({-half,4.46f,18.5f},{.20f,.92f,11},{concrete},true);
        const float wall=-half-3.7f;
        part({wall-3.22f,2.85f,6},{.26f,5.7f,3.03f},{alloy},true);
        for (float z : {4.55f,7.45f})
            part({wall-1.56f,2.85f,z},{3.42f,5.7f,.24f},{alloy},true);
        part({wall-1.56f,6.22f,6},{3.55f,.25f,3.12f},{concrete},true);
        part({wall+1.35f,upper_level-.17f,7.4f},{2.7f,.34f,5.7f},{alloy},true);
        for (int i=0;i<4;++i) {
            const float t=static_cast<float>(i);
            part({wall+1.35f,upper_level+.17f*t,10.35f+t*.51f},{2.7f,.34f,.51f},{concrete},true);
        }
        part({wall+1.87f,3.83f,12.31f},{3.74f,.34f,1.26f},{alloy},true);
        part({wall+.23f,1.21f,7.53f},{.15f,.31f,.16f},{accent,{},.91f});
        part({wall+.23f,4.45f,7.53f},{.15f,.31f,.16f},{accent,{},.91f});
        draw.lift(entry+Vec3{wall,0,6});
    } else part({-half,4.46f,12},{.20f,.92f,24},{concrete},true);
    part({half,4.46f,7.2f},{.20f,.92f,14.4f},{concrete},true);
    part({half,4.46f,22.5f},{.20f,.92f,3},{concrete},true);
    part({half+1.48f,3.83f,17.88f},{3,.34f,6.97f},{alloy},true);
    for (int i=0;i<20;++i) {
        const float t=static_cast<float>(i);
        const float rise=.20f*(t+1);
        part({half+1.48f,rise-.16f,2.42f+t*.6f},{3,.32f,.60f},{concrete},true);
    }
    part({half+3.04f,1.8f,11.58f},{.13f,3.6f,18.7f},{alloy},true);
    // Profile-specific roof equipment gives each landmark a distinct skyline.
    if (index==2 || index==4) {
        for (float x : {-5.f,0.f,5.f}) {
            part({x,5.42f,9},{2.7f,2.84f,4},{alloy},true,false,draw.art.armor);
            part({x,7.04f,9},{.34f,.43f,.34f},{accent,{},.87f});
        }
    } else if (index==1 || index==7) {
        for (int i=0;i<3;++i) {
            const auto step=static_cast<float>(i);
            part({-3,4.5f+step,11},{10.f-step*2.7f,1.05f,9.f-step*2.4f},{alloy},true);
            part({-3,4.8f+step,6.48f+step*1.2f},{7.f-step*1.8f,.15f,.09f},{accent,{},.81f});
        }
    } else {
        part({-4,5.3f,10},{7,2.6f,8},{alloy},true,false,draw.art.slope);
        part({-4,7.6f,10},{.21f,2.25f,.21f},{accent,{},.61f});
    }
}

void metro(ChunkWriter &draw) {
    draw.floor(-82,25,-87,87);
    draw.floor(31,82,-87,87);
    draw.floor(25,31,-87,2);
    draw.floor(25,31,60,87);
    draw.floor(25,31,2,60,-4.f);
    draw.floor(25,31,14,48);
    for (int i=0;i<20;++i) {
        const float step=static_cast<float>(i);
        const float y=-(step+1)*.20f;
        for (float z : {2.3f+step*.60f,59.7f-step*.60f})
            draw.box({28,y-.14f,z},{5.84f,.28f,.60f},{concrete},true);
    }
    for (float x : {25.f,31.f}) {
        draw.box({x,-2,31},{.28f,4,58},{alloy},true);
        for (float z : {8.f,54.f})
            draw.box({x,.38f,z},{.15f,.78f,12},{cyan,{},.42f},true);
    }
    for (float z : {16.f,23.f,30.f,39.f,46.f}) {
        draw.box({28,-.64f,z},{4.6f,.085f,.21f},{cyan,{},.95f});
        draw.box({25.55f,-3.96f,z},{.09f,.09f,5},{amber,{},.73f});
    }
    // Platform shelter and the cross-passage keep the main walkable lane clear.
    for (float z : {22.f,38.f})
        draw.box({26.03f,-3.62f,z},{1.25f,.76f,2.65f},{alloy},true);
    draw.door({28,-2.85f,31},5.7f,"Hidden shelter gate",south_shelter_token,shelter_index);
    draw.pickup({29.68f,-3.36f,42},Use::Cache,34,"Shelter supply case","Rescue supplies recovered.");
    draw.log({29.9f,-2.75f,36},"Rainline shelter log","2087 / Last train held for evacuees. Grid overrides locked doors.");
    draw.box({28,3.26f,1},{7.4f,.27f,2.25f},{alloy},false,false,draw.art.slope);
    draw.box({28,2.73f,.58f},{4.f,.77f,.12f},{{224,246,255},draw.art.district_signs[6],.87f});
    for (float x : {24.60f,31.40f})
        draw.box({x,1.59f,1},{.27f,3.18f,.29f},{cyan,{},.61f},true);
}

void debris(ChunkWriter &draw,std::size_t index) {
    const auto accent=district_accents[index];
    const float side=index%2==0 ? 1.f:-1.f;
    for (float z : {-56.f,-34.f,8.f,43.f,65.f}) {
        draw.box({side*7.25f,1.65f,z},{.15f,3.3f,.17f},{alloy},true);
        draw.box({side*6.75f,3.26f,z},{1.04f,.17f,.37f},{alloy});
        draw.box({side*6.69f,3.14f,z},{.51f,.09f,.24f},{accent,{},z==8 ? .12f:.95f});
        if (z!=8) draw.decal({side*5.78f,.042f,z},{2.2f,1,5.3f},draw.art.reflection,accent,true);
    }
    // A stalled shuttle, crash barrier, fallen service drone and hardy street plants.
    draw.box({-side*9,.68f,-29},{2.7f,1.36f,7.4f},{alloy},true,false,draw.art.armor);
    draw.box({-side*9,1.72f,-29},{2.45f,1,6.91f},{concrete,draw.art.industrial_facade,.11f},false,false,draw.art.slope);
    draw.box({-side*9,.88f,-25.28f},{2.14f,.11f,.065f},{amber,{},.60f});
    draw.decal({-side*9,.036f,-29},{4.8f,1,9.7f},draw.art.shadow,{255,255,255});
    draw.box({side*9,.43f,-6},{2.8f,.86f,.84f},{alloy},true,false,draw.art.armor);
    draw.box({side*9,.67f,-5.57f},{2.46f,.17f,.06f},{amber,{},.66f});
    draw.box({-side*11,.31f,9},{1.15f,.62f,.96f},{alloy},true,false,draw.art.armor);
    draw.box({-side*11,.61f,9},{.23f,.07f,.33f},{accent,{},.53f});
    for (float x : {-39.f,-35.f,41.f}) {
        draw.box({x,.21f,-8},{2.8f,.42f,1.72f},{alloy},true);
        for (unsigned i=0;i<5;++i)
            draw.box({x-1.f+static_cast<float>(i)*.48f,.69f,-8},{.28f,.88f,.34f},
                     {{84,128,100}},false,true,draw.art.slope);
    }
}

void blocks(ChunkWriter &draw,std::size_t index) {
    const Rgb accent=district_accents[index];
    const bool low_silhouette=index==3 || index==4 || index==6 || index==7;
    for (float side : {-1.f,1.f}) {
        for (unsigned block=0;block<3;++block) {
            const float b=static_cast<float>(block);
            const float x=side*(block==0 ? 25.f:53.f+3.f*b),z=block==2 ? 55.f:-48.f-13.f*b;
            const float height=low_silhouette ? 4.3f+1.7f*b:8.f+4.f*b+static_cast<float>(index%3)*2.f;
            const Vec3 base{x,height*.5f,z};
            draw.box(base,{16,height,13},{alloy},true);
            draw.box({x,height*.58f,z+6.53f},{15.6f,height*.71f,.055f},
                     {{223,240,250},low_silhouette ? draw.art.industrial_facade:draw.art.violet_facade,.33f});
            draw.box({x,height*.51f,z+6.64f},{12.7f,.12f,.07f},{accent,{},.69f});
            draw.box({x,height+.38f,z},{16.5f,.75f,13.5f},{concrete},false,false,draw.art.armor);
            if (block!=1)
                draw.box({x+1.f,height+1.4f,z},{8.5f,2.0f,7.3f},{alloy},false,false,draw.art.slope);
        }
    }
}

void street_landmark(ChunkWriter &draw,std::size_t index) {
    const auto accent=district_accents[index];
    const float sign_x=index%2==0 ? 12.5f:-12.5f;
    draw.box({sign_x,1.68f,-24},{.18f,3.36f,.18f},{alloy},true);
    draw.box({sign_x,2.88f,-24},{4.6f,.92f,.25f},{{210,240,250},draw.art.district_signs[index],.86f});
    // Distinct street silhouettes close to the junction without blocking its travel lanes.
    if (index==0 || index==5) {
        for (float x : {-16.f,-20.f,-24.f}) {
            draw.box({x,.27f,-8},{3.15f,.54f,2.5f},{concrete},true);
            draw.box({x,1.2f,-8},{.22f,1.5f,.22f},{{104,93,79}},true);
            draw.box({x,2.25f,-8},{1.62f,1.28f,1.58f},{{79,139,111}},false,true,draw.art.slope);
        }
    } else if (index==1 || index==2) {
        for (float x : {10.1f,17.3f}) {
            draw.box({x,1.95f,-1},{.63f,3.9f,.63f},{alloy},true);
            draw.box({x,2.75f,-1.34f},{.18f,1.37f,.05f},{accent,{},.9f});
        }
        draw.box({13.7f,4.16f,-1},{8,.26f,1.8f},{alloy},false,false,draw.art.slope);
    } else if (index==3 || index==7) {
        for (float z : {-4.f,1.f,6.f}) {
            draw.box({-16,.48f,z},{3.52f,.96f,1.45f},{alloy},true);
            draw.box({-16,2.6f,z-.15f},{3.7f,.24f,2.2f},{concrete},false,false,draw.art.slope);
            draw.box({-16,2.56f,z+.9f},{3.4f,.075f,.06f},{accent,{},.86f});
        }
    } else {
        draw.box({-15,1.15f,4},{6.2f,2.3f,2.4f},{alloy,draw.art.industrial_facade},true);
        draw.box({-15,2.62f,4},{6.4f,.65f,2.7f},{concrete},false,false,draw.art.armor);
        for (float x : {-17.f,-13.f})
            draw.box({x,1.15f,5.21f},{.48f,.62f,.034f},{accent,{},.91f});
    }
}

void district_geometry(ChunkWriter &draw,std::size_t index) {
    if (index==6) metro(draw);
    else {
        draw.floor(-82,82,-87,87);
        facility(draw,index);
    }
    debris(draw,index);
    blocks(draw,index);
    street_landmark(draw,index);
    if (index!=6) {
        const Vec3 entry=city_districts[index].local_entrance;
        constexpr std::array<std::string_view,8> logs{
            "2087 / Neighbours moved upstairs after the street locks failed.",
            "2087 / Field array repeated a voice after its transmitter was cut.",
            "2087 / NEXUS ordered the barricades closed with civilians inside.",
            "2087 / Vendors turned their stalls into a medical supply exchange.",
            "2087 / Maintenance isolated the rail batteries before the surge.",
            "2087 / Triage called for an evacuation that never arrived.",
            "",
            "2087 / The memorial recorded the final public broadcast."};
        draw.log(entry+Vec3{3.5f,1.19f,3},"Read city incident log",logs[index]);
        constexpr std::array use{Use::Health,Use::Energy,Use::Cache,Use::DistrictCard,Use::Energy,Use::Health,Use::Cache,Use::Cache};
        draw.pickup(entry+Vec3{-3.4f,.61f,17},use[index],std::array{33u,35u,37u,quarantine_card,38u,39u,34u,40u}[index],
                    index==3 ? "Take quarantine access card":index==0 || index==5 ? "Take field medkit":
                    index==2 || index==7 ? "Recover district data fragment":"Take sealed energy cell",
                    index==3 ? "Quarantine clearance added to inventory.":index==2 || index==7 ?
                    "Recovered a city record from 2087.":"Supply added to inventory.");
    }
    if (index==1) {
        draw.pickup({35,.53f+4,31},Use::Cache,45,"Recover rooftop cache","Recovered the missing Aster field records.",roof_cache_index);
    }
    if (index==7) {
        draw.plaza_checkpoint({0,0,17});
        for (float x : {-17.f,17.f}) {
            draw.box({x,.22f,22},{10,.44f,9},{concrete,draw.art.paving,0,4},true);
            draw.box({x,2.30f,22},{2.7f,4.2f,2.4f},{alloy},true,false,draw.art.slope);
            draw.box({x,3.85f,22},{.12f,2.32f,2.52f},{amber,{},.83f});
        }
    }
    draw.road(-5,5,-87,87);
    draw.road(-82,82,-20,-10);
    for (float stripe : {-4.8f,4.8f}) {
        draw.box({stripe,.029f,0},{.08f,.018f,173},{cyan,{},.30f});
        draw.box({0,.03f,-15+stripe},{163,.018f,.08f},{amber,{},.23f});
    }
    const auto center=city_districts[index].center;
    if (center.x<0) draw.box({-81.75f,2.5f,0},{.5f,5,174},{alloy},true);
    if (center.x>0) draw.box({81.75f,2.5f,0},{.5f,5,174},{alloy},true);
    if (center.z<-1) draw.box({0,2.5f,-86.75f},{164,5,.5f},{alloy},true);
    if (center.z>-1) draw.box({0,2.5f,86.75f},{164,5,.5f},{alloy},true);
}

float distance_to_district(Vec3 p,const CityDistrict &district) {
    const float dx=std::max(0.f,std::abs(p.x-district.center.x)-district_half_x);
    const float dz=std::max(0.f,std::abs(p.z-district.center.z)-district_half_z);
    return dx*dx+dz*dz;
}
}

bool expansion_shelter(Vec3 point) {
    const int district=district_at(point);
    if (district<0) return false;
    const auto index=static_cast<std::size_t>(district);
    const Vec3 p=point-city_districts[index].center-city_districts[index].local_entrance;
    if (index==6) return point.y<-1.4f;
    return std::abs(p.x)<half_widths[index] && p.z>0 && p.z<facility_depth && p.y<facility_height-.2f;
}

void install_city_expansion(lam::World &world,const Art &art,City &city) {
    city.expanded=true;
    city.expansion_art=art;
    for (std::size_t i=0;i<city.chunks.size();++i) {
        ChunkWriter draw(world,city,i,Pass::Metadata);
        district_geometry(draw,i);
    }
}

void stream_city(lam::World &world,City &city,Vec3 position,Weather weather) {
    if (!city.expanded) return;
    const Vec3 delta=position-city.stream_position;
    if (city.has_stream_position && city.surface_weather==weather && delta.x*delta.x+delta.z*delta.z<2.25f)
        return;
    city.has_stream_position=true;
    city.stream_position=position;
    for (std::size_t i=0;i<city.chunks.size();++i) {
        auto &chunk=city.chunks[i];
        const auto &district=city_districts[i];
        const float distance=distance_to_district(position,district);
        const bool load=!chunk.resident && distance<=load_range*load_range;
        if (chunk.resident && distance>unload_range*unload_range) {
            for (const auto entity:chunk.meshes) world.destroy(entity);
            chunk.meshes.clear();
            chunk.road_surfaces.clear();
            chunk.reflections.clear();
            chunk.resident=false;
        } else if (load) {
            ChunkWriter draw(world,city,i,Pass::Exterior);
            district_geometry(draw,i);
            chunk.resident=true;
        }
        if (chunk.resident && (load || city.surface_weather!=weather)) {
            const auto wet=weather_profile(weather).rain;
            for (const auto e:chunk.reflections) world.get<MeshInstance>(e).visible=wet>0;
            for (const auto road:chunk.road_surfaces) {
                auto &material=world.get<MeshInstance>(road).material;
                material.tint={static_cast<std::uint8_t>(65.f-17.f*wet),
                               static_cast<std::uint8_t>(78.f-13.f*wet),
                               static_cast<std::uint8_t>(96.f-7.f*wet)};
                material.emission=.07f*wet;
            }
        }
        const Vec3 offset=position-(district.center+district.local_entrance+Vec3{0,0,12});
        const float interior_distance=offset.x*offset.x+offset.z*offset.z;
        if (chunk.interior_resident && interior_distance>47.f*47.f) {
            for (const auto entity:chunk.interior) world.destroy(entity);
            chunk.interior.clear();
            chunk.interior_resident=false;
        } else if (!chunk.interior_resident && i!=6 && interior_distance<=36.f*36.f) {
            ChunkWriter draw(world,city,i,Pass::Interior);
            district_geometry(draw,i);
            chunk.interior_resident=true;
        }
    }
    city.surface_weather=weather;
}
}
