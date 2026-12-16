#include "city.h"
#include "showcase_assets.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <utility>

namespace echo {
namespace {
using namespace lam::three;

constexpr Rgb cyan{79, 227, 244}, violet{174, 108, 240}, amber{242, 169, 94};
constexpr Rgb concrete{86, 99, 116}, gunmetal{52, 65, 83}, road{65, 73, 88};

class District {
public:
    District(lam::World &world, const Art &art) : world_(world), art_(art) {}

    lam::Entity mesh(MeshId mesh_id, Vec3 center, Vec3 size, lam::three::Material material, Vec3 angles = {},
              bool detail = false, bool shadow = false) {
        const auto e = world_.create();
        world_.add<Transform3D>(e, Transform3D{center, angles, size});
        world_.add<MeshInstance>(e, MeshInstance{mesh_id, material, true, detail, shadow});
        ++city.meshes;
        return e;
    }

    void box(Vec3 center, Vec3 size, lam::three::Material material, bool solid = false, bool detail = false) {
        mesh(art_.box, center, size, material, {}, detail && !solid);
        if (solid) city.solids.push_back({center - size * .5f, center + size * .5f});
    }

    void shade(Vec3 center, Vec3 size) {
        if (!art_.shadow.value) return;
        mesh(art_.plane, center, size, {{255,255,255}, art_.shadow, 1}, {}, true, true);
    }

    // Local +Z is the front of a prop. Collision is reserved for axis-aligned road props.
    void prop(Vec3 origin, float yaw, Vec3 center, Vec3 size, lam::three::Material finish, MeshId shape,
              bool detail = false) {
        mesh(shape, origin + rotate(center, {0,yaw,0}), size, finish, {0,yaw,0}, detail);
    }

    void entrance(Vec3 face, float yaw, Rgb accent) {
        auto part = [&](Vec3 center, Vec3 size, lam::three::Material material, MeshId shape) {
            prop(face, yaw, center, size, material, shape);
        };
        part({0,1.12f,.06f}, {2.43f,2.28f,.16f}, {{34,44,59}}, art_.box);
        for (float side : {-1.f, 1.f}) {
            part({side * .56f,1.04f,.17f}, {1.03f,2.02f,.07f}, {{77,111,133}, {}, .10f}, art_.box);
            part({side * .13f,1.02f,.22f}, {.035f,.32f,.035f}, {accent, {}, .72f}, art_.box);
            part({side * 1.26f,1.23f,.28f}, {.13f,2.41f,.40f}, {concrete}, art_.box);
        }
        part({0,2.58f,.63f}, {3.40f,.24f,1.48f}, {gunmetal}, art_.slope);
        part({0,2.53f,1.31f}, {2.76f,.07f,.058f}, {accent, {}, 1}, art_.box);
        part({0,.035f,.72f}, {3.25f,.09f,1.53f}, {concrete, art_.paving, 0, 2}, art_.box);
    }

    void tower(Vec3 base, float width, float depth, int floors, int style, Rgb accent) {
        const float height = static_cast<float>(floors) * 1.48f;
        const float podium = style == 1 ? 3.6f : 2.8f;
        const TextureId skin = style == 2 ? art_.industrial_facade :
                               style == 1 ? art_.violet_facade : art_.cyan_facade;
        box(base + Vec3{0,height*.5f,0}, {width,height,depth}, {gunmetal}, true);
        box(base + Vec3{0,podium*.5f,0}, {width+.17f,podium,depth+.17f}, {concrete});
        const float windows = height - podium;
        const float center = podium + windows*.5f;
        for (float side : {-1.f, 1.f}) {
            box(base + Vec3{0,center,side*(depth*.5f+.032f)}, {width-.14f,windows,.048f},
                {{255,255,255},skin,.26f});
            box(base + Vec3{side*(width*.5f+.032f),center,0}, {.048f,windows,depth-.14f},
                {{255,255,255},skin,.26f});
            box(base + Vec3{side*(width*.42f),center,-depth*.5f-.08f}, {.20f,windows,.15f}, {concrete});
            if (style == 0)
                box(base + Vec3{side*width*.42f,center,depth*.5f+.10f}, {.058f,windows,.063f}, {accent,{},.88f});
        }
        box(base + Vec3{0,podium,0}, {width+.44f,.20f,depth+.42f}, {gunmetal});
        box(base + Vec3{0,height,0}, {width+.45f,.22f,depth+.45f}, {concrete});

        if (style == 0) {
            mesh(art_.slope, base + Vec3{0,height+1.43f,0}, {width*.72f,2.8f,depth*.70f}, {gunmetal});
            box(base + Vec3{0,height+2.85f,0}, {width*.45f,.10f,depth*.43f}, {accent,{},.94f});
            box(base + Vec3{0,height+4.0f,0}, {.105f,2.3f,.105f}, {concrete}, false, true);
            box(base + Vec3{0,height+5.2f,0}, {.22f,.16f,.22f}, {amber,{},1}, false, true);
        } else if (style == 1) {
            for (int tier = 1; tier <= 3; ++tier) {
                const float t = static_cast<float>(tier);
                box(base + Vec3{width*.11f,height+t*.74f,0},
                    {width*(.91f-.16f*t),.76f,depth*(.94f-.15f*t)}, {tier == 3 ? concrete : gunmetal});
            }
            box(base + Vec3{width*.11f,height+1.36f,depth*.32f}, {width*.54f,.095f,.075f}, {accent,{},.97f});
        } else {
            for (float x : {-1.6f, 1.6f}) {
                mesh(art_.armor, base + Vec3{x,height+.56f,.65f}, {2.12f,1.22f,2.55f}, {concrete});
                for (int grille = 0; grille < 4; ++grille)
                    box(base + Vec3{x-.64f + static_cast<float>(grille)*.41f,height+.65f,1.93f},
                        {.20f,.59f,.05f}, {{39,56,72}}, false, true);
            }
            box(base + Vec3{0,height+.27f,-depth*.47f}, {width*.76f,.08f,.10f}, {amber,{},.9f});
        }
        const float street = base.x < 0 ? 1.f : -1.f;
        entrance(base + Vec3{street*(width*.5f+.11f),0,0}, street*1.5707963f, accent);
        ++city.buildings;
    }

    void barrier(Vec3 origin, Rgb accent) {
        box(origin + Vec3{0,.55f,0}, {1.7f,1.1f,1.3f}, {concrete}, true);
        box(origin + Vec3{0,.91f,0}, {1.76f,.12f,1.37f}, {accent,{},.91f});
        for (float x : {-.50f, 0.f, .50f})
            mesh(art_.box, origin + Vec3{x,.62f,.66f}, {.16f,.4f,.032f}, {gunmetal}, {0,0,-.40f}, true);
        shade(origin + Vec3{0,.028f,0}, {2.8f,1,2.1f});
    }

