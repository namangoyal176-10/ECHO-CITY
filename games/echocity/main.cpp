#include "city.h"
#include "crew.h"
#include "echo_display.h"
#include "echo_vision.h"
#include "gameplay.h"
#include "interface.h"
#include "hud_layout.h"
#include "journal.h"
#include "mobile_ui.h"
#ifdef __ANDROID__
#include "android_bridge.h"
#endif
#include "raven.h"
#include "weapons_view.h"
#include "soundscape.h"
#include "save_writer.h"
#include <lam/core/log.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string_view>
#include <utility>
#include <memory>
#include <numeric>
#include <system_error>

#include <lam/core/app.h>
#include <lam/core/fs.h>
#include <lam/core/platform.h>
#include <lam/core/raylib_platform.h>
#include <raylib.h>
#include <rlgl.h>
#include <numbers>

namespace echo {
namespace {
using namespace lam::three;

EchoTuning tune_echo(const AbilityProgress &progress) {
    const auto level=[&](Ability ability) { return static_cast<float>(progress.levels[ability_index(ability)]); };
    return EchoUpgrades{9.f*level(Ability::EchoRange),3.f*level(Ability::EchoDuration),
                        5.f*level(Ability::EchoEfficiency)}.apply();
}

struct Player {
    CharacterBody body{checkpoint};
    Vec3 previous = body.feet;
    OperatorState operator_state;
    float facing=0;
};

struct Session {
    Renderer renderer;
    City city;
    Raven raven;
    CharacterStyle character_style;
    std::string character_path;
    bool wardrobe=false, character_settings_dirty=false, rig_loaded=false;
    float preview_yaw=.26f, defeat_remaining=0;
    Soundscape audio;
    AudioSettings audio_settings;
    AudioBus audio_bus=AudioBus::Master;
    Exploration exploration;
    Expedition expedition;
    Combat combat;
    WeaponView weapon_view;
    CollisionGrid::Query shot_cache;
    std::vector<Bounds> shot_solids;
    bool fire=false,aim=false,reload=false,fire_edge=false,armory=false,combat_drill=false,combat_smoke=false;
    unsigned shots_fired=0,robot_hits=0,reloads_finished=0;
    unsigned armory_weapon=0;
    float hit_marker=0,combat_activity=0,combat_save=0,reload_glow=0,resupply=0;
    Parkour traversal;
    Traversal last_robot_noise_motion=Traversal::Ground;
    SuitAbilities suit;
    Circuit circuit;
    std::optional<std::size_t> circuit_action;
    std::optional<Ability> requested_ability;
    int circuit_input=-1;
    bool ability_menu=false;
    float surveillance=0, relay_jam=0, machine_jam=0;

    SecurityCrew security;
    EchoVision vision;
    MobileTutorial tutorial;
    float tutorial_stealth=0;
    EchoDistortion echo_distortion;
    EchoTuning echo_tuning=EchoUpgrades{}.apply();
    ScanIndex scans;
    CollisionGrid::Query echo_query;
    std::array<Bounds,18> echo_edges{};
    std::size_t echo_edge_count=0;
    std::string_view echo_notice;
    float echo_notice_time=0;
    bool request_echo=false;
    bool echo_can_use=true;
    bool signal_drill=false;
    bool relay_drill=false,machine_drill=false;
    bool echo_smoke=false;
    bool echo_spent_energy=false;
    float hit_flash=0;
    float hit_cooldown=0;
    bool yard_drill=false;
    std::string progress_path;
    std::string_view notification;
    float notice_until=0;
    bool inventory=false, journal=false;
    bool use_health=false,use_energy=false;
    bool progress_dirty=false;
    CollisionGrid::Query collision_cache, camera_cache;
    std::vector<Bounds> dynamic_solids;
    std::vector<std::size_t> moving_doors,local_doors,local_lifts;
    std::array<int,2> dynamic_cell{999,999};
    CharacterSettings movement{.gravity = 22.f, .jump_speed = 7.8f, .acceleration = 26.5f, .braking = 33.f, .step_height = .31f};
    CharacterInput input;
    CameraRig camera{.pitch = -.13f, .adaptive_shoulder=true};
    CameraFollow follow;
    PerspectiveView view;
    RenderStats stats;
    lam::Entity player;
    MenuItem selected = MenuItem::Resume;
    float sensitivity = 1, boom_scale=1, camera_boom=0;
    double pose_time = 0;
    float exposure=-1.f;
    unsigned light_phase=~0u;
    bool blackout_illuminated=false;
    bool restart_checkpoint=false;
    int helix_smoke_stage=-1;
    bool helix_smoke_recovered=false;
#ifdef __ANDROID__
    MobileSettings mobile;
    std::unique_ptr<SaveWriter> saves;
    TouchScreen pause_page=TouchScreen::Pause;
    std::array<int,10> pointer_ids{};
    std::size_t pointer_count=0;
    MobileLifecycle mobile_lifecycle;
    TouchMapper touches;
    TouchFrame touch_frame;
    std::string mobile_settings_path;
    bool mobile_settings_dirty=false;
#ifndef NDEBUG
    std::array<float,180> frame_samples{};
    double render_ms_sum=0;
    unsigned mobile_sample_frames=0;
#endif
#endif
    bool capturing = false;
    bool debug = false;
    Quality quality=Quality::Medium;
    Weather weather=Weather::Clear;
    bool expanded_map=false;
    bool interact=false;
    bool include_pose=false;
    bool sound_enabled = true;
    bool smoke = false;
    bool stopped_at_barrier = false;
    bool jumped = false;
    bool crouched = false;
    bool spent_energy = false;
    bool first_person = false;
    bool third_person = false;
};

void setup(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    const auto &options = ctx.app().options();
    session.smoke = options.has("--smoke");
    session.quality=options.has("--low") ? Quality::Low : options.has("--high") ? Quality::High : Quality::Medium;
    session.weather=options.has("--storm") ? Weather::Storm:options.has("--fog") ? Weather::Fog:
                    options.has("--rain") ? Weather::Rain:Weather::Clear;
    session.yard_drill=options.has("--yard-drill");
    session.echo_smoke=options.has("--echo-smoke");
    session.signal_drill=options.has("--signal-drill") || session.echo_smoke;
    session.include_pose=options.has("--include-pose");
    session.relay_drill=options.has("--relay-drill");
    session.machine_drill=options.has("--machine-drill");
    session.combat_drill=options.has("--blackout-drill");
    session.combat_smoke=options.has("--combat-smoke");
    bool training=options.has("--combat-training") || session.combat_smoke;
#ifdef __ANDROID__
    training|=android::training_requested();
#endif
    const bool graphics = ctx.app().platform().has_gpu();
#ifdef __ANDROID__
    const auto data_dir=android::storage();
    if (!data_dir.empty()) {
        try {
            session.saves=std::make_unique<SaveWriter>();
        } catch (const std::system_error &error) {
            LAM_LOG_WARN("Background saves unavailable: {}",error.what());
        }
        session.mobile_settings_path=lam::join_path(data_dir,"mobile-settings-v1.txt");
        auto stored=read_save_file(session.mobile_settings_path);
        auto settings=stored ? parse_mobile_settings(*stored):std::optional<MobileSettings>{};
        if (!settings) {
            if (const auto backup=read_save_file(session.mobile_settings_path+".bak");backup)
                settings=parse_mobile_settings(*backup);
            if (settings) LAM_LOG_WARN("Recovered Android settings from the backup");
        }
        if (settings) session.mobile=*settings;
        else if (stored) LAM_LOG_WARN("Android settings file is invalid; using safe defaults");
    }
    session.quality=session.mobile.quality;
    session.weather=session.mobile.weather;
    session.audio_settings=session.mobile.audio;
    if (graphics) SetTargetFPS(session.mobile.fps);
#else
    const auto data_dir=graphics ? ctx.app().data_dir():std::string{};
    if (graphics) SetWindowMinSize(640, 400);
#endif
    if (graphics && !data_dir.empty() && !options.scripted()) {
        session.character_path=lam::join_path(data_dir,"raven-style-v1.txt");
        for (const auto &path:{session.character_path,session.character_path+".bak"}) {
            const auto raw=read_save_file(path);
            if (!raw) continue;
            if (const auto preferred=parse_character_style(*raw)) {
                session.character_style=*preferred;
                break;
            }
        }
    }
    session.sound_enabled = graphics && ctx.app().config().audio && IsAudioDeviceReady();
    session.audio_settings.muted = session.audio_settings.muted || !session.sound_enabled;
    auto &world = ctx.world();
    const auto art = make_art(session.renderer, graphics);
    bool practice=options.has("--practice") || training;
#if defined(__ANDROID__) && !defined(NDEBUG)
    practice|=android::practice_requested();
#endif
    session.city = build_city(world,art,practice,true,training);
    if (graphics) session.weapon_view.create(world,art);
    session.shot_cache.nearby.reserve(160);
    session.shot_solids.reserve(180);
    for (const auto entity:session.city.action_models)
        if (entity) world.get<MeshInstance>(entity).detail=false;
    session.scans.build(session.city.actions);
    session.security.create(world,session.city,art,graphics || session.include_pose,&session.renderer);
    session.collision_cache.nearby.reserve(64);
    session.camera_cache.nearby.reserve(64);
    session.dynamic_solids.reserve(64);
    session.local_doors.reserve(12);
    session.local_lifts.reserve(3);
    session.moving_doors.reserve(8);
    if (graphics || session.include_pose) {
        session.raven.set_style(session.character_style);
        session.rig_loaded=session.raven.create(world,session.renderer,art);
        if (!session.rig_loaded) LAM_LOG_ERROR("Raven GLB could not be loaded");
    }
    session.player = world.create();
    auto &raven=world.add<Player>(session.player);
    if (practice) raven.body.feet=raven.previous=practice_checkpoint;
    if (training) {
        for (unsigned i=0;i<weapon_count;++i) session.expedition.arsenal.unlock(static_cast<Weapon>(i));
        session.expedition.arsenal.select(Weapon::Pulse);
        session.expedition.arsenal.reward(18);
        session.expedition.abilities.credits=1;
        session.expedition.abilities.upgrade(Ability::Shield);
    }
    const bool helix_showcase=options.has("--helix-showcase");
    const bool meridian_showcase=options.has("--showcase");
    if (!practice && (helix_showcase || meridian_showcase)) {
        raven.body.feet=raven.previous=helix_showcase ? Vec3{34,.08f,47.2f}:Vec3{0,0,15.7f};
        session.exploration.visit(raven.body.feet);
    }
    if (options.has("--helix-smoke")) {
        session.helix_smoke_stage=0;
        raven.body.feet=raven.previous={34,-.01f,30.6f};
        session.expedition.energy_supplies=2;
    }
    if (session.combat_drill) {
        raven.body.feet=raven.previous=landmarks[combat_checkpoint_index].respawn;
        session.expedition.tracked=TrackedMission::Operation;
    }
    if (session.combat_smoke) raven.body.feet=raven.previous={26.4f,0,57.2f};
    if (session.yard_drill) raven.body.feet=raven.previous={43,0,-26};
    if (session.relay_drill && session.city.relay_installed) {
        raven.body.feet=raven.previous={12.5f,0,-48.3f};
        session.expedition.tracked=TrackedMission::Above;
    }

    session.exploration.visit(checkpoint);
    if (session.machine_drill && session.city.expanded) {
        raven.body.feet=raven.previous=landmarks[machine_checkpoint_index].respawn;
        session.exploration.visit(raven.body.feet);
        session.expedition.tracked=TrackedMission::Machine;
    }
    if (session.signal_drill) {
        raven.body.feet=raven.previous=session.echo_smoke ? Vec3{38.5f,-4.f,66.6f}:Vec3{35.5f,-4.f,65.2f};
        session.exploration.visit(landmarks[4].respawn);
    }
    if (graphics && !practice && !options.scripted() && !helix_showcase && !meridian_showcase && !session.yard_drill && !session.signal_drill && !session.relay_drill && !session.machine_drill && !session.combat_drill) {
#ifdef __ANDROID__
        const auto &folder=data_dir;
#else
        const auto folder=ctx.app().data_dir();
#endif
        if (!folder.empty()) session.progress_path=lam::join_path(folder,"exploration-v1.txt");
        if (!session.progress_path.empty()) {
            const auto primary=read_save_file(session.progress_path);
            auto progress=primary ? parse_progress(*primary):std::optional<Progress>{};
#ifdef __ANDROID__
            if (!progress) {
                if (const auto backup=read_save_file(session.progress_path+".bak");backup)
                    progress=parse_progress(*backup);
                if (progress) {
                    session.notification="Previous checkpoint backup restored";
                    session.notice_until=5;
                    LAM_LOG_WARN("Recovered Android progress from the backup");
                }
            }
#endif
            if (progress) {
                session.expedition=progress->expedition;
                session.security.restore_annex(session.expedition.operation.defeated);
                session.exploration=progress->exploration;
                auto &player=world.get<Player>(session.player);
                player.body.feet=player.previous=session.exploration.respawn();
                session.echo_tuning=tune_echo(session.expedition.abilities);
                for (std::size_t i=0;i<session.city.actions.size();++i) {
                    const auto &action=session.city.actions[i];
                    const auto entity=session.city.action_models[i];
                    if (entity && ((collectible(action.kind) && session.expedition.taken(action.token)) ||
                                   operation_taken(session.expedition,action.kind)))
                        world.get<MeshInstance>(entity).visible=false;
                }
            } else if (primary) {
                session.notification="Progress file could not be read";
                session.notice_until=5;
                LAM_LOG_WARN("Progress file failed validation");
            }
        }
    }
    stream_city(world,session.city,world.get<Player>(session.player).body.feet,session.weather);
    if (session.sound_enabled) session.audio.start();
#ifdef __ANDROID__
    session.audio.suspend(true);
    if (!session.audio.ready()) TraceLog(LOG_WARNING,"ECHO_AUDIO: sound unavailable");
#endif
}

void save_progress(Session &session);

void save_character_settings(Session &session) {
    if (!session.character_settings_dirty || session.character_path.empty()) return;
    const auto encoded=serialize_character_style(session.character_style);
#ifdef __ANDROID__
    if (session.saves) {
        session.saves->submit(SaveWriter::Slot::Character,session.character_path,encoded);
        session.character_settings_dirty=false;
        return;
    }
#endif
    if (lam::write_file_atomic(session.character_path,encoded)) session.character_settings_dirty=false;
}

void change_style(Session &session,bool armor,bool visor,bool helmet) {
    if (!armor && !visor && !helmet) return;
    auto &style=session.character_style;
    if (armor) style.armor=(style.armor+1u)%armor_styles.size();
    if (visor) style.visor=(style.visor+1u)%visor_styles.size();
    if (helmet) style.helmet=(style.helmet+1u)%helmet_styles.size();
    session.raven.set_style(style);
    session.character_settings_dirty=true;
    save_character_settings(session);
}

void track_mission(Session &session,TrackedMission mission) {
    if (session.expedition.tracked==mission) return;
    session.expedition.tracked=mission;
    session.progress_dirty=true;
    save_progress(session);
}

void toggle_pause(lam::App &app, Session &session) {
    app.set_paused(!app.paused());
    session.request_echo=false;
    session.selected = MenuItem::Resume;
    session.fire=session.fire_edge=session.aim=session.reload=false;
    session.audio.emit({SoundCue::Menu,{},.48f,false});
}

void notify(Session &session,std::string_view message);

void choose_ability(Session &session,unsigned index) {
    auto &progress=session.expedition.abilities;
    const auto ability=static_cast<Ability>(index);
    if (index>=ability_catalog.size()) return;
    const auto &rule=ability_catalog[index];
    if (rule.active && progress.equipped!=ability && progress.equip(ability)) {
        notify(session,"Ability equipped");
    } else if (progress.upgrade(ability)) {
        if (rule.active) progress.equip(ability);
        notify(session,"Suit upgrade installed");
        session.audio.emit({SoundCue::Upgrade,{},.65f,false});
    } else {
        notify(session,progress.levels[index]==rule.maximum ? "Ability at maximum level":"Earn more upgrade credits");
        return;
    }
    session.echo_tuning=tune_echo(progress);
    session.progress_dirty=true;
    save_progress(session);
}

void equip_weapon(Session &session,Weapon weapon) {
    auto &kit=session.expedition.arsenal;
    const bool switch_clip=!kit.drawn || kit.selected!=weapon;
    if (!kit.select(weapon)) return;
    if (!switch_clip) return;
    session.combat.cancel_reload();
    session.combat.cooldown=std::max(session.combat.cooldown,.20f);
    session.raven.cue(SuitClip::WeaponEquip);
    session.audio.emit({SoundCue::WeaponSwitch,{},.63f,false});
    session.progress_dirty=true;
    save_progress(session);
}
void cycle_weapon(Session &session,int direction) {
    const auto &kit=session.expedition.arsenal;
    const auto current=static_cast<int>(weapon_index(kit.selected));
    for (int i=1;i<=static_cast<int>(weapon_count);++i) {
        const auto index=static_cast<unsigned>(current+i*direction+static_cast<int>(weapon_count))%weapon_count;
        const auto next=static_cast<Weapon>(index);
        if (kit.owns(next)) { equip_weapon(session,next); return; }
    }
}
bool buy_weapon(Session &session,unsigned choice) {
    auto &kit=session.expedition.arsenal;
    const auto weapon=static_cast<Weapon>(session.armory_weapon);
    if (choice==3 && weapon!=Weapon::Emp) {
        notify(session,"This upgrade extends THUNDER shutdown");
        return false;
    }
    if (kit.owns(weapon) && (choice==4 ? (kit.cosmetics & (1u<<session.armory_weapon))!=0:
                                              kit.slots[session.armory_weapon].has(static_cast<Upgrade>(choice)))) {
        notify(session,"Upgrade already installed");
        return false;
    }
    const bool bought=choice==4 ? kit.buy_finish(weapon):kit.purchase(weapon,static_cast<Upgrade>(choice));
    notify(session,bought ? "Armory upgrade installed":"Requires an unlocked weapon and salvage");
    if (bought) {
        session.audio.emit({SoundCue::Upgrade,{},.66f,false});
        session.progress_dirty=true;
        save_progress(session);
    }
    return bought;
}

struct PlayInput {
    CharacterInput movement;
    float yaw=0,pitch=0;
    bool use=false,echo=false,view=false;
};

void apply_play_input(Session &session,const PlayInput &commands) {
    const bool buffered_jump=session.input.jump;
    session.input=commands.movement;
    session.input.jump|=buffered_jump;
    session.interact|=commands.use;
    session.request_echo|=commands.echo;
    if (commands.view)
        session.camera.mode=session.camera.mode==ViewMode::FirstPerson ? ViewMode::ThirdPerson:ViewMode::FirstPerson;
    session.camera.look(commands.yaw,commands.pitch);
}

#ifndef __ANDROID__
constexpr std::array operation_keys{KEY_ONE,KEY_TWO,KEY_THREE,KEY_FOUR,KEY_FIVE,KEY_SIX};

void desktop_input(lam::Ctx &ctx) {
    auto &app = ctx.app();
    auto &session = ctx.res<Session>();
    if (!app.platform().has_gpu()) return;
    if (session.armory) {
        if (IsKeyPressed(KEY_ESCAPE) || IsKeyPressed(KEY_B)) {
            session.armory=false;
            toggle_pause(app,session);
        } else {
            for (unsigned i=0;i<weapon_count;++i)
                if (IsKeyPressed(KEY_ONE+static_cast<int>(i))) session.armory_weapon=i;
            if (IsKeyPressed(KEY_ENTER)) equip_weapon(session,static_cast<Weapon>(session.armory_weapon));
            for (unsigned i=0;i<5;++i)
                if (IsKeyPressed(KEY_FIVE+static_cast<int>(i))) buy_weapon(session,i);
        }
        return;
    }
    if (session.circuit.active || session.ability_menu) {
        if (IsKeyPressed(KEY_ESCAPE) || (session.ability_menu && IsKeyPressed(KEY_P))) {
            session.circuit.active=false;
            session.circuit_action.reset();
            if (std::exchange(session.ability_menu,false)) toggle_pause(app,session);
        } else {
            const auto count=session.circuit.active ? 4u:6u;
            for (unsigned i=0;i<count;++i) if (IsKeyPressed(operation_keys[i])) {
                if (session.circuit.active) session.circuit_input=static_cast<int>(i);
                else choose_ability(session,i);
                break;
            }
        }
        return;
    }
    const bool wardrobe_hotkey=IsWindowFocused() && !app.options().hidden && !session.smoke && IsKeyPressed(KEY_F3);
    if (session.wardrobe) {
        if (wardrobe_hotkey || IsKeyPressed(KEY_ESCAPE)) {
            session.wardrobe=false;
            toggle_pause(app,session);
        } else {
            const float direction=static_cast<float>(IsKeyDown(KEY_RIGHT))-static_cast<float>(IsKeyDown(KEY_LEFT));
            session.preview_yaw=std::remainder(session.preview_yaw+direction*ctx.time().frame_dt*1.7f,6.2831853f);
            change_style(session,IsKeyPressed(KEY_ONE),IsKeyPressed(KEY_TWO),IsKeyPressed(KEY_THREE));
        }
        return;
    }
    if (wardrobe_hotkey && !app.paused() && session.raven.ready()) {
        session.wardrobe=true;
        session.input={};
        session.interact=false;
        toggle_pause(app,session);
        if (session.capturing) EnableCursor();
        session.capturing=false;
        return;
    }

    if (!app.options().hidden && !session.smoke) {
        const bool focused = IsWindowFocused();
        if (!focused && session.capturing) {
            app.set_paused(true);
            session.selected = MenuItem::Resume;
        }
        if (focused) {
            const bool had_journal=session.journal;
            if (IsKeyPressed(KEY_F1)) session.debug = !session.debug;
            if (IsKeyPressed(KEY_F4) && !app.paused()) {
                app.quit(session.city.training ? 78:77);
                return;
            }
            if (IsKeyPressed(KEY_F2)) session.quality=static_cast<Quality>((static_cast<unsigned>(session.quality)+1u)%3u);
            if (IsKeyPressed(KEY_M) && session.sound_enabled)
                session.audio_settings.muted=!session.audio_settings.muted;
            if (IsKeyPressed(KEY_T)) {
                session.weather=next_weather(session.weather);
                session.notification=weather_name(session.weather);
                session.notice_until=3;
            };
            if (!session.city.practice && IsKeyPressed(KEY_L) && (!app.paused() || session.journal)) {
                session.journal=!session.journal;
                toggle_pause(app,session);
            }
            if (session.journal) {
                const auto current=static_cast<unsigned>(session.expedition.tracked);
                if (IsKeyPressed(KEY_UP)) track_mission(session,tracked_missions[(current+tracked_missions.size()-1)%tracked_missions.size()]);
                if (IsKeyPressed(KEY_DOWN)) track_mission(session,tracked_missions[(current+1u)%tracked_missions.size()]);
                if (IsKeyPressed(KEY_ESCAPE)) {
                    session.journal=false;
                    toggle_pause(app,session);
                }
            } else if (IsKeyPressed(KEY_I)) session.inventory=!session.inventory;
            if (!app.paused() && IsKeyPressed(KEY_B)) {
                session.armory=true;
                session.armory_weapon=weapon_index(session.expedition.arsenal.selected);
                toggle_pause(app,session);
                if (std::exchange(session.capturing,false)) EnableCursor();
                return;
            }
            if (!app.paused() && IsKeyPressed(KEY_P)) {
                session.ability_menu=true;
                toggle_pause(app,session);
                if (std::exchange(session.capturing,false)) EnableCursor();
                return;
            }
            if (!app.paused()) {
                session.use_health|=IsKeyPressed(KEY_H);
                session.use_energy|=IsKeyPressed(KEY_J);
            }
            if (IsKeyPressed(KEY_N)) session.expanded_map=!session.expanded_map;
            if ((IsKeyDown(KEY_LEFT_ALT) || IsKeyDown(KEY_RIGHT_ALT)) && IsKeyPressed(KEY_ONE)) session.audio_bus=AudioBus::Master;
            if ((IsKeyDown(KEY_LEFT_ALT) || IsKeyDown(KEY_RIGHT_ALT)) && IsKeyPressed(KEY_TWO)) session.audio_bus=AudioBus::Music;
            if ((IsKeyDown(KEY_LEFT_ALT) || IsKeyDown(KEY_RIGHT_ALT)) && IsKeyPressed(KEY_THREE)) session.audio_bus=AudioBus::Effects;
            if (IsKeyPressed(KEY_LEFT_BRACKET)) session.audio_settings.adjust(session.audio_bus,-.10f);
            if (IsKeyPressed(KEY_RIGHT_BRACKET)) session.audio_settings.adjust(session.audio_bus,.10f);
            if (IsKeyPressed(KEY_MINUS)) session.sensitivity = std::max(.40f, session.sensitivity - .15f);
            if (IsKeyPressed(KEY_EQUAL)) session.sensitivity = std::min(2.20f, session.sensitivity + .15f);

            if (!session.journal && !had_journal && IsKeyPressed(KEY_ESCAPE)) toggle_pause(app,session);
            else if (app.paused() && !session.journal && !had_journal) {
                if (IsKeyPressed(KEY_TAB) || IsKeyPressed(KEY_UP) || IsKeyPressed(KEY_DOWN)) {
                    constexpr int count=3;
                    const int delta=IsKeyPressed(KEY_UP) ? -1:1;
                    session.selected=static_cast<MenuItem>((static_cast<int>(session.selected)+delta+count)%count);
                    session.audio.emit({SoundCue::Menu,{},.40f,false});
                }

                if (IsKeyPressed(KEY_ENTER)) {
                    if (session.selected == MenuItem::Quit) app.quit(0);
                    else {
                        session.restart_checkpoint=session.selected==MenuItem::Recover;
                        toggle_pause(app,session);
                    }
                } else if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) {
                    const auto layout = pause_layout(GetScreenWidth(), GetScreenHeight());
                    const auto pointer = GetMousePosition();
                    if (CheckCollisionPointRec(pointer, layout.quit)) app.quit(0);
                    else if (CheckCollisionPointRec(pointer,layout.recover)) {
                        session.restart_checkpoint=true;
                        toggle_pause(app,session);
                    } else if (CheckCollisionPointRec(pointer, layout.resume)) toggle_pause(app, session);
                }
            }
        }

        const bool capture = focused && !app.paused() && !app.quitting() && !session.armory;
        const bool changed = capture != session.capturing;
        if (changed) {
            session.capturing = capture;
            if (capture) DisableCursor();
            else EnableCursor();
        }
        if (capture) {
            const bool alt=IsKeyDown(KEY_LEFT_ALT) || IsKeyDown(KEY_RIGHT_ALT);
            if (!alt) for (unsigned i=0;i<weapon_count;++i)
                if (IsKeyPressed(KEY_ONE+static_cast<int>(i))) equip_weapon(session,static_cast<Weapon>(i));
            const float wheel=GetMouseWheelMove();
            if (wheel!=0) cycle_weapon(session,wheel>0 ? 1:-1);
            if (IsKeyPressed(KEY_TAB)) {
                auto &kit=session.expedition.arsenal;
                if (kit.drawn) {
                    kit.drawn=false;
                    session.combat.cancel_reload();
                    session.raven.cue(SuitClip::WeaponHolster);
                    session.progress_dirty=true;
                }
                else equip_weapon(session,kit.selected);
            }
            session.reload|=IsKeyPressed(KEY_R);
            session.aim=IsMouseButtonDown(MOUSE_BUTTON_RIGHT) && session.expedition.arsenal.drawn;
            session.fire_edge|=!changed && IsMouseButtonPressed(MOUSE_BUTTON_LEFT);
            session.fire=!changed && IsMouseButtonDown(MOUSE_BUTTON_LEFT);
            if (IsKeyPressed(KEY_LEFT_CONTROL) || IsKeyPressed(KEY_RIGHT_CONTROL)) session.requested_ability=Ability::Dodge;
            if (IsKeyPressed(KEY_X)) session.requested_ability=Ability::Slide;
            if (IsKeyPressed(KEY_G)) session.requested_ability=Ability::Shield;
            const auto mouse=changed ? Vector2{}:GetMouseDelta();
            const float scale=.0019f*session.sensitivity*(session.aim ? .59f:1.f);
            apply_play_input(session,{
                .movement={.right=static_cast<float>(IsKeyDown(KEY_D))-static_cast<float>(IsKeyDown(KEY_A)),
                           .forward=static_cast<float>(IsKeyDown(KEY_W))-static_cast<float>(IsKeyDown(KEY_S)),
                           .jump=IsKeyPressed(KEY_SPACE),.sprint=IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT),
                           .crouch=IsKeyDown(KEY_C)},
                .yaw=-scale*mouse.x,.pitch=-scale*mouse.y,.use=IsKeyPressed(KEY_E),
                .echo=IsKeyPressed(KEY_Q),.view=IsKeyPressed(KEY_V)});
        } else {
            session.input = {};
            session.interact=session.fire=session.fire_edge=session.aim=session.reload=false;
        }
    }

}
#else

