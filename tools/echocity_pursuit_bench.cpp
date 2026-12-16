#include "crew.h"

#include <algorithm>
#include <charconv>
#include <chrono>
#include <cstdio>
#include <string_view>

#include <lam/core/app.h>

namespace {
int district_probe() {
    using namespace echo;
    using namespace lam::three;
    lam::App app({.settings_file=""});
    app.register_component<Transform3D>().register_component<MeshInstance>();
    auto &world=app.main_world();
    Renderer renderer;
    const auto art=make_art(renderer,false);
    const auto start=std::chrono::steady_clock::now();
    auto city=build_city(world,art);
    const auto loaded=std::chrono::steady_clock::now();
    std::size_t peak_meshes=0, peak_chunks=0, peak_interiors=0, samples=0;
    for (int z=-252;z<=252;z+=8) {
        for (int step=0;step<=60;++step) {
            const int x=(z%16==0 ? -240+8*step:240-8*step);
            stream_city(world,city,{static_cast<float>(x),0,static_cast<float>(z)});
            std::size_t meshes=0,chunks=0,interiors=0;
            for (const auto &chunk:city.chunks) {
                meshes+=chunk.meshes.size()+chunk.interior.size();
                chunks+=chunk.resident;
                interiors+=chunk.interior_resident;
            }
            peak_meshes=std::max(peak_meshes,meshes);
            peak_chunks=std::max(peak_chunks,chunks);
            peak_interiors=std::max(peak_interiors,interiors);
            ++samples;
        }
    }
    const auto end=std::chrono::steady_clock::now();
    std::printf("samples=%zu init_ms=%.3f traverse_ms=%.3f peak_districts=%zu peak_interiors=%zu peak_new_mesh_entities=%zu colliders=%zu\n",
                samples,std::chrono::duration<double,std::milli>(loaded-start).count(),
                std::chrono::duration<double,std::milli>(end-loaded).count(),
                peak_chunks,peak_interiors,peak_meshes,city.solids.size());
    return peak_chunks<=4 && peak_interiors<=2 && peak_meshes>0 ? 0:1;
}
}

int main(int argc,char **argv) {
    if (argc>1 && std::string_view(argv[1])=="--districts") return district_probe();
    using namespace echo;
    using namespace lam::three;
    unsigned ticks=120000;
    if (argc>1) {
        const std::string_view arg=argv[1];
        const auto [end,error]=std::from_chars(arg.data(),arg.data()+arg.size(),ticks);
        if (error!=std::errc{} || end!=arg.end() || ticks<240) return 2;
    }
    const std::string_view workload=argc>2 ? argv[2]:"pursuit";
    if (workload!="explore" && workload!="pursuit" && workload!="group" && workload!="yard") return 2;
    lam::App app({.settings_file=""});
    app.register_component<Transform3D>().register_component<MeshInstance>();
    auto &world=app.main_world();
    Renderer renderer;
    const auto art=make_art(renderer,false);
    const auto city=build_city(world,art);
    SecurityCrew crew;
    Soundscape silent;
    crew.create(world,city,art,true);

    constexpr float dt=1.f/60.f;
    unsigned pursued=0, attacks=0;
    std::size_t peak=0;
    const auto start=std::chrono::steady_clock::now();
    for (unsigned i=0;i<ticks;++i) {
        const unsigned span=workload=="explore" ? 600u:300u;
        const auto phase=i%span;
        if (phase==0) crew.reset();
        const float progress=static_cast<float>(phase)/static_cast<float>(span);
        Vec3 target{63.2f,-.01f,-50.f+progress*8.f};
        if (workload=="explore") target={2.8f,-.01f,18.f-progress*48.f};
        if (workload=="group") target={56.5f+progress*7.f,-.01f,-39.f-progress*7.f};
        if (workload=="yard") target={24.6f+progress*11.f,-.01f,-52.4f};
        if (workload=="group" && phase%16u==0) crew.noise(target,NoiseKind::Sprint);
        if (crew.step(city,{target,false,workload!="explore"},dt,silent)>0) ++attacks;
        peak=std::max(peak,crew.active());
        if (crew.threat()==Detection::Pursued) ++pursued;
        crew.pose(world,target,static_cast<double>(i)*dt);
    }
    const auto elapsed=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
    std::printf("workload=%.*s ticks=%u pursued=%u strikes=%u peak=%zu seconds=%.6f\n",
                static_cast<int>(workload.size()),workload.data(),ticks,pursued,attacks,peak,elapsed);
    return 0;
}