    void vehicle(Vec3 origin, bool reverse, Rgb paint, bool carrier) {
        const float yaw = reverse ? 3.1415926f : 0.f;
        const float length = carrier ? 4.1f : 3.50f;
        auto part = [&](Vec3 center, Vec3 size, lam::three::Material material, MeshId shape) {
            prop(origin, yaw, center, size, material, shape);
        };
        part({0,.49f,0}, {1.81f,.55f,length}, {gunmetal}, art_.armor);
        part({0,.78f,0}, {1.84f,.35f,length*.94f}, {paint}, art_.slope);
        part({0,1.04f,-.35f}, {1.50f,carrier ? .64f : .46f,length*.53f}, {{50,75,96}}, art_.slope);
        part({0,1.33f,-.37f}, {1.25f,.055f,length*.31f}, {concrete}, art_.armor);
        for (float x : {-.78f,.78f}) {
            for (float z : {-length*.31f,length*.31f})
                part({x,.31f,z}, {.43f,.54f,.62f}, {{29,38,48}}, art_.armor);
            part({x*.77f,.70f,length*.45f}, {.49f,.07f,.045f}, {{105,183,195},{},.42f}, art_.box);
            part({x*.77f,.71f,-length*.45f}, {.46f,.09f,.05f}, {{180,97,89},{},.52f}, art_.box);
        }
        city.solids.push_back({origin + Vec3{-.93f,0,-length*.5f}, origin + Vec3{.93f,1.32f,length*.5f}});
        shade(origin + Vec3{0,.029f,0}, {2.65f,1,length+1.05f});
        ++city.vehicles;
    }

    void bench(Vec3 p) {
        box(p + Vec3{0,.45f,0}, {1.66f,.13f,.61f}, {concrete}, true);
        box(p + Vec3{0,.74f,-.25f}, {1.67f,.45f,.13f}, {gunmetal}, true);
        for (float x : {-.62f,.62f})
            box(p + Vec3{x,.22f,0}, {.15f,.45f,.50f}, {gunmetal}, true);
        shade(p + Vec3{0,.047f,0}, {2.3f,1,1.28f});
    }

    void crates(Vec3 p) {
        for (float x : {-.49f,.49f}) {
            box(p + Vec3{x,.36f,0}, {.86f,.72f,.80f}, {gunmetal}, true);
            box(p + Vec3{x,.59f,.405f}, {.71f,.07f,.02f}, {amber,{},.45f}, false, true);
        }
        box(p + Vec3{.37f,.95f,0}, {.63f,.46f,.63f}, {concrete}, true);
        shade(p + Vec3{0,.047f,0}, {2.5f,1,1.50f});
    }

    void signal(Vec3 p, Rgb accent) {
        box(p + Vec3{0,1.28f,0}, {.17f,2.55f,.17f}, {gunmetal}, true);
        box(p + Vec3{0,2.95f,0}, {1.96f,.76f,.16f}, {{240,248,255},art_.sign,.65f});
        for (float side : {-1.f, 1.f}) {
            box(p + Vec3{0,3.32f,.095f*side}, {1.96f,.037f,.047f}, {accent,{},.91f});
            box(p + Vec3{0,2.58f,.095f*side}, {1.96f,.037f,.047f}, {accent,{},.91f});
        }
        for (int line = 0; line < 4; ++line)
            box(p + Vec3{.28f,3.52f+.14f*static_cast<float>(line),0},
                {.94f-.13f*static_cast<float>(line),.035f,.065f}, {accent,{},.90f}, false, true);
    }

    void meridian_showcase() {
        if (!art_.showcase) return;
        const auto &bank=*art_.showcase;
        const auto model=[&](StreetProp kind,Vec3 at,float yaw,float scale,bool detail=false) {
            for (const auto &part:bank.props[static_cast<std::size_t>(kind)])
                mesh(part.mesh,at,{scale,scale,scale},part.material,{0,yaw,0},detail);
        };
        auto asphalt=bank.road;
        asphalt.uv_repeat=5.f;
        for (float z:{-5.8f,6.2f,18.2f})
            mesh(art_.plane,{0,.025f,z},{9.35f,1,12},asphalt);
        auto paving=bank.pavement;
        paving.uv_repeat=2.f;
        auto wall=bank.wall;
        wall.uv_repeat=2.f;
        auto metal=bank.panel;
        metal.uv_repeat=1.5f;
        for (float side:{-1.f,1.f}) {
            const auto accent=side<0 ? amber:cyan;
            for (float z:{-7.f,-1.f,5.f,11.f,17.f}) {
                mesh(art_.plane,{side*5.8f,.023f,z},{2.45f,1,6.f},paving);
                box({side*4.82f,.034f,z},{.28f,.051f,1.3f},metal,false,true);
                for (int rib=0;rib<5;++rib)
                    box({side*4.82f,.067f,z+static_cast<float>(rib-2)*.21f},{.21f,.013f,.045f},
                        {{44,51,59}},false,true);
            }
            for (float z:{-8.6f,1.8f,16.5f}) {
                const float x=side*7.66f;
                box({x,2.12f,z},{.38f,4.23f,4.63f},wall,true);
                box({x-side*.225f,1.51f,z+.32f},{.08f,2.56f,2.03f},metal);
                box({x-side*.29f,1.58f,z-1.24f},{.08f,1.36f,.98f},{{45,94,107},{},.32f});
                box({x-side*.33f,1.60f,z+.99f},{.085f,2.29f,.05f},{accent,{},.94f});
                box({x-side*.70f,3.12f,z},{1.63f,.23f,4.88f},{gunmetal});
                box({x-side*1.50f,3.04f,z},{.06f,.085f,4.60f},{accent,{},.90f});
                for (float offset:{-1.69f,1.57f})
                    box({x-side*.36f,3.58f,z+offset},{.39f,1.29f,.55f},metal,false,true);
            }
            for (float z:{-4.4f,8.2f,21.1f}) {
                const Vec3 bed{side*6.75f,.18f,z};
                box(bed,{.87f,.37f,1.53f},metal,true);
                for (int leaves=0;leaves<5;++leaves) {
                    const auto i=static_cast<float>(leaves);
                    mesh(art_.slope,bed+Vec3{0,.38f+.035f*i,(i-2)*.23f},
                         {.25f,.76f,.29f},{{72,98,71}},{.24f*(i-2),side*.45f,.19f*(i-2)},true);
                }
            }
        }
        model(StreetProp::Truck,{-3.25f,.32f,-9.1f},.08f,3.8f);
        city.solids.push_back({{-4.32f,0,-10.88f},{-2.18f,2.16f,-7.32f}});
        shade({-3.25f,.023f,-9.1f},{3.25f,1,4.9f});
        model(StreetProp::Cargo,{5.95f,.028f,10.2f},.36f,1.44f);
        city.solids.push_back({{5.47f,0,9.69f},{6.44f,.72f,10.73f}});
        model(StreetProp::Containers,{-6.56f,.028f,-5.6f},.38f,1.06f,true);
        model(StreetProp::Canopy,{7.77f,0,-5.1f},-1.57f,1.35f,true);
        model(StreetProp::Turbine,{10.5f,5.4f,8.2f},.70f,1.3f,true);
        box({4.42f,4.55f,-13.8f},{5.90f,3.52f,.32f},metal);
        mesh(art_.plane,{4.42f,4.55f,-13.62f},{5.59f,1,3.18f},bank.poster,{1.5707963f,0,0});
        box({4.42f,6.34f,-13.58f},{5.98f,.067f,.09f},{amber,{},.96f});
        box({4.42f,2.75f,-13.58f},{5.98f,.042f,.08f},{cyan,{},.86f});
        for (float x:{2.1f,6.7f})
            box({x,1.38f,-13.8f},{.24f,2.76f,.27f},metal,true);
        for (float z:{-6.7f,-5.4f,-4.8f}) {
            const float spin=z*.97f;
            mesh(art_.slope,{4.04f,.08f,z},{.47f,.13f,.28f},metal,{.31f,spin,.16f},true);
        }
        attach_action(city,{Use::Terminal,{6.28f,1.15f,-6.68f},"Read Meridian service relay",
            "MERIDIAN SERVICE: The last train left empty. Helix moved the people still waiting into its emergency lobby."});
        box({6.43f,1.15f,-6.68f},{.27f,.48f,.58f},{cyan,{},.62f},true);
    }

