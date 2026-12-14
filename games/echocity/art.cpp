#include "art.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <vector>

namespace echo {
namespace {
using namespace lam::three;

Vec3 normal(Vec3 a, Vec3 b, Vec3 c) {
    const auto u = b - a, v = c - a;
    return normalized({u.y*v.z-u.z*v.y, u.z*v.x-u.x*v.z, u.x*v.y-u.y*v.x});
}

void triangle(std::vector<Vertex> &mesh, Vec3 a, Vec3 b, Vec3 c) {
    const auto n = normal(a, b, c);
    mesh.push_back({a, n, 0, 0});
    mesh.push_back({b, n, 1, 0});
    mesh.push_back({c, n, 1, 1});
}

MeshId beveled(Renderer &renderer, float taper) {
    constexpr std::array<Vec3, 8> ring{{{-.33f, -.5f, -.5f}, {-.5f, -.5f, -.33f}, {-.5f, -.5f, .33f},
        {-.33f, -.5f, .5f}, {.33f, -.5f, .5f}, {.5f, -.5f, .33f}, {.5f, -.5f, -.33f}, {.33f, -.5f, -.5f}}};
    auto upper = [taper](Vec3 p) { return Vec3{p.x * taper, .5f, p.z * taper}; };
    std::vector<Vertex> mesh;
    mesh.reserve(ring.size() * 12);
    for (std::size_t i = 0; i < ring.size(); ++i) {
        const auto a = ring[i], b = ring[(i + 1) % ring.size()];
        triangle(mesh, a, b, upper(b));
        triangle(mesh, a, upper(b), upper(a));
        triangle(mesh, Vec3{0, .5f, 0}, upper(a), upper(b));
        triangle(mesh, Vec3{0, -.5f, 0}, b, a);
    }
    return renderer.add_mesh(mesh);
}

using Pixels = std::vector<Rgba>;

std::uint32_t noise(std::uint32_t x, std::uint32_t y) {
    auto value = (x * 0x45d9f3bu) ^ (y * 0x27d4eb2du) ^ 0x63af2a17u;
    value = (value ^ (value >> 16)) * 0x45d9f3bu;
    return value ^ (value >> 16);
}

TextureId street_texture(Renderer &renderer, bool pavers) {
    constexpr int size = 64;
    Pixels pixels;
    pixels.reserve(size * size);
    for (int y = 0; y < size; ++y) {
        for (int x = 0; x < size; ++x) {
            const bool seam = pavers && (y % 16 == 0 || (x + (y / 16 % 2) * 16) % 32 == 0);
            const bool tar_seam = !pavers && (x + (y / 12) * 3) % 61 == 0;
            const auto n = static_cast<int>(noise(static_cast<unsigned>(x), static_cast<unsigned>(y)) % 39);
            const auto intensity = static_cast<std::uint8_t>(seam ? 147 + n : tar_seam ? 135 + n : 191 + n);
            pixels.push_back({intensity, intensity, static_cast<std::uint8_t>(intensity + 8u), 255});
        }
    }
    return renderer.upload_texture(pavers ? "pavers" : "asphalt", size, size, pixels);
}

TextureId facade(Renderer &renderer, std::string_view name, Rgb wall, Rgb window, bool industrial) {
    constexpr int width = 64, height = 128;
    Pixels pixels;
    pixels.reserve(width * height);
    for (int y = 0; y < height; ++y) {
        const int floor = y / 16, dy = y % 16;
        for (int x = 0; x < width; ++x) {
            const int bay = x / 16, dx = x % 16;
            const bool glass = dx >= 3 && dx <= 12 && dy >= 4 && dy <= (industrial ? 9 : 12);
            const auto choice = noise(static_cast<unsigned>(bay), static_cast<unsigned>(floor)) % 7;
            const bool light = glass && choice >= 4;
            const int wear = static_cast<int>(noise(static_cast<unsigned>(x), static_cast<unsigned>(y)) % 8);
            if (light) {
                pixels.push_back({static_cast<std::uint8_t>(window.r + wear),
                    static_cast<std::uint8_t>(window.g + wear), static_cast<std::uint8_t>(window.b + wear), 255});
            } else if (glass) {
                pixels.push_back({static_cast<std::uint8_t>(25 + wear), static_cast<std::uint8_t>(37 + wear),
                                  static_cast<std::uint8_t>(54 + wear), 255});
            } else {
                const int offset = (dx == 0 || dy == 0 ? -18 : 0) + wear;
                pixels.push_back({static_cast<std::uint8_t>(wall.r + offset), static_cast<std::uint8_t>(wall.g + offset),
                                  static_cast<std::uint8_t>(wall.b + offset), 255});
            }
        }
    }
    return renderer.upload_texture(name, width, height, pixels);
}

TextureId sector_sign(Renderer &renderer) {
    constexpr int width = 64, height = 32;
    constexpr std::array<std::array<int,5>,8> letters{{
        {{7,4,7,1,7}}, {{7,4,6,4,7}}, {{7,4,4,4,7}}, {{7,2,2,2,2}},
        {{7,5,5,5,7}}, {{6,5,6,5,5}}, {{7,5,5,5,7}}, {{5,5,7,1,1}}
    }};
    std::array<Rgba, width*height> pixels;
    for (int y = 0; y < height; ++y) {
        for (int x = 0; x < width; ++x) {
            bool lit = false;
            if (y >= 11 && y <= 20 && x >= 5 && x < 59) {
                const int index = (x-5)/7, column = (x-5)%7/2;
                lit = (x-5)%7 < 6 && (letters[static_cast<std::size_t>(index)][static_cast<std::size_t>((y-11)/2)] &
                                       (1 << (2-column))) != 0;
            }
            const bool border = y == 3 || y == 29 || (y == 25 && x/4%2 == 0);
            pixels[static_cast<std::size_t>(y*width+x)] =
                lit ? Rgba{183,241,249,255} : border ? Rgba{59,123,149,255} : Rgba{22,39,57,255};
        }
    }
    return renderer.upload_texture("sector-sign", width, height, pixels);
}

TextureId shadow(Renderer &renderer) {
    constexpr int size = 32;
    std::array<Rgba, size * size> pixels{};
    for (int y = 0; y < size; ++y) {
        for (int x = 0; x < size; ++x) {
            const float px = (static_cast<float>(x) + .5f) / (size * .5f) - 1;
            const float py = (static_cast<float>(y) + .5f) / (size * .5f) - 1;
            const float alpha = std::max(0.0f, 1.0f - px*px - py*py);
            pixels[static_cast<std::size_t>(y * size + x)] = {9, 13, 21, static_cast<std::uint8_t>(alpha * alpha * 175)};
        }
    }
    return renderer.upload_texture("contact", size, size, pixels);
}

} // namespace

Art make_art(Renderer &renderer, bool graphics) {
    const auto cube = unit_box();
    constexpr Vec3 up{0, 1, 0};
    constexpr std::array<Vertex, 6> plane{{
        {{-.5f,0,-.5f},up,0,0}, {{-.5f,0,.5f},up,0,1}, {{.5f,0,.5f},up,1,1},
        {{-.5f,0,-.5f},up,0,0}, {{.5f,0,.5f},up,1,1}, {{.5f,0,-.5f},up,1,0}}};
    Art art{.box = renderer.add_mesh(cube), .armor = beveled(renderer, 0.90f),
            .slope = beveled(renderer, 0.62f), .plane = renderer.add_mesh(plane),
            .asphalt = {}, .paving = {}, .cyan_facade = {}, .violet_facade = {}, .industrial_facade = {}, .sign = {}, .shadow = {}};
    if (graphics) {
        art.asphalt = street_texture(renderer, false);
        art.paving = street_texture(renderer, true);
        art.cyan_facade = facade(renderer, "glass.cyan", {65, 85, 107}, {82, 194, 219}, false);
        art.violet_facade = facade(renderer, "glass.violet", {65, 73, 97}, {170, 117, 211}, false);
        art.industrial_facade = facade(renderer, "service.facade", {77, 89, 102}, {203, 151, 99}, true);
        art.sign = sector_sign(renderer);
        art.shadow = shadow(renderer);
    }
    return art;
}

} // namespace echo
