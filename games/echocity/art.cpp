#include "art.h"
#include "showcase_assets.h"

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
    constexpr int size = 128;
    Pixels pixels;
    pixels.reserve(size * size);
    for (int y = 0; y < size; ++y) {
        for (int x = 0; x < size; ++x) {
            const int seam_x=(x+(y/16%2)*16)%32;
            const bool seam=pavers && (y%16==0 || seam_x==0);
            const bool bevel=pavers && (y%16==1 || seam_x==1);
            const int crack_x=41+y/7+static_cast<int>(noise(22,static_cast<unsigned>(y/8))%4);
            const bool crack=!pavers && (x==crack_x || (x==crack_x+1 && y%9<5));
            const int grain=static_cast<int>(noise(static_cast<unsigned>(x),static_cast<unsigned>(y))%35);
            const int patch=static_cast<int>(noise(static_cast<unsigned>(x/16),static_cast<unsigned>(y/16))%15);
            const auto intensity=static_cast<std::uint8_t>(seam ? 122+grain:bevel ? 209+grain:
                                  crack ? 116+grain:(pavers ? 170:156)+grain+patch);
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

TextureId lettering(Renderer &renderer,std::string_view label,Rgb light) {
    constexpr std::array<unsigned,26> glyphs{025755,065656,074447,065556,074647,074644,074557,
        055755,072227,031157,055655,044447,057555,057755,075557,075744,075573,075655,
        074717,072222,055557,055552,055775,055255,055222,071247};
    constexpr int width=128,height=32;
    std::array<Rgba,width*height> pixels{};
    const int left=(width-static_cast<int>(label.size())*8)/2;
    for (int y=0;y<height;++y)
        for (int x=0;x<width;++x) {
            const int row=(y-10)/2;
            const int pos=x-left;
            bool lit=false;
            if (y>=10 && row<5 && pos>=0 && pos/8<static_cast<int>(label.size()) && pos%8<6) {
                const char letter=label[static_cast<std::size_t>(pos/8)];
                if (letter>='A' && letter<='Z')
                    lit=(glyphs[static_cast<std::size_t>(letter-'A')]&(1u<<((4-row)*3+2-pos%8/2)))!=0;
            }
            const bool edge=y==3 || y==28 || (y==25 && x%8<5);
            pixels[static_cast<std::size_t>(y*width+x)]=lit ? Rgba{light.r,light.g,light.b,255}:
                edge ? Rgba{65,98,126,255}:Rgba{13,25,42,255};
        }
    return renderer.upload_texture(label,width,height,pixels);
}

TextureId wet_streak(Renderer &renderer) {
    constexpr int width=16,height=32;
    std::array<Rgba,width*height> pixels{};
    for (int y=0;y<height;++y)
        for (int x=0;x<width;++x) {
            const float across=1.f-std::abs((static_cast<float>(x)+.5f)/8.f-1.f);
            const float along=1.f-std::abs((static_cast<float>(y)+.5f)/16.f-1.f);
            const auto wash=static_cast<int>(noise(static_cast<unsigned>(x/2),static_cast<unsigned>(y))%36);
            pixels[static_cast<std::size_t>(y*width+x)]={244,250,255,
                static_cast<std::uint8_t>(static_cast<float>(32+wash)*across*across*along)};
        }
    return renderer.upload_texture("reflected-neon",width,height,pixels);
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
    const auto ring=[&](float hole) {
        constexpr int segments=8;
        std::vector<Vertex> mesh;
        for (int i=0;i<segments;++i) {
            const auto radial=[&](int sector,float radius,float height) {
                const float angle=static_cast<float>(sector)*6.2831853f/segments;
                return Vec3{std::cos(angle)*radius,height,std::sin(angle)*radius};
            };
            const auto quads=[&](Vec3 a,Vec3 b,Vec3 c,Vec3 d) {
                triangle(mesh,a,b,c);
                triangle(mesh,a,c,d);
            };
            const Vec3 a=radial(i,.5f,.5f), b=radial(i+1,.5f,.5f);
            const Vec3 c=radial(i,.5f,-.5f), d=radial(i+1,.5f,-.5f);
            const Vec3 e=radial(i,hole,.5f), f=radial(i+1,hole,.5f);
            const Vec3 g=radial(i,hole,-.5f), h=radial(i+1,hole,-.5f);
            quads(a,b,d,c);
            if (hole>0) {
                quads(e,g,h,f);
                quads(a,e,f,b);
                quads(c,d,h,g);
            } else {
                triangle(mesh,a,e,b);
                triangle(mesh,c,d,g);
            }
        }
        return renderer.add_mesh(mesh);
    };
    Art art{.box = renderer.add_mesh(cube), .armor = beveled(renderer, 0.90f),
            .slope = beveled(renderer, 0.62f), .plane = renderer.add_mesh(plane),
            .actuator=ring(0.f), .duct=ring(.35f),
            .asphalt = {}, .paving = {}, .cyan_facade = {}, .violet_facade = {}, .industrial_facade = {}, .sign = {}, .shadow = {}, .reflection={}, .rail_sign={}, .dispatch_sign={}, .showcase=std::make_shared<ShowcaseAssets>(load_showcase(renderer))};
    if (graphics) {
        art.asphalt = street_texture(renderer, false);
        art.paving = street_texture(renderer, true);
        art.cyan_facade = facade(renderer, "glass.cyan", {65, 85, 107}, {82, 194, 219}, false);
        art.violet_facade = facade(renderer, "glass.violet", {65, 73, 97}, {170, 117, 211}, false);
        art.industrial_facade = facade(renderer, "service.facade", {77, 89, 102}, {203, 151, 99}, true);
        art.sign = sector_sign(renderer);
        art.shadow = shadow(renderer);
        art.reflection=wet_streak(renderer);
        art.rail_sign=lettering(renderer,"RAINLINE",{254,193,110});
        art.dispatch_sign=lettering(renderer,"EVAC DISPATCH",{124,240,249});
        constexpr std::array names{"PALEWATER","ASTER FIELD","NEXUS HOLD","AFTERLIGHT","RELAY DEPOT","VELA TRIAGE","SOUTH RAINLINE","MEMORIAL"};
        constexpr std::array colors{Rgb{115,240,194},Rgb{112,229,250},Rgb{253,119,99},Rgb{221,166,248},
                                    Rgb{255,180,94},Rgb{198,234,253},Rgb{103,193,247},Rgb{255,202,128}};
        for (std::size_t i=0;i<names.size();++i) art.district_signs[i]=lettering(renderer,names[i],colors[i]);
    }
    return art;
}

} // namespace echo