    void slab(float left,float right,float north,float south,float top,Rgb color) {
        box({(left+right)*.5f,top-.3f,(north+south)*.5f},{right-left,.6f,south-north},
            {color,art_.paving,0,16},true);
    }

    void avenue(float left,float right,float north,float south,float y=.009f) {
        const Bounds b{{left,y,north},{right,y,south}};
        city.roads.push_back(b);
        box((b.min+b.max)*.5f,{right-left,.018f,south-north},{road,art_.asphalt,0,15});
    }

    void door(Vec3 center,float width,bool east_west=false,unsigned gate=0) {
        const Vec3 size=east_west ? Vec3{.25f,2.30f,width}:Vec3{width,2.30f,.25f};
        const auto entity=mesh(art_.box,center,size,{gate==1 ? concrete:Rgb{76,115,132},art_.industrial_facade,gate==1 ? .08f:.33f});
        const auto index=city.doors.size();
        city.doors.push_back({Door{Bounds{center-size*.5f,center+size*.5f}},entity});
        attach_action(city,{Use::Door,center,gate==1 ? "Concealed maintenance door":
                           gate==2 ? "NEXUS archive bulkhead":"Access door",{},index,0,false,false,gate});
    }

    void stairway(float x,float z,float width,int steps,float first_top,float rise,float tread) {
        const float bottom=std::min(first_top,first_top+static_cast<float>(steps)*rise)-.34f;
        for (int i=0;i<steps;++i) {
            const float n=static_cast<float>(i);
            const float top=first_top+n*rise;
            box({x,(bottom+top)*.5f,z+(n+.5f)*tread},{width,top-bottom,std::abs(tread)},{concrete},true);
            if (i%3==0)
                box({x,top+.014f,z+n*tread+.048f},{width*.90f,.021f,.07f},{cyan,{},.66f},false,true);
        }
    }

    void ramp(float x,float start,float finish,float width,float rise) {
        const int increments=static_cast<int>(std::ceil(rise/.10f));
        for (int i=0;i<increments;++i) {
            const float before=static_cast<float>(i)/static_cast<float>(increments);
            const float after=static_cast<float>(i+1)/static_cast<float>(increments);
            const float a=std::lerp(start,finish,before),b=std::lerp(start,finish,after);
            city.solids.push_back({{x-width*.5f,0,std::min(a,b)},
                                  {x+width*.5f,rise*after,std::max(a,b)}});
        }
        const float run=finish-start;
        const float tilt=-(run>0.f ? 1.f:-1.f)*std::atan2(rise,std::abs(run));
        mesh(art_.box,{x,rise*.5f-.035f,(start+finish)*.5f},
             {width,.095f,std::hypot(run,rise)},{gunmetal,art_.paving,0,4},{tilt,0,0});
    }

    void broken_lamp(Vec3 p,Rgb accent) {
        mesh(art_.armor,p+Vec3{.17f,1.48f,0},{.18f,3.0f,.18f},{gunmetal},{0,0,-.16f},true);
        const auto head=mesh(art_.box,p+Vec3{.43f,2.91f,0},{.52f,.10f,.30f},{accent,{},.91f});
        city.damaged_lights.push_back(head);
        for (int i=0;i<3;++i) {
            const auto spark=mesh(art_.box,p+Vec3{.51f+.07f*static_cast<float>(i),2.77f,0},
                {.027f,.17f,.027f},{amber,{},1},{.35f*static_cast<float>(i),0,.41f},true);
            city.sparks.push_back(spark);
        }
    }

