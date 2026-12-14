#include "city.h"

#include <array>
#include <utility>

namespace echo {
namespace {
using namespace lam::three;

constexpr Rgb cyan{83, 240, 255};
constexpr Rgb violet{181, 96, 255};

class CityBuilder {
public:
    CityBuilder(lam::World &world, MeshId cube) : world_(world), cube_(cube) {}

    void box(Vec3 center, Vec3 size, Material finish, bool solid = false) {
        const auto entity = world_.create();
        world_.add<Transform3D>(entity, Transform3D{center, {}, size});
        world_.add<MeshInstance>(entity, MeshInstance{cube_, finish});
        if (solid) city.solids.push_back({center - size * 0.5f, center + size * 0.5f});
        ++city.meshes;
    }

    void tower(Vec3 base, float width, float depth, int floors, Rgb accent) {
        const float height = static_cast<float>(floors) * 1.48f;
        box(base + Vec3{0, height * 0.5f, 0}, {width, height, depth}, {{39, 48, 70}}, true);
        box(base + Vec3{0, height, 0}, {width + 0.35f, 0.21f, depth + 0.35f}, {{57, 69, 94}});
        box(base + Vec3{0, height + 0.65f, 0}, {width * 0.58f, 1.4f, depth * 0.52f}, {{40, 48, 72}});
        box(base + Vec3{0, height + 1.37f, 0}, {width * 0.64f, 0.12f, depth * 0.57f}, {accent, {}, 0.84f});
        for (int floor = 1; floor < floors; ++floor) {
            const float y = static_cast<float>(floor) * 1.48f + 0.12f;
            const bool lit = floor % 4 != 2;
            const Material glass{lit ? accent : Rgb{40, 58, 87}, {}, lit ? 0.46f : 0.05f};
            for (const float side : {-1.0f, 1.0f}) {
                for (const float bay : {-0.30f, 0.0f, 0.30f}) {
                    box(base + Vec3{bay * width, y, side * (depth * 0.5f + 0.025f)},
                        {width * 0.20f, 0.29f, 0.055f}, glass);
                    box(base + Vec3{side * (width * 0.5f + 0.025f), y, bay * depth},
                        {0.055f, 0.29f, depth * 0.20f}, glass);
                }
            }
        }
        for (const float side : {-1.0f, 1.0f}) {
            const float x = side * (width * 0.5f + 0.055f);
            box(base + Vec3{x, 1.65f, 0}, {0.1f, 3.3f, depth * 0.36f}, {{24, 31, 48}});
            box(base + Vec3{x + side * 0.07f, 3.3f, 0}, {0.13f, 0.095f, depth * 0.40f}, {accent, {}, 1});
        }
        ++city.buildings;
    }

    void barrier(Vec3 position, Rgb accent) {
        box(position + Vec3{0, 0.55f, 0}, {1.7f, 1.1f, 1.3f}, {{66, 75, 96}}, true);
        box(position + Vec3{0, 0.86f, 0}, {1.77f, 0.12f, 1.37f}, {accent, {}, 0.88f});
    }

    City city;

private:
    lam::World &world_;
    MeshId cube_;
};

} // namespace

City build_city(lam::World &world, Renderer &renderer, MeshId cube) {
    const TextureId pavement = renderer.checker_texture("city.pavement", {235, 240, 249}, {184, 193, 212});
    CityBuilder builder(world, cube);
    builder.box({0, -0.27f, 0}, {84, 0.52f, 92}, {{36, 42, 58}, pavement, 0, 32}, true);
    builder.box({0, -0.005f, 0}, {8.8f, 0.018f, 88}, {{34, 40, 55}});
    builder.box({0, 0.002f, -16}, {78, 0.018f, 7.4f}, {{34, 40, 55}});

    for (const float side : {-1.0f, 1.0f}) {
        const float x = side * 5.55f;
        const Rgb accent = side < 0 ? cyan : violet;
        // Leave the east-west intersection open.
        for (const auto [z, length] : std::array<std::array<float, 2>, 2>{{{-32, 24}, {12, 48}}}) {
            builder.box({x, -0.005f, z}, {2.3f, 0.038f, length}, {{58, 66, 85}, pavement, 0, 12});
            builder.box({side * 4.47f, 0.027f, z}, {0.085f, 0.04f, length}, {accent, {}, 0.83f});
        }
        for (int i = -5; i <= 5; ++i) {
            const float z = static_cast<float>(i) * 7.0f;
            if (i == -2) continue;
            builder.box({side * 5.8f, 1.75f, z}, {0.16f, 3.5f, 0.16f}, {{62, 74, 98}}, true);
            builder.box({side * 5.42f, 3.55f, z}, {0.93f, 0.11f, 0.19f}, {accent, {}, 1});
            builder.box({side * 2.95f, 0.02f, z}, {0.08f, 0.025f, 2.1f}, {{123, 151, 174}, {}, 0.28f});
        }
    }

    struct Building { float x, z, w, d; int floors; };
    constexpr Building buildings[] = {
        {-12, 17, 8, 10, 8}, { 12, 18, 8, 10, 10}, {-12, 3, 9, 11, 12}, {12, 4, 8, 10, 9},
        {-12,-9, 8,  8, 7}, { 13, -8, 9,  8, 15}, {-13,-27, 9, 11, 11}, {13,-28, 9, 11, 8},
        {-28, 8,12, 14,13}, { 28,  7, 11, 14, 11}, {-29,-28,12, 11, 10}, {29,-27,12,12,13},
        {-24,25,12, 11, 9}, { 26, 25, 11, 11, 7}, {  0,-39, 13, 9, 16},
    };
    for (const auto &b : buildings)
        builder.tower({b.x, 0, b.z}, b.w, b.d, b.floors, b.x < 0 ? cyan : violet);

    builder.barrier({0, 0, 4}, cyan);
    builder.barrier({-3.3f, 0, -6.4f}, violet);
    builder.barrier({3.5f, 0, 13}, cyan);
    builder.box({-0.5f, 1.76f, -21}, {7.6f, 0.4f, 1.5f}, {{69, 75, 99}}, true);
    builder.box({-0.5f, 1.92f, -21.77f}, {7.6f, 0.09f, 0.06f}, {violet, {}, 1});

    // A simple perimeter keeps the prototype explorable without an unbounded fall.
    constexpr float wall = 1.0f;
    builder.box({0, 1, 43}, {82, 2, wall}, {{29, 41, 61}}, true);
    builder.box({0, 1,-44}, {82, 2, wall}, {{29, 41, 61}}, true);
    builder.box({-41, 1, 0}, {wall, 2, 88}, {{29, 41, 61}}, true);
    builder.box({ 41, 1, 0}, {wall, 2, 88}, {{29, 41, 61}}, true);
    return std::move(builder.city);
}

} // namespace echo
