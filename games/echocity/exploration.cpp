#include "exploration.h"

#include <algorithm>
#include <bit>
#include <cmath>
#include <numbers>

namespace echo {
using lam::three::dot;
namespace {

bool near_marker(Vec3 a, Vec3 b, float radius, float vertical) {
    return std::hypot(a.x-b.x,a.z-b.z) < radius && std::abs(a.y-b.y) < vertical;
}

} // namespace

bool Exploration::known(std::size_t index) const { return index<landmarks.size() && (discovered & (1u << index)) != 0; }
unsigned Exploration::count() const { return static_cast<unsigned>(std::popcount(discovered)); }

bool Exploration::visit(Vec3 feet) {
    bool changed = false;
    for (std::size_t i=0;i<landmarks.size();++i) {
        const auto &marker = landmarks[i];
        if (!near_marker(feet,marker.location,marker.secret ? 2.5f : 4.5f,1.5f)) continue;
        changed |= !known(i);
        discovered |= 1u << i;
        if (marker.checkpoint) checkpoint_index=i;
    }
    return changed;
}

std::string_view location_name(Vec3 p) {
    if (p.y>=4.18f && p.x>-76 && p.x<-56 && p.z>7 && p.z<22) return "Exchange Roof";
    for (const auto &near : landmarks)
        if (!near.secret && near_marker(p,near.location,11,2.2f)) return near.name;
    switch (audio_zone(p)) {
        case Zone::Metro: return "Meridian Metro";
        case Zone::Works: return "Relay Works";
        case Zone::Rooftop: return "Upper Decks";
        case Zone::Downtown: break;
    }
    if (p.x < -41) return "Glass Quarter";
    if (p.z < -44) return "Signal Heights";
    if (p.z > 43) return "Rainline Approach";
    return "Central Meridian";
}

Zone audio_zone(Vec3 p) {
    if (p.y < -1.4f && p.z > 43.f) return Zone::Metro;
    if (p.y >= 4.18f) return Zone::Rooftop;
    if (p.x > 41.f) return Zone::Works;
    return Zone::Downtown;
}

Surface surface_at(Vec3 p) {
    const auto zone=audio_zone(p);
    return zone==Zone::Metro || zone==Zone::Rooftop ||
           (zone==Zone::Works && p.z > -32.f && p.z < -17.f) ? Surface::Metal : Surface::Concrete;
}

std::string_view compass(float yaw) {
    constexpr std::array<std::string_view,8> directions{"N","NW","W","SW","S","SE","E","NE"};
    const int sector=static_cast<int>(std::lround(yaw/(std::numbers::pi_v<float>/4.f)));
    return directions[static_cast<std::size_t>((sector%8+8)%8)];
}

std::string_view quality_name(Quality quality) {
    constexpr std::array<std::string_view,3> names{"LOW","MEDIUM","HIGH"};
    return names[static_cast<std::size_t>(quality)];
}

int CollisionGrid::cell(float coordinate) {
    return static_cast<int>(std::clamp(std::floor((coordinate+96.f)/16.f),0.f,11.f));
}

void CollisionGrid::build(std::span<const Bounds> solids) {
    solids_.assign(solids.begin(),solids.end());
    for (auto &indices : cells_) indices.clear();
    for (std::size_t i=0;i<solids.size();++i) {
        const Bounds b=solids[i];
        for (int z=cell(b.min.z);z<=cell(b.max.z);++z)
            for (int x=cell(b.min.x);x<=cell(b.max.x);++x)
                cells_[static_cast<std::size_t>(z*dimension+x)].push_back(i);
    }
}

std::span<const Bounds> CollisionGrid::query(Vec3 p,float radius,Query &cache) const {
    const std::array area{cell(p.x-radius),cell(p.x+radius),cell(p.z-radius),cell(p.z+radius)};
    if (cache.cells==area) return cache.nearby;
    cache.cells=area;
    cache.nearby.clear();
    // Assign each overlapping collider to the first shared cell. Large floor slabs appear once.
    for (int z=area[2];z<=area[3];++z) {
        for (int x=area[0];x<=area[1];++x) {
            for (const std::size_t i : cells_[static_cast<std::size_t>(z*dimension+x)]) {
                const Bounds &b=solids_[i];
                if (x==std::max(area[0],cell(b.min.x)) && z==std::max(area[2],cell(b.min.z)))
                    cache.nearby.push_back(b);
            }
        }
    }
    return cache.nearby;
}

Bounds Door::collider() const {
    auto panel=closed;
    panel.min.y=std::lerp(closed.min.y,closed.max.y,opening);
    return panel;
}

bool Door::near(Vec3 feet) const { return near_marker(feet,(closed.min+closed.max)*.5f,2.65f,2.2f); }

bool Door::toggle(Vec3 feet) {
    if (!near(feet)) return false;
    open=!open;
    return true;
}

void Door::step(float seconds,Vec3 feet) {
    const float motion=std::max(0.f,seconds)*1.8f;
    const float next=open ? std::min(1.f,opening+motion) : std::max(0.f,opening-motion);
    Door candidate=*this;
    candidate.opening=next;
    const Bounds body{feet+Vec3{-.38f,0,-.38f},feet+Vec3{.38f,1.8f,.38f}};
    if (!open && lam::three::overlaps(candidate.collider(),body)) {
        open=true;
        return;
    }
    opening=next;
}

} // namespace echo
