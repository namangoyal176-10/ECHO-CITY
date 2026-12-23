#include "interface.h"
#include "journal.h"
#include "hud_layout.h"

#include <algorithm>
#include <cmath>

namespace echo {
namespace {

constexpr Color ink{9, 17, 28, 232}, seam{48, 78, 97, 255}, text{228, 239, 246, 255};
constexpr Color muted_text{155, 181, 199, 255}, cyan{97, 236, 248, 255}, coral{241, 131, 142, 255};

void framed(Rectangle box) {
    DrawRectangleRec(box, ink);
    DrawRectangleLinesEx(box, 1, seam);
    DrawRectangleRec({box.x, box.y, 3, box.height}, cyan);
}

void center_caption(HudLane lane,int top,const char *value,int font,Color color,int height) {
    if (lane.width<24) return;
    const int full=MeasureText(value,font);
    const int box=std::min(lane.width,full+20);
    const int x=lane.left+(lane.width-box)/2;
    DrawRectangle(x,top,box,height,ink);
    BeginScissorMode(x+8,top,box-16,height);
    DrawText(value,x+std::max(8,(box-full)/2),top+(height-font)/2,font,color);
    EndScissorMode();
}

void gauge(int x, int y, int width, const char *name, float value, Color accent) {
    DrawText(name, x, y, 13, muted_text);
    const char *amount = TextFormat("%d", static_cast<int>(std::lround(value)));
    DrawText(amount, x + width - MeasureText(amount, 15), y-1, 15, accent);
    DrawRectangle(x, y+18, width, 5, {41,55,73,255});
    DrawRectangle(x, y+18, static_cast<int>(static_cast<float>(width)*std::clamp(value,0.f,100.f)*.01f),
                  5, accent);
}

void button(Rectangle box, const char *label, bool selected) {
    const bool focus = selected || CheckCollisionPointRec(GetMousePosition(), box);
    DrawRectangleRec(box, focus ? Color{34,77,93,255} : Color{22,38,52,255});
    DrawRectangleLinesEx(box, 1, focus ? cyan : seam);
    const int text_x = static_cast<int>(box.x + (box.width - static_cast<float>(MeasureText(label, 17))) * .5f);
    DrawText(label, text_x, static_cast<int>(box.y)+11, 17, text);
}

} // namespace

PauseLayout pause_layout(int width, int height) {
    const float w = std::min(356.f, static_cast<float>(width) - 24.f);
    const float x = (static_cast<float>(width)-w)*.5f, y = (static_cast<float>(height)-293.f)*.5f;
    return {{x,y,w,338}, {x+20,y+73,w-40,39}, {x+20,y+119,w-40,39}, {x+20,y+165,w-40,39}};
}

void draw_interface(const OperatorState &state, const lam::three::CharacterBody &body,
                    lam::three::ViewMode camera, lam::three::RenderStats stats, unsigned long long ticks,
                    bool debug,bool paused,Quality quality,const AudioSettings &audio,AudioBus bus,
                    float sensitivity,MenuItem selected) {
    const int width = GetScreenWidth(), height = GetScreenHeight();
    const auto first_person = camera == lam::three::ViewMode::FirstPerson;
    const float brand=width<900 ? 146.f:224.f;
    framed({20,20,brand,56});
    DrawText("ECHO CITY",33,27,width<900 ? 20:25,text);
    if (width>=900) DrawText("THE SILENT APOCALYPSE",34,54,12,muted_text);

    if (width >= 440) {
        framed({static_cast<float>(width-156),20,136,56});
        DrawText(TextFormat("%d FPS", GetFPS()), width-142, 29, 18, cyan);
        DrawText(first_person ? "FIRST PERSON" : "THIRD PERSON", width-142, 53, 11, muted_text);
    }

    framed({20,static_cast<float>(height-113),242,93});
    gauge(34,height-101,212,"RAVEN  /  HEALTH",state.health,coral);
    gauge(34,height-67,212,"SUIT ENERGY",state.energy,cyan);

    if (first_person && !paused) {
        DrawLine(width/2-6,height/2,width/2-2,height/2,cyan);
        DrawLine(width/2+2,height/2,width/2+6,height/2,cyan);
        DrawLine(width/2,height/2-6,width/2,height/2-2,cyan);
        DrawLine(width/2,height/2+2,width/2,height/2+6,cyan);
    }
    if (debug) {
        framed({20,88,244,101});
        DrawText(TextFormat("XYZ  %.2f / %.2f / %.2f",body.feet.x,body.feet.y,body.feet.z),34,100,14,text);
        DrawText(TextFormat("%s  |  %llu ticks",body.grounded ? "Grounded" : "Airborne",ticks),34,124,14,text);
        DrawText(TextFormat("%zu drawn  %zu culled  %zu tris",stats.meshes,stats.culled,stats.triangles),34,145,14,text);
        DrawText(TextFormat("%s  |  Mouse look %.0f%%",quality_name(quality).data(),sensitivity*100.f),
                 34,166,14,cyan);
    }
    if (!paused) return;

    DrawRectangle(0,0,width,height,{6,10,19,166});
    const auto layout = pause_layout(width,height);
    const int x = static_cast<int>(layout.panel.x), y = static_cast<int>(layout.panel.y);
    framed(layout.panel);
    DrawText("PAUSED",x+20,y+22,30,text);
    button(layout.resume,"Resume",selected == MenuItem::Resume);
    button(layout.recover,"Return to checkpoint",selected == MenuItem::Recover);
    button(layout.quit,"Quit to desktop",selected == MenuItem::Quit);
    DrawText(TextFormat("F2  %s   M  %s   R  Rain",quality_name(quality).data(),audio.muted ? "Muted":"Sound on"),
             x+20,y+224,13,muted_text);
    DrawText(TextFormat("1 Master %d   2 Music %d   3 Effects %d",
             static_cast<int>(audio.master*100.f+.5f),static_cast<int>(audio.music*100.f+.5f),
             static_cast<int>(audio.effects*100.f+.5f)),x+20,y+246,13,muted_text);
    const char *selected_bus=bus==AudioBus::Master ? "Master" : bus==AudioBus::Music ? "Music":"Effects";
    DrawText(TextFormat("[ / ]  Adjust %s volume",selected_bus),x+20,y+268,13,cyan);
    DrawText(TextFormat("- / =  Mouse sensitivity  %.0f%%",sensitivity*100.f),x+20,y+290,13,muted_text);
    DrawText("WASD Move   E Use   V View   Q Echo",x+20,y+312,12,muted_text);
}


void draw_exploration(const City &city,const Exploration &exploration,const Expedition &expedition,Vec3 feet,
                      float yaw,bool expanded,bool paused) {
    if (paused) return;
    const int width=GetScreenWidth(),height=GetScreenHeight();
    const auto place=locate_interior(feet);
    const auto name=place.building>=0 ? building_plans[static_cast<std::size_t>(place.building)].name:location_name(feet);
    const auto direction=compass(yaw);
    constexpr std::array<const char *,4> floors{"B1","G","1","ROOF"};
    const char *location=place.building>=0 ?
        TextFormat("%s    %s  /  %s",direction.data(),name.data(),floors[static_cast<std::size_t>(place.floor+1)]) :
        TextFormat("%s    %s",direction.data(),name.data());
    center_caption(desktop_center_lane(width),17,location,16,cyan,28);
    constexpr Color trail{77,119,142,255}, mass{49,66,87,255}, target{221,174,100,255};
    const bool underground=audio_zone(feet)==Zone::Metro;
    const float size=expanded ? static_cast<float>(std::min(width-36,height-110)):148.f;
    const float x=expanded ? (static_cast<float>(width)-size)*.5f:static_cast<float>(width)-size-20.f;
    const float y=expanded ? (static_cast<float>(height)-size)*.5f:90.f;
    const Rectangle panel{x,y,size,size+27.f};
    framed(panel);
    const float inset=7.f;
    const Rectangle map{x+inset,y+inset,size-2*inset,size-2*inset};
    const auto focus=map_focus(feet,expanded,city.expanded,underground);
    const float scale=std::min(map.width,map.height)/focus.span;
    const auto point=[&](Vec3 p) {
        return Vector2{map.x+map.width*.5f+(p.x-focus.center.x)*scale,map.y+map.height*.5f+(p.z-focus.center.z)*scale};
    };
    const auto stamp=[&](Bounds b,Color tint) {
        const Vector2 a=point(b.min),c=point(b.max);
        DrawRectangleRec({a.x,a.y,std::max(1.f,c.x-a.x),std::max(1.f,c.y-a.y)},tint);
    };
    BeginScissorMode(static_cast<int>(map.x),static_cast<int>(map.y),
                     static_cast<int>(map.width),static_cast<int>(map.height));
    if (underground) {
        for (const auto &b:city.solids)
            if (b.max.y <= -3.76f && b.max.y >= -4.13f && b.min.z>43.f) stamp(b,trail);
    } else {
        for (const auto &b:city.roads) stamp(b,trail);
        for (const auto &b:city.solids) {
            const float w=b.max.x-b.min.x, d=b.max.z-b.min.z;
            if (b.min.y<=.1f && b.max.y>2.1f && w>2.f && d>2.f && w<30 && d<35) stamp(b,mass);
        }
    }
    if (expanded && city.expanded && !underground)
        for (const auto &district:city_districts) {
            const auto p=point(district.center+Vec3{0,0,-27});
            DrawText(district.name.data(),static_cast<int>(p.x)-MeasureText(district.name.data(),11)/2,
                     static_cast<int>(p.y),11,cyan);
        }
    for (std::size_t i=0;i<(city.expanded ? landmarks.size():original_landmark_count) && !city.practice;++i) {
        const auto &landmark=landmarks[i];
        const bool known=exploration.known(i);
        if (landmark.secret && !known) continue;
        if (underground!=(landmark.location.y<-1.f)) continue;
        const auto p=point(landmark.location);
        DrawCircleV(p,i==exploration.checkpoint_index ? 4.5f:3.f,known ? cyan:target);
        if (expanded && (underground || i<original_landmark_count || known)) DrawText(landmark.name.data(),static_cast<int>(p.x)+6,static_cast<int>(p.y)-4,10,text);
    }
    if (!underground) {
        const auto marker=[&](Vec3 world,Color tint,const char *label) {
            const auto p=point(world);
            DrawCircleV(p,expanded ? 3.7f:2.4f,tint);
            if (expanded) DrawText(label,static_cast<int>(p.x)+5,static_cast<int>(p.y)-4,10,text);
        };
        for (std::size_t i=0;i<building_plans.size();++i) {
            const auto &b=building_plans[i];
            const Vec3 d{b.width*.5f,0,b.depth*.5f};
            stamp({b.center-d,b.center+d},mass);
            marker({b.center.x,0,b.center.z-d.z},expedition.visited(i) ? cyan:trail,b.name.data());
        }
        if (expanded || place.building>=0) {
            const float level=place.floor<0 ? basement_level:place.floor==0 ? ground_level:
                              place.floor==1 ? upper_level:roof_level;
            for (const auto stairs:city.stair_markers)
                if (std::abs(stairs.y-level)<.38f) marker(stairs,{165,185,232,255},"Stairs");
            for (const auto &lift:city.lifts)
                marker(lift.motion.shaft.min,{166,130,235,255},"Lift");
        }
    }
    const auto objective=journal_objective(expedition.tracked,expedition,exploration,city.actions,city.practice);
    if (objective.point) {
        const auto p=point(navigation_point(feet,*objective.point));
        DrawPolyLines(p,4,expanded ? 7.f:4.5f,0,target);
        if (expanded) DrawText("Tracked",static_cast<int>(p.x)+8,static_cast<int>(p.y)-4,10,target);
    }
    const auto p=point(feet);
    DrawCircleV(p,3,WHITE);
    DrawLineV(p,{p.x-std::sin(yaw)*9.f,p.y-std::cos(yaw)*9.f},WHITE);
    EndScissorMode();
    const char *progress=exploration.complete() ? "SURVEY COMPLETE" :
        TextFormat("SURVEY  %u/%u",exploration.count(),required_discoveries);
    DrawText(progress,static_cast<int>(x)+10,static_cast<int>(y+size)+5,12,cyan);
}

void draw_wardrobe(CharacterStyle look) {
    const int x=GetScreenWidth()*57/100, y=GetScreenHeight()/2-114;
    const int width=std::max(235,GetScreenWidth()-x-32);
    framed({static_cast<float>(x),static_cast<float>(y),static_cast<float>(width),225});
    DrawText(TextFormat("%s / SUIT CUSTOMIZATION",characters.front().name.data()),x+15,y+16,17,cyan);
    DrawText(TextFormat("1   Armor   %s",armor_styles[look.armor]),x+15,y+62,16,text);
    DrawText(TextFormat("2   Emissive   %s",visor_styles[look.visor]),x+15,y+94,16,text);
    DrawText(TextFormat("3   Helmet   %s",helmet_styles[look.helmet]),x+15,y+126,16,text);
    DrawText("Left / Right   Rotate",x+15,y+167,14,muted_text);
    DrawText("F3 or Escape   Return",x+15,y+192,14,muted_text);
}

void draw_journal(const City &city,const Expedition &expedition,const Exploration &exploration) {
    const int width=GetScreenWidth(),height=GetScreenHeight();
    const auto count=static_cast<int>(tracked_missions.size());
    const int row_height=std::clamp((height-108)/count,35,49);
    const int panel_height=80+row_height*count;
    const int x=std::max(26,(width-600)/2),y=std::max(18,(height-panel_height)/2);
    DrawRectangle(0,0,width,height,{7,13,24,230});
    framed({static_cast<float>(x),static_cast<float>(y),static_cast<float>(width-2*x),static_cast<float>(panel_height)});
    DrawText("MISSION JOURNAL",x+20,y+16,22,cyan);
    DrawText("Up / Down to track    L or Escape to return",x+20,y+45,14,muted_text);
    for (std::size_t i=0;i<tracked_missions.size();++i) {
        const auto mission=tracked_missions[i];
        const auto objective=journal_objective(mission,expedition,exploration,city.actions);
        const bool selected=mission==expedition.tracked;
        const int row=y+76+static_cast<int>(i)*row_height;
        if (selected) DrawRectangle(x+12,row-4,width-2*x-24,row_height-4,{26,53,66,240});
        DrawText(journal_title(mission).data(),x+21,row,16,selected ? cyan:muted_text);
        DrawText(objective.instruction.data(),x+21,row+20,13,text);
    }
}

void draw_mission(const City &city,const Expedition &expedition,const Exploration &exploration,Vec3 feet,
                  const Action *action,std::string_view notice,bool inventory,bool paused) {
    if (paused) return;
    const int width=GetScreenWidth(),height=GetScreenHeight();
    const auto objective=journal_objective(expedition.tracked,expedition,exploration,city.actions,city.practice);
    const auto title=city.practice ? "PRACTICE RANGE":journal_title(expedition.tracked).data();
    const char *instruction=objective.point ? TextFormat("%s  /  %.0f m",objective.instruction.data(),
        objective_distance(feet,navigation_point(feet,*objective.point))):objective.instruction.data();
    const auto lane=desktop_center_lane(width);
    if (lane.width>=24) {
        DrawRectangle(lane.left,48,lane.width,48,ink);
        BeginScissorMode(lane.left+8,48,lane.width-16,48);
        DrawText(title,lane.left+10,54,15,cyan);
        DrawText(instruction,lane.left+10,75,13,text);
        EndScissorMode();
    }
    // Bottom prompts reserve the full health/energy column at all desktop widths.
    const HudLane interaction{274,std::max(0,width-300)};
    if (action) {
        const bool locked=!expedition.allowed(*action);
        const bool cabin=action->kind!=Use::RideLift || std::abs(feet.y-action->point.y+1.24f)<.37f;
        if (cabin) {
            const char *hint=TextFormat("[E]  %s%s",action->label.data(),locked ? " / clearance needed":"");
            center_caption(interaction,height-107,hint,15,locked ? coral:cyan,26);
        }
    }
    if (!notice.empty()) center_caption(interaction,height-145,notice.data(),14,text,24);
    if (!inventory) return;
    const float x=static_cast<float>(width)*.5f-142.f;
    const float y=static_cast<float>(height)*.5f-78.f;
    framed({x,y,284,210});
    const int left=static_cast<int>(x)+14, top=static_cast<int>(y)+12;
    DrawText("RAVEN  /  INVENTORY",left,top,17,cyan);
    DrawText(TextFormat("Medkits  %u   [H] Use",expedition.health_supplies),left,top+28,14,text);
    DrawText(TextFormat("Energy cells  %u   [J] Use",expedition.energy_supplies),left,top+49,14,text);
    DrawText(TextFormat("Aster access card  %s",expedition.has_card() ? "ACQUIRED":"MISSING"),left,top+70,14,text);
    DrawText(TextFormat("Data module  %s",expedition.has_data() ? "CARRIED":
                       expedition.mission==Mission::Complete ? "DELIVERED":"MISSING"),left,top+91,14,text);
    DrawText(TextFormat("Rewards %u   NEXUS %s",expedition.recovered,
             expedition.nexus==NexusStage::ReturnModule ? "CARRIED":
             expedition.nexus==NexusStage::Complete ? "DELIVERED":"MISSING"),left,top+112,14,text);
    DrawText(TextFormat("Rainline fragment  %s",expedition.signal==SignalStage::ReturnFragment ? "CARRIED":
                       expedition.signal==SignalStage::Complete ? "DELIVERED":"MISSING"),left,top+133,14,text);
    DrawText(TextFormat("Quarantine access card  %s",expedition.taken(quarantine_card) ? "ACQUIRED":"MISSING"),
             left,top+154,14,text);
    if (expedition.taken(blackout_recorder))
        DrawText(expedition.taken(blackout_complete) ? "Blackout recorder  UPLOADED":"Blackout recorder  CARRIED",
                 left,top+175,14,text);
}

void draw_security(Detection alert,float flash,bool debug,std::size_t active) {
    constexpr std::array<const char *,4> names{"HIDDEN","SUSPICIOUS","DETECTED","PURSUED"};
    constexpr std::array<Color,4> colors{{{118,222,207,255},{249,202,107,255},{255,134,102,255},{255,75,94,255}}};
    const int width=GetScreenWidth(),height=GetScreenHeight();
    if (flash>0) {
        const auto alpha=static_cast<unsigned char>(std::min(1.f,flash/.48f)*145.f);
        DrawRectangleLinesEx({2,2,static_cast<float>(width)-4.f,static_cast<float>(height)-4.f},8,{255,54,77,alpha});
    }
    const auto index=static_cast<unsigned>(alert);
    const auto lane=desktop_center_lane(width);
    if (lane.width<164) return;
    const int x=lane.left+(lane.width-164)/2;
    DrawRectangle(x,124,164,25,ink);
    for (unsigned i=0;i<=index;++i) DrawRectangle(x+8+static_cast<int>(i)*7,131,4,11,colors[index]);
    DrawText(names[index],x+43,130,14,colors[index]);
    if (debug) DrawText(TextFormat("Active units: %u",static_cast<unsigned>(active)),x,154,12,text);
}

void draw_weather(double time,Quality quality,Weather weather) {
    const auto air=weather_profile(weather);
    if (air.rain==0) return;
    const int width=GetScreenWidth(),height=GetScreenHeight();
    if (width<=0 || height<=0) return;
    const float w=static_cast<float>(width),h=static_cast<float>(height);
    const float phase=static_cast<float>(std::fmod(time,171.0));
    const auto budget=quality==Quality::Low ? 34.f:quality==Quality::High ? 104.f:68.f;
    const auto count=static_cast<unsigned>(budget*air.rain);
    for (unsigned i=0;i<count;++i) {
        const float n=static_cast<float>(i);
        const float x=std::fmod(w+n*297.71f+phase*air.wind*(45.f+static_cast<float>(i%7)*8.f),w);
        const float y=std::fmod(h+n*131.29f+phase*(395.f+static_cast<float>(i%6)*71.f),h);
        DrawLineV({x,y},{x-7.f*air.wind,y-13.f-static_cast<float>(i%8)},{132,182,217,60});
    }
}

} // namespace echo