    void expand(bool outer_city) {
        // Signal Heights: civic tower and a broad, readable northern approach.
        avenue(-5.8f,5.8f,-85,-39,.011f);
        avenue(-75,75,-69,-59,.025f);
        for (float side : {-1.f,1.f}) {
            box({side*4.4f,.028f,-61},{.09f,.026f,43},{side<0 ? cyan:violet,{},.72f});
            for (int rank=0;rank<3;++rank) {
                const float n=static_cast<float>(rank);
                const Vec3 base{side*(21+n*18),0,-74};
                tower(base,11+n*1.1f,8,10+rank*4,rank,side<0 ? cyan:violet);
            }
        }
        box({3.4f,2.5f,-68},{1.8f,5,1.8f},{gunmetal},true);
        for (int tier=0;tier<4;++tier) {
            const float y=4.9f+static_cast<float>(tier)*2.75f;
            mesh(art_.slope,{3.4f,y,-68},{3.0f-static_cast<float>(tier)*.44f,2.8f,2.3f},
                 {tier%2==0 ? violet:gunmetal,{},.47f});
        }
        broken_lamp({-6.3f,0,-56},violet);

        // Glass Exchange: open brokerage hall, rear airlock and a concealed maintenance vault.
        avenue(-80,-38,6,15,.015f);
        avenue(-70,-65,-55,6,.016f);
        slab(-76,-56,7,22,.025f,concrete);
        box({-76,1.88f,14.5f},{.32f,3.76f,15},{gunmetal},true);
        box({-56,1.88f,14.5f},{.32f,3.76f,15},{gunmetal},true);
        box({-66,1.88f,22},{20,3.76f,.34f},{gunmetal},true);
        box({-70,1.88f,7},{12,3.76f,.32f},{concrete},true);
        box({-57.6f,1.88f,7},{3.2f,3.76f,.32f},{concrete},true);
        box({-66,3.98f,14.5f},{20,.44f,15},{gunmetal},true);
        stairway(-73.45f,-2.72f,2.7f,18,4.20f/18.f,4.20f/18.f,.54f);
        box({-75.9f,4.69f,14.5f},{.16f,.98f,15},{concrete},true);
        box({-56.1f,4.69f,14.5f},{.16f,.98f,15},{concrete},true);
        box({-66,4.69f,21.91f},{20,.98f,.16f},{concrete},true);
        box({-64,4.69f,7.10f},{15.8f,.98f,.16f},{concrete},true);
        box({-61,4.74f,16.4f},{2.1f,1.08f,1.8f},{gunmetal},true);
        box({-61,5.30f,16.4f},{2.0f,.10f,.16f},{violet,{},.87f});
        box({-66,3.1f,6.8f},{18,.16f,.12f},{cyan,{},.89f});
        box({-73.65f,1.44f,15.4f},{4.7f,2.88f,.30f},{concrete},true);
        box({-62.4f,1.44f,15.4f},{12.8f,2.88f,.30f},{concrete},true);
        door({-70.0f,1.175f,15.4f},2.55f);
        bench({-65.5f,.025f,11.5f});
        crates({-72.0f,.025f,19.9f});
        signal({-61.4f,0,5.4f},cyan);
        vehicle({-63,0,2},true,{85,118,132},false);
        for (float z : {-42.f,-17.f,34.f,58.f}) {
            tower({-64,0,z},12,11,z < 0 ? 11 : 8,z < 0 ? 0 : 2,violet);
            broken_lamp({-53,0,z+4},cyan);
        }

        // Relay Works: open workshops and a shallow service ramp to a walkable Skydeck.
        avenue(38,80,-31,-20,.014f);
        avenue(55,64,-58,6,.020f);
        slab(50,66,8,24,5.04f,gunmetal);
        box({50,2.36f,16},{.35f,4.72f,16},{concrete},true);
        box({66,2.36f,16},{.35f,4.72f,16},{concrete},true);
        box({58,2.36f,24},{16,4.72f,.35f},{gunmetal},true);
        box({54.3f,2.36f,8},{8.6f,4.72f,.35f},{gunmetal},true);
        box({64,2.36f,8},{4,4.72f,.35f},{gunmetal},true);
        door({60.3f,1.15f,8},3.25f);
        stairway(53.7f,-4.6f,3.5f,21,.24f,.24f,.60f);
        for (float side : {-1.f,1.f})
            box({58+side*7.9f,5.61f,16},{.18f,1.15f,16},{concrete},true);
        box({54.2f,5.58f,23.9f},{8.4f,1.1f,.18f},{concrete},true);
        box({64,5.58f,23.9f},{4,1.1f,.18f},{concrete},true);
        ramp(60.25f,46.f,24.f,3.45f,5.04f);
        box({60.8f,5.58f,8.15f},{10.2f,1.1f,.18f},{concrete},true);
        box({61.1f,1.09f,17},{3.3f,2.18f,2.5f},{gunmetal},true);
        box({61.1f,2.24f,17},{2.8f,.10f,.34f},{cyan,{},1});
        for (float z : {-50.f,-33.f,33.f,52.f,68.f}) {
            const float x=z<0 || z==33.f ? 73.f:61.f;
            box({x,2.2f,z},{10.5f,4.4f,8.4f},{gunmetal,art_.industrial_facade},true);
            mesh(art_.slope,{x,4.9f,z},{11.2f,1.25f,8.8f},{concrete});
            box({x,5.6f,z-1},{1.1f,1.2f,2},{gunmetal});
            broken_lamp({x-7,0,z-1},amber);
        }
        vehicle({49,0,-26},false,{85,102,108},true);
        vehicle({68,0,28},false,{96,105,131},true);
        crates({62,0,-23});
        ramp(71,-8,-3.2f,3.4f,1.20f);
        box({71,.60f,-1.85f},{3.4f,1.20f,2.7f},{concrete},true);
        box({71,.86f,-.45f},{3.4f,.13f,.13f},{amber,{},.87f});
        signal({58,0,-28},cyan);

        // Rainline station: open stairs, a cut-and-cover concourse and an under-road service tunnel.
        avenue(-6,6,36,83,.013f);
        avenue(8,13,44,81,.014f);
        avenue(-63,11,65,73,.015f);
        slab(14,22,44,69,-4.0f,concrete);
        stairway(18,44,7.6f,16,-.24f,-.24f,.58f);
        for (float x : {14.08f,21.92f}) {
            box({x,-1.78f,50.8f},{.25f,4.4f,13.6f},{gunmetal},true);
            box({x,.49f,55.8f},{.18f,1.04f,23.6f},{concrete},true);
        }
        box({14.08f,-1.78f,63.7f},{.25f,4.4f,12.2f},{gunmetal},true);
        box({21.92f,-1.78f,58.8f},{.25f,4.4f,2.4f},{gunmetal},true);
        box({18,-1.9f,68.9f},{8,4.3f,.27f},{concrete},true);
        box({18,-.23f,61.3f},{7.8f,.41f,12},{gunmetal},true);
        slab(21.9f,48,61.3f,68.7f,-4.0f,gunmetal);
        box({35,-2.02f,61.35f},{26.2f,4.0f,.25f},{concrete},true);
        box({32.25f,-2.02f,68.65f},{20.7f,4.0f,.25f},{concrete},true);
        box({46.5f,-2.02f,68.65f},{3.2f,4.0f,.25f},{concrete},true);
        box({43.8f,-.58f,68.65f},{2.2f,1.20f,.3f},{concrete},true);
        door({43.8f,-2.85f,68.65f},2.20f,false,1);
        if (outer_city) blackout_passage();
        else box({47.9f,-2.02f,65},{.29f,4.0f,7.6f},{gunmetal},true);
        door({32,-2.85f,65.1f},3.8f,true);
        // Partition leaves one closable doorway in the tunnel.
        box({32,-2.05f,62.4f},{.34f,3.9f,1.85f},{gunmetal},true);
        box({32,-2.05f,67.7f},{.34f,3.9f,1.75f},{gunmetal},true);
        for (int i=0;i<7;++i) {
            const float x=23.f+3.8f*static_cast<float>(i);
            box({x,-.88f,65},{.18f,.095f,4.6f},{i%3==0 ? violet:cyan,{},.93f});
            box({x,-3.975f,65},{.12f,.04f,5.9f},{gunmetal},false,true);
        }
        slab(40.7f,57.3f,68.7f,80.f,-4.f,gunmetal);
        for (float x:{40.7f,57.3f}) box({x,-2.f,74.4f},{.28f,4.f,11.4f},{concrete},true);
        box({52.5f,-2.f,68.55f},{9.6f,4.f,.28f},{concrete},true);
        box({49,-2.f,79.8f},{16.6f,4.f,.28f},{concrete},true);
        box({49,-2.f,70.3f},{.25f,4.f,3.6f},{gunmetal},true);
        box({49,-2.f,77.f},{.25f,4.f,5.6f},{gunmetal},true);
        box({49,-.58f,73.15f},{.29f,1.2f,2.1f},{gunmetal},true);
        door({49,-2.85f,73.15f},2.10f,true,2);
        box({46.8f,-3.41f,75.8f},{1.2f,1.18f,2.6f},{gunmetal,art_.industrial_facade},true);
        box({42.2f,-3.28f,75.8f},{1.6f,1.44f,.88f},{concrete,art_.industrial_facade},true);
        box({55.2f,-3.46f,74.8f},{1.2f,1.08f,2.3f},{gunmetal},true);
        for (float x:{42.f,47.f,52.f,56.f})
            box({x,-.92f,74.7f},{.18f,.12f,3.2f},{violet,{},.92f});
        for (float z:{70.5f,74.8f,77.8f}) {
            box({40.88f,-1.53f,z},{.075f,.07f,1.0f},{cyan,{},.9f});
            box({57.11f,-1.53f,z},{.075f,.07f,1.0f},{violet,{},.9f});
        }
        const auto relay=mesh(art_.armor,signal_relay,{.66f,.63f,.28f},{violet,{},.79f});
        attach_action(city,{Use::SignalRelay,signal_relay,"Decode Rainline relay",
                            "The wall panel answers the pulse. Use Echo Vision nearby."},relay);
        const Vec3 card{42.2f,-2.47f,75.57f}, fragment{55.2f,-2.72f,74.6f};
        const auto chip=mesh(art_.armor,card,{.28f,.15f,.24f},{amber,{},.92f});
        const auto core=mesh(art_.armor,fragment,{.49f,.36f,.46f},{violet,{},1});
        attach_action(city,{Use::SignalCard,card,"Take Rainline access card",{},0,24},chip);
        attach_action(city,{Use::Fragment,fragment,"Recover NEXUS signal fragment",{},0,25},core);
        signal({11,0,43},cyan);
        for (float x : {-42.f,-23.f,34.f,53.f}) {
            tower({x,0,77},10,8,x>0 ? 8:13,2,x>0 ? cyan:violet);
            broken_lamp({x,0,72},violet);
        }
        vehicle({-10,0,52},false,{94,101,123},true);

        // Silhouettes beyond the walkable perimeter. These use shared meshes and fog into the sky.
        for (int i=0;!outer_city && i<28;++i) {
            const float x=-96.f+7.4f*static_cast<float>(i);
            const float h=13.f+static_cast<float>((i*17)%31);
            box({x,h*.5f,-98.f-static_cast<float>(i%3)*4},{5.5f,h,7.0f},
                {{59,71,92},art_.violet_facade,.28f},false,true);
        }
    }

