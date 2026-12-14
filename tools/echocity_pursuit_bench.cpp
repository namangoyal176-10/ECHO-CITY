#include "crew.h"

#include <charconv>
#include <chrono>
#include <cstdio>
#include <string_view>

#include <lam/core/app.h>

int main(int argc,char **argv) {
    using namespace echo;
    using namespace lam::three;
    unsigned ticks=120000;
    if (argc>1) {
        const std::string_view arg=argv[1];
        const auto [end,error]=std::from_chars(arg.data(),arg.data()+arg.size(),ticks);
        if (error!=std::errc{} || end!=arg.end() || ticks<240) return 2;
    }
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
    const auto start=std::chrono::steady_clock::now();
    for (unsigned i=0;i<ticks;++i) {
        const auto phase=i%300u;
        if (phase==0) crew.reset();
        const float progress=static_cast<float>(phase)/300.f;
        const Vec3 target{63.2f,-.01f,-50.f+progress*8.f};
        if (crew.step(city,{target,false,true},dt,silent)>0) ++attacks;
        if (crew.threat()==Detection::Pursued) ++pursued;
        crew.pose(world,target,static_cast<double>(i)*dt);
    }
    const auto elapsed=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
    std::printf("ticks=%u pursued=%u strikes=%u seconds=%.6f\n",ticks,pursued,attacks,elapsed);
    return pursued>=ticks/4u ? 0:1;
}