TouchScreen mobile_screen(const lam::App &app,const Session &session) {
    if (session.armory) return TouchScreen::Armory;
    if (app.paused()) return session.pause_page;
    if (session.circuit.active) return TouchScreen::Circuit;
    if (session.ability_menu) return TouchScreen::Abilities;
    if (session.inventory) return TouchScreen::Inventory;
    if (session.expanded_map) return TouchScreen::Map;
    return TouchScreen::Play;
}

TouchLayout mobile_layout(TouchScreen screen,bool combat=false) {
    return touch_layout(android::safe_area(static_cast<float>(GetScreenWidth()),static_cast<float>(GetScreenHeight())),screen,combat);
}

void notify(Session &session,std::string_view message);

void save_mobile_settings(Session &session) {
    if (!session.mobile_settings_dirty || session.mobile_settings_path.empty()) return;
    auto data=serialize_mobile_settings(session.mobile);
    if (session.saves) {
        session.saves->submit(SaveWriter::Slot::Settings,session.mobile_settings_path,std::move(data));
        session.mobile_settings_dirty=false;
    } else if (lam::write_file_atomic(session.mobile_settings_path,data)) session.mobile_settings_dirty=false;
}

void mobile_input(lam::Ctx &ctx) {
    auto &app=ctx.app();
    auto &session=ctx.res<Session>();
    if (session.saves) {
        const auto error=session.saves->take_error();
        if (!error.empty()) {
            LAM_LOG_WARN("Android save write failed: {}",error);
            notify(session,"Storage write failed. Keep the app open and check available space.");
            session.progress_dirty=true;
            session.mobile_settings_dirty=true;
            session.character_settings_dirty=true;
        }
    }
    const bool had_audio=session.mobile_lifecycle.audio;
    const auto packets=android::drain_touch();
    const bool lost=session.mobile_lifecycle.update(android::foreground(),IsWindowFocused(),
                                                   app.platform().has_gpu(),android::audio_focus());
    if (had_audio!=session.mobile_lifecycle.audio)
        session.audio.suspend(!session.mobile_lifecycle.audio);
    if (!session.mobile_lifecycle.playable) {
        if (lost) {
            app.set_paused(true);
            session.pause_page=TouchScreen::Pause;
            session.wardrobe=false;
            session.touches.reset();
            session.touch_frame={};
            session.input={};
            session.interact=session.request_echo=session.use_health=session.use_energy=false;
            save_progress(session);
            save_mobile_settings(session);
            save_character_settings(session);
        }
        return;
    }

    std::array<TouchPoint,10> points{};
    const int count=std::clamp(GetTouchPointCount(),0,static_cast<int>(points.size()));
    session.pointer_count=static_cast<std::size_t>(count);
    for (int i=0;i<count;++i) {
        const auto position=GetTouchPosition(i);
        const auto id=GetTouchPointId(i);
        points[static_cast<std::size_t>(i)]={id,position.x,position.y};
        session.pointer_ids[static_cast<std::size_t>(i)]=id;
    }
    const auto screen=mobile_screen(app,session);
    const auto layout=mobile_layout(screen,session.expedition.arsenal.unlocked!=0);
    session.touches.set_dead_zone(session.mobile.stick_dead_zone());
    session.touch_frame=packets.empty() ? session.touches.input(std::span(points).first(session.pointer_count),layout):
                                        session.touches.input_packets(packets,layout);
    const auto &input=session.touch_frame;
    if (input.cancelled) {
        session.input={};
        session.interact=session.request_echo=session.use_health=session.use_energy=false;
    }
    const bool back=android::consume_back() || IsKeyPressed(KEY_BACK) || IsKeyPressed(KEY_ESCAPE);
    using A=TouchAction;
    if (screen==TouchScreen::Armory) {
        if (back || input.hit(A::Pause)) {
            session.armory=false;
            session.inventory=true;
            toggle_pause(app,session);
        } else {
            for (unsigned i=0;i<weapon_count;++i) if (input.hit(operation_buttons[i])) {
                session.armory_weapon=i;
                equip_weapon(session,static_cast<Weapon>(i));
            }
            constexpr std::array upgrades{A::OptionFour,A::OptionFive,A::OptionSix,A::Reload,A::CycleWeapon};
            for (unsigned i=0;i<upgrades.size();++i) if (input.hit(upgrades[i])) buy_weapon(session,i);
        }
    } else if (screen==TouchScreen::Circuit || screen==TouchScreen::Abilities) {
        if (back || input.hit(A::Pause)) {
            session.circuit.active=false;
            session.circuit_action.reset();
            session.ability_menu=false;
        } else {
            const auto option_count=screen==TouchScreen::Circuit ? 4u:6u;
            for (unsigned i=0;i<option_count;++i) if (input.hit(operation_buttons[i])) {
                if (screen==TouchScreen::Circuit) session.circuit_input=static_cast<int>(i);
                else choose_ability(session,i);
                break;
            }
        }
    } else if (screen==TouchScreen::Pause) {
        if (back || input.hit(A::Resume)) toggle_pause(app,session);
        if (input.hit(A::Quit)) app.quit(0);
        if (input.hit(A::Restart)) {
            session.restart_checkpoint=true;
            toggle_pause(app,session);
        }
        if (input.hit(A::Help)) session.pause_page=TouchScreen::Help;
        if (!session.city.practice && input.hit(A::Journal)) session.pause_page=TouchScreen::Journal;
        if (input.hit(A::Settings)) session.pause_page=TouchScreen::Settings;
        if (input.hit(A::Wardrobe) && session.raven.ready()) {
            session.pause_page=TouchScreen::Wardrobe;
            session.wardrobe=true;
        }
#ifndef NDEBUG
        if (input.hit(A::Diagnostics)) {
            session.debug=!session.debug;
            if (session.debug) android::log_device();
            toggle_pause(app,session);
        }
#endif
    } else if (screen==TouchScreen::Wardrobe) {
        const float spin=static_cast<float>(input.down(A::TurnRight))-static_cast<float>(input.down(A::TurnLeft));
        session.preview_yaw=std::remainder(session.preview_yaw+spin*ctx.time().frame_dt*1.7f,6.2831853f);
        change_style(session,input.hit(A::ArmorStyle),input.hit(A::VisorStyle),input.hit(A::HelmetStyle));
        if (back || input.hit(A::Pause)) {
            session.wardrobe=false;
            session.pause_page=TouchScreen::Pause;
        }
    } else if (screen==TouchScreen::Journal) {
        if (back || input.hit(A::Pause)) session.pause_page=TouchScreen::Pause;
        for (std::size_t i=0;i<journal_buttons.size();++i)
            if (input.hit(journal_buttons[i])) track_mission(session,tracked_missions[i]);
    } else if (screen==TouchScreen::Help) {
        if (back || input.hit(A::Pause)) session.pause_page=TouchScreen::Pause;
        if (input.hit(A::Tutorial)) {
            if (session.tutorial.active && session.tutorial.next!=TutorialStep::Complete) session.tutorial.skip();
            else {
                session.tutorial.start();
                session.tutorial_stealth=0;
            }
            session.pause_page=TouchScreen::Pause;
            toggle_pause(app,session);
        }
    } else if (screen==TouchScreen::Camera) {
        if (back || input.hit(A::Pause)) session.pause_page=TouchScreen::Settings;
        auto &settings=session.mobile;
        if (input.hit(A::Sensitivity)) settings.sensitivity=(settings.sensitivity+1)%3;
        if (input.hit(A::Vertical)) settings.vertical=(settings.vertical+1)%3;
        if (input.hit(A::Invert)) settings.invert=!settings.invert;
        if (input.hit(A::Smooth)) settings.smoothing=(settings.smoothing+1)%3;
        if (input.hit(A::Boom)) settings.boom=(settings.boom+1)%3;
        if (input.hit(A::DeadZone)) settings.dead_zone=(settings.dead_zone+1)%3;
        if (input.pressed & (action_bit(A::Sensitivity)|action_bit(A::Vertical)|action_bit(A::Invert)|
                             action_bit(A::Smooth)|action_bit(A::Boom)|action_bit(A::DeadZone))) {
            session.mobile_settings_dirty=true;
            save_mobile_settings(session);
        }
    } else if (screen==TouchScreen::Settings) {
        if (back || input.hit(A::Pause)) session.pause_page=TouchScreen::Pause;
        if (input.hit(A::CameraOptions)) session.pause_page=TouchScreen::Camera;
        auto &settings=session.mobile;
        if (input.hit(A::AudioTest)) {
            if (!session.audio.ready()) notify(session,"Audio device unavailable");
            else if (settings.audio.muted || settings.audio.master==0 || settings.audio.effects==0)
                notify(session,"Turn on Master and SFX to hear the test");
            else if (!session.mobile_lifecycle.audio) notify(session,"Audio focus is unavailable");
            else {
                session.audio.emit({SoundCue::EchoStart,{},.90f,false});
                notify(session,"Played an Echo Vision test tone");
            }
        }
        if (input.hit(A::Quality)) settings.quality=static_cast<Quality>((static_cast<int>(settings.quality)+1)%3);
        if (input.hit(A::FrameRate)) {
            settings.fps=settings.fps==30 ? 60:30;
            SetTargetFPS(settings.fps);
        }
        if (input.hit(A::Distance)) settings.distance=(settings.distance+1)%3;
        const auto cycle=[](float &value) { value=value>=.99f ? 0.f:std::min(1.f,value+.20f); };
        if (input.hit(A::Master)) cycle(settings.audio.master);
        if (input.hit(A::Music)) cycle(settings.audio.music);
        if (input.hit(A::Effects)) cycle(settings.audio.effects);
        if (input.hit(A::Mute)) settings.audio.muted=!settings.audio.muted;
        if (input.hit(A::Rain)) settings.weather=next_weather(settings.weather);
        if (input.hit(A::Brightness)) settings.brightness=(settings.brightness+1)%3;
        if (input.hit(A::Sensitivity)) settings.sensitivity=(settings.sensitivity+1)%3;
        if (input.hit(A::Opacity)) settings.opacity=(settings.opacity+1)%3;
        if (input.hit(A::Scale)) settings.scale=(settings.scale+1)%3;
        if (input.hit(A::EffectsQuality)) settings.effects=(settings.effects+1)%3;
        if (input.pressed & (action_bit(A::Quality)|action_bit(A::FrameRate)|action_bit(A::Distance)|
                             action_bit(A::Master)|action_bit(A::Music)|action_bit(A::Effects)|action_bit(A::Mute)|action_bit(A::Rain)|action_bit(A::Brightness)|
                             action_bit(A::Sensitivity)|action_bit(A::Opacity)|action_bit(A::Scale)|action_bit(A::EffectsQuality))) {
            session.quality=settings.quality;
            session.weather=settings.weather;
            session.audio_settings=settings.audio;
            session.mobile_settings_dirty=true;
            save_mobile_settings(session);
        }
    } else if (screen==TouchScreen::Inventory) {
        if (input.hit(A::Armory)) {
            session.inventory=false;
            session.armory=true;
            session.armory_weapon=weapon_index(session.expedition.arsenal.selected);
            toggle_pause(app,session);
        }
        if (back || input.hit(A::Inventory)) session.inventory=false;
        if (input.hit(A::Ability)) {
            session.inventory=false;
            session.ability_menu=true;
        }
        session.use_health|=input.hit(A::Health);
        session.use_energy|=input.hit(A::Energy);
    } else if (screen==TouchScreen::Map) {
        if (back || input.hit(A::Map)) session.expanded_map=false;
    } else {
        if (back || input.hit(A::Pause)) toggle_pause(app,session);
        else if (input.hit(A::Inventory)) session.inventory=true;
        else if (input.hit(A::Map)) session.expanded_map=true;
        else {
            if (input.hit(A::Ability)) session.requested_ability=session.expedition.abilities.equipped;
            if (input.hit(A::Aim)) session.aim=!session.aim;
            if (input.hit(A::CycleWeapon)) cycle_weapon(session,1);
            const auto &kit=session.expedition.arsenal;
            if (input.hit(A::Fire) && !kit.drawn && kit.unlocked) equip_weapon(session,kit.selected);
            session.fire=input.down(A::Fire);
            session.fire_edge|=input.hit(A::Fire);
            session.reload|=input.hit(A::Reload);
            const float look_scale=session.mobile.camera_scale()*(session.aim ? .59f:1.f);
            const bool look=std::hypot(input.look_x,input.look_y)>1.5f;
            const bool move=std::hypot(input.right,input.forward)>.2f;
            if (look) session.tutorial.observe(move && session.tutorial.next==TutorialStep::Together ? TutorialStep::Together:TutorialStep::Look);
            apply_play_input(session,{
                .movement={.right=input.right,.forward=input.forward,.jump=input.hit(A::Jump),
                           .sprint=input.down(A::Sprint)||input.hit(A::Sprint),.crouch=input.down(A::Crouch)||input.hit(A::Crouch)},
                .yaw=-input.look_x*look_scale,.pitch=-input.look_y*session.mobile.pitch_scale(),.use=input.hit(A::Interact),
                .echo=input.hit(A::Echo),.view=input.hit(A::View)});
        }
    }
    if (screen!=mobile_screen(app,session)) {
        session.fire=session.fire_edge=session.aim=session.reload=false;
        session.touches.transition();
        session.input={};
        session.interact=false;
    }
}
#endif

