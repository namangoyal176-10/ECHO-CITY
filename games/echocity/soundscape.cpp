#include "soundscape.h"

#include <algorithm>
#include <cmath>
#include <numbers>

extern "C" unsigned int EchoAudioSubBufferFrames(AudioStream stream);

namespace echo {
namespace {
constexpr unsigned rate=22050;
constexpr float tau=2.f*std::numbers::pi_v<float>;

float noise(std::uint32_t &seed) {
    seed=seed*1664525u+1013904223u;
    return static_cast<float>(seed>>16)/32767.5f-1.f;
}
float sine(float hz,float time) {return std::sin(tau*hz*time);}

struct Recipe {float seconds,hz,noise,fall,ring;};
constexpr std::array recipes{
    Recipe{.15f,117,.90f,.55f,0}, Recipe{.19f,95,.96f,.50f,0},
    Recipe{.18f,188,.45f,.63f,.52f}, Recipe{.22f,153,.66f,.61f,.47f},
    Recipe{.20f,179,.59f,.44f,0}, Recipe{.24f,76,1.f,.53f,0},
    Recipe{.50f,690,.12f,.38f,.67f}, Recipe{1.8f,39,1.8f,.77f,.17f},
    Recipe{.78f,114,.30f,.04f,.41f}, Recipe{.69f,322,.20f,-.53f,.46f},
    Recipe{.62f,540,1.1f,.21f,.13f}, Recipe{.66f,71,.56f,.32f,.38f},
    Recipe{.29f,49,.17f,.33f,0}, Recipe{.13f,584,.06f,-.23f,.32f},
    Recipe{.43f,88,.76f,.61f,.28f}, Recipe{2.18f,74,.28f,-.38f,.37f},
    Recipe{.36f,401,.08f,-.39f,.66f}, Recipe{.29f,610,.16f,-.45f,.73f},
    Recipe{.33f,179,.22f,.21f,.41f}, Recipe{.44f,488,.04f,-.62f,.55f},
    Recipe{.20f,891,.12f,-.22f,.69f}, Recipe{.16f,207,.56f,.29f,.17f},
    Recipe{.24f,123,.62f,.52f,.21f}, Recipe{.29f,99,.72f,.46f,.27f},
    Recipe{.17f,107,.53f,.43f,.39f}, Recipe{.58f,158,.29f,-.11f,.33f},
    Recipe{.25f,64,.90f,.46f,.35f}, Recipe{.34f,610,.24f,-.76f,.54f},
    Recipe{.43f,339,.22f,-.19f,.40f}, Recipe{.54f,493,.55f,-.61f,.63f},
    Recipe{.66f,402,.47f,.32f,.60f}, Recipe{.43f,216,.29f,-.39f,.61f},
    Recipe{.64f,92,.35f,-.77f,.50f}, Recipe{.34f,71,.99f,.58f,.49f},
    Recipe{.26f,132,.61f,.65f,.10f}, Recipe{.48f,429,.08f,-.41f,.68f},
    Recipe{.19f,402,.04f,-.65f,.34f}, Recipe{.86f,224,.21f,.54f,.31f},
    Recipe{.28f,593,.23f,.18f,.78f}, Recipe{.32f,831,.03f,-.31f,.46f},
    Recipe{.72f,312,.12f,-.27f,.67f}, Recipe{.26f,134,.16f,.17f,.07f},
    Recipe{.35f,705,.04f,-.27f,.25f}, Recipe{.32f,386,.15f,.49f,.25f},
    Recipe{.24f,182,.52f,.16f,.58f}, Recipe{.30f,121,.61f,.22f,.25f},
    Recipe{.48f,83,1.4f,.43f,.02f}, Recipe{.32f,193,.64f,.54f,.19f},
    Recipe{.31f,501,.07f,-.43f,.61f}, Recipe{.67f,493,.13f,-.49f,.78f},
    Recipe{.52f,178,.28f,.41f,.31f}, Recipe{.58f,294,.34f,-.74f,.72f},
    Recipe{.51f,390,.32f,.57f,.49f}, Recipe{.29f,249,.78f,.72f,.36f},
    Recipe{.66f,465,.07f,-.46f,.83f}, Recipe{1.02f,324,.08f,-.51f,.84f},
    Recipe{.58f,185,.42f,.71f,.39f}, Recipe{.69f,236,.18f,-.55f,.55f},
    Recipe{.94f,219,.48f,-.79f,.83f}, Recipe{.40f,97,.92f,.62f,.77f},
    Recipe{.13f,218,.66f,.61f,.45f},
    Recipe{.19f,310,.39f,.59f,.27f}, Recipe{.34f,121,.89f,.70f,.62f},
    Recipe{.54f,242,.63f,.63f,.82f}, Recipe{.38f,187,.38f,-.37f,.50f},
    Recipe{.25f,622,.10f,-.32f,.41f}, Recipe{.20f,341,.37f,.28f,.31f},
    Recipe{.13f,104,.27f,.36f,.09f}, Recipe{.15f,152,.47f,.48f,.25f},
    Recipe{.21f,128,.67f,.44f,.29f}, Recipe{.61f,121,.45f,.73f,.44f},
};

static_assert(recipes.size()==static_cast<std::size_t>(SoundCue::Count));

std::vector<float> effect(Recipe r,std::uint32_t seed,bool tunnel_echo) {
    std::vector<float> clip(static_cast<std::size_t>(r.seconds*rate));
    float filtered=0;
    for (std::size_t i=0;i<clip.size();++i) {
        const float t=static_cast<float>(i)/rate, f=t/r.seconds;
        const float grit=noise(seed);
        filtered+=.17f*(grit-filtered);
        const float envelope=std::min(1.f,f*24.f)*std::exp(-4.f*f)*(1.f-f);
        const float bell=std::sin(tau*r.hz*t*(1.f-r.fall*f));
        const float overtone=sine(r.hz*2.68f,t)*std::exp(-2.4f*f);
        clip[i]=envelope*(.57f*bell+r.noise*(.76f*filtered+.11f*grit)+r.ring*overtone);
    }
    if (tunnel_echo) {
        constexpr std::size_t first=1984,second=3859;
        const auto dry=clip;
        clip.resize(dry.size()+second);
        for (std::size_t i=0;i<dry.size();++i) {
            clip[i+first]+=.41f*dry[i];
            clip[i+second]+=.20f*dry[i];
        }
    }
    return clip;
}

std::vector<float> bed(unsigned type) {
    constexpr float seconds=6;
    std::vector<float> clip(static_cast<std::size_t>(seconds*rate));
    std::uint32_t seed=1847u+type*311u;
    float filtered=0;
    for (std::size_t i=0;i<clip.size();++i) {
        const float t=static_cast<float>(i)/rate;
        const float wash=noise(seed);
        filtered+=(type==1 ? .030f:.075f)*(wash-filtered);
        const float seam=std::min({1.f,t*8.f,(seconds-t)*8.f});
        const float swell=.65f+.28f*sine(1.f/3.f,t);
        float color=0;
        switch(type) {
            case 0: color=.23f*filtered*swell+.018f*sine(48,t)+.010f*sine(96,t)+
                          .009f*(.57f+.43f*sine(.5f,t))*sine(145.f,t); break;
            case 1: color=.19f*filtered+.035f*sine(58,t)+.013f*sine(174,t)*swell; break;
            case 2: color=.22f*filtered+.043f*sine(63,t)+.021f*sine(126,t)+.014f*sine(231,t)*swell; break;
            case 3: color=.46f*filtered*swell+.014f*sine(46,t); break;
            case 4: color=.29f*wash+.22f*filtered; break;
            default: color=.26f*filtered+.031f*sine(59.f,t)+.012f*sine(118.f,t)*swell+
                           .006f*sine(123.f,t)*swell; break;
        }
        clip[i]=color*seam;
    }
    return clip;
}

std::vector<float> score(bool danger) {
    constexpr std::array<std::array<float,3>,4> chords{{
        {{55.f,130.81f,164.81f}},{{43.65f,130.81f,174.61f}},
        {{65.41f,130.81f,207.65f}},{{49.f,123.47f,146.83f}}}};
    constexpr unsigned seconds=16;
    std::vector<float> clip(seconds*rate);
    for (std::size_t i=0;i<clip.size();++i) {
        const float t=static_cast<float>(i)/rate;
        const float measure=std::fmod(t,4.f);
        const auto &chord=chords[static_cast<std::size_t>(t/4.f)];
        const float fade=std::min({1.f,measure/.40f,(4.f-measure)/.60f});
        const float pulse=.78f+.22f*sine(.5f,t);
        const float time_in_beat=std::fmod(t,danger ? .38f:.75f);
        const float envelope=std::min(1.f,time_in_beat*90.f)*std::exp(-(danger ? 11.f:7.f)*time_in_beat);
        const float arp=chord[(i/(rate*3u/4u))%chord.size()]*(danger ? 2.f:3.f);
        const float pluck=envelope*(.011f*sine(arp,t)+.004f*sine(2.003f*arp,t));
        clip[i]=danger ? fade*(.066f*sine(chord[0],t)*(.52f+.48f*sine(3.f,t))+
                               .013f*sine(chord[0]*1.416f,t)+.024f*sine(2.01f*chord[0],t)*pulse):
                         fade*(.045f*sine(chord[0],t)*pulse+.024f*sine(chord[1],t)
                              +.019f*sine(chord[2],t)+.006f*sine(2.f*chord[1],t));
        const float bridge=std::sin(std::numbers::pi_v<float>*t/seconds);
        clip[i]+=fade*pluck+bridge*.008f*sine(danger ? 83.33f:110.f,t)*pulse;
    }
    return clip;
}

} // namespace

void Soundscape::start() {
    if (!IsAudioDeviceReady()) return;
    for (std::size_t i=0;i<effects_.size();++i) {
        const auto cue=static_cast<SoundCue>(i);
        auto recipe=recipes[i];
        const bool reflection=cue==SoundCue::Drip || cue==SoundCue::IndoorWalk ||
                              cue==SoundCue::IndoorRun || cue==SoundCue::LiftArrive;
        if (cue==SoundCue::PulseFire) { recipe.hz=338; recipe.noise=.27f; recipe.ring=.31f; }
        if (cue==SoundCue::PlasmaFire) { recipe.hz=108; recipe.noise=.69f; recipe.ring=.56f; }
        if (cue==SoundCue::EmpFire) { recipe.hz=211; recipe.noise=.36f; recipe.ring=.70f; }
        effects_[i]=effect(recipe,123u+static_cast<unsigned>(i)*41u,reflection);
    }
    for (unsigned i=0;i<ambience_.size();++i) ambience_[i]=bed(i);
    rain_=bed(4);
    ventilation_=bed(5);
    music_=score(false);
    suspense_=score(true);
    SetAudioStreamBufferSizeDefault(chunk_size);
    stream_=LoadAudioStream(rate,32,2);
    const auto frames=EchoAudioSubBufferFrames(stream_);
    if (IsAudioStreamValid(stream_) && frames>0 && frames<=65536) {
        refill_frames_=static_cast<int>(frames);
        pcm_.resize(static_cast<std::size_t>(refill_frames_)*2);
        UpdateAudioStream(stream_,pcm_.data(),refill_frames_);
        UpdateAudioStream(stream_,pcm_.data(),refill_frames_);
        PlayAudioStream(stream_);
        TraceLog(LOG_INFO,"ECHO_AUDIO: actual refill %i frames at %u Hz",refill_frames_,rate);
    } else {
        if (IsAudioStreamValid(stream_)) UnloadAudioStream(stream_);
        stream_={};
        TraceLog(LOG_WARNING,"ECHO_AUDIO: playback stream could not open (%u Hz stereo)",rate);
    }
}

void Soundscape::set_listener(Vec3 feet,float yaw,bool indoors) {
    listener_=feet+Vec3{0,1.50f,0};
    yaw_=yaw;
    indoors_=indoors;
}

void Soundscape::emit(SoundEvent event) {
    if (suspended_ || !IsAudioStreamValid(stream_)) return;
    if (event.spatial) {
        const Stereo gain=spatial_gain(event.position,listener_,yaw_,36);
        if (gain.left+gain.right<.005f) return;
    }
    for (auto &voice:voices_) {
        if (voice.active) continue;
        voice={event,0,{},true};
        return;
    }
    voices_[replacement_++%voices_.size()]={event,0,{},true};
}

void Soundscape::movement(MovementEvents events,Surface surface,bool sprinting,Vec3 feet) {
    if (events.footstep) {
        const auto cue=surface==Surface::Metal ? (sprinting ? SoundCue::MetalRun:SoundCue::MetalWalk)
                                              : indoors_ ? (sprinting ? SoundCue::IndoorRun:SoundCue::IndoorWalk)
                                                         : (sprinting ? SoundCue::ConcreteRun:SoundCue::ConcreteWalk);
        emit({cue,feet,sprinting ? .75f:.48f,false});
        if (surface==Surface::Metal && audio_zone(feet)==Zone::Metro)
            emit({SoundCue::Drip,feet+Vec3{1.8f,.8f,2.3f},.15f,true});
    }
    if (events.jumped) emit({SoundCue::Jump,feet,.40f,false});
    if (events.landed) emit({SoundCue::Land,feet,std::min(.85f,.27f+.045f*events.impact),false});
}

void Soundscape::update(const AudioSettings &settings,bool paused,Weather weather,float dt,float health,float danger) {
    if (suspended_ || !IsAudioStreamValid(stream_)) return;
    dt=std::clamp(dt,0.f,.1f);
    const Vec3 feet=listener_-Vec3{0,1.5f,0};
    const Zone zone=audio_zone(feet);
    const auto air=weather_profile(weather);
    zone_.step(zone,dt);
    zone_.shelter(indoors_,dt);
    tension_=std::lerp(tension_,std::clamp(danger,0.f,1.f),1.f-std::exp(-1.35f*dt));
    const float change=1.f-std::exp(-8.f*dt);
    master_=std::lerp(master_,settings.muted ? 0.f:settings.master,change);
    music_gain_=std::lerp(music_gain_,settings.music*(paused?.45f:1.f),change);
    effects_gain_=std::lerp(effects_gain_,settings.effects*(paused?.40f:1.f),change);
    rain_gain_=std::lerp(rain_gain_,zone!=Zone::Metro && !indoors_ ? air.rain*.52f:0.f,change);

    if (!paused) {
        environment_clock_-=dt;
        low_beat_-=dt;
        if (health<32 && low_beat_<=0) {
            emit({SoundCue::Heartbeat,{},.72f,false});
            low_beat_=.38f+health*.012f;
        }
        if (environment_clock_<=0) {
            ++cycle_;
            environment_clock_=3.f+static_cast<float>(cycle_%6);
            if (indoors_) emit({cycle_%3==0 ? SoundCue::Drip:SoundCue::Machinery,
                                listener_+Vec3{4,-.4f,-3.f},.31f});
            else if (zone==Zone::Metro) emit({cycle_%3==0 ? SoundCue::Machinery:SoundCue::Drip,
                listener_+Vec3{3,1,6},.59f});
            else if (weather==Weather::Storm && cycle_%3==0) emit({SoundCue::Thunder,listener_+Vec3{11,6,13},.85f});
            else if (zone==Zone::Works) emit({cycle_%3==0 ? SoundCue::Radio:SoundCue::Machinery,
                                            listener_+Vec3{9,.5f,7},.67f});
            else emit({cycle_%3==0 ? SoundCue::Radio:SoundCue::Robot,
                       listener_+Vec3{cycle_%2==0 ? -12.f:13.f,1,-9},.55f});
        }
    }

    for (int buffer=0;buffer<2 && IsAudioStreamProcessed(stream_);++buffer) {
        for (auto &voice:voices_) {
            if (!voice.active) continue;
            const Stereo target=voice.event.spatial ? spatial_gain(voice.event.position,listener_,yaw_,36)
                                                   : Stereo{.707f,.707f};
            if (voice.cursor==0) voice.current=target;
            else voice.current={std::lerp(voice.current.left,target.left,.30f),
                                std::lerp(voice.current.right,target.right,.30f)};
        }
        for (int i=0;i<refill_frames_;++i,++frame_) {
            const std::size_t loop=frame_%rain_.size();
            float bed_sample=rain_[loop]*rain_gain_;
            if (!indoors_ && zone!=Zone::Metro) bed_sample+=rain_[(loop+491)%rain_.size()]*air.wind*.048f;
            for (std::size_t z=0;z<ambience_.size();++z)
                bed_sample+=zone_.weights[z]*ambience_[z][loop];
            bed_sample=bed_sample*(1.f-.83f*zone_.indoor)+ventilation_[loop]*zone_.indoor*.65f;
            const float base=std::lerp(music_[frame_%music_.size()],suspense_[frame_%suspense_.size()],tension_)*music_gain_+bed_sample*effects_gain_;
            Stereo signal{base,base};
            for (auto &voice:voices_) {
                if (!voice.active) continue;
                const auto &clip=effects_[static_cast<std::size_t>(voice.event.cue)];
                const float sample=clip[voice.cursor++]*effects_gain_*voice.event.gain;
                signal.left+=sample*voice.current.left;
                signal.right+=sample*voice.current.right;
                if (voice.cursor>=clip.size()) voice.active=false;
            }
            const auto index=static_cast<std::size_t>(i)*2;
            pcm_[index]=protect_audio_peak(signal.left*master_);
            pcm_[index+1]=protect_audio_peak(signal.right*master_);
        }
        UpdateAudioStream(stream_,pcm_.data(),refill_frames_);
    }
}

void Soundscape::suspend(bool suspended) {
    if (suspended_==suspended || !IsAudioStreamValid(stream_)) return;
    suspended_=suspended;
    if (suspended) {
        StopAudioStream(stream_);
        for (auto &voice:voices_) voice.active=false;
    } else {
        std::fill(pcm_.begin(),pcm_.end(),0.f);
        UpdateAudioStream(stream_,pcm_.data(),refill_frames_);
        UpdateAudioStream(stream_,pcm_.data(),refill_frames_);
        PlayAudioStream(stream_);
    }
}

bool Soundscape::ready() const { return IsAudioStreamValid(stream_); }

void Soundscape::stop() {
    if (IsAudioStreamValid(stream_)) UnloadAudioStream(stream_);
    stream_={};
}

} // namespace echo
