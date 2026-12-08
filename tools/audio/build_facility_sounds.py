"""Rebuild the original Facility PCM banks. Requires NumPy and SciPy only at authoring time."""
from pathlib import Path
import hashlib
import json
import wave

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 22050
DEST = Path(__file__).resolve().parents[2] / "data/audio"
# Group, material family, dominant body frequency (Hz), decay length (s), gain (dB).
# Every cue has independently generated takes. A pulse train denotes a mechanical operation.
MOVEMENT = {
    "step_concrete": ("thud", 109, .22, -15), "step_steel": ("plate", 176, .23, -17),
    "step_grate": ("rattle", 245, .26, -18), "step_stock": ("plate", 131, .27, -16),
    "servo": ("brush", 680, .14, -25), "climb": ("latch", 130, .26, -18),
    "jump": ("thud", 126, .13, -20), "land": ("thud", 78, .34, -12),
}
EQUIPMENT = {
    "probe_tick": ("plate",1490,.105,-21), "probe_latch": ("cycle",795,.13,-25),
    "tool_draw": ("brush", 560, .21,-17), "tool_stow": ("latch", 218,.16,-18),
    "dock_out": ("cycle", 255,.20,-15), "dock_in": ("latch",161,.19,-13),
    "belt": ("cycle", 310,.31,-18), "pouch": ("cloth",620,.24,-16),
    "pickup": ("brush",285,.15,-20), "place": ("thud",154,.15,-19),
    "latch": ("cycle",298,.24,-16), "hinge": ("brush",234,.41,-21),
    "rummage": ("rattle",410,.25,-21), "impact_steel": ("plate",192,.29,-13),
    "impact_concrete": ("thud",115,.21,-14), "impact_plastic": ("shell",270,.15,-17),
    "impact_container": ("shell",167,.24,-15), "impact_fabric": ("cloth",420,.17,-18),
    "impact_stock": ("plate",87,.46,-11), "hammer_sheet": ("sheet",218,.34,-8),
    "hammer_steel": ("plate",124,.27,-7), "hammer_concrete": ("thud",98,.19,-8),
    "hammer_soft": ("shell",161,.18,-11), "wrench_engage": ("latch",350,.11,-17),
    "wrench_tick": ("latch",263,.09,-21), "wrench_creak": ("brush",165,.19,-22),
    "wrench_release": ("cycle",204,.18,-14), "wrench_snap": ("sheet",270,.20,-10),
    "bolt_out": ("rattle",398,.21,-19), "uni_cycle": ("cycle",332,.14,-20),
    "uni_install": ("cycle",119,.27,-12), "uni_anchor": ("cycle",89,.32,-11),
    "uni_remove": ("cycle",170,.23,-15), "uni_empty": ("latch",480,.09,-21),
    "uni_reload": ("rattle",235,.29,-17),
}
MACHINERY = {
    "motor_start": ("brush",155,.70,-16), "motor_stop": ("brush",112,.45,-21),
    "generator_start": ("cycle",104,.70,-13), "switch": ("latch",204,.14,-17),
    "endstop": ("plate",140,.31,-11), "roller_contact": ("rattle",236,.19,-23),
    "brake": ("thud",133,.27,-16), "chain": ("rattle",412,.24,-21),
    "aurora_correct": ("brush",270,.20,-25), "optic": ("brush",465,.10,-29),
}
# Rotational frequency, airflow center (Hz), airflow fraction, length (s), gain (dB).
LOOPS = {
    "probe_hover": (156,840,.78,1.5,-28),
    "extractor": (29,460,.78,3.4,-13), "coolant": (44,290,.39,3.1,-16),
    "generator": (25,185,.30,3.6,-13), "bridge_motor": (39,320,.48,2.8,-15),
    "vehicle_motor": (61,585,.34,2.5,-19),
    "trolley_motor": (56,410,.49,2.7,-17), "hoist_motor": (34,263,.36,3.2,-15),
    "aurora_hover": (73,630,.64,2.9,-26), "vent_bed": (21,360,.90,4.2,-20),
    "power_bed": (60,170,.38,3.7,-27),
}

def filtered(rng, count, lo, hi):
    sos = butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos")
    return sosfilt(sos, rng.normal(size=count))