void game_input(lam::Ctx &ctx) {
    auto &app=ctx.app();
    auto &session=ctx.res<Session>();
#ifdef __ANDROID__
    mobile_input(ctx);
    if (!session.mobile_lifecycle.audio) return;
#else
    if (!app.platform().has_gpu()) return;
    desktop_input(ctx);
#endif

    const auto &player=ctx.world().get<Player>(session.player);
    session.audio.set_listener(player.body.feet,session.camera.yaw,locate_interior(player.body.feet).indoors || expansion_shelter(player.body.feet));
    constexpr std::array suspense{0.f,.41f,.76f,1.f};
    session.audio.update(session.audio_settings,app.paused(),session.weather,ctx.time().frame_dt,
                         player.operator_state.health,std::max(suspense[static_cast<unsigned>(session.security.threat())],.82f*session.combat_activity));
}

void smoke_input(Session &session, std::uint64_t tick) {
    session.input = {.right = tick > 90 && tick < 132 ? 1.0f : 0.0f,
                     .forward = tick < 90 ? 1.0f : 0.0f,
                     .jump = tick == 104, .sprint = tick >= 92 && tick < 103, .crouch = tick >= 150};
    if (tick == 105) {
        session.camera.mode = ViewMode::FirstPerson;
        session.camera.look(.20f,.18f);
    }
    if (tick == 145) session.camera.mode = ViewMode::ThirdPerson;
}

void refresh_dynamic_cell(Session &session,Vec3 feet) {
    constexpr float size=12.f;
    const std::array cell{static_cast<int>(std::floor(feet.x/size)),static_cast<int>(std::floor(feet.z/size))};
    if (cell==session.dynamic_cell) return;
    session.dynamic_cell=cell;
    session.local_doors.clear();
    session.local_lifts.clear();
    const float x=(static_cast<float>(cell[0])+.5f)*size,z=(static_cast<float>(cell[1])+.5f)*size;
    const auto near=[&](Vec3 origin){return std::abs(origin.x-x)<17.f && std::abs(origin.z-z)<17.f;};
    for (std::size_t i=0;i<session.city.doors.size();++i)
        if (near(session.city.doors[i].motion.closed.min)) session.local_doors.push_back(i);
    for (std::size_t i=0;i<session.city.lifts.size();++i)
        if (near(session.city.lifts[i].motion.shaft.min)) session.local_lifts.push_back(i);
}

std::span<const Bounds> near_solids(Session &session,Vec3 feet,float radius=5.4f) {
    refresh_dynamic_cell(session,feet);
    const auto nearby=session.city.collision.query(feet,radius,radius>2.f ? session.camera_cache:session.collision_cache);
    bool copied=false;
    const auto append=[&](Bounds b) {
        if (!copied) {
            session.dynamic_solids.assign(nearby.begin(),nearby.end());
            copied=true;
        }
        session.dynamic_solids.push_back(b);
    };
    for (const auto i:session.local_doors) {
        const auto &fixture=session.city.doors[i];
        const auto offset=fixture.motion.closed.min-feet;
        if (fixture.motion.opening<1.f && lam::three::dot(offset,offset)<64.f) append(fixture.motion.collider());
    }
    for (const auto i:session.local_lifts) {
        const auto &lift=session.city.lifts[i].motion;
        const auto offset=lift.shaft.min-feet;
        if (std::hypot(offset.x,offset.z)>radius+4.f) continue;
        append(lift.deck());
        for (unsigned level=0;level<2;++level)
            if (!lift.at(level)) append(lift.landing_gate(level));
        if (lift.moving()) append(lift.car_gate());
    }
    return copied ? std::span<const Bounds>(session.dynamic_solids):nearby;
}

void save_progress(Session &session) {
    if (!session.progress_dirty || session.progress_path.empty()) return;
#ifdef __ANDROID__
    if (session.saves) {
        session.saves->submit(SaveWriter::Slot::Progress,session.progress_path,
                              serialize_progress({session.expedition,session.exploration}));
        session.progress_dirty=false;
        return;
    }
#endif
    if (lam::write_file_atomic(session.progress_path,serialize_progress({session.expedition,session.exploration})))
        session.progress_dirty=false;
}

void notify(Session &session,std::string_view message) {
    session.notification=message;
    session.notice_until=5.f;
}

void feedback(Session &session,Reply reply,Vec3 point) {
    auto cue=SoundCue::Menu;
    bool emit=true,spatial=false;
    switch (reply) {
        case Reply::None: emit=false; break;
        case Reply::Denied: cue=SoundCue::Denied; break;
        case Reply::Granted: case Reply::Complete: cue=SoundCue::Granted; break;
        case Reply::Pickup: cue=SoundCue::Pickup; break;
        case Reply::Terminal: cue=SoundCue::Terminal; break;
        case Reply::Switch: cue=SoundCue::Switch; spatial=true; break;
        case Reply::Checkpoint: cue=SoundCue::Granted; break;
        case Reply::DoorOpen: cue=SoundCue::Door; spatial=true; break;
        case Reply::DoorClose: cue=SoundCue::DoorClose; spatial=true; break;
        case Reply::Lift: cue=SoundCue::LiftMotor; spatial=true; break;
    }
    if (emit) session.audio.emit({cue,point,.72f,spatial});
}

