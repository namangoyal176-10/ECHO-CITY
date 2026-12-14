#include "soundscape.h"

#include <algorithm>
#include <cmath>
#include <numbers>
#include <vector>

namespace echo {
namespace {

constexpr unsigned sample_rate = 22050;
constexpr float tau = 2.0f * std::numbers::pi_v<float>;

float noise(std::uint32_t &state) {
    state = state * 1664525u + 1013904223u;
    return static_cast<float>(state >> 16) / 32767.5f - 1.0f;
}

Sound pulse(float seconds, float frequency, float grit, std::uint32_t seed) {
    std::vector<float> pcm(static_cast<std::size_t>(seconds * sample_rate));
    float filter = 0;
    for (std::size_t i = 0; i < pcm.size(); ++i) {
        const float t = static_cast<float>(i) / sample_rate;
        const float f = t / seconds;
        filter += .22f * (noise(seed) - filter);
        const float envelope = std::sin(std::numbers::pi_v<float> * f) * std::exp(-5.f*f);
        pcm[i] = envelope * (.62f * std::sin(tau * frequency * t * (1.f - .41f*f)) + grit * filter);
    }
    const Wave wave{static_cast<unsigned>(pcm.size()), sample_rate, 32, 1, pcm.data()};
    return LoadSoundFromWave(wave);
}

} // namespace

void Soundscape::start() {
    if (!IsAudioDeviceReady()) return;
    sounds_ = {pulse(.14f, 110, .88f, 91), pulse(.15f, 96, .67f, 171),
               pulse(.20f, 176, .56f, 505), pulse(.24f, 76, .92f, 102)};
    SetAudioStreamBufferSizeDefault(chunk_size);
    wind_ = LoadAudioStream(sample_rate, 32, 1);
    if (IsAudioStreamValid(wind_)) {
        SetAudioStreamVolume(wind_, .44f);
        PlayAudioStream(wind_);
        update(false, false);
    }
}

void Soundscape::update(bool muted, bool paused) {
    if (!IsAudioStreamValid(wind_)) return;
    SetAudioStreamVolume(wind_, muted ? 0.f : paused ? .19f : .44f);
    for (int buffer = 0; buffer < 2 && IsAudioStreamProcessed(wind_); ++buffer) {
        for (float &sample : samples_) {
            filter_ += .045f * (noise(rng_) - filter_);
            const float gust = .38f + .23f * std::sin(tau * .07f * time_) + .13f * std::sin(tau * .16f * time_);
            const float drone = .027f * std::sin(tau * 48.f * time_) + .013f * std::sin(tau * 73.f * time_);
            sample = filter_ * gust + drone;
            time_ += 1.f / sample_rate;
            if (time_ >= 100.f) time_ -= 100.f; // Each oscillator makes an integer number of cycles.
        }
        UpdateAudioStream(wind_, samples_.data(), chunk_size);
    }
}

void Soundscape::play(MovementEvents events, bool muted, bool sprinting) {
    if (muted) return;
    const auto trigger = [&](std::size_t index, float volume) {
        if (!IsSoundValid(sounds_[index])) return;
        SetSoundVolume(sounds_[index], volume);
        PlaySound(sounds_[index]);
    };
    if (events.footstep) trigger(step_++ % 2u, sprinting ? .36f : .23f);
    if (events.jumped) trigger(2, .36f);
    if (events.landed) trigger(3, .28f + .022f * std::min(10.f, events.impact));
}

void Soundscape::stop() {
    if (IsAudioStreamValid(wind_)) UnloadAudioStream(wind_);
    wind_ = {};
    for (Sound &sound : sounds_) {
        if (IsSoundValid(sound)) UnloadSound(sound);
        sound = {};
    }
}

} // namespace echo
