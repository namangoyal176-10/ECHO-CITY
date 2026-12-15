#pragma once

#include "audio_model.h"
#include "gameplay.h"

#include <array>
#include <cstdint>
#include <vector>

#include <raylib.h>

namespace echo {

class Soundscape {
public:
    void start();
    void set_listener(Vec3 feet,float yaw,bool indoors);
    void update(const AudioSettings &settings,bool paused,Weather weather,float dt,float health,float danger=0);
    void emit(SoundEvent event);
    void movement(MovementEvents events,Surface surface,bool sprinting,Vec3 feet);
    void suspend(bool suspended);
    void stop();
    bool ready() const;

private:
    static constexpr int chunk_size=2048;
    struct Voice {
        SoundEvent event{SoundCue::Menu};
        std::size_t cursor=0;
        Stereo current{};
        bool active=false;
    };
    AudioStream stream_{};
    bool suspended_=false;
    std::array<std::vector<float>,static_cast<std::size_t>(SoundCue::Count)> effects_;
    std::array<std::vector<float>,4> ambience_;
    std::vector<float> music_, suspense_;
    float tension_=0;
    std::vector<float> rain_;
    std::vector<float> ventilation_;
    bool indoors_=false;
    std::array<Voice,14> voices_{};
    std::vector<float> pcm_;
    int refill_frames_=0;
    std::size_t frame_=0;
    std::size_t replacement_=0;
    Vec3 listener_{};
    float yaw_=0;
    ZoneBlend zone_{};
    float master_=0,music_gain_=0,effects_gain_=0,rain_gain_=0,low_beat_=0,environment_clock_=4;
    unsigned cycle_=0;
};

} // namespace echo
