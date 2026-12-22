"""Synthesize original mono WAVs. No recordings or sample libraries are used."""
import math
from pathlib import Path
import random
import wave
from array import array

out = Path(__file__).resolve().parents[1] / "assets/audio"
out.mkdir(exist_ok=True)
rate = 22050
tau = math.tau

def render(name, duration, source):
    rng = random.Random(1947)
    pcm = array("h")
    for index in range(int(duration * rate)):
        t = index / rate
        pcm.append(round(32767 * max(-1, min(1, source(t, rng, duration)))))
    with wave.open(str(out / (name + ".wav")), "wb") as stream:
        stream.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())

def tone(t, hz):
    return math.sin(t * hz * tau)

def music(t, rng, duration):
    section = int(t / 2) % 4
    chord = [(55, 82.5, 130.5), (49, 73.5, 116.5), (41.5, 62, 103.5), (46.5, 69.5, 110)][section]
    local = t % 2
    gate = min(1, local * 3.5, (2 - local) * 4)
    step = (t % .5) * 2
    return gate * (.071 * sum(tone(t, n) for n in chord) + .041 * (1 - step)**4 * tone(t, chord[int(t * 2) % 3] * 4))

render("night_signal", 8, music)
render("air_exchange", 6, lambda t,r,d: (.011*r.uniform(-1,1)+.05*tone(t,48)+.022*tone(t,96))*(.52+.48*tone(t,1/6))*min(1,t*4,(d-t)*4))
render("boot", .21, lambda t,r,d: (.25*r.uniform(-1,1)+.34*tone(t,86-215*t))*math.exp(-27*t)*min(1,t*190))
render("shutter", .77, lambda t,r,d: (.10*r.uniform(-1,1)+.18*tone(t,54+52*t)+.07*tone(t,125-72*t))*min(1,t*13,(d-t)*9))
render("watcher", .70, lambda t,r,d: .24*tone(t,318+180*t)*(.35+.65*max(0,tone(t,12)))*min(1,t*30,(d-t)*14))
render("pulse", .33, lambda t,r,d: (.24*tone(t,662-1400*t)+.11*r.uniform(-1,1))*math.exp(-10*t)*min(1,t*80))
render("restored", 1.2, lambda t,r,d: sum(.16*tone(t,n)*max(0,min(1,(t-k)*42))*math.exp(-3.8*max(0,t-k)) for n,k in [(293.66,0),(392,.15),(587.33,.34)]))

render("blackout_rhythm", 8, lambda t,r,d: min(1,t*3,(d-t)*3)*(.093*tone(t,62)+.20*tone(t,82)*math.exp(-19*(t%.5))+.051*tone(t,370)*math.exp(-32*(t%.25))))
render("echo_x1", .28, lambda t,r,d: (.29*tone(t,570-720*t)+.11*tone(t,103)+.08*r.uniform(-1,1))*math.exp(-12*t)*min(1,t*140))
render("inferno", .40, lambda t,r,d: (.32*tone(t,152-120*t)+.19*r.uniform(-1,1))*math.exp(-8*t)*min(1,t*130))
render("thunder", .35, lambda t,r,d: (.27*tone(t,292+210*t)*tone(t,46)+.14*r.uniform(-1,1))*math.exp(-9*t)*min(1,t*75))
render("reload", .36, lambda t,r,d: (.21*tone(t,210)+.15*r.uniform(-1,1))*sum(math.exp(-110*(t-k)) if t>=k else 0 for k in (.015,.13,.25)))
render("servo", .24, lambda t,r,d: (.15*tone(t,132+106*t)+.09*tone(t,368))*math.exp(-17*t)*min(1,t*80))