    void blackout_passage() {
        constexpr Rgb warning{250,176,96}, rail{72,91,108};
        slab(47.9f,60,61.3f,68.6f,-4,gunmetal);
        slab(51,57,51.36f,61.31f,-4,gunmetal);
        for (float z:{62.2f,67.8f}) box({47.9f,-2.02f,z},{.29f,4,2.35f},{gunmetal},true);
        box({47.9f,-.58f,65.1f},{.29f,1.2f,3.8f},{gunmetal},true);
        door(blackout_gate_point,3.45f,true);
        auto &hatch=city.actions.back();
        hatch.label="Blackout service hatch";
        hatch.required_token=blackout_scan;
        hatch.discover_site=blackout_site_index;
        for (float z:{61.37f,68.55f}) {
            if (z>65) box({54,-2,z},{12,4,.29f},{gunmetal},true);
            else {
                box({49.45f,-2,z},{3.1f,4,.29f},{gunmetal},true);
                box({58.5f,-2,z},{3,4,.29f},{gunmetal},true);
            }
        }
        box({59.9f,-2,65},{.29f,4,7.4f},{gunmetal},true);
        stairway(54,61.80f,5.8f,18,-4.f+4.f/18.f,4.f/18.f,-.58f);
        for (float x:{51.f,57.f}) {
            box({x,-1.65f,56.48f},{.19f,4.7f,10.6f},{rail},true);
            box({x,.73f,56.48f},{.30f,.12f,10.6f},{warning,{},.81f});
        }
        box({54,.58f,61.81f},{6,.97f,.17f},{rail},true);
        for (float x:{49.4f,53.2f,57.f}) {
            city.blackout_lamps.push_back(mesh(art_.box,{x,-.63f,65.8f},{.25f,.12f,3.1f},{warning,{},.24f}));
            box({x,-3.97f,67.88f},{2.9f,.023f,.09f},{warning,{},.65f});
        }
        box({51.45f,-3.57f,66.9f},{1.45f,.86f,1.05f},{gunmetal},true);
        box({57.5f,-3.47f,66.8f},{1.22f,1.06f,1.12f},{rail},true);
        box({56.45f,-3.52f,65.92f},{1.09f,.96f,.78f},{rail},true);
        const auto recorder=mesh(art_.armor,blackout_recorder_point,{.45f,.26f,.32f},{warning,{},.96f});
        attach_action(city,{Use::Cache,blackout_recorder_point,"Recover the evacuation recorder",
                            "Recorder secured. Take the escape stairs to the egress checkpoint.",
                            0,blackout_recorder,false,false,0,blackout_scan},recorder);

        const auto panel=[&](Use use,Vec3 p,std::string_view label,std::string_view message,unsigned requirement=64) {
            box(p-Vec3{0,.65f,0},{.62f,1.2f,.38f},{rail},true);
            const auto screen=mesh(art_.armor,p,{.58f,.36f,.26f},{warning,{},.91f});
            attach_action(city,{use,p,label,message,use==Use::Checkpoint ? egress_checkpoint_index:0u,
                                0,false,false,0,requirement},screen);
        };
        panel(Use::BlackoutNotice,blackout_dispatch_point,"Read evacuation dispatch",
              "2087 / Rainline rescue frequency dark. Restore the concourse breaker.");
        panel(Use::BlackoutPower,blackout_power_point,"Restore Rainline breaker",
              "Backup power restored. Follow the amber conduit and scan the east tunnel wall.",blackout_notice);
        panel(Use::Checkpoint,landmarks[egress_checkpoint_index].location+Vec3{0,1.3f,0},
              "Use Rainline Egress checkpoint","Evacuation recording uploaded.");
        for (float z:{20.f,25.f,30.f,36.f,41.f}) {
            box({7.9f,.042f,z},{1.75f,.035f,.13f},{warning,{},.76f});
            if (z==36) continue;
            box({-7.8f,.42f,z},{1.2f,.86f,.72f},{rail},true);
        }
        for (float x:{24.f,28.f,34.f,40.f,44.f})
            city.blackout_lamps.push_back(mesh(art_.box,{x,-3.965f,63.5f},{2.9f,.025f,.085f},{warning,{},.24f}));
        attach_action(city,{Use::Terminal,{51.1f,-2.65f,67.1f},"Read rescue team log",
            "2087 / We sent the last evacuees up the east stair. The Sentinel stayed.",
            0,0,false,false,0,blackout_scan});
        box({51.1f,-2.65f,67.1f},{.51f,.25f,.12f},{warning,{},.88f});
        signal({10.5f,0,40},warning);
        box({18,3.72f,43.96f},{7.4f,.74f,.23f},{{224,242,252},art_.rail_sign,.89f});
        for (const float x:{13.55f,22.45f}) {
            box({x,1.88f,44},{.28f,3.78f,.36f},{gunmetal},true);
            box({x,2.36f,43.8f},{.075f,2.45f,.05f},{warning,{},.91f});
        }
        box({-7,2.86f,12.06f},{4.28f,.92f,.13f},{{225,242,252},art_.dispatch_sign,.90f});
        box({-7,3.43f,12.64f},{4.53f,.23f,1.65f},{rail},false,false);
        shade({-7,.036f,12.3f},{3.f,1,2.35f});
        bench({-7.1f,0,22.5f});
        vehicle({8.9f,0,28},true,{95,111,132},true);
    }