def transient(rng, family, frequency, duration):
    t = np.arange(round(duration*RATE))/RATE
    base = frequency*rng.uniform(.92,1.07)
    scale = {"sheet":1.0,"plate":.73,"rattle":.53,"shell":.52,"thud":.35,
             "latch":.33,"cycle":.39,"cloth":.16,"brush":.19}[family]
    strike = np.zeros_like(t)
    offsets = [0]
    if family == "cycle": offsets += [duration*.27,duration*.54]
    if family == "rattle": offsets += sorted(rng.uniform(.016,duration*.63,3))
    for i, offset in enumerate(offsets):
        u = np.maximum(t-offset,0)
        attack = (1-np.exp(-u/.0013))*(.72**i)
        noise = filtered(rng,len(t),450,5100)
        if family in ("brush","cloth"):
            feather = (np.sin(np.pi*t/duration)**1.25) * (1+.24*np.sin(2*np.pi*t*23))
            return feather*(filtered(rng,len(t),base*.45,base*3.4)+.08*noise)
        body = np.zeros_like(t)
        for ratio, gain in [(1,.59),(1.63,.32),(2.79,.23),(4.26,.13)]:
            hz = base*ratio*rng.uniform(.976,1.024)
            tail = duration*scale/(2.5+ratio*.48)
            body += gain*np.sin(2*np.pi*hz*u)*np.exp(-u/tail)
        grit = filtered(rng,len(t),base*.6,base*3.2)*np.exp(-u/(duration*.22))
        strike += attack*(body+.66*grit+.52*noise*np.exp(-u/.0085))
    return strike*np.minimum(1,(duration-t)/.017)

def rotating(rng, frequency, airflow, fraction, duration):
    n = round(RATE*duration)
    u = np.arange(n)/n
    bins = np.fft.rfftfreq(n,1/RATE)
    # Shape a periodic noise bed in frequency space, so its endpoints loop naturally.
    spectrum = np.fft.rfft(rng.normal(size=n))
    envelope = bins/(bins+85)/(1+(bins/airflow)**2)
    air = np.fft.irfft(spectrum*envelope,n=n)
    air /= max(air.std(),.001)
    rot = round(frequency*duration)
    hum = sum(g*np.sin(2*np.pi*u*rot*k+.15*np.sin(2*np.pi*u*3)) for k,g in [(1,.6),(2,.48),(4,.25),(7,.12)])
    return fraction*.5*air*(.90+.10*np.sin(2*np.pi*u*rot)) + (1-fraction*.65)*hum

def write_bank(name, takes):
    packed = []
    for a in takes:
        a = a - a.mean()
        a = a*.76/max(np.max(abs(a)),.001)
        packed.append(np.rint(a*32767).astype("<i2"))
    with wave.open(str(DEST/(name+".wav")),"wb") as wav:
        wav.setparams((1,2,RATE,0,"NONE","not compressed"))
        wav.writeframes(b"".join(a.tobytes() for a in packed))

def build():
    DEST.mkdir(exist_ok=True,parents=True)
    catalog = {}
    sets = {"Movement":MOVEMENT,"Equipment":EQUIPMENT,"Machinery":MACHINERY,
            "Interface":{"denied":("shell",370,.10,-22),"interface":("latch",330,.08,-23)},
            "Ambience":{"settle":("plate",78,.50,-24)}}
    for category, entries in sets.items():
        for name,(family,freq,duration,gain) in entries.items():
            rng = np.random.default_rng(int.from_bytes(hashlib.sha256(name.encode()).digest()[:8],"little"))
            takes = [transient(rng,family,freq,duration) for _ in range(3)]
            write_bank(name,takes)
            catalog[name] = dict(bus=category, variants=3, frames=len(takes[0]), db=gain, loop=False,
                                 cooldown=.22 if name.startswith("impact_") else .075,
                                 limit=3, radius=20 if category=="Machinery" or name.startswith("hammer") else 12,
                                 family=family)
    for name,(freq,air,fraction,duration,gain) in LOOPS.items():
        rng = np.random.default_rng(sum(name.encode()))
        take = rotating(rng,freq,air,fraction,duration)
        write_bank(name,[take])
        catalog[name] = dict(bus="Ambience" if name.endswith("_bed") else "Machinery", variants=1,
                             frames=len(take),db=gain,loop=True,cooldown=0,limit=3,
                             radius=8 if name in ("aurora_hover","probe_hover") else 22,family="rotor and filtered air")
    (DEST/"catalog.json").write_text(json.dumps(catalog,indent=2,sort_keys=True)+"\n")

if __name__ == "__main__":
    build()
