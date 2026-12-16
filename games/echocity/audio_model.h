#pragma once
#include "exploration.h"

namespace echo {

enum class AudioBus { Master, Music, Effects };
enum class SoundCue {
    ConcreteWalk, ConcreteRun, MetalWalk, MetalRun, Jump, Land, Drip, Thunder, Machinery,
    Robot, Radio, Door, Heartbeat, Menu, DoorClose, LiftMotor, LiftArrive,
    Pickup, Denied, Granted, Terminal, Switch, IndoorWalk, IndoorRun, RobotStep, Drone, HeavyStep, Scan, Suspicion, Detection,
    Alert, Pursuit, EnemyWarn, EnemyStrike, DamageHit, Escape, EchoStart, EchoWave, EchoEnemy, EchoResource, EchoSecret, EchoLow, EchoReady, EchoEnd,
    ClimbStart, VaultStart, SlideStart, DodgeStart, HackPrompt, HackSuccess, HackFailure,
    ShieldOn, ShieldOff, ShieldImpact, Upgrade, RelayComplete,
    RobotShutdown, RobotRecover, HunterCharge, HunterPulse, StalkerStep, PulseFire, PlasmaFire, EmpFire, WeaponReload, WeaponReady, WeaponSwitch, EnergyDry, EnergyImpact, RobotHit, RobotDefeat, Count
};

struct SoundEvent {
    SoundCue cue;
    Vec3 position{};
    float gain = 1;
    bool spatial = true;
};

struct AudioSettings {
    float master = .80f;
    float music = .45f;
    float effects = .80f;
    bool muted = false;
    void adjust(AudioBus bus,float delta);
    float level(AudioBus bus) const;
};

float protect_audio_peak(float sample);

struct Stereo {
    float left;
    float right;
};

Stereo spatial_gain(Vec3 source,Vec3 listener,float yaw,float max_distance);

struct ZoneBlend {
    std::array<float,4> weights{1,0,0,0};
    void step(Zone zone,float seconds);
    float indoor = 0;
    void shelter(bool inside,float seconds);
};

} // namespace echo
