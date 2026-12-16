#pragma once

#include "audio_model.h"
#include <optional>
#include <string>


namespace echo {

enum class TouchAction : std::uint8_t {
    Jump, Sprint, Crouch, Interact, Echo, View, Inventory, Map, Pause,
    Resume, Quit, Quality, FrameRate, Distance, Master, Music, Effects, Mute, Health, Energy, Rain, Help, Settings, Brightness, Sensitivity, Opacity, Scale, EffectsQuality, Restart, Diagnostics, CameraOptions, Vertical, Invert, Smooth, Boom, DeadZone, AudioTest, Tutorial, Journal, TrackAster, TrackInfiltration, TrackSignal, TrackBlackout, Wardrobe, ArmorStyle, VisorStyle, HelmetStyle, TurnLeft, TurnRight, TrackAbove, Ability, OptionOne, OptionTwo, OptionThree, OptionFour, OptionFive, OptionSix, TrackMachine, TrackOperation, Fire, Aim, Reload, CycleWeapon, Armory
};

constexpr std::uint64_t action_bit(TouchAction action) {
    return std::uint64_t{1} << static_cast<unsigned>(action);
}

struct TouchPoint { int id; float x,y; };
struct ScreenRect {
    float x=0,y=0,width=0,height=0;
    bool contains(float px,float py) const;
};

struct TouchButton {
    TouchAction action;
    ScreenRect rect;
};

enum class TouchScreen { Play, Pause, Inventory, Map, Settings, Help, Camera, Journal, Wardrobe, Abilities, Circuit, Armory };
inline constexpr std::array journal_buttons{TouchAction::TrackAster,TouchAction::TrackInfiltration,
                                            TouchAction::TrackSignal,TouchAction::TrackBlackout,TouchAction::TrackAbove,TouchAction::TrackMachine,TouchAction::TrackOperation};
inline constexpr std::array operation_buttons{TouchAction::OptionOne,TouchAction::OptionTwo,TouchAction::OptionThree,
    TouchAction::OptionFour,TouchAction::OptionFive,TouchAction::OptionSix};
static_assert(static_cast<unsigned>(TouchAction::Armory)<64);

struct TouchLayout {
    ScreenRect safe, joystick, camera;
    std::array<TouchButton,17> buttons{};
    unsigned count=0;
    float scale=1;
    std::span<const TouchButton> controls() const { return std::span(buttons).first(count); }
};
TouchLayout touch_layout(ScreenRect safe,TouchScreen screen,bool combat=false);

struct TouchFrame {
    float right=0,forward=0,look_x=0,look_y=0;
    std::uint64_t pressed=0,held=0;
    bool cancelled=false;
    bool hit(TouchAction action) const { return (pressed&action_bit(action))!=0; }
    bool down(TouchAction action) const { return (held&action_bit(action))!=0; }
};

struct TouchPacket {
    std::array<TouchPoint,10> points{};
    std::size_t count=0;
    bool cancelled=false;
    std::span<const TouchPoint> active() const { return std::span(points).first(count); }
};

class TouchMapper {
public:
    TouchFrame input(std::span<const TouchPoint> points,const TouchLayout &layout);
    TouchFrame input_packets(std::span<const TouchPacket> packets,const TouchLayout &layout);
    void reset();
    void transition();
    void set_dead_zone(float fraction);
private:
    struct Contact {
        int id=-1;
        int role=-1; // -3 camera, -2 joystick, -1 ignored, otherwise TouchAction
        float x=0,y=0;
    };
    std::array<Contact,10> tracked_{};
    bool wait_release_=false;
    float dead_zone_=.12f;
};

struct MobileSettings {
    Quality quality=Quality::Low;
    int fps=30;
    int distance=0; // Auto, Near, Far
    AudioSettings audio;
    Weather weather=Weather::Clear;
    int brightness=1,sensitivity=1,opacity=1,scale=0,effects=1;
    int vertical=1,smoothing=1,boom=1,dead_zone=1;
    bool invert=false;
    float pitch_scale() const;
    float camera_rate() const;
    float camera_boom() const;
    float stick_dead_zone() const;
    float fog_distance() const;
    float camera_scale() const;
    float render_scale() const;
    float button_opacity() const;
};

std::string serialize_mobile_settings(const MobileSettings &settings);
std::optional<MobileSettings> parse_mobile_settings(std::string_view text);

enum class TutorialStep : std::uint8_t {
    Move, Look, Together, Jump, Sprint, Crouch, Door, Pickup, Echo, Stealth, Objective, Complete
};
struct MobileTutorial {
    bool active=false;
    TutorialStep next=TutorialStep::Move;
    void start() { active=true; next=TutorialStep::Move; }
    void skip() { active=false; }
    void observe(TutorialStep event);
    std::string_view prompt() const;
};

struct MobileLifecycle {
    bool playable=false;
    bool audio=false;
    bool update(bool foreground,bool focused,bool surface,bool audio_focus);
};

} // namespace echo