    void communications_route() {
        city.relay_installed=true;
        constexpr Rgb safety{248,174,81}, cladding{83,104,118};
        slab(9.5f,16.5f,-60,-54,3.45f,gunmetal);
        slab(9.3f,17.3f,-69.8f,-61.8f,3.55f,gunmetal);
        slab(17.3f,22,-68.65f,-62.7f,3.55f,cladding);
        slab(17.3f,22,-68.65f,-62.7f,6.51f,gunmetal);
        for (float x:{9.7f,16.15f}) {
            box({x,1.48f,-56.9f},{.34f,2.96f,5.8f},{cladding},true);
            box({x,3.82f,-56.8f},{.17f,.74f,4.8f},{cladding},true);
        }
        box({12.5f,1.48f,-54.12f},{6.75f,2.96f,.30f},{gunmetal,art_.industrial_facade,.17f},true);
        box({9.43f,3.94f,-67.6f},{.17f,.78f,4.29f},{cladding},true);
        box({9.43f,3.94f,-62.18f},{.17f,.78f,.76f},{cladding},true);
        box({17.17f,3.94f,-69.24f},{.17f,.78f,1.08f},{cladding},true);
        box({17.17f,3.94f,-62.19f},{.17f,.78f,.78f},{cladding},true);
        for (float z:{-68.62f,-62.72f}) box({19.53f,4.94f,z},{4.53f,2.78f,.27f},{gunmetal},true);
        box({21.92f,4.94f,-65.7f},{.27f,2.78f,5.86f},{gunmetal},true);
        for (float z:{-67.76f,-63.38f})
            box({17.33f,4.94f,z},{.27f,2.78f,1.6f},{gunmetal},true);
        box({17.33f,6.13f,-65.6f},{.27f,.47f,3.94f},{gunmetal},true);
        door(relay_archive_point,2.90f,true);
        auto &archive=city.actions.back();
        archive.label="Concealed NEXUS archive";
        archive.required_token=above_scan;
        archive.discover_site=relay_archive_index;
        const auto transmission=mesh(art_.armor,relay_cache_point,{.47f,.29f,.38f},{cyan,{},.98f});
        attach_action(city,{Use::Cache,relay_cache_point,"Recover NEXUS transmission",
            "NEXUS transmission recovered. Return to a checkpoint.",0,above_transmission,false,false,0,above_scan},transmission);
        box({20.77f,3.87f,-66.05f},{.73f,.64f,.68f},{cladding},true);
        city.relay_light=mesh(art_.box,{19.8f,6.06f,-65.64f},{2.7f,.12f,.19f},{cyan,{},.21f});
        attach_action(city,{Use::Terminal,{20.63f,4.67f,-67.38f},"Read transmission notes",
            "2087 / The evacuation orders carried a fourth signal. NEXUS deleted the witness list."});

        const auto panel=[&](Vec3 point,Use kind,std::string_view label,std::string_view message,
                             std::size_t target=0,unsigned gate=64) {
            box(point-Vec3{0,.63f,0},{.55f,1.10f,.45f},{cladding},true);
            const auto screen=mesh(art_.armor,point,{.61f,.36f,.26f},{safety,{},.89f});
            attach_action(city,{kind,point,label,message,target,0,false,false,0,gate},screen);
        };
        panel(relay_brief_point,Use::RelayBrief,"Read restricted COMMS dispatch","Climb the marked maintenance ladder. Inspect the mast, then cross the roof.");
        panel(relay_mast_point,Use::RelayMast,"Inspect the relay mast","NEXUS mirrored the signal. Jump the gap and use cover at the security console.",0,above_brief);
        city.circuits.push_back({1,2719,above_hack,2,true});
        panel(relay_terminal_point,Use::Hack,"Hack the rooftop security console",
              "Camera disabled, Watcher jammed temporarily, and service lift powered.",0,above_mast);
        city.circuits.push_back({0,817,service_power,1,false});
        panel({19.2f,1.14f,-53.1f},Use::Hack,"Decode the service log",
              "Service log decrypted. The original relay transmitters were built for evacuation.",1);
        city.circuits.push_back({2,2157,roof_cache,1,false});
        panel({19.2f,4.70f,-67.5f},Use::Hack,"Decode the encrypted roof cache",
              "Rooftop cache decoded. Spare energy cell and upgrade credit recovered.",2,above_transmission);
        for (float x:{11.93f,13.07f}) box({x,1.94f,-53.74f},{.09f,3.91f,.10f},{safety,{},.69f});
        for (int i=0;i<12;++i) box({12.5f,.20f+static_cast<float>(i)*.28f,-53.74f},
                                      {1.12f,.075f,.12f},{safety,{},.57f});
        city.ladders.push_back({relay_ladder_point,{12.5f,3.485f,-53.05f},{12.5f,3.485f,-54.82f}});
        attach_action(city,{Use::Ladder,relay_ladder_point+Vec3{0,1,0},"Climb maintenance ladder",{},0});
        attach_action(city,{Use::Ladder,{12.5f,4.60f,-54.59f},"Descend maintenance ladder",{},0,1});
        box({12.5f,3.49f,-59.70f},{4.2f,.042f,.18f},{safety,{},.93f});
        box({12.5f,3.59f,-62.02f},{4.2f,.042f,.18f},{cyan,{},.87f});
        box({11.03f,4.10f,-64.8f},{1.46f,1.10f,.90f},{cladding},true);
        box({14.20f,4.04f,-66.5f},{1.64f,.98f,.86f},{cladding},true);
        box({14.20f,4.55f,-66.5f},{1.66f,.081f,.90f},{safety,{},.72f});
        city.relay_camera=mesh(art_.armor,{12.1f,6.12f,-68.9f},{.43f,.32f,.49f},{Rgb{255,83,91},{},.95f});
        box({12.1f,4.84f,-69.23f},{.18f,2.57f,.18f},{cladding},true);
        box({12.5f,2.61f,-53.82f},{4.41f,.57f,.09f},{{229,243,252},art_.sign,.88f});
        // The service lift uses the standard car and gate colliders.
        const float wall=9.52f,z=-64, top_deck=3.55f;
        const Bounds shaft{{wall-3.12f,0,z-1.30f},{wall+.03f,6.08f,z+1.30f}};
        for (float side:{-1.f,1.f}) box({wall-1.54f,2.71f,z+side*1.41f},{3.45f,5.51f,.23f},{gunmetal},true);
        box({wall-3.23f,2.71f,z},{.22f,5.51f,2.86f},{gunmetal},true);
        const auto platform=mesh(art_.box,{wall-1.54f,ground_level-.095f,z},{3.13f,.19f,2.60f},{cyan,{},.61f});
        std::array<lam::Entity,2> gates{};
        const auto lift=city.lifts.size();
        for (unsigned level=0;level<2;++level) {
            const float y=level==0 ? ground_level:top_deck;
            gates[level]=mesh(art_.box,{wall,y+1.37f,z},{.21f,2.74f,2.6f},{gunmetal});
            world_.get<MeshInstance>(gates[level]).visible=level!=0;
            attach_action(city,{Use::CallLift,{wall+.54f,y+1.23f,z+1.08f},"Call relay service lift",{},lift,level,false,false,0,above_hack});
            attach_action(city,{Use::RideLift,{wall-1.67f,y+1.24f,z},"Operate relay service lift",{},lift,level,false,false,0,above_hack});
        }
        city.lifts.push_back({Lift{.shaft=shaft,.upper=top_deck},platform,gates});
    }

    void machine_yard() {
        constexpr Rgb trim{119,195,158};
        // Gaps on both sides stay open. The crate rows interrupt surveillance across the yard.
        for (const float x:{24.1f,36.8f}) {
            box({x,.93f,-56.6f},{.24f,1.86f,3.5f},{gunmetal,art_.industrial_facade},true);
            box({x,.93f,-49.75f},{.24f,1.86f,3.f},{gunmetal,art_.industrial_facade},true);
        }
        for (const float x:{26.1f,34.9f}) {
            box({x,.85f,-48.25f},{3.6f,1.7f,.32f},{gunmetal},true);
            box({x,1.73f,-48.25f},{3.65f,.07f,.35f},{trim,{},.78f});
        }
        for (const Vec3 p:std::array<Vec3,3>{{{29.3f,0,-54.8f},{35.35f,0,-51.25f},{28.1f,0,-46.5f}}}) {
            box(p+Vec3{0,.88f,0},{1.62f,1.76f,.94f},{gunmetal,art_.industrial_facade},true);
            box(p+Vec3{0,1.49f,.49f},{1.47f,.09f,.05f},{amber,{},.74f});
        }
        for (const float x:{30.5f,35.6f})
            box({x,1.37f,-55.75f},{.25f,2.74f,3.95f},{gunmetal},true);
        box({33.05f,1.37f,-57.7f},{5.32f,2.74f,.23f},{gunmetal},true);
        for (const float x:{31.04f,34.83f})
            box({x,1.37f,-53.9f},{x<32.f ? 1.15f:1.67f,2.74f,.24f},{gunmetal,art_.industrial_facade},true);
        box({33.05f,2.57f,-53.9f},{4.06f,.54f,.25f},{gunmetal},true);
        slab(30.37f,35.73f,-57.82f,-53.77f,3.11f,gunmetal);
        door(machine_hatch,2.40f);
        auto &hatch=city.actions.back();
        hatch.label="Concealed machine archive";
        hatch.required_token=machine_scan;
        hatch.discover_site=machine_archive_index;

        box(machine_module-Vec3{0,.61f,0},{1.15f,.86f,.82f},{gunmetal},true);
        const auto payload=mesh(art_.armor,machine_module,{.48f,.20f,.33f},{cyan,{},.98f});
        attach_action(city,{Use::Cache,machine_module,"Recover patrol data",
            "Patrol data recovered. Break pursuit and reach a checkpoint.",0,machine_data,false,false,0,machine_scan},payload);
        city.machine_light=mesh(art_.box,{33.05f,2.45f,-56.1f},{2.85f,.09f,.28f},{trim,{},.12f});

        box(machine_terminal-Vec3{0,.66f,0},{.76f,1.00f,.54f},{gunmetal},true);
        const auto console=mesh(art_.slope,machine_terminal,{.80f,.38f,.42f},{amber,{},.45f});
        const auto circuit=city.circuits.size();
        city.circuits.push_back({1,9121,machine_power,1,false,true});
        attach_action(city,{Use::Hack,machine_terminal,"Restore the disabled dispatch terminal",
            "Dispatch restored. Stalker offline briefly. Use Echo to trace the archive.",circuit},console);
        attach_action(city,{Use::Terminal,{25.4f,1.19f,-50.52f},"Read the last maintenance dispatch",
            "Dispatch 084: the machines rewrote their patrol ledger. Copy the original from the sealed bay."});

        const auto safe=landmarks[machine_checkpoint_index].location+Vec3{0,1.08f,0};
        box(safe-Vec3{0,.64f,0},{.62f,.88f,.46f},{gunmetal},true);
        const auto beacon=mesh(art_.armor,safe,{.58f,.29f,.28f},{cyan,{},.96f});
        attach_action(city,{Use::Checkpoint,safe,"Signal Heights safehouse","",machine_checkpoint_index},beacon);
        bench({25.8f,0,-43.16f});
    }