void use_action(lam::World &world,Session &session,Player &player,std::size_t index) {
    const Action &action=session.city.actions[index];
    Reply reply=Reply::None;
    const bool quiet=session.security.threat()<Detection::Detected;
    switch(action.kind) {
        case Use::CombatBrief: case Use::CombatRifle: case Use::CombatModule:
        case Use::CombatDisable: case Use::CombatPlasma:
            reply=session.expedition.apply(action,player.operator_state,quiet);
            if (action.kind==Use::CombatBrief || reply==Reply::Pickup || reply==Reply::Granted)
                track_mission(session,TrackedMission::Operation);
            if (reply==Reply::Pickup) {
                if (const auto model=session.city.action_models[index]) world.get<MeshInstance>(model).visible=false;
                if (action.kind==Use::CombatRifle) session.raven.cue(SuitClip::WeaponEquip);
            }
            session.progress_dirty|=reply==Reply::Granted || reply==Reply::Pickup;
            notify(session,reply==Reply::Denied ? "Complete the previous annex objective":action.message);
            break;
        case Use::CombatSupply:
            if (!session.expedition.allowed(action) || session.resupply>0) {
                notify(session,"Cell bank offline or recharging");
                reply=Reply::Denied;
            } else {
                auto &kit=session.expedition.arsenal;
                unsigned added=0;
                for (unsigned i=0;i<weapon_count;++i) {
                    const auto weapon=static_cast<Weapon>(i);
                    added+=kit.refill(weapon,weapon_specs[i].reserve/2);
                }
                if (added) {
                    session.resupply=24;
                    session.progress_dirty=true;
                    reply=Reply::Pickup;
                }
                notify(session,added ? action.message:"Energy reserve already full");
            }
            break;
        case Use::TrainingReset:
            session.security.reset();
            session.combat={};
            for (unsigned i=0;i<weapon_count;++i)
                session.expedition.arsenal.refill(static_cast<Weapon>(i),weapon_specs[i].reserve);
            player.operator_state={};
            session.suit={};
            notify(session,"Targets restored and suit energy replenished");
            break;
        case Use::Ladder:
            if (session.traversal.start_ladder(session.city.ladders[action.target],player.body,action.token!=0,
                                               session.movement,near_solids(session,player.body.feet,5.f))) {
                session.audio.emit({SoundCue::ClimbStart,action.point,.70f});
                notify(session,"Maintenance ladder / crouch to release");
            } else notify(session,"Stand at the amber ladder to climb");
            break;
        case Use::RelayBrief: case Use::RelayMast:
            reply=session.expedition.apply(action,player.operator_state,quiet);
            if (reply==Reply::Granted) {
                session.progress_dirty=true;
                track_mission(session,TrackedMission::Above);
            }
            notify(session,reply==Reply::Denied ? "Read the restricted COMMS dispatch first":action.message);
            break;
        case Use::Hack: {
            const auto &fixture=session.city.circuits[action.target];
            if (session.expedition.taken(fixture.token)) {
                notify(session,action.message);
            } else if (!session.expedition.allowed(action)) {
                notify(session,"Complete the previous relay objective first");
                reply=Reply::Denied;
            } else if (fixture.relay_network && session.surveillance>.55f) {
                notify(session,"Surveillance lockout. Break the camera's line of sight.");
                reply=Reply::Denied;
            } else {
                if (fixture.machine_network) track_mission(session,TrackedMission::Machine);
                session.circuit.start(fixture.difficulty,fixture.seed);
                session.circuit_action=index;
                session.circuit_input=-1;
                session.input={};
                session.audio.emit({SoundCue::HackPrompt,action.point,.68f});
                session.raven.cue(SuitClip::Hack);
            }
            break;
        }
        case Use::Door: {
            const bool occupied=locate_interior(player.body.feet).building==3 &&
                player.body.feet.x>building_plans[3].center.x+2.f;
            if (!session.expedition.allowed(action) || (action.nexus_access && !quiet && !occupied)) {
                reply=Reply::Denied;
                notify(session,action.required_token==quarantine_card ? "Quarantine access card required":
                               action.discover_site==combat_archive_index ? "Eliminate both annex guards and scan the vault":
                               action.required_combat==BlackoutStage::Return ? "Disable NEXUS security first":
                               action.required_token==machine_scan ? "Restore dispatch power and scan the archive with Echo Vision":
                               action.required_token==above_scan ? "Disable the roof camera, then scan the archive with Echo Vision":
                               action.required_token==blackout_scan ? "Restore power, then scan this hatch with Echo Vision":
                               action.required_token==south_shelter_token ? "Use Echo Vision to decode this gate":
                               action.signal_gate ? "Rainline access card required":
                               action.nexus_access ? "NEXUS interlock engaged. Break surveillance.":
                                                     "Restricted archive. Aster clearance card required.");
            } else {
                auto &door=session.city.doors[action.target].motion;
                door.toggle(player.body.feet);
                if (std::find(session.moving_doors.begin(),session.moving_doors.end(),action.target)==session.moving_doors.end())
                    session.moving_doors.push_back(action.target);
                reply=door.open ? Reply::DoorOpen:Reply::DoorClose;
                if (door.open) session.tutorial.observe(TutorialStep::Door);
                notify(session,door.open ? "Door opening":"Door closing");
            }
            break;
        }
        case Use::CallLift: case Use::RideLift: {
            if (!session.expedition.allowed(action)) {
                notify(session,"Hack the rooftop security console to power the lift");
                reply=Reply::Denied;
                break;
            }
            auto &lift=session.city.lifts[action.target].motion;
            const bool changed=action.kind==Use::CallLift ? lift.request(action.token):lift.depart(player.body.feet);
            if (changed) { reply=Reply::Lift; notify(session,"Elevator in transit"); }
            else if (lift.moving()) notify(session,"Wait for the elevator to arrive");
            else if (action.kind==Use::CallLift) notify(session,"Elevator is at this landing");
            else notify(session,"Stand fully inside the elevator");
            break;
        }
        case Use::Lights: {
            auto &group=session.city.interior_lights[action.target];
            group.on=!group.on;
            for (const auto panel:group.panels) {
                auto &light=world.get<MeshInstance>(panel);
                light.material.emission=group.on ? .92f:.06f;
                const Rgb accent=action.target%2u==0 ? Rgb{73,229,243}:Rgb{175,108,240};
                light.material.tint=group.on ? accent:Rgb{41,49,65};
            }
            reply=Reply::Switch;
            notify(session,group.on ? "Work lights on":"Work lights off");
            break;
        }
        case Use::BlackoutNotice: case Use::BlackoutPower:
            reply=session.expedition.apply(action,player.operator_state,quiet);
            if (reply==Reply::Granted) {
                if (action.kind==Use::BlackoutNotice) track_mission(session,TrackedMission::Blackout);
                session.progress_dirty=true;
            }
            notify(session,reply==Reply::Denied ? "Read the emergency dispatch at Meridian first":action.message);
            break;
        default:
            {
            const bool combat_before=session.expedition.operation.stage==BlackoutStage::Complete;
            const bool machine_complete_before=session.expedition.taken(machine_complete);
            const bool above_complete_before=session.expedition.taken(above_complete);
            const bool blackout_complete_before=session.expedition.taken(blackout_complete);
            const auto previous_signal=session.expedition.signal;
            const auto previous_nexus=session.expedition.nexus;
            reply=session.expedition.apply(action,player.operator_state,quiet);
            if (collectible(action.kind) && session.expedition.taken(action.token)) {
                const auto marker=session.city.action_models[index];
                if (marker) world.get<MeshInstance>(marker).visible=false;
                session.progress_dirty=true;
                session.tutorial.observe(TutorialStep::Pickup);
            }
            if (action.kind==Use::Checkpoint) {
                session.exploration.checkpoint_index=action.target;
                session.exploration.discovered|=1u<<action.target;
                session.progress_dirty=true;
            }
            if (!combat_before && session.expedition.operation.stage==BlackoutStage::Complete) {
                notify(session,"Operation Blackout complete. THUNDER unlocked.");
                session.audio.emit({SoundCue::RelayComplete,{},.86f,false});
            } else if (!machine_complete_before && session.expedition.taken(machine_complete)) {
                notify(session,"The Machine Hunt complete. Patrol ledger uploaded.");
                session.audio.emit({SoundCue::RelayComplete,{},.87f,false});
            } else if (!above_complete_before && session.expedition.taken(above_complete)) {
                notify(session,"Above the Silence complete. NEXUS transmission uploaded.");
                session.audio.emit({SoundCue::RelayComplete,{},.87f,false});
            } else if (session.expedition.signal!=previous_signal) {
                session.progress_dirty=true;
                notify(session,action.kind==Use::SignalRelay ? "Transmission decoded. Use Q to scan the tunnel.":
                    action.kind==Use::SignalCard ? "Rainline card acquired. Unlock the archive bulkhead.":
                    action.kind==Use::Fragment ? "Fragment recovered. Return to a checkpoint.":
                    "The Forgotten Signal complete. NEXUS fragment delivered.");
            } else if (!blackout_complete_before && session.expedition.taken(blackout_complete))
                notify(session,"Blackout Relay complete. Recorder uploaded and energy cell recovered.");
            else if (reply==Reply::Complete) notify(session,previous_nexus==NexusStage::ReturnModule &&
                 session.expedition.nexus==NexusStage::Complete ? "Silent Infiltration complete. NEXUS has been delivered.":
                 "Aster Recovery complete. Data delivered and suit restored.");
            else if (reply==Reply::Checkpoint) notify(session,"Checkpoint activated");
            else if (reply==Reply::Denied) notify(session,action.kind==Use::Checkpoint &&
                                                   session.expedition.operation.stage==BlackoutStage::Return ? "Break pursuit before uploading the power module":
                                                   action.kind==Use::Checkpoint && session.expedition.taken(machine_data) &&
                                                   !session.expedition.taken(machine_complete) ? "Lose the patrol before uploading the ledger":
                                                   action.kind==Use::Data ? "Archive clearance required":
                                                   "Break enemy contact before handling NEXUS");
            else if (reply==Reply::Granted) notify(session,action.kind==Use::Nexus ? "NEXUS recovered. Reach a checkpoint undetected.":
                   session.expedition.has_data() ? "Data module secured. Return to a checkpoint.":
                   "Aster clearance card added to inventory.");
            else if (reply==Reply::Pickup || reply==Reply::Terminal)
                notify(session,action.message.empty() ? action.label:action.message);
            }
            break;
    }
    if (reply==Reply::Complete || reply==Reply::Terminal || reply==Reply::Granted) session.tutorial.observe(TutorialStep::Objective);
    if (reply==Reply::DoorOpen || reply==Reply::DoorClose) session.raven.cue(SuitClip::Door);
    if (collectible(action.kind) && (reply==Reply::Pickup || reply==Reply::Granted)) session.raven.cue(SuitClip::Pickup);
    feedback(session,reply,action.point);
    save_progress(session);
}


void echo_feedback(Session &session,std::string_view message,SoundCue cue,Vec3 position,bool spatial=false) {
    session.echo_notice=message;
    session.echo_notice_time=2.6f;
    session.audio.emit({cue,position,.68f,spatial});
}

void tick_echo(Session &session,Player &player,float dt) {
    if (!session.request_echo && session.vision.cooldown()<=0 && session.echo_notice_time<=0 &&
        session.echo_can_use) return;
    if (session.echo_notice_time>0) session.echo_notice_time-=dt;
    auto &vision=session.vision;
    if (session.request_echo) {
        session.request_echo=false;
        const auto &tuning=session.echo_tuning;
        const auto origin=player.body.feet+Vec3{0,.91f,0};
        switch (vision.activate(player.operator_state,origin,tuning)) {
            case EchoResult::LowEnergy:
                echo_feedback(session,"Insufficient suit energy for Echo Vision",SoundCue::EchoLow,origin);
                break;
            case EchoResult::Cooling:
                session.echo_notice="Echo Vision is recharging";
                session.echo_notice_time=1.45f;
                break;
            case EchoResult::Activated: {
                session.raven.cue(SuitClip::Echo);
                session.tutorial.observe(TutorialStep::Echo);
                echo_feedback(session,"Robots can trace the pulse",SoundCue::EchoStart,origin,true);
                session.audio.emit({SoundCue::EchoWave,origin,.71f,true});
                session.security.echo_noise(player.body.feet,tuning.noise);
                session.scans.reveal(vision,session.city.actions,session.expedition,tuning.radius);
                for (std::size_t i=0;i<original_landmark_count;++i) {
                    if (landmarks[i].secret && !session.exploration.known(i))
                        vision.record({landmarks[i].location+Vec3{0,.75f,0},ScanKind::Secret,
                                       session.city.actions.size()+i,landmarks[i].name});
                }
                std::array<std::size_t,SecurityCrew::population> ids{};
                const auto count=session.security.nearby(origin,tuning.radius,ids);
                for (std::size_t i=0;i<count;++i) {
                    const auto &robot=session.security.roster()[ids[i]];
                    vision.record({robot.position,ScanKind::Enemy,ids[i],{}});
                }
                session.echo_edge_count=0;
                std::array<float,18> distances{};
                const auto local=session.city.collision.query(origin,tuning.radius,session.echo_query);
                for (const auto b:local) {
                    const auto extent=b.max-b.min;
                    if (std::max({extent.x,extent.y,extent.z})>34.f) continue;
                    const Vec3 offset{std::clamp(origin.x,b.min.x,b.max.x)-origin.x,
                                      std::clamp(origin.y,b.min.y,b.max.y)-origin.y,
                                      std::clamp(origin.z,b.min.z,b.max.z)-origin.z};
                    const auto distance=dot(offset,offset);
                    if (distance>tuning.radius*tuning.radius) continue;
                    auto size=session.echo_edge_count;
                    if (size==distances.size() && distances.back()<=distance) continue;
                    if (size<distances.size()) ++session.echo_edge_count;
                    auto i=std::min(size,distances.size()-1);
                    while (i>0 && distances[i-1]>distance) {
                        distances[i]=distances[i-1];
                        session.echo_edges[i]=session.echo_edges[i-1];
                        --i;
                    }
                    distances[i]=distance;
                    session.echo_edges[i]=b;
                }
                break;
            }
        }
    }
    const bool scanning=vision.active();
    const float previous=vision.wave(),age=vision.age();
    vision.step(dt);
    const bool ready=vision.cooldown()==0 && player.operator_state.energy>=session.echo_tuning.energy;
    if (ready && !session.echo_can_use)
        echo_feedback(session,"Echo Vision ready",SoundCue::EchoReady,player.body.feet);
    session.echo_can_use=ready;
    if (!scanning) return;
    if (!vision.active()) {
        session.security.clear_highlights();
        session.audio.emit({SoundCue::EchoEnd,vision.origin(),.46f,true});
        return;
    }
    if (age>=EchoVision::sweep_seconds) return;
    bool resource=false, enemy=false, secret=false;
    for (const auto &hit:vision.hits()) {
        if (!vision.reached(hit) || (age>0 && hit.distance<=previous)) continue;
        if (hit.kind==ScanKind::Enemy) {
            const auto offset=session.security.roster()[hit.id].position-vision.origin();
            if (dot(offset,offset)>vision.tuning().radius*vision.tuning().radius) continue;
            session.security.highlight(hit.id,EchoVision::sweep_seconds+vision.tuning().duration-vision.age());
            if (!enemy) session.audio.emit({SoundCue::EchoEnemy,hit.point,.64f,true});
            enemy=true;
        }
        if (hit.kind==ScanKind::Resource && !resource) {
            echo_feedback(session,"Survival resources located",SoundCue::EchoResource,hit.point,true);
            resource=true;
        }
        if (hit.kind==ScanKind::Secret) {
            const Action *action=hit.id<session.city.actions.size() ? &session.city.actions[hit.id]:nullptr;
            const bool route=action && action->signal_gate==1;
            if (!route && action && action->discover_site && discover_echo_site(session.expedition,session.exploration,*action)) {
                echo_feedback(session,action->discover_site==shelter_index ? "Hidden shelter unlocked. Use the gate.":
                    action->discover_site==blackout_site_index ? "Blackout hatch decoded. Open it from either side.":
                    action->discover_site==combat_archive_index ? "Power vault decoded. Open the annex hatch.":
                    action->discover_site==machine_archive_index ? "Machine archive located. Open the marked hatch.":
                    action->discover_site==relay_archive_index ? "Concealed NEXUS archive decoded. Open it from the rooftop.":
                    "Rooftop cache mapped.",SoundCue::EchoSecret,hit.point,true);
                session.progress_dirty=true;
                save_progress(session);
                secret=true;
            }
            if (route && vision.origin().y<-1.5f && session.expedition.reveal_route()) {
                echo_feedback(session,"Concealed route found. USE the maintenance wall.",SoundCue::EchoSecret,hit.point,true);
                session.progress_dirty=true;
                save_progress(session);
            } else if (!route && !secret) {
                echo_feedback(session,"Hidden landmark signature located",SoundCue::EchoSecret,hit.point,true);
            }
            secret=true;
        }
    }
    if (enemy && !resource && !secret && session.echo_notice_time<1.8f) {
        session.echo_notice="Robot signatures located";
        session.echo_notice_time=2.2f;
    }
}