# Phase 3 environmental layers. Faded edges keep the loops click-free.
render("meridian_rain", 4, lambda t,r,d: (.13*r.uniform(-1,1)+.012*tone(t,81))*(.74+.22*tone(t,.25))*min(1,t*6,(d-t)*6))
render("duct_room", 4, lambda t,r,d: (.057*tone(t,44)+.028*tone(t,88)+.021*tone(t,141)+.011*r.uniform(-1,1))*min(1,t*6,(d-t)*6))
render("market_transformer", 6, lambda t,r,d: (.044*tone(t,55)+.020*tone(t,110)*(.7+.3*tone(t,2.5))+.013*r.uniform(-1,1))*min(1,t*6,(d-t)*6))
render("court_wind", 6, lambda t,r,d: (.032*r.uniform(-1,1)+.037*tone(t,38)*tone(t,1/3))*(.55+.45*tone(t,1/6))*min(1,t*6,(d-t)*6))
render("metal_walk", .24, lambda t,r,d: (.19*r.uniform(-1,1)*math.exp(-43*t)+.16*tone(t,218)*math.exp(-20*t)+.083*tone(t,629)*math.exp(-39*t))*min(1,t*170))
render("drone_scan", .44, lambda t,r,d: (.079*tone(t,145+180*t)+.041*tone(t,306)+.026*r.uniform(-1,1))*min(1,t*12,(d-t)*10))
render("robot_alert", .59, lambda t,r,d: (.21*tone(t,390+185*t)+.075*tone(t,769))*min(1,t*32,(d-t)*10)*(0.4+.6*max(0,tone(t,9))))
render("vehicle_motor",2.0,lambda t,r,d: .19*tone(t,68)+.076*tone(t,136)+.045*tone(t,204)+.028*tone(t,340))
render("vehicle_latch",.21,lambda t,r,d: (.15*tone(t,240)+.12*r.uniform(-1,1))*math.exp(-25*t)*min(1,t*170))
render("vehicle_brake",.35,lambda t,r,d: (.08*r.uniform(-1,1)+.08*tone(t,680-250*t))*math.exp(-12*t)*min(1,t*48))
render("vehicle_impact",.32,lambda t,r,d: (.25*r.uniform(-1,1)+.27*tone(t,80-50*t))*math.exp(-17*t)*min(1,t*220))
render("vehicle_recover",.65,lambda t,r,d: (.14*tone(t,224)+.10*tone(t,336)+.06*tone(t,470))*min(1,t*18,(d-t)*8))
render("vehicle_tire",2.0,lambda t,r,d: (.068*r.uniform(-1,1)+.024*tone(t,57)+.012*tone(t,171))*(.79+.21*tone(t,.5))*min(1,t*15,(d-t)*15))

# Distinct four-cylinder timbre and a short suspension/strut transient.
render("vehicle_motor_suv", 2., lambda t,r,d: .20*tone(t,54)+.082*tone(t,108)+.034*tone(t,162)+.018*tone(t,270))
render("vehicle_suspension", .16, lambda t,r,d: (.15*tone(t,76-145*t)+.068*r.uniform(-1,1))*math.exp(-31*t)*min(1,t*185))

render("vehicle_soft_hit", .19, lambda t,r,d: (.22*tone(t,102-150*t)+.08*r.uniform(-1,1))*math.exp(-32*t)*min(1,t*195))

render("guardian_warning", .85, lambda t,r,d: (.20*tone(t,212+70*t)+.07*tone(t,430))*min(1,t*24,(d-t)*15)*(.4+.6*max(0,tone(t,7))))
render("guardian_impact", .48, lambda t,r,d: (.26*tone(t,69-75*t)+.18*r.uniform(-1,1))*math.exp(-9*t)*min(1,t*100))

# Phase 7 original combat cues and Guardian score.
render("robot_fire", .29, lambda t,r,d: (.20*tone(t,454-650*t)+.11*tone(t,108)+.060*r.uniform(-1,1))*math.exp(-16*t)*min(1,t*100))
render("robot_hit", .16, lambda t,r,d: (.18*r.uniform(-1,1)+.11*tone(t,790-820*t))*math.exp(-34*t)*min(1,t*180))
render("robot_offline", .72, lambda t,r,d: (.18*tone(t,220-188*t)+.12*tone(t,89-76*t)+.07*r.uniform(-1,1))*math.exp(-5*t)*min(1,t*85))
render("guardian_score", 8., lambda t,r,d: min(1.,t*3.,(d-t)*3.)*(.13*tone(t,46.25)+.048*tone(t,69.3)+.19*tone(t,86-17*(t%1.))*math.exp(-16*(t%.40))+.081*tone(t,277.2)*math.exp(-21*(t%.25))))
render("stalker_servo", .24, lambda t,r,d: (.09*tone(t,295-420*t)+.12*r.uniform(-1,1))*math.exp(-22*t)*min(1,t*150))
render("titan_servo", .37, lambda t,r,d: (.18*tone(t,62)+.10*tone(t,124-112*t)+.06*r.uniform(-1,1))*math.exp(-11*t)*min(1,t*130))
render("echo_memory", 1.6, lambda t,r,d: (.13*tone(t,222+19*t)+.09*tone(t,332-14*t)+.05*tone(t,660))*min(1,t*7,(d-t)*3))