    void combat_annex() {
        constexpr Rgb trim{79,199,197};
        for (float x:{-17.8f,-7.5f}) {
            const bool east=x>-10.f;
            box({x,.98f,east ? -57.21f:-58.5f},{.26f,1.96f,east ? 2.52f:5.1f},{gunmetal,art_.industrial_facade},true);
            box({x,.98f,-49.2f},{.26f,1.96f,5.6f},{gunmetal,art_.industrial_facade},true);
        }
        for (float x:{-15.3f,-9.6f}) box({x,.90f,-46.1f},{3.1f,1.8f,.34f},{gunmetal},true);
        for (Vec3 point:std::array<Vec3,3>{{{-15.45f,0,-52.5f},{-11.3f,0,-49.85f},{-8.75f,0,-56.25f}}}) {
            box(point+Vec3{0,.66f,0},{1.68f,1.32f,.88f},{gunmetal,art_.industrial_facade},true);
            box(point+Vec3{0,1.28f,0},{1.73f,.10f,.92f},{amber,{},.72f});
        }
        slab(-12.9f,-10.8f,-56.7f,-54.6f,.92f,gunmetal);
        box({-12,.96f,-54.63f},{1.72f,.075f,.12f},{trim,{},.83f});
        slab(-17.25f,-13.1f,-62.35f,-58.20f,2.95f,gunmetal);
        for (float x:{-17.2f,-13.15f})
            box({x,1.34f,-60.3f},{.23f,2.68f,4.10f},{gunmetal},true);
        box({-15.2f,1.34f,-62.30f},{4.13f,2.68f,.24f},{gunmetal},true);
        for (float x:{-16.7f,-13.7f}) box({x,1.33f,-58.25f},{1.2f,2.66f,.24f},{gunmetal},true);
        box({-15.2f,2.53f,-58.25f},{3.06f,.43f,.25f},{gunmetal},true);
        door(combat_hatch,2.0f);
        auto &door_action=city.actions.back();
        door_action.label="Concealed annex power vault";
        door_action.required_combat=BlackoutStage::Retrieve;
        door_action.discover_site=combat_archive_index;
        const auto panel=[&](Use kind,Vec3 p,std::string_view label,std::string_view message,Rgb tint,
                             BlackoutStage gate=BlackoutStage::Locate) {
            box(p-Vec3{0,.55f,0},{.67f,.76f,.52f},{gunmetal},true);
            const auto entity=mesh(art_.armor,p,{.70f,.25f,.36f},{tint,{},.95f});
            Action action{kind,p,label,message};
            action.required_combat=gate;
            attach_action(city,action,entity);
        };
        panel(Use::CombatBrief,combat_brief,"Read Watchline evacuation orders",
              "Recover the ECHO-X1. Two machines are still guarding the annex.",trim);
        panel(Use::CombatRifle,combat_rifle,"Recover ECHO-X1",
              "ECHO-X1 ready. Aim at the guards, fire from cover and reload when low.",cyan,BlackoutStage::Recover);
        panel(Use::CombatModule,combat_module,"Recover the power module",
              "Power module secured. Connect it to the NEXUS disconnect.",cyan,BlackoutStage::Retrieve);
        panel(Use::CombatDisable,combat_disable,"Disable NEXUS security",
              "Security offline. East exit unlocked. Upload at a checkpoint.",amber,BlackoutStage::Disable);
        box({-10.25f,1.59f,-61.2f},{4.9f,3.18f,.24f},{gunmetal,art_.industrial_facade},true);
        door({-7.81f,1.15f,-59.78f},2.59f,true);
        auto &exit=city.actions.back();
        exit.label="NEXUS maintenance exit";
        exit.required_combat=BlackoutStage::Return;
        box({-7.8f,2.62f,-59.8f},{.27f,.62f,2.86f},{gunmetal},true);
        panel(Use::CombatPlasma,{-8.2f,1.1f,-60.4f},"Recover INFERNO from the service locker",
              "INFERNO unlocked. Close-range spread, separate reserve.",amber,BlackoutStage::Clear);
        panel(Use::CombatSupply,{-8.9f,1.08f,-49.1f},"Use emergency energy cell bank",
              "Energy ammunition replenished.",trim,BlackoutStage::Clear);
        const Vec3 evac=landmarks[combat_checkpoint_index].location+Vec3{0,1.1f,0};
        const auto beacon=mesh(art_.armor,evac,{.60f,.26f,.34f},{trim,{},.94f});
        attach_action(city,{Use::Checkpoint,evac,"Watchline evac checkpoint",{},combat_checkpoint_index},beacon);
        city.annex_light=mesh(art_.box,{-15.2f,2.52f,-58.02f},{2.4f,.105f,.18f},{amber,{},.96f});
    }