void tick_operations(Session &session,Player &player,float dt) {
    if (session.suit.tick(dt)) session.audio.emit({SoundCue::ShieldOff,{},.58f,false});
    session.relay_jam=std::max(0.f,session.relay_jam-dt);
    session.machine_jam=std::max(0.f,session.machine_jam-dt);
    const bool network_live=session.city.relay_installed && !session.expedition.taken(above_hack);
    constexpr Vec3 sensor{12.1f,6.12f,-68.56f};
    const Vec3 eye=player.body.feet+Vec3{0,player.body.crouched ? .94f:1.56f,0};
    const Vec3 ray=eye-sensor;
    const float distance=dot(ray,ray);
    bool visible=false;
    if (network_live && player.body.feet.y>3.4f && distance<144.f && ray.z>0 && normalized(ray).z>.81f) {
        const auto swept=sweep_character_box(sensor,.015f,.03f,ray,near_solids(session,player.body.feet,13.f));
        visible=dot(swept,swept)>.98f*distance;
    }
    session.surveillance=std::clamp(session.surveillance+dt*(visible ? 2.f:-1.2f),0.f,1.f);
    if (!session.circuit.active || !session.circuit_action) return;
    const auto &action=session.city.actions[*session.circuit_action];
    const auto &fixture=session.city.circuits[action.target];
    const auto away=eye-action.point;
    const bool timeout=session.circuit.tick(dt);
    if (timeout || dot(away,away)>10.f || (fixture.relay_network && session.surveillance>.88f)) {
        notify(session,timeout ? "Circuit timed out. Reconnect to retry":
                               "Circuit connection lost. Move into cover and reconnect");
        session.audio.emit({SoundCue::HackFailure,action.point,.68f});
        session.circuit.active=false;
        session.circuit_action.reset();
        return;
    }
    const int glyph=std::exchange(session.circuit_input,-1);
    if (glyph<0) return;
    switch (session.circuit.press(static_cast<unsigned>(glyph))) {
        case Circuit::Result::Solved:
            if (session.expedition.award(fixture.token,fixture.reward)) {
                if (fixture.relay_network) session.relay_jam=18.f;
                if (fixture.machine_network) session.machine_jam=22.f;
                session.security.noise(action.point,NoiseKind::Circuit);
                if (fixture.token==roof_cache) ++session.expedition.energy_supplies;
                session.progress_dirty=true;
                save_progress(session);
            }
            notify(session,action.message);
            session.audio.emit({SoundCue::HackSuccess,action.point,.85f});
            session.circuit_action.reset();
            break;
        case Circuit::Result::Failed:
            notify(session,"Circuit rejected the sequence. Reconnect to retry");
            session.circuit_action.reset();
            [[fallthrough]];
        case Circuit::Result::Mismatch:
            session.audio.emit({SoundCue::HackFailure,action.point,.61f});
            break;
        case Circuit::Result::Correct:
            session.audio.emit({SoundCue::Menu,action.point,.35f});
            break;
        case Circuit::Result::Waiting:
            break;
    }
}

void activate_ability(Session &session,Player &player,CharacterInput input,Ability ability) {
    if (session.traversal.state!=Traversal::Ground || session.circuit.active || player.operator_state.health<=0) return;
    if (ability!=Ability::Shield && !player.body.grounded) {
        notify(session,"This ability needs stable ground");
        return;
    }
    if (ability==Ability::Slide && !player.operator_state.sprinting &&
        std::hypot(player.body.velocity.x,player.body.velocity.z)<4.25f) {
        notify(session,"Sprint before sliding");
        return;
    }
    const auto outcome=session.suit.activate(ability,session.expedition.abilities,player.operator_state);
    if (outcome!=OperationEvent::Accepted) {
        notify(session,outcome==OperationEvent::Locked ? "Unlock this ability in the suit menu":
                       outcome==OperationEvent::Cooling ? "Ability recharging":"Insufficient suit energy");
        return;
    }
    if (ability==Ability::Shield) {
        session.audio.emit({SoundCue::ShieldOn,{},.72f,false});
        session.raven.cue(SuitClip::Shield);
        return;
    }
    Vec3 heading=rotate({input.right,0,-input.forward},{0,session.camera.yaw,0});
    if (ability==Ability::Slide) heading=player.body.velocity;
    else if (dot(heading,heading)<.04f) heading=rotate({0,0,-1},{0,session.camera.yaw,0});
    session.traversal.boost(ability==Ability::Slide ? Traversal::Slide:Traversal::Dodge,
                            heading,ability_catalog[ability_index(ability)].duration);
    session.audio.emit({ability==Ability::Slide ? SoundCue::SlideStart:SoundCue::DodgeStart,player.body.feet,.77f});
}

std::span<const Bounds> combat_solids(Session &session,Vec3 from,Vec3 to) {
    const Vec3 center=(from+to)*.5f;
    const float radius=.5f*std::sqrt(dot(to-from,to-from))+1.2f;
    const auto stable=session.city.collision.query(center,radius,session.shot_cache);
    session.shot_solids.assign(stable.begin(),stable.end());
    const auto relevant=[&](Bounds box) {
        return box.min.x<=center.x+radius && box.max.x>=center.x-radius &&
               box.min.z<=center.z+radius && box.max.z>=center.z-radius;
    };
    for (const auto &door:session.city.doors)
        if (door.motion.opening<1.f && relevant(door.motion.closed)) session.shot_solids.push_back(door.motion.collider());
    for (const auto &fixture:session.city.lifts) {
        const auto &lift=fixture.motion;
        if (!relevant(lift.shaft)) continue;
        session.shot_solids.push_back(lift.deck());
        for (unsigned floor=0;floor<2;++floor)
            if (!lift.at(floor)) session.shot_solids.push_back(lift.landing_gate(floor));
        if (lift.moving()) session.shot_solids.push_back(lift.car_gate());
    }
    return session.shot_solids;
}

void tick_combat(Session &session,Player &player,float dt) {
    auto &kit=session.expedition.arsenal;
    auto &combat=session.combat;
    if (!kit.unlocked) return;
    session.hit_marker=std::max(0.f,session.hit_marker-dt);
    session.combat_activity=std::max(0.f,session.combat_activity-dt*.19f);
    session.reload_glow=std::max(0.f,session.reload_glow-dt);
    session.resupply=std::max(0.f,session.resupply-dt);
    session.combat_save+=dt;
    session.weapon_view.tick(dt);
    if (combat.tick(kit,dt)) {
        ++session.reloads_finished;
        session.reload_glow=.28f;
        session.progress_dirty=true;
        session.audio.emit({SoundCue::WeaponReady,player.body.feet,.52f});
    }
    const auto reload_cue=[&] {
        session.raven.cue(kit.selected==Weapon::Plasma ? SuitClip::PlasmaReload:SuitClip::WeaponReload);
        session.audio.emit({SoundCue::WeaponReload,player.body.feet,.61f});
    };
    const bool ready=kit.drawn && !session.circuit.active && !session.traversal.guided() && !session.inventory && !session.expanded_map && player.operator_state.health>0;
    const bool wants_reload=std::exchange(session.reload,false);
    const bool wants_fire=std::exchange(session.fire_edge,false) || session.fire;
    if (ready && wants_reload && combat.begin_reload(kit)) reload_cue();
    constexpr std::array fire_sounds{SoundCue::PulseFire,SoundCue::PlasmaFire,SoundCue::EmpFire};
    constexpr std::array fire_clips{SuitClip::WeaponPulse,SuitClip::WeaponPlasma,SuitClip::WeaponEmp};
    std::array<Target,SecurityCrew::population> candidates;
    const auto targets=std::span(candidates).first(session.security.targets(candidates));
    if (ready && wants_fire && combat.cooldown<=0 && combat.reload<=0) {
        const auto head=player.body.feet+Vec3{0,player.body.crouched ? .98f:1.53f,0};
        const auto yaw=session.camera.yaw,pitch=session.camera.pitch;
        Vec3 forwards=rotate({0,0,-1},{pitch,yaw,0});
        const auto camera_offset=session.view.eye-head;
        const bool view_valid=dot(camera_offset,camera_offset)<49.f && dot(session.view.target-session.view.eye,session.view.target-session.view.eye)>.5f;
        if (view_valid) forwards=normalized(session.view.target-session.view.eye);
        const auto eye=view_valid ? session.view.eye:head;
        const auto far=eye+forwards*weapon_specs[weapon_index(kit.selected)].range;
        const auto trace=cast_energy(eye,far,combat_solids(session,eye,far),targets);
        const Vec3 impact=eye+(far-eye)*trace.fraction;
        const auto offset=rotate({.16f,-.16f,-.13f},{0,yaw,0});
        const auto barrel=head+offset;
        const auto blocked=cast_energy(head,barrel,combat_solids(session,head,barrel),{});
        const auto muzzle=blocked.blocked ? head:barrel;
        const Vec3 aim=dot(impact-muzzle,forwards)>.28f ? normalized(impact-muzzle):forwards;
        switch (combat.fire(kit,muzzle,aim)) {
            case Trigger::Fired: {
                ++session.shots_fired;
                const auto selected=weapon_index(kit.selected);
                session.raven.cue(fire_clips[selected]);
                session.weapon_view.flash(muzzle+aim*.27f,kit.selected,false,true);
                session.audio.emit({fire_sounds[selected],muzzle,.75f});
                session.security.noise(muzzle,NoiseKind::Weapon);
                session.combat_activity=1.f;
                session.progress_dirty=true;
                break;
            }
            case Trigger::Dry: session.audio.emit({SoundCue::EnergyDry,{},.66f,false}); break;
            case Trigger::Reloading: reload_cue(); break;
            case Trigger::None: break;
        }
    }
    unsigned impact_audio=0;
    for (auto &bolt:combat.bolts) {
        if (bolt.ttl<=0) continue;
        const auto end=bolt.point+bolt.velocity*std::min(bolt.ttl,dt);
        if (const auto hit=combat.advance(bolt,dt,combat_solids(session,bolt.point,end),targets)) {
            const auto result=session.security.strike(*hit,player.body.feet);
            const bool energized=result!=RobotHit::Ignored;
            session.weapon_view.flash(hit->point,hit->weapon,energized);
            if (energized) {
                ++session.robot_hits;
                session.hit_marker=.15f;
            }
            if (result==RobotHit::Defeated) {
                kit.reward(2);
                kit.refill(kit.selected,kit.selected==Weapon::Pulse ? 6u:2u);
                session.progress_dirty=true;
                if (!session.city.practice && hit->id>=SecurityCrew::annex_first &&
                    session.expedition.operation.guard_down(static_cast<unsigned>(hit->id-SecurityCrew::annex_first))) {
                    if (session.expedition.operation.stage==BlackoutStage::Scan)
                        notify(session,"Annex clear. Scan the power vault with Echo Vision.");
                    save_progress(session);
                }
            }
            if (impact_audio++<3)
                session.audio.emit({result==RobotHit::Defeated ? SoundCue::RobotDefeat:result==RobotHit::Jammed ?
                    SoundCue::RobotShutdown:energized ? SoundCue::RobotHit:SoundCue::EnergyImpact,hit->point,.51f});
        }
    }
    if (session.combat_save>=6.f) {
        session.combat_save=0;
        save_progress(session);
    }
}

