#include "city.h"

#include <array>
#include <utility>

namespace echo {
namespace {
using namespace lam::three;

constexpr Rgb cyan{79, 227, 244}, violet{174, 108, 240}, amber{242, 169, 94};
constexpr Rgb concrete{86, 99, 116}, gunmetal{52, 65, 83}, road{65, 73, 88};

class District {
public:
    District(lam::World &world, const Art &art) : world_(world), art_(art) {}

    void mesh(MeshId mesh_id, Vec3 center, Vec3 size, Material material, Vec3 angles = {},
              bool detail = false, bool shadow = false) {
        const auto e = world_.create();
        world_.add<Transform3D>(e, Transform3D{center, angles, size});
        world_.add<MeshInstance>(e, MeshInstance{mesh_id, material, true, detail, shadow});
        ++city.meshes;
    }

    void box(Vec3 center, Vec3 size, Material material, bool solid = false, bool detail = false) {
        mesh(art_.box, center, size, material, {}, detail);
        if (solid) city.solids.push_back({center - size * .5f, center + size * .5f});
    }

    void shade(Vec3 center, Vec3 size) {
        if (!art_.shadow.value) return;
        mesh(art_.plane, center, size, {{255,255,255}, art_.shadow, 1}, {}, true, true);
    }

    // Local +Z is the front of a prop. Collision is reserved for axis-aligned road props.
    void prop(Vec3 origin, float yaw, Vec3 center, Vec3 size, Material finish, MeshId shape,
              bool detail = false) {
        mesh(shape, origin + rotate(center, {0,yaw,0}), size, finish, {0,yaw,0}, detail);
    }

    void entrance(Vec3 face, float yaw, Rgb accent) {
        auto part = [&](Vec3 center, Vec3 size, Material material, MeshId shape) {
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
        auto part = [&](Vec3 center, Vec3 size, Material material, MeshId shape) {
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

    City city;
private:
    lam::World &world_;
    const Art &art_;
};

} // namespace

City build_city(lam::World &world, const Art &art) {
    District district(world, art);
    district.box({0,-.31f,0}, {84,.60f,92}, {{76,82,97},art.paving,0,27}, true);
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

    district.box({0,1,43}, {82,2,1}, {gunmetal}, true);
    district.box({0,1,-44}, {82,2,1}, {gunmetal}, true);
    district.box({-41,1,0}, {1,2,88}, {gunmetal}, true);
    district.box({41,1,0}, {1,2,88}, {gunmetal}, true);
    return std::move(district.city);
}

} // namespace echo