    City city;
private:
    lam::World &world_;
    const Art &art_;
};

} // namespace

City build_city(lam::World &world, const Art &art,bool practice,bool expand,bool training) {
    District district(world, art);
    if (practice) {
        district.city.training=training;
        if (training) attach_action(district.city,{Use::TrainingReset,{32.4f,1.15f,55.5f},"Reset training targets and energy"});
        district.city.practice=true;
        district.slab(19,52,25,70,-.01f,concrete);
        district.box({19,1.5f,47.5f},{.32f,3,45}, {gunmetal},true);
        district.box({52,1.5f,47.5f},{.32f,3,45}, {gunmetal},true);
        district.box({35.5f,1.5f,25},{33,3,.32f}, {gunmetal},true);
        district.box({35.5f,1.5f,70},{33,3,.32f}, {gunmetal},true);
        district.ramp(24,57,52,3,1.0f);
        district.box({24,.48f,50.5f},{3,1,3},{concrete},true);
        district.stairway(24,49,3,5,.78f,-.20f,.47f);
        district.box({44,1.15f,62.35f},{3.6f,2.30f,.32f},{gunmetal},true);
        district.box({45.65f,1.15f,61},{.32f,2.3f,2.7f},{gunmetal},true);
        district.box({42.35f,1.15f,61},{.32f,2.3f,2.7f},{gunmetal},true);
        district.door({44,1.15f,59.65f},2.95f);
        auto &lock=district.city.actions.back();
        lock.restricted=true;
        lock.label="Practice archive door";
        const Vec3 card{38,.82f,57},data{44,.94f,61};
        const auto access_item=district.mesh(art.armor,card,{.28f,.13f,.28f},{amber,{},.98f});
        const auto data_item=district.mesh(art.armor,data,{.34f,.32f,.29f},{violet,{},.99f});
        attach_action(district.city,{Use::Card,card,"Practice access card",{},0,0},access_item);
        attach_action(district.city,{Use::Data,data,"Practice data module",{},0,1},data_item);
        district.signal({34,0,53},cyan);
        install_interiors(world,art,district.city);
        district.city.collision.build(district.city.solids);
        return std::move(district.city);
    }
    // Split the surface around the metro excavation. The walkable perimeter is 162 by 172 metres.
    district.slab(-82,82,-88,-59.85f,-.01f,{76,82,97});
    district.slab(-82,82,-40.15f,44,-.01f,{76,82,97});
    district.slab(-82,-42.85f,-59.85f,-40.15f,-.01f,{76,82,97});
    district.slab(-19.15f,82,-59.85f,-40.15f,-.01f,{76,82,97});
    district.slab(-82,14,44,69,-.01f,{76,82,97});
    if (expand) {
        district.slab(22,51,44,69,-.01f,{76,82,97});
        district.slab(57,82,44,69,-.01f,{76,82,97});
        district.slab(51,57,44,51.36f,-.01f,{76,82,97});
        district.slab(51,57,61.8f,69,-.01f,{76,82,97});
    } else district.slab(22,82,44,69,-.01f,{76,82,97});
    district.slab(-82,82,69,86,-.01f,{76,82,97});
    district.city.roads.push_back({{-4.7f,0,-44},{4.7f,0,44}});
    district.city.roads.push_back({{-39,0,-19.7f},{39,0,-12.3f}});
    district.box({0,-.008f,0}, {9.4f,.028f,88}, {road,art.asphalt,0,19});
    district.box({0,0,-16}, {78,.024f,7.4f}, {road,art.asphalt,0,17});
    for (float side : {-1.f, 1.f}) {
        const float x = side*5.72f;
        const Rgb accent = side < 0 ? cyan : violet;
        for (const auto [z,length] : std::array<std::array<float,2>,2>{{{-32,24},{12,48}}}) {
            district.box({x,.004f,z}, {2.45f,.036f,length}, {concrete,art.paving,0,10});
            district.box({side*4.47f,.025f,z}, {.072f,.045f,length}, {accent,{},.64f});
        }
        for (int i = -5; i <= 5; ++i) {
            const float z = static_cast<float>(i)*7.0f;
            if (i == -2) continue;
            district.box({side*6.02f,1.82f,z}, {.17f,3.64f,.17f}, {gunmetal}, true);
            district.box({side*5.55f,3.61f,z}, {1.04f,.18f,.38f}, {gunmetal});
            district.box({side*5.31f,3.55f,z}, {.52f,.085f,.23f}, {accent,{},.96f});
            district.box({side*3.08f,.021f,z}, {.08f,.018f,2.43f}, {{146,154,164},{},.19f});
        }
        for (int i = 0; i < 6; ++i)
            district.box({side*(.48f+static_cast<float>(i)*.59f),.026f,-12.22f}, {.34f,.018f,1.12f},
                         {{149,153,161},{},.19f}, false, true);
        for (float z : {-16.f, 10.f, 27.f}) {
            district.box({side*19.0f,.022f,z}, {21,.02f,2.1f}, {gunmetal,art.paving,0,8});
            district.box({side*16.f,.036f,z+.93f}, {13.8f,.026f,.036f}, {accent,{},.57f});
        }
    }

    struct Building { float x,z,w,d; int floors,style; };
    constexpr Building buildings[] = {
        {-12,17,8,10,8,0}, {12,18,8,10,10,1}, {-12,3,9,11,12,1}, {12,4,8,10,9,0},
        {-12,-9,8,8,7,2}, {13,-8,9,8,15,1}, {-13,-27,9,11,11,0}, {13,-28,9,11,8,2},
        {-28,8,12,14,13,1}, {28,7,11,14,11,0}, {-29,-28,12,11,10,2}, {29,-27,12,12,13,0},
        {-24,25,12,11,9,2}, {26,25,11,11,7,1}, {0,-39,13,9,16,1},
    };
    for (const auto &b : buildings)
        district.tower({b.x,0,b.z}, b.w,b.d,b.floors,b.style,b.x < 0 ? cyan : violet);

    district.barrier({0,0,4}, cyan);
    district.barrier({-3.3f,0,-6.4f}, violet);
    district.barrier({3.5f,0,13}, amber);
    district.vehicle({-3.0f,0,14.4f}, false, {102,111,135}, true);
    district.vehicle({3.38f,0,1.1f}, true, {90,113,130}, false);
    district.vehicle({-3.0f,0,-26.0f}, false, {104,96,124}, false);
    district.vehicle({25.0f,0,-14.0f}, true, {106,111,120}, true);
    district.bench({-6.17f,0,5.3f});
    district.bench({6.18f,0,17.1f});
    district.crates({-9.0f,0,10.9f});
    district.crates({7.21f,0,-15.0f});
    district.crates({17.8f,0,-18.55f});
    district.signal({-6.65f,0,8.3f}, cyan);
    district.signal({6.71f,0,-9.4f}, violet);
    district.signal({18.7f,0,-15.8f}, amber);
    for (int i = 0; i < 22; ++i) {
        const float x = (i % 2 ? -1.f : 1.f)*(3.85f+.17f*static_cast<float>(i%5));
        const float z = 21.f-static_cast<float>(i)*2.34f;
        district.mesh(art.armor,{x,.08f,z},{.26f,.14f,.34f}, {gunmetal},
                      {0,static_cast<float>(i)*.63f,0}, true);
    }
    district.box({-.5f,1.76f,-21}, {7.6f,.4f,1.5f}, {gunmetal}, true);
    district.box({-.5f,1.92f,-21.77f}, {7.6f,.09f,.06f}, {amber,{},.95f});

    district.expand(expand);
    if (expand) {
        district.meridian_showcase();
        // Seam aprons close the gaps between the old ground limits and the district grid.
        district.slab(-82,82,86,86.03f,-.01f,concrete);
        install_city_expansion(world,art,district.city);
    } else {
        district.box({0,2.5f,85.5f},{164,5,1},{gunmetal},true);
        district.box({0,2.5f,-87.5f},{164,5,1},{gunmetal},true);
        district.box({-81.5f,2.5f,-1},{1,5,174},{gunmetal},true);
        district.box({81.5f,2.5f,-1},{1,5,174},{gunmetal},true);
    }
    install_interiors(world,art,district.city);
    if (expand) {
        district.communications_route();
        district.machine_yard();
        district.combat_annex();
    }
    district.city.collision.build(district.city.solids);
    return std::move(district.city);
}

} // namespace echo