void physics(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    auto &player = ctx.world().get<Player>(session.player);
    const auto tick = ctx.time().tick;
    if (session.smoke) smoke_input(session,tick);
    if (session.combat_smoke) {
        if (tick%300u==1u) {
            session.security.reset();
            session.combat={};
            session.expedition.arsenal.slots[0].rounds=8;
            session.expedition.arsenal.refill(Weapon::Pulse,64);
            player.body.feet={26.4f,0,57.2f};
            player.operator_state={};
        }
        const auto point=session.security.roster()[SecurityCrew::annex_first].position-player.body.feet;
        session.camera.yaw=std::atan2(-point.x,-point.z);
        session.camera.pitch=-.06f;
        session.fire=true;
        session.reload=tick==40 || tick==145;
    }
    if (session.echo_smoke) {
        session.interact=tick==1;
        session.request_echo=tick==12;
    }
    if (session.helix_smoke_stage>=0) {
        constexpr std::array targets{40.f,51.5f,43.f,30.6f};
        auto &stage=session.helix_smoke_stage;
        session.input={};
        if (stage<static_cast<int>(targets.size())) {
            const float dz=targets[static_cast<std::size_t>(stage)]-player.body.feet.z;
            session.camera.yaw=dz>0.f ? 3.14159265f:0.f;
            if (std::abs(dz)<.25f) ++stage;
            else session.input.forward=1.f;
        } else if (stage==static_cast<int>(targets.size())) {
            session.restart_checkpoint=true;
            ++stage;
        }
    }
    player.previous = player.body.feet;
    const bool recovering=std::exchange(session.restart_checkpoint,false);
    if (recovering) {
        player.operator_state.health=0;
        session.defeat_remaining=0;
        session.traversal={};
        session.circuit={};
        session.interact=false;
        session.request_echo=false;
    }
    auto input = session.input;
    session.input.jump = false;
    const float dt=ctx.time().tick_dt;
    if (session.defeat_remaining>0) {
        session.defeat_remaining=std::max(0.f,session.defeat_remaining-dt);
        session.interact=session.request_echo=false;
        session.use_health=session.use_energy=false;
        if (session.defeat_remaining>0) return;
    }
    if (session.notice_until>0) session.notice_until-=dt;
    if (session.hit_flash>0) session.hit_flash=std::max(0.f,session.hit_flash-dt);
    if (session.hit_cooldown>0) session.hit_cooldown-=dt;
    if (session.use_health && session.expedition.consume(Use::Health,player.operator_state)) {
        session.progress_dirty=true;
        notify(session,"Medkit applied");
        feedback(session,Reply::Pickup,player.body.feet);
    }
    if (session.use_energy && session.expedition.consume(Use::Energy,player.operator_state)) {
        session.progress_dirty=true;
        notify(session,"Energy cell installed");
        feedback(session,Reply::Pickup,player.body.feet);
    }
    if (session.use_health || session.use_energy) save_progress(session);
    session.use_health=session.use_energy=false;
    tick_operations(session,player,dt);
    if (const auto requested=std::exchange(session.requested_ability,std::nullopt))
        activate_ability(session,player,input,*requested);
    if (session.circuit.active) input={};
    bool contextual=false;
    if ((session.interact || input.jump) && session.traversal.state==Traversal::Hang) {
        contextual=session.traversal.mantle(player.body,session.movement,near_solids(session,player.body.feet,3.5f));
        session.interact=false;
        input.jump=false;
    }
    if (session.interact && !session.traversal.guided() && !session.circuit.active) {
        const auto visible=near_solids(session,player.body.feet,2.8f);
        if (const auto action=select_action(session.city.actions,session.expedition,player.body.feet,session.camera.yaw,visible))
            use_action(ctx.world(),session,player,*action);
        else {
            contextual=session.traversal.start_obstacle(player.body,session.movement,session.camera.yaw,
                                                        near_solids(session,player.body.feet,3.7f));
            if (contextual) {
                session.audio.emit({SoundCue::VaultStart,player.body.feet,.66f});
                if (session.traversal.state==Traversal::Hang) notify(session,"Ledge caught. Use or jump to climb / crouch to drop");
            }
        }
    }
    for (auto &fixture:session.city.lifts) {
        auto &lift=fixture.motion;
        const bool was_moving=lift.moving();
        if (!was_moving) continue;
        lift.step(dt,player.body);
        ctx.world().get<Transform3D>(fixture.platform).position.y=lift.platform-.095f;
        for (unsigned level=0;level<2;++level)
            ctx.world().get<MeshInstance>(fixture.gates[level]).visible=!lift.at(level);
        if (!lift.moving()) session.audio.emit({SoundCue::LiftArrive,{lift.shaft.max.x,lift.platform+1,lift.shaft.min.z},.65f});
    }
    // Exterior lobbies are always mechanically safe to leave, even in a blackout.
    // Scan only ten entrance panels so a panel can finish closing after a teleport.
    for (std::size_t i=0;i<session.city.doors.size();++i) {
        auto &door=session.city.doors[i].motion;
        if (!door.automatic) continue;
        const bool previous=door.open;
        door.update_approach(player.body.feet);
        if (previous!=door.open && std::ranges::find(session.moving_doors,i)==session.moving_doors.end())
            session.moving_doors.push_back(i);
    }
    std::erase_if(session.moving_doors,[&](std::size_t index) {
        auto &fixture=session.city.doors[index];
        auto &door=fixture.motion;
        door.step(dt,player.body.feet);
        const auto bounds=door.collider();
        auto &panel=ctx.world().get<Transform3D>(fixture.model);
        panel.position=(bounds.min+bounds.max)*.5f;
        panel.scale.y=std::max(.001f,bounds.max.y-bounds.min.y);
        ctx.world().get<MeshInstance>(fixture.model).visible=door.opening<1.f;
        return door.opening==(door.open ? 1.f:0.f);
    });
    session.interact=false;
    if (!contextual && input.jump && !player.body.grounded &&
        session.traversal.start_obstacle(player.body,session.movement,session.camera.yaw,near_solids(session,player.body.feet,3.7f))) {
        session.audio.emit({SoundCue::VaultStart,player.body.feet,.66f});
        if (session.traversal.state==Traversal::Hang) notify(session,"Ledge caught. Use or jump to climb / crouch to drop");
    }
    const auto motion=session.traversal.state;
    if (motion!=session.last_robot_noise_motion) {
        if (motion==Traversal::Ladder || motion==Traversal::Mantle || motion==Traversal::Vault)
            session.security.noise(player.body.feet,NoiseKind::Climb);
        else if (motion==Traversal::Slide) session.security.noise(player.body.feet,NoiseKind::Slide);
        else if (motion==Traversal::Dodge) session.security.noise(player.body.feet,NoiseKind::Dodge);
        session.last_robot_noise_motion=motion;
    }
    MovementEvents events;
    const bool guided=session.traversal.guided() && player.operator_state.health>0 &&
        session.traversal.tick(player.body,session.movement,dt,input.crouch,near_solids(session,player.body.feet,5.2f));
    if (guided) {
        player.operator_state.sprinting=false;
        player.operator_state.jump_buffer=0;
        player.facing=session.camera.yaw;
    } else {
        const auto respawn=session.city.practice ? practice_checkpoint:session.exploration.respawn();
        const auto solids=near_solids(session,player.body.feet,1.8f);
        const float protection=session.suit.protection(session.expedition.abilities);
        events=motion==Traversal::Slide || motion==Traversal::Dodge ?
            session.traversal.step_boost(player.operator_state,player.body,session.movement,dt,solids,respawn,protection):
            update_operator(player.operator_state,player.body,session.movement,input,session.camera.yaw,dt,solids,respawn,protection);
    }
    player.facing=character_heading(player.facing,session.camera.yaw,player.body.velocity,dt);
    if (events.landed) session.raven.cue(player.body.feet.y>3.25f ? SuitClip::RoofLand:SuitClip::Land);
    if (events.respawned) {
        player.previous = player.body.feet;
        session.follow = {};
        session.camera_boom=0;
        if (session.helix_smoke_stage==5) {
            const auto target=session.exploration.respawn();
            const auto offset=player.body.feet-target;
            session.helix_smoke_recovered=dot(offset,offset)<.001f && session.expedition.energy_supplies==2;
        }
        session.raven.cue(SuitClip::Recover);
        player.facing=session.camera.yaw;
        if (recovering) notify(session,"Returned to the active checkpoint. Progress retained.");
        else if (session.hit_cooldown>0) notify(session,"Raven defeated. Recovered at the active checkpoint.");
        session.security.reset();
        session.security.restore_annex(session.expedition.operation.defeated);
        session.combat={};
        session.fire=session.fire_edge=session.reload=false;
        session.relay_jam=session.machine_jam=0;
        session.last_robot_noise_motion=Traversal::Ground;
        session.vision.cancel();
        session.traversal={};
        session.suit={};
        session.circuit={};
        session.circuit_action.reset();
        session.request_echo=false;
        session.hit_cooldown=0;
    }
    if (session.tutorial.active) {
        if (std::hypot(player.body.velocity.x,player.body.velocity.z)>.8f)
            session.tutorial.observe(TutorialStep::Move);
        if (events.jumped) session.tutorial.observe(TutorialStep::Jump);
        if (player.operator_state.sprinting) session.tutorial.observe(TutorialStep::Sprint);
        if (player.body.crouched) session.tutorial.observe(TutorialStep::Crouch);
        if (session.tutorial.next==TutorialStep::Stealth) {
            std::array<std::size_t,1> found{};
            if (player.body.crouched && session.security.threat()<Detection::Detected &&
                session.security.nearby(player.body.feet,13.f,found)>0) {
                session.tutorial_stealth+=dt;
                if (session.tutorial_stealth>=1.25f) session.tutorial.observe(TutorialStep::Stealth);
            } else session.tutorial_stealth=0;
        }
    }
    if (events.footstep)
        session.security.noise(player.body.feet,player.body.crouched ? NoiseKind::Crouch:
            player.operator_state.sprinting ? NoiseKind::Sprint:NoiseKind::Walk);
    if (events.jumped) session.security.noise(player.body.feet,NoiseKind::Jump);
    if (events.landed) session.security.noise(player.body.feet,NoiseKind::Land);
    tick_echo(session,player,dt);
    if (session.echo_smoke) session.echo_spent_energy|=player.operator_state.energy<=80.01f;
    tick_combat(session,player,dt);
    const float damage=session.security.step(session.city,{player.body.feet,player.body.crouched,
                                              player.operator_state.sprinting,motion==Traversal::Dodge || motion==Traversal::Slide,
                                              motion==Traversal::Ladder || motion==Traversal::Hang || motion==Traversal::Mantle},
                                              dt,session.audio,session.relay_jam,session.machine_jam);
    if (session.hit_cooldown<=0 && apply_damage(player.operator_state,{damage*session.suit.protection(session.expedition.abilities)})) {
        session.hit_cooldown=.55f;
        session.hit_flash=.48f;
        if (player.operator_state.health==0) {
            session.defeat_remaining=.72f;
            player.body.velocity={};
            session.raven.cue(SuitClip::Defeat);
        } else session.raven.cue(SuitClip::Damage);
        session.audio.emit({session.suit.shield>0 ? SoundCue::ShieldImpact:SoundCue::DamageHit,{},.92f,false});
        if (session.circuit.active) {
            session.circuit.active=false;
            session.circuit_action.reset();
            notify(session,"Taking damage interrupted the circuit");
        }
    }
    if (session.expedition.enter_relay(player.body.feet)) {
        session.progress_dirty=true;
        notify(session,"Relay perimeter reached. Evade patrols and enter the NEXUS bay.");
        save_progress(session);
    }
    if (session.sound_enabled && (events.footstep || events.jumped || events.landed)) {
        const auto place=locate_interior(player.body.feet);
        const auto finish=place.indoors && (place.building==3 || place.floor<0) ? Surface::Metal:
                          surface_at(player.body.feet);
        session.audio.movement(events,finish,player.operator_state.sprinting,player.body.feet);
    }
    if (dot(player.body.feet-player.previous,player.body.feet-player.previous)>0.000001f) {
        const auto old_checkpoint=session.exploration.checkpoint_index;
        const bool landmark=session.exploration.visit(player.body.feet);
        const auto place=locate_interior(player.body.feet);
        const bool discovered_building=session.expedition.visit(place);
        if (discovered_building) notify(session,building_plans[static_cast<std::size_t>(place.building)].name);
        if (landmark) session.audio.emit({SoundCue::Radio,{},.34f,false});
        if (landmark || discovered_building || old_checkpoint!=session.exploration.checkpoint_index) {
            session.progress_dirty=true;
            save_progress(session);
        }
    }

    if (session.smoke) {
        session.stopped_at_barrier |= tick > 77 && tick < 90 && std::abs(player.body.velocity.z) < .01f
                                     && player.body.feet.z > 4.8f && player.body.feet.z < 5.2f;
        session.jumped |= player.body.feet.y > .55f;
        session.crouched |= player.body.crouched;
        session.spent_energy |= player.operator_state.energy < 99.f;
    }
}

void update_view(lam::Ctx &ctx) {
    auto &session = ctx.res<Session>();
    auto &world = ctx.world();
    const auto &player = world.get<Player>(session.player);
    const bool first_person = session.camera.mode == ViewMode::FirstPerson;
    session.first_person |= first_person;
    session.third_person |= !first_person;
    if (!ctx.app().platform().has_gpu() && !session.include_pose) return;
    const auto &kit=session.expedition.arsenal;
    if (session.armory) {
        const auto selected=static_cast<Weapon>(session.armory_weapon);
        constexpr Vec3 origin{531,1.2f,521};
        session.preview_yaw+=ctx.time().frame_dt*.74f;
        session.weapon_view.pose(world,selected,origin,session.preview_yaw,-.16f,true,
                                 (kit.cosmetics & (1u<<session.armory_weapon))!=0);
        session.view={origin+Vec3{.92f,.31f,1.36f},origin+Vec3{0,.07f,-.12f},44.f};
        return;
    }
    if (session.wardrobe) {
        session.weapon_view.pose(world,kit.selected,{},0,0,false,false);
        session.raven.preview(world,session.renderer,session.preview_yaw,ctx.time().frame_dt);
        const auto origin=Raven::preview_origin;
        const float aspect=static_cast<float>(GetScreenWidth())/static_cast<float>(std::max(1,GetScreenHeight()));
        session.view={origin+Vec3{.08f,1.31f,-3.28f},origin+Vec3{-.31f*aspect,.91f,0},42.f};
        return;
    }
    stream_city(world,session.city,player.body.feet,session.weather);
    const bool paused = ctx.app().paused();
    const float alpha = paused ? 1.f : ctx.time().alpha;
    const Vec3 feet = player.previous + (player.body.feet - player.previous) * alpha;
    const float height = body_height(player.body, session.movement);
    const float dt = paused ? 0.f : ctx.time().frame_dt;
    session.pose_time += static_cast<double>(dt);
    const auto near=near_solids(session,feet);
    auto camera=session.camera;
    const bool enclosed=locate_interior(feet).indoors || expansion_shelter(feet) || feet.y<-1.5f;
    if (enclosed) camera.boom=2.38f;
    else camera.boom=4.46f;
#ifdef __ANDROID__
    camera.rotation_rate=session.mobile.camera_rate();
    if (!enclosed && feet.y>=-.4f) camera.boom=session.mobile.camera_boom();
#endif
    session.boom_scale=std::lerp(session.boom_scale,session.traversal.state==Traversal::Slide ? .87f:1.f,
                                 1.f-std::exp(-12.f*std::clamp(dt,0.f,.1f)));
    camera.boom*=session.boom_scale*(session.aim ? .68f:1.f);
    session.camera_boom=session.camera_boom>0 ?
        std::min(camera.boom,std::lerp(session.camera_boom,camera.boom,1.f-std::exp(-9.f*std::clamp(dt,0.f,.10f)))):camera.boom;
    camera.boom=session.camera_boom;
    session.view=follow_camera(camera,feet,height-.10f,near,session.follow,dt);
    if (!first_person) session.view.vertical_fov=session.aim ? 56.f:enclosed ? 67.f:62.f;
    const bool drawn=kit.drawn && kit.owns(kit.selected) && !session.traversal.guided() &&
                     !session.circuit.active && player.operator_state.health>0;
    if (drawn && session.aim) session.view.vertical_fov=55.f;
    const auto aim_dir=normalized(session.view.target-session.view.eye);
    if (drawn && session.combat.kick>0) session.view.target.y+=session.combat.kick*2.6f;
    const bool body_visible=!first_person && session.follow.fraction>=.20f;
    float ground=feet.y-10.f;
    if (ctx.app().platform().has_gpu()) {
        for (const Bounds b:near)
            if (feet.x>=b.min.x && feet.x<=b.max.x && feet.z>=b.min.z && feet.z<=b.max.z &&
                b.max.y<=feet.y+.035f) ground=std::max(ground,b.max.y);
    }
    session.raven.pose(world,session.renderer,{feet,drawn && session.aim ? camera.yaw:player.facing,player.body,player.operator_state,dt,
        body_visible,ground,session.quality,session.traversal.state,drawn,session.aim});
    if (kit.unlocked) {
        const auto side=normalized(Vec3{-aim_dir.z,0,aim_dir.x});
        const auto near_grip=session.view.eye+aim_dir*.41f+side*(session.aim ? .11f:.27f)-Vec3{0,.28f,0};
        const auto grip=body_visible ? session.raven.grip().value_or(feet+Vec3{.31f,height*.61f,0}):near_grip;
        const float pitch=std::asin(std::clamp(aim_dir.y,-1.f,1.f))+session.combat.kick-(session.combat.reload>0 ? .32f:0.f);
        const float yaw=std::atan2(-aim_dir.x,-aim_dir.z);
        session.weapon_view.pose(world,kit.selected,grip,yaw,pitch,drawn,
                                 (kit.cosmetics & (1u<<weapon_index(kit.selected)))!=0,
                                 session.combat.reload>0 ? .52f+.24f*std::sin(static_cast<float>(session.pose_time)*9.f):
                                 session.reload_glow>0 ? 1.f:.87f);
    }
    if (session.city.annex_light)
        world.get<MeshInstance>(session.city.annex_light).material.emission=session.expedition.operation.stage>=BlackoutStage::Return ? .12f:.96f;
    session.security.pose(world,feet,session.pose_time);
    const bool blackout_powered=session.expedition.taken(blackout_power);
    if (session.blackout_illuminated!=blackout_powered) {
        session.blackout_illuminated=blackout_powered;
        for (const auto lamp:session.city.blackout_lamps)
            world.get<MeshInstance>(lamp).material.emission=blackout_powered ? .91f:.24f;
    }
    if (session.city.relay_installed) {
        const bool ready=session.expedition.taken(above_hack);
        auto &camera_mesh=world.get<MeshInstance>(session.city.relay_camera);
        camera_mesh.material.tint=ready ? Rgb{82,114,125}:Rgb{255,83,91};
        camera_mesh.material.emission=ready ? .13f:.95f;
        world.get<MeshInstance>(session.city.relay_light).material.emission=ready ? .94f:.21f;
    }
    if (session.city.machine_light)
        world.get<MeshInstance>(session.city.machine_light).material.emission=session.expedition.taken(machine_power) ? .96f:.12f;
    const auto pulse=static_cast<unsigned>(session.pose_time*24.0);
    if (ctx.app().platform().has_gpu() && session.light_phase!=pulse) {
        session.light_phase=pulse;
        for (std::size_t i=0;i<session.city.damaged_lights.size();++i) {
            auto &light=world.get<MeshInstance>(session.city.damaged_lights[i]);
            light.material.emission=(pulse+i*3)%31u<3u ? .12f:.94f;
        }
        for (std::size_t i=0;i<session.city.sparks.size();++i)
            world.get<MeshInstance>(session.city.sparks[i]).visible=(pulse+i*7)%97u<2u;
        for (std::size_t i=0;i<session.city.sparks.size();++i) {
            auto &spark=world.get<Transform3D>(session.city.sparks[i]);
            spark.rotation.z=.15f*static_cast<float>((pulse+i*7)%9u);
        }
    }
}

void render(lam::Ctx &ctx) {
    if (!ctx.app().platform().has_gpu()) return;
#if defined(__ANDROID__) && !defined(NDEBUG)
    const auto render_started=GetTime();
#endif
    auto &session = ctx.res<Session>();
    if (session.wardrobe || session.armory) {
        Atmosphere stage{.fog={12,22,36},.toward_light={-.61f,.64f,-.48f},.ambient=.64f,.fog_start=5,.fog_end=12};
        session.stats=session.renderer.draw(ctx.world(),session.view,stage,false);
        return;
    }
    const bool underground=session.view.eye.y < -.35f;
#ifdef __ANDROID__
    const float fog_distance=session.mobile.fog_distance();
#else
    const float fog_distance=session.quality==Quality::Low ? 64.f:session.quality==Quality::High ? 140.f:103.f;
#endif
    const auto p=ctx.world().get<Player>(session.player).body.feet;
    const auto place=locate_interior(p);
    const bool power=!place.indoors || session.city.interior_lights[static_cast<std::size_t>(place.building)].on;
    float ambient=place.indoors ? (power ? .76f:.47f):(underground ? .73f:.65f);
    Rgb fog=underground ? Rgb{22,28,37}:Rgb{44,56,80};
    float resolution_scale=1.f;
    Quality effects=session.quality;
#ifdef __ANDROID__
    ambient+=std::array{.06f,.19f,.29f}[static_cast<std::size_t>(session.mobile.brightness)];
    fog=underground ? Rgb{34,42,58}:Rgb{57,70,96};
    resolution_scale=session.mobile.render_scale();
    if (session.mobile.effects==0) effects=Quality::Low;
    if (session.mobile.effects==2) effects=Quality::High;
#endif
    const bool inside=place.indoors || expansion_shelter(p);
    const bool meridian=!inside && !underground && !session.city.practice && std::abs(p.x)<8.f && p.z>-15.f && p.z<25.f;
    const bool helix=place.indoors && place.building==1 && place.floor==0 && !session.city.practice;
    if (meridian) { ambient+=.105f; fog={49,63,80}; }
    if (helix && power) ambient+=.10f;
    const auto weather=weather_profile(session.weather);
    if (inside && !place.indoors) ambient+=.11f;
    const auto region=district_at(p);
    if (!inside && !underground) {
        if (region==2 || region==4) fog={75,65,83};
        if (region==5 || region==6) fog={53,72,91};
        if (session.weather==Weather::Fog) fog={83,94,110};
        if (session.weather==Weather::Storm && effects!=Quality::Low) {
            const auto phase=std::fmod(session.pose_time,19.2);
            if (phase>18.95) ambient+=static_cast<float>((19.2-phase)*.32);
        }
    }
    if (session.exposure<0) session.exposure=ambient;
    session.exposure=std::lerp(session.exposure,ambient,1.f-std::exp(-7.f*std::clamp(ctx.time().frame_dt,0.f,.10f)));
    const Vec3 light=inside || underground ? Vec3{-.21f,.91f,-.39f}:Vec3{-.57f,.74f,-.35f};
    Atmosphere air{.fog = fog,
                         .toward_light = light, .ambient = session.exposure,
                         .fog_start = underground ? 8.f:23.f,
                         .fog_end = underground ? 39.f:inside ? fog_distance:std::max(36.f,fog_distance*weather.range),
                         .night_sky = !underground && !inside, .low_detail = session.quality==Quality::Low,
                         .interior_id=place.indoors ? place.building:-1,.interior_floor=place.floor,
                         .pulse={session.vision.origin(),session.vision.wave(),.76f*session.vision.opacity()}};
    air.surface_detail=session.quality!=Quality::Low;
    if (effects!=Quality::Low && meridian) {
        air.accents={AccentLight{{-6,2.8f,7},{255,167,85},10.f,.25f},
                     AccentLight{{4.4f,4.6f,-13.6f},{255,183,105},13.f,.30f},
                     AccentLight{{5.7f,3.4f,4},{69,209,246},11.f,.21f}};
    }
    if (effects!=Quality::Low && helix && power) {
        air.accents={AccentLight{{32.5f,2.9f,42},{255,159,86},5.6f,.28f},
                     AccentLight{{35.5f,2.9f,45},{77,202,245},5.f,.30f}};
    }
    const bool distort=session.echo_distortion.begin(session.vision,effects,resolution_scale,meridian || helix);
    air.use_render_target=distort;
    session.stats = session.renderer.draw(ctx.world(), session.view, air, session.debug);
    if (session.vision.active()) draw_echo_world(session.vision,session.view,
                              std::span(session.echo_edges).first(session.echo_edge_count),effects);
    const bool sheltered=(p.x>-76 && p.x<-56 && p.z>7 && p.z<22 && p.y<3.7f) ||
                         (p.x>50 && p.x<66 && p.z>8 && p.z<24 && p.y<4.7f);
    if (session.suit.shield>0 && session.camera.mode==ViewMode::ThirdPerson && session.follow.fraction>.34f) {
        const auto &view=session.view;
        BeginMode3D({{view.eye.x,view.eye.y,view.eye.z},{view.target.x,view.target.y,view.target.z},
                     {0,1,0},view.vertical_fov,CAMERA_PERSPECTIVE});
        const float fade=std::min(1.f,session.suit.shield*4.f);
        rlCheckRenderBatchLimit(144);
        rlBegin(RL_LINES);
        rlColor4ub(69,230,255,static_cast<unsigned char>(105*fade));
        constexpr unsigned sectors=24;
        for (unsigned ring=0;ring<3;++ring) {
            for (unsigned i=0;i<sectors;++i) {
                for (unsigned vertex=i;vertex<=i+1;++vertex) {
                    const float angle=2.f*std::numbers::pi_v<float>*static_cast<float>(vertex)/sectors;
                    const float x=std::cos(angle)*.94f, y=std::sin(angle)*.94f;
                    rlVertex3f(p.x+(ring==1 ? 0.f:x),p.y+.87f+(ring==2 ? 0.f:y),p.z+(ring==0 ? 0.f:ring==1 ? x:y));
                }
            }
        }
        rlEnd();
        EndMode3D();
    }
    draw_attack_telegraphs(session.security,session.view);
    session.weapon_view.effects(session.combat,session.view,session.quality);
    if (distort) session.echo_distortion.end(session.vision);
    if (session.suit.shield>0 && session.camera.mode==ViewMode::FirstPerson)
        DrawRectangleLinesEx({2,2,static_cast<float>(GetScreenWidth()-4),static_cast<float>(GetScreenHeight()-4)},
                             2,Fade(Color{69,230,255,255},std::min(.65f,session.suit.shield)));
    if (!underground && !sheltered && !inside) draw_weather(session.pose_time,effects,session.weather);
#if defined(__ANDROID__) && !defined(NDEBUG)
    if (ctx.app().paused() || !session.mobile_lifecycle.playable) {
        session.mobile_sample_frames=0;
        session.render_ms_sum=0;
    } else {
        session.render_ms_sum+=(GetTime()-render_started)*1000;
        session.frame_samples[session.mobile_sample_frames++]=GetFrameTime()*1000.f;
        if (session.mobile_sample_frames==session.frame_samples.size()) {
            const float total=std::accumulate(session.frame_samples.begin(),session.frame_samples.end(),0.f);
            std::ranges::sort(session.frame_samples);
            TraceLog(LOG_INFO,"ECHO_PERF target=%d mean_fps=%.1f frame_p50/p95/max_ms=%.1f/%.1f/%.1f render_cpu_ms=%.1f meshes=%zu triangles=%zu scale=%.2f",
                     session.mobile.fps,180000.f/std::max(total,1.f),session.frame_samples[89],
                     session.frame_samples[170],session.frame_samples.back(),session.render_ms_sum/180,
                     session.stats.meshes,session.stats.triangles,resolution_scale);
            session.mobile_sample_frames=0;
            session.render_ms_sum=0;
        }
    }
#endif
}

void operation_overlay(const Session &session) {
    const bool circuit=session.circuit.active;
    const auto &progress=session.expedition.abilities;
    const auto &puzzle=session.circuit;
    constexpr Color cyan{83,226,248,255}, amber{254,185,102,255};
    constexpr std::array symbols{"RING","CROSS","TRI","GRID"};
#ifdef __ANDROID__
    const auto layout=mobile_layout(circuit ? TouchScreen::Circuit:TouchScreen::Abilities);
    const float scale=layout.scale;
    const float center_x=layout.safe.x+layout.safe.width*.5f, center_y=layout.safe.y+layout.safe.height*.5f;
#else
    const float scale=std::clamp(static_cast<float>(GetScreenHeight())/540.f,.66f,1.45f);
    const float center_x=static_cast<float>(GetScreenWidth())*.5f,center_y=static_cast<float>(GetScreenHeight())*.5f;
#endif
    const auto label=[&](const char *message,float x,float y,int size,Color color) {
        const int font=std::max(10,static_cast<int>(static_cast<float>(size)*scale));
        DrawText(message,static_cast<int>(x-static_cast<float>(MeasureText(message,font))*.5f),
                 static_cast<int>(y),font,color);
    };
    DrawRectangle(0,0,GetScreenWidth(),GetScreenHeight(),{5,12,22,223});
    label(circuit ? "RELAY CIRCUIT":"RAVEN SUIT SYSTEMS",center_x,center_y-132*scale,27,cyan);
    if (circuit) {
        label(puzzle.reveal>0 ? "Memorize the sequence":"Repeat the sequence in order",center_x,center_y-94*scale,17,RAYWHITE);
        for (unsigned i=0;i<puzzle.length;++i) {
            const float x=center_x+(static_cast<float>(i)-static_cast<float>(puzzle.length-1)*.5f)*67*scale;
            label(i<puzzle.cursor || puzzle.reveal>0 ? symbols[puzzle.pattern[i]]:"···",x,center_y-64*scale,16,
                  i<puzzle.cursor ? cyan:amber);
        }
        label(TextFormat("%.1f s  /  %u attempts",puzzle.remaining,puzzle.attempts),
              center_x,center_y+48*scale,16,RAYWHITE);
#ifndef __ANDROID__
        label("Esc to disconnect",center_x,center_y+78*scale,14,cyan);
#endif
    } else {
        label(TextFormat("%u upgrade credits / select to upgrade or equip",progress.credits),
              center_x,center_y-90*scale,16,RAYWHITE);
        if (session.notice_until>0) label(session.notification.data(),center_x,center_y-60*scale,15,cyan);
#ifndef __ANDROID__
        label("P or Esc to close",center_x,center_y+145*scale,14,cyan);
#endif
    }
    const auto draw_option=[&](unsigned i,Rectangle box,bool pressed) {
        DrawRectangleRec(box,pressed ? Color{30,83,96,255}:Color{15,29,47,245});
        DrawRectangleLinesEx(box,1.0f,cyan);
        const float x=box.x+box.width*.5f;
        if (circuit) {
#ifdef __ANDROID__
            label(symbols[i],x,box.y+box.height*.32f,16,cyan);
#else
            label(TextFormat("%u  %s",i+1,symbols[i]),x,box.y+box.height*.32f,16,cyan);
#endif
        } else {
            const auto &rule=ability_catalog[i];
            const unsigned level=progress.levels[i];
            const bool equipped=ability_index(progress.equipped)==i;
#ifdef __ANDROID__
            label(rule.name.data(),x,box.y+4*scale,15,equipped ? cyan:RAYWHITE);
#else
            label(TextFormat("%u  %s",i+1,rule.name.data()),x,box.y+4*scale,15,equipped ? cyan:RAYWHITE);
#endif
            const char *status=equipped ? "EQUIPPED":rule.active && level ? "AVAILABLE":
                               level ? "INSTALLED":"LOCKED";
            label(level<rule.maximum ? TextFormat("%s / LV %u / UPGRADE %u",status,level,rule.cost+level):
                                       TextFormat("%s / LV %u",status,level),x,box.y+24*scale,12,amber);
        }
    };
#ifdef __ANDROID__
    for (const auto &button:layout.controls()) {
        const auto &r=button.rect;
        const auto option=std::ranges::find(operation_buttons,button.action);
        if (option!=operation_buttons.end()) {
            draw_option(static_cast<unsigned>(option-operation_buttons.begin()),{r.x,r.y,r.width,r.height},session.touch_frame.down(button.action));
        } else {
            DrawRectangleLinesEx({r.x,r.y,r.width,r.height},1.0f,cyan);
            label("CLOSE",r.x+r.width*.5f,r.y+13*scale,16,cyan);
        }
    }
#else
    const unsigned cols=circuit ? 4u:2u;
    const float width=circuit ? 92.f:216.f;
    for (unsigned i=0;i<(circuit ? 4u:6u);++i) {
        draw_option(i,{center_x+(static_cast<float>(i%cols)-static_cast<float>(cols)*.5f)*(width+9)*scale,
            center_y+(-18.f+53.f*static_cast<float>(i/cols))*scale,width*scale,44*scale},false);
    }
#endif
}

void armory_overlay(const Session &session) {
    const auto &kit=session.expedition.arsenal;
    const auto weapon=static_cast<Weapon>(session.armory_weapon);
    const auto &stats=weapon_specs[session.armory_weapon];
    const bool owned=kit.owns(weapon);
    const float width=static_cast<float>(GetScreenWidth()),height=static_cast<float>(GetScreenHeight());
    const float scale=std::clamp(std::min(width/680.f,height/420.f),.56f,1.25f);
    constexpr Color cyan{89,233,247,255},dim{124,143,167,255},amber{248,171,86,255};
    const int left=static_cast<int>(30*scale),top=static_cast<int>(32*scale),small=std::max(11,static_cast<int>(14*scale));
    DrawText("WATCHLINE ARMORY",left,top,static_cast<int>(23*scale),cyan);
    DrawText(TextFormat("%u salvage",kit.salvage),left,top+static_cast<int>(28*scale),small,amber);
    DrawText(TextFormat("%s   /   %s",stats.name.data(),owned ? kit.drawn && kit.selected==weapon ? "EQUIPPED":"AVAILABLE":"LOCKED"),
             left,top+static_cast<int>(51*scale),small,RAYWHITE);
    const auto &slot=kit.slots[session.armory_weapon];
    const auto damage=stats.damage*(slot.has(Upgrade::Damage) ? 1.22f:1.f);
    DrawText(TextFormat("%.0f per bolt   /   %u bolts   /   %.0f range",damage,stats.pellets,stats.range),
             left,top+static_cast<int>(72*scale),small,dim);
    DrawText(TextFormat("%u capacity   /   %.2fs reload",owned ? kit.capacity(weapon):stats.capacity,
                         stats.reload*(slot.has(Upgrade::Reload) ? .74f:1.f)),
             left,top+static_cast<int>(93*scale),small,dim);
    if (weapon==Weapon::Emp) DrawText(TextFormat("%.1fs shutdown",stats.shutdown*(slot.has(Upgrade::Utility) ? 1.45f:1.f)),
                                      left,top+static_cast<int>(114*scale),small,dim);
    if (session.notice_until>0) DrawText(session.notification.data(),left,static_cast<int>(height)-small-9,small,cyan);
    constexpr std::array upgrade_names{"CAPACITY","RELOAD","DAMAGE","EMP TIME","FINISH"};
    const auto status=[&](unsigned n) {
        const bool installed=n==4 ? (kit.cosmetics & (1u<<session.armory_weapon))!=0:slot.has(static_cast<Upgrade>(n));
        return installed ? "OK":n==3 && weapon!=Weapon::Emp ? "EMP ONLY":n==2 ? "4":n==4 ? "2":"3";
    };
#ifdef __ANDROID__
    const auto layout=mobile_layout(TouchScreen::Armory);
    for (const auto &button:layout.controls()) {
        const auto box=button.rect;
        const char *label="CLOSE";
        if (button.action>=TouchAction::OptionOne && button.action<=TouchAction::OptionThree)
            label=weapon_specs[static_cast<unsigned>(button.action)-static_cast<unsigned>(TouchAction::OptionOne)].name.data();
        else if (button.action!=TouchAction::Pause) {
            const unsigned n=button.action==TouchAction::Reload ? 3u:button.action==TouchAction::CycleWeapon ? 4u:
                             static_cast<unsigned>(button.action)-static_cast<unsigned>(TouchAction::OptionFour);
            label=TextFormat("%s %s",upgrade_names[n],status(n));
        }
        DrawRectangleRec({box.x,box.y,box.width,box.height},{12,30,48,235});
        DrawRectangleLinesEx({box.x,box.y,box.width,box.height},1,cyan);
        DrawText(label,static_cast<int>(box.x+(box.width-static_cast<float>(MeasureText(label,small)))*.5f),
                 static_cast<int>(box.y+box.height*.34f),small,RAYWHITE);
    }
#else
    const int y=static_cast<int>(height)-static_cast<int>(95*scale);
    DrawText("1–3 PREVIEW    ENTER EQUIP    B / ESC CLOSE",left,y,small,cyan);
    for (unsigned i=0;i<upgrade_names.size();++i) {
        const int x=left+static_cast<int>(static_cast<float>(i)*122*scale);
        DrawText(TextFormat("%u  %s",i+5,upgrade_names[i]),x,y+static_cast<int>(25*scale),small,dim);
        DrawText(status(i),x,y+static_cast<int>(46*scale),small,amber);
    }
#endif
}

void combat_hud(const Session &session) {
    const auto &kit=session.expedition.arsenal;
    if (!kit.drawn || !kit.owns(kit.selected)) return;
    const auto index=weapon_index(kit.selected);
    const auto &slot=kit.slots[index];
    const int w=GetScreenWidth(),h=GetScreenHeight(),cx=w/2,cy=h/2;
    const Color tint=session.hit_marker>0 ? Color{255,196,102,255}:Color{104,232,248,255};
    const int gap=session.aim ? 4:7;
    DrawLine(cx-gap-6,cy,cx-gap,cy,tint);
    DrawLine(cx+gap,cy,cx+gap+6,cy,tint);
    DrawLine(cx,cy-gap-6,cx,cy-gap,tint);
    DrawLine(cx,cy+gap,cx,cy+gap+6,tint);
    const char *caption=session.combat.reload>0 ? TextFormat("RELOADING %.1fs",session.combat.reload):
        TextFormat("%s    %u / %u",weapon_specs[index].name.data(),slot.rounds,slot.reserve);
    const int font=std::max(13,h/38),y=h-40-font;
#ifdef __ANDROID__
    const int x=cx-MeasureText(caption,font)/2;
#else
    const auto lane=desktop_center_lane(GetScreenWidth());
    const int x=lane.left+(lane.width-MeasureText(caption,font))/2;
#endif
    DrawRectangle(x-9,y-4,MeasureText(caption,font)+18,font+9,{8,18,30,223});
    DrawText(caption,x,y,font,session.reload_glow>0 ? Color{255,235,171,255}:tint);
}

void overlay(lam::Ctx &ctx) {
    if (!ctx.app().platform().has_gpu()) return;
    auto &session = ctx.res<Session>();
    const auto &player = ctx.world().get<Player>(session.player);
    if (session.armory) { armory_overlay(session); return; }
    if (session.circuit.active || session.ability_menu) {
        operation_overlay(session);
        return;
    }
    if (session.wardrobe) {
#ifdef __ANDROID__
        draw_wardrobe_touch(mobile_layout(TouchScreen::Wardrobe),session.touch_frame,session.character_style,session.mobile);
#else
        draw_wardrobe(session.character_style);
#endif
        return;
    }
#ifndef __ANDROID__
    if (session.journal) { draw_journal(session.city,session.expedition,session.exploration); return; }
    draw_interface(player.operator_state, player.body, session.camera.mode, session.stats,
                   static_cast<unsigned long long>(ctx.time().tick), session.debug, ctx.app().paused(),
                   session.quality,session.audio_settings,session.audio_bus,session.sensitivity,session.selected);
    draw_exploration(session.city,session.exploration,session.expedition,player.body.feet,session.camera.yaw,
                     session.expanded_map,ctx.app().paused());
#endif
    const auto visible=near_solids(session,player.body.feet,2.8f);
    const auto choice=select_action(session.city.actions,session.expedition,player.body.feet,session.camera.yaw,visible);
    const Action *action=choice ? &session.city.actions[*choice]:nullptr;
    const bool show_ops=!ctx.app().paused() && !session.expanded_map && !session.inventory && !session.journal;
    const Action *hint=nullptr;
    if (show_ops && !action && !session.city.practice) {
        static constexpr Action vault_hint{Use::Ladder,{},"Vault obstacle"};
        static constexpr Action ledge_hint{Use::Ladder,{},"Grab ledge"};
        static constexpr Action hang_hint{Use::Ladder,{},"Climb ledge / crouch to drop"};
        auto probe=Parkour{};
        auto body=player.body;
        if (session.traversal.state==Traversal::Hang) hint=&hang_hint;
        else if (session.traversal.state==Traversal::Ground && probe.start_obstacle(body,session.movement,session.camera.yaw,visible))
            hint=probe.state==Traversal::Vault ? &vault_hint:&ledge_hint;
    }
    if (hint) action=hint;
    std::string ability_status;
    if (show_ops) {
        const auto index=ability_index(session.expedition.abilities.equipped);
        ability_status=session.suit.shield>0 ? TextFormat("SHIELD %.1fs",session.suit.shield):
            session.suit.cooldown[index]>0 ? TextFormat("%s %.1fs",ability_catalog[index].name.data(),session.suit.cooldown[index]):
            TextFormat("%s / %.0f ENERGY",ability_catalog[index].name.data(),ability_catalog[index].energy);
        if (session.surveillance>.13f) ability_status="SURVEILLANCE / FIND COVER";
    }
#ifdef __ANDROID__
    const auto screen=mobile_screen(ctx.app(),session);
    const auto layout=mobile_layout(screen,session.expedition.arsenal.unlocked!=0);
    const unsigned hostiles=screen==TouchScreen::Play ? draw_echo_markers(session.vision,session.security,session.expedition,
        session.view,static_cast<int>(layout.safe.y+123*layout.scale),
        static_cast<int>(layout.safe.y+layout.safe.height-45*layout.scale)):0;
    draw_mobile(layout,screen,session.touch_frame,session.mobile,session.city,session.exploration,
                session.expedition,player.operator_state,session.vision,session.security.threat(),player.body.feet,
                session.camera.yaw,ability_status,session.echo_notice_time>0 ? session.echo_notice:
                session.notice_until>0 ? session.notification:std::string_view{},action,hostiles,session.camera.mode==ViewMode::FirstPerson,session.tutorial);
#ifndef NDEBUG
    if (session.debug && screen==TouchScreen::Play) {
        std::string ids;
        for (std::size_t i=0;i<session.pointer_count;++i) {
            if (i) ids+=' ';
            ids+=std::to_string(session.pointer_ids[i]);
        }
        const auto safe=layout.safe;
        const int x=static_cast<int>(safe.x+15*layout.scale),y=static_cast<int>(safe.y+147*layout.scale);
        const int size=std::max(10,static_cast<int>(13*layout.scale));
        DrawRectangle(x-4,y-4,41*size,5*size+12,{8,15,25,235});
        DrawText(TextFormat("%d FPS / %.1f ms | %.2f %.2f %.2f",GetFPS(),1000.f*GetFrameTime(),
                           player.body.feet.x,player.body.feet.y,player.body.feet.z),x,y,size,RAYWHITE);
        DrawText(TextFormat("Yaw %.2f pitch %.2f | stick %.2f %.2f",session.camera.yaw,session.camera.pitch,
                           session.touch_frame.right,session.touch_frame.forward),x,y+size+2,size,RAYWHITE);
        DrawText(TextFormat("Touch [%s] edges %llx | enemies %zu",ids.c_str(),
                 static_cast<unsigned long long>(session.touch_frame.pressed),session.security.active()),x,y+2*(size+2),size,RAYWHITE);
        DrawText(TextFormat("Missions %u / %u / %u | %s | audio %s",
                 static_cast<unsigned>(session.expedition.mission),static_cast<unsigned>(session.expedition.nexus),
                 static_cast<unsigned>(session.expedition.signal),quality_name(session.quality).data(),
                 !session.audio.ready() ? "unavailable":session.mobile_lifecycle.audio ? "active":"suspended"),
                 x,y+3*(size+2),size,RAYWHITE);
        DrawText(TextFormat("APK %s | %.10s | threat %u",ECHOCITY_ANDROID_VERSION,ECHOCITY_BUILD_REVISION,
                 static_cast<unsigned>(session.security.threat())),x,y+4*(size+2),size,RAYWHITE);
    }
#endif
#else
    const std::string_view notice=session.echo_notice_time>0 ? session.echo_notice:
                                  session.notice_until>0 ? session.notification:std::string_view{};
    if (!session.expanded_map) draw_mission(session.city,session.expedition,session.exploration,player.body.feet,action,
                                          notice,session.inventory,ctx.app().paused());
    if (!ctx.app().paused()) {
        draw_security(session.security.threat(),session.hit_flash,session.debug,session.security.active());
        if (!session.expanded_map && !session.inventory)
            draw_echo_hud(session.vision,session.security,session.expedition,session.view,player.operator_state,session.echo_tuning.energy,
                          ability_status);
    }
#endif
    if (show_ops) combat_hud(session);
}

class CityGame final : public lam::Plugin {
public:
    std::string_view name() const override { return "echo.city"; }

    void build(lam::App &app) override {
        app.insert_resource<Session>();
        app.register_component<Transform3D>().register_component<MeshInstance>().register_component<Player>();
        app.add_startup(setup, "echo.setup");
        app.add_system({.stage = lam::Stage::FrameBegin, .fn = game_input, .name = "echo.game_input",
                        .scope = lam::SystemScope::Once});
        app.add_system(lam::Stage::Physics, physics, "echo.character");
        app.add_system(lam::Stage::Update, update_view, "echo.camera");
        app.add_system(lam::Stage::Render, render, "echo.render");
        app.add_system(lam::Stage::RenderUI, overlay, "echo.overlay");
    }

    void shutdown(lam::App &app) override {
        auto &session = app.res<Session>();
        if (session.capturing && app.platform().has_gpu()) EnableCursor();
        save_progress(session);
        save_character_settings(session);
#ifdef __ANDROID__
        save_mobile_settings(session);
        if (session.saves) {
            session.saves->flush();
            const auto error=session.saves->take_error();
            if (!error.empty()) LAM_LOG_WARN("Android save at shutdown: {}",error);
        }
#endif
        session.audio.stop();
        session.raven.release(app.main_world(),session.renderer);
        if (app.platform().has_gpu()) session.echo_distortion.release();
        session.renderer.release_textures();
    }
};

int smoke_result(lam::App &app) {
    const auto &session = app.res<Session>();
    const auto &player = app.main_world().get<Player>(session.player);
    const bool present = session.city.buildings >= 15 && session.city.vehicles >= 4;
    const bool motion = session.stopped_at_barrier && session.jumped && session.crouched &&
                        player.body.grounded && session.spent_energy;
    const bool cameras = session.first_person && session.third_person;
    std::printf("EchoCity smoke: ticks=%llu buildings=%zu vehicles=%zu scene_meshes=%zu blocked=%d jumped=%d "
                "crouched=%d grounded=%d cameras=%d energy_used=%d drawn=%zu triangles=%zu culled=%zu\n",
                static_cast<unsigned long long>(app.tick()), session.city.buildings, session.city.vehicles,
                session.city.meshes, session.stopped_at_barrier, session.jumped, session.crouched,
                player.body.grounded, cameras, session.spent_energy, session.stats.meshes,
                session.stats.triangles, session.stats.culled);
    const bool rendered = !app.platform().has_gpu() || session.stats.meshes > 15;
    const bool rig_ready=!session.include_pose || session.rig_loaded;
    const float area=session.city.expanded ? (city_limits.max.x-city_limits.min.x)*(city_limits.max.z-city_limits.min.z):surface_area;
    std::printf("World: %.0f square metres, %zu colliders, %u original discoveries\n",
                area,session.city.solids.size(),session.exploration.count());
    std::printf("Interiors: %zu rooms, %zu floors, %zu stair flights, %zu elevators, %zu interactions\n",
                session.city.interior_rooms,session.city.interior_floors,session.city.interior_stairs,
                session.city.lifts.size(),session.city.actions.size());
    std::printf("Security: %zu robots, %zu active, threat=%u\n",SecurityCrew::population,session.security.active(),
                static_cast<unsigned>(session.security.threat()));
    return present && motion && cameras && rendered && rig_ready && session.exploration.known(0) && app.tick() >= 180 ? 0 : 2;
}

} // namespace
} // namespace echo

static int run_game(int argc, char **argv) {
#ifdef __ANDROID__
    echo::android::install_logging();
#endif
    const bool audio = std::none_of(argv + 1, argv + argc,
                                    [](const char *arg) { return std::string_view(arg) == "--mute"; });
    lam::App app({.title = "ECHO CITY: The Silent Apocalypse", .audio = audio,
                  .wait_for_startup_assets = false, .settings_file = ""}, argc, argv);
    app.add_plugin<lam::PlatformPlugin>(lam::PlatformConfig{.f11_fullscreen = false, .dev_hotkeys = false});
    app.add_plugin<echo::CityGame>();
    const int result = app.run();
    if (result || app.options().print_schedule) return result;
    if (app.options().has("--helix-smoke")) {
        const auto &session=app.res<echo::Session>();
        std::printf("Helix smoke: passages=%d/4 checkpoint_recovery=%d\n",
                    std::min(4,session.helix_smoke_stage),session.helix_smoke_recovered);
        return session.helix_smoke_recovered ? 0:6;
    }
    if (app.options().has("--combat-smoke")) {
        const auto &session=app.res<echo::Session>();
        std::printf("Combat smoke: shots=%u robot_hits=%u reloads=%u\n",
                    session.shots_fired,session.robot_hits,session.reloads_finished);
        return session.shots_fired>=6 && session.robot_hits>=1 && session.reloads_finished>=1 ? 0:2;
    }
    if (app.options().has("--echo-smoke")) {
        const auto &session=app.res<echo::Session>();
        const bool revealed=session.expedition.signal==echo::SignalStage::FindCard;
        std::printf("Echo Vision smoke: route_revealed=%d spent_energy=%d cooldown=%.2f\n",
                    revealed,session.echo_spent_energy,session.vision.cooldown());
        return revealed && session.echo_spent_energy && session.vision.cooldown()>0 ? 0:2;
    }
    if (!app.options().has("--smoke")) return result;
    return echo::smoke_result(app);
}


int main(int argc,char **argv) {
#ifdef __ANDROID__
    return run_game(argc,argv);
#else
    int game=run_game(argc,argv);
    while (game==77 || game==78) {
        std::vector<std::string> args{argv[0]};
        for (int i=1;i<argc;++i) {
            const std::string_view setting=argv[i];
            if (setting=="--mute" || setting=="--low" || setting=="--high") args.emplace_back(setting);
        }
        if (game==77) args.emplace_back("--combat-training");
        std::vector<char *> next;
        for (auto &arg:args) next.push_back(arg.data());
        next.push_back(nullptr);
        game=run_game(static_cast<int>(args.size()),next.data());
    }
    return game;
#endif
}
