"""Oyunun sesleri (Claude üretti): 44,1 kHz, tek kanal, 16 bit WAV. Kayıt kullanılmaz, hepsi hesaplanır.

Çalıştırma: python claude_sounds.py [ses ...]. Aynı girdi her zaman aynı dosyayı verir.
"""
import sys
import wave
import zlib
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

OUT = Path(__file__).resolve().parent.parent
RATE = 44100


class Take:
    """Bir sesin tek kaydı; dice bu kaydın kendine özgü rastgeleliğidir."""

    def __init__(self, seconds, seed):
        self.t = np.arange(int(seconds * RATE)) / RATE
        self.dice = np.random.default_rng(seed)
        self.out = np.zeros(self.t.size)

    def noise(self, low, high, order=2):
        raw = self.dice.standard_normal(self.t.size)
        band = butter(order, [max(low, 15), min(high, RATE * .49)], "bandpass", fs=RATE, output="sos")
        made = sosfilt(band, raw)
        return made / (np.std(made) + 1e-9) * .3

    def fall(self, start, rate, attack=.001):
        """start anında başlayıp üstel sönen zarf."""
        u = self.t - start
        return np.where(u < 0, 0, np.minimum(1, u / attack) * np.exp(-np.maximum(u, 0) * rate))

    def hump(self, start, length, sharp=2.0, peak=.5):
        u = np.clip((self.t - start) / length, 0, 1)
        return np.sin(np.pi * u ** (np.log(.5) / np.log(peak))) ** sharp

    def tone(self, start_hz, end_hz=None, drop=8.0):
        """Perdesi start_hz'den end_hz'e üstel inen ton."""
        end_hz = start_hz if end_hz is None else end_hz
        hz = end_hz + (start_hz - end_hz) * np.exp(-self.t * drop)
        return np.sin(2 * np.pi * np.cumsum(hz) / RATE)

    def struck(self, hz, partials, rate, start=0.0, bright=.7, spread=.004):
        """Vurulan sert cisim: uyumsuz kısmi titreşimler, tizler daha çabuk söner."""
        made = np.zeros(self.t.size)
        u = np.maximum(self.t - start, 0)
        for k, ratio in enumerate(partials):
            f = hz * ratio * (1 + self.dice.uniform(-spread, spread))
            if f > RATE * .45:
                continue
            # İki yakın mod birbirini döver; metal canlı duyulur.
            for f2, gain in ((f, 1.0), (f * 1.0021, .5)):
                made += gain * bright ** k * np.sin(2 * np.pi * f2 * u) * np.exp(-u * rate * (1 + .35 * k))
        return made * (self.t >= start) * np.minimum(1, u / .0006)

    def crackle(self, rate_hz, low, high, decay):
        """Seyrek çıtırtılar."""
        made = np.zeros(self.t.size)
        for at in self.dice.uniform(0, self.t[-1], self.dice.poisson(rate_hz * self.t[-1])):
            hz = np.exp(self.dice.uniform(np.log(low), np.log(high)))
            i = int(at * RATE)
            u = np.arange(min(int(.05 * RATE), self.t.size - i)) / RATE
            click = np.sin(2 * np.pi * hz * u) * .5 + self.dice.standard_normal(u.size) * .5
            made[i:i + u.size] += self.dice.pareto(2.2) * .25 * click * np.exp(-u * decay * self.dice.uniform(.6, 1.6))
        return np.clip(made, -1.5, 1.5)


STEEL = (1, 1.51, 2.32, 2.93, 3.87, 4.76, 6.1, 7.4)
WOOD = (1, 1.63, 2.41, 3.2)
STONE = (1, 1.38, 1.93, 2.71, 3.3)


def swing(s, heavy=False):
    n = .34 if heavy else .22
    pitch = s.dice.uniform(.9, 1.12) * (.62 if heavy else 1)
    s.out += s.noise(300 * pitch, 900 * pitch) * s.hump(0, n, 2.4, .55) * 1.1
    s.out += s.noise(1100 * pitch, 3600 * pitch) * s.hump(n * .15, n * .75, 3, .6) * .8


def swing_heavy(s):
    swing(s, True)
    s.out += s.noise(70, 220) * s.hump(0, .36, 2, .6) * 1.0


def hit(s, heavy=False):
    low = s.dice.uniform(.92, 1.1) * (68 if heavy else 105)
    s.out += s.tone(low * 2.2, low, 32) * s.fall(0, 13 if heavy else 22) * 1.0
    s.out += s.noise(200, 1100) * s.fall(0, 34) * 1.6
    s.out += s.noise(1800, 6000) * s.fall(0, 90) * .9
    # Etin ıslak yırtılması.
    s.out += s.noise(700, 2600) * s.hump(.018, .09, 1.5, .3) * (1 + .8 * np.sign(s.tone(63))) * .35


def hit_heavy(s):
    hit(s, True)
    s.out += s.noise(40, 160) * s.fall(.004, 14) * 1.8
    s.out += s.crackle(60, 500, 1900, 160) * s.fall(.01, 22) * .7


def hit_wood(s):
    s.out += s.struck(s.dice.uniform(210, 265), WOOD, 42) * .7 + s.noise(500, 3500) * s.fall(0, 75) * 1.2
    s.out += s.tone(130, 85, 30) * s.fall(0, 28) * .6


def critical(s):
    s.out += s.noise(2500, 9000) * s.fall(0, 55) * 1.2 + s.struck(640, STEEL, 24, bright=.8) * .28
    s.out += s.tone(210, 70, 26) * s.fall(0, 16) * .8


def block(s):
    f = s.dice.uniform(.93, 1.08)
    s.out += s.struck(430 * f, STEEL, 17, bright=.72) * .3 + s.struck(170 * f, WOOD, 34) * .55
    s.out += s.noise(1500, 7000) * s.fall(0, 85) * 1.1


def parry(s):
    f = s.dice.uniform(.96, 1.05)
    s.out += s.struck(1240 * f, STEEL, 4.6, bright=.78) * .22 + s.struck(1760 * f, STEEL, 6.5, .012, .7) * .16
    s.out += s.noise(3000, 12000) * s.fall(0, 70) * 1.3
    s.out += s.noise(4000, 9000) * s.hump(.01, .13, 1.5, .25) * .25


def wall(s):
    f = s.dice.uniform(.92, 1.1)
    s.out += s.struck(720 * f, STEEL, 30, bright=.75) * .3 + s.struck(330 * f, STONE, 60) * .5
    s.out += s.noise(1200, 6500) * s.fall(0, 60) * 1.0 + s.crackle(70, 1500, 5000, 260) * s.fall(.03, 16) * .5


def stagger(s):
    s.out += s.tone(125, 48, 11) * s.fall(0, 8, .006) * .9 + s.noise(120, 700) * s.hump(0, .3, 1.5, .25) * .8


def dodge(s):
    f = s.dice.uniform(.9, 1.1)
    s.out += s.noise(180 * f, 900 * f) * s.hump(0, .26, 2, .4) * 1.2
    s.out += s.noise(1200, 3800) * s.hump(.02, .2, 2, .3) * .35 + s.noise(60, 260) * s.fall(.2, 40) * .9


def step(s):
    f = s.dice.uniform(.85, 1.15)
    s.out += s.noise(70 * f, 260 * f) * s.fall(0, 46, .003) * 1.5 + s.noise(700, 3200) * s.fall(.008, 60, .006) * .5
    s.out += s.crackle(90, 900, 3800, 320) * s.hump(.01, .1, 1, .3) * .35


def down(s):
    s.out += s.tone(95, 41, 14) * s.fall(0, 7, .003) * 1.1 + s.noise(60, 420) * s.fall(0, 13) * 1.4
    s.out += s.tone(80, 45, 14) * s.fall(.17, 16, .003) * .5 + s.noise(150, 900) * s.fall(.17, 20) * .7
    s.out += s.struck(900, STEEL, 26, .05, .7) * .08 + s.struck(1130, STEEL, 30, .19, .7) * .06


def denied(s):
    s.out += s.tone(150, 105, 20) * s.fall(0, 24, .004) * .8 + s.struck(230, WOOD, 60) * .3


def loot(s):
    s.out += s.noise(400, 2200) * s.hump(0, .16, 1.5, .3) * .7
    for k, at in enumerate((.05, .1, .13, .19)):
        s.out += s.struck(s.dice.uniform(2300, 3900), STEEL, 26, at, .6) * (.17 - .025 * k)


def drink(s):
    for at in (.03, .24, .44):
        glug = np.where(s.t > at, 1, 0)
        s.out += np.sin(2 * np.pi * np.cumsum(190 + 480 * np.clip((s.t - at) / .11, 0, 1)) / RATE) * s.hump(at, .13, 1.6, .5) * glug * .6
        s.out += s.noise(500, 1800) * s.hump(at, .1, 2) * .3


def crumble(s):
    s.out += s.tone(70, 34, 6) * s.fall(0, 4.5, .004) * .9 + s.noise(50, 500) * s.fall(0, 5) * 1.5
    s.out += s.noise(300, 3000) * s.fall(.02, 6.5) * .8
    for at in np.sort(s.dice.uniform(.03, 1.0, 17)):
        s.out += s.struck(s.dice.uniform(150, 620), STONE if at < .6 else WOOD, 48, at) * .5 * (1.15 - at)


def ram(s):
    s.out += s.tone(110, 38, 16) * s.fall(0, 5.5, .002) * 1.3 + s.struck(88, WOOD, 13, bright=.8) * .7
    s.out += s.noise(100, 900) * s.fall(0, 22) * 1.6 + s.struck(310, STEEL, 15, bright=.7) * .16
    s.out += s.crackle(55, 400, 2200, 130) * s.fall(.02, 6) * .9


def charge(s):
    rise = np.clip(s.t / .4, 0, 1)
    hum = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 1.1 * rise)) / RATE) / (k + 1) for k, f in enumerate((110, 165.6, 221, 331)))
    s.out += hum * s.hump(0, .45, 1.2, .72) * (1 + .4 * s.tone(23)) * .4 + s.noise(1500, 6000) * rise ** 2 * s.hump(0, .45, 1, .8) * .5


def cast(s):
    s.out += s.noise(300, 1600) * s.fall(0, 9, .012) * 1.3 + s.noise(2500, 8000) * s.fall(.01, 13, .02) * .5
    s.out += s.tone(520, 150, 9) * s.fall(0, 8, .008) * .5 + s.tone(783, 226, 9) * s.fall(0, 10, .008) * .25


def shot(s):
    f = s.dice.uniform(.95, 1.06)
    s.out += s.tone(240 * f, 165 * f, 30) * s.fall(0, 26, .001) * .8 + s.struck(330 * f, (1, 2, 3.01, 4.03), 30, bright=.6) * .4
    s.out += s.noise(900, 5000) * s.fall(0, 45) * .8 + s.noise(1500, 5000) * s.hump(.03, .2, 2, .2) * .4


def heal(s):
    for at, f in ((0, 523.25), (.09, 659.25), (.18, 783.99), (.27, 1046.5)):
        u = np.maximum(s.t - at, 0)
        s.out += (np.sin(2 * np.pi * f * u) + .3 * np.sin(4 * np.pi * f * u + .5)) * s.fall(at, 5, .03) * .2
    s.out += s.noise(3000, 9000) * s.hump(0, .8, 2, .4) * .12


def resonator(x, hz, width):
    """Ses yolunun tek boğumu."""
    r = np.exp(-np.pi * width / RATE)
    a = [1, -2 * r * np.cos(2 * np.pi * hz / RATE), r * r]
    return lfilter([sum(a)], a, x)


def throat(s, pitch, formants, breath, rough=0.0, length=None):
    """Gırtlak darbeleri ve ses yolunun biçimi. pitch: örnek başına Hz."""
    length = length or s.t[-1]
    jitter = np.repeat(s.dice.normal(0, .012 + rough * .05, s.t.size // 300 + 1), 300)[:s.t.size]
    phase = np.cumsum(pitch * (1 + jitter)) / RATE
    saw = 1 - 2 * (phase % 1) ** .6
    if rough:
        saw *= 1 + rough * np.sign(np.sin(np.pi * phase))
    source = saw + s.noise(400, 6000) * breath
    made = sum(gain * resonator(source, f, 70 + f * .07) for f, gain in formants)
    return made / (np.max(np.abs(made)) + 1e-9)


VOICES = {  # perde, boğum çarpanı, nefes, hırıltı
    "voice_full": (128, 1.0, .5, .12), "voice_deep": (84, .86, .45, .2), "voice_hoarse": (112, .95, 1.9, .55), "voice_thin": (212, 1.19, .55, .05),
}


def grunt(s, name):
    base, size, breath, rough = VOICES[name]
    base *= s.dice.uniform(.93, 1.08)
    u = np.clip(s.t / .3, 0, 1)
    pitch = base * (1.32 - .55 * u + .12 * np.sin(np.pi * u))
    vowel = s.dice.uniform(.9, 1.1)
    made = throat(s, pitch, ((620 * size * vowel, 1), (1130 * size, .6), (2450 * size, .28), (3400 * size, .12)), breath, rough)
    s.out += made * np.minimum(1, s.t / .012) * np.exp(-np.maximum(s.t - .07, 0) * 14)
    s.out += s.noise(700, 3000) * s.fall(0, 60) * .15


def growl(s):
    base = s.dice.uniform(62, 80)
    u = s.t / s.t[-1]
    made = throat(s, base * (1.5 - .7 * u), ((380, 1), (820, .7), (1700, .35), (2900, .2)), 1.6, .8)
    s.out += made * s.hump(0, s.t[-1], .8, .25) * (1 + .5 * s.tone(31))


def howl(s):
    u = s.t / s.t[-1]
    made = throat(s, 190 * np.exp(-1.35 * u) + 40, ((520, 1), (980, .7), (2100, .3)), 1.3, .5)
    s.out += made * s.hump(0, s.t[-1], .7, .2)


def seamless(s, fade):
    """Sonunu başına karıştırır; döngü eşit güçle birleşir."""
    n = int(fade * RATE)
    share = np.linspace(0, 1, n)
    body = s.out[:-n].copy()
    body[:n] = body[:n] * np.sqrt(share) + s.out[-n:] * np.sqrt(1 - share)
    s.out = body


def slow(s, cycles, phase):
    """Döngü boyunca tam sayıda salınım, böylece birleşim yerinde de süreklidir."""
    loop = s.t[-1] - 1.0 + 1 / RATE
    return np.sin(2 * np.pi * (cycles * s.t / loop + phase))


def wind(s):
    gust = .55 + .25 * slow(s, 1, 0) + .2 * slow(s, 3, .3)
    s.out += s.noise(60, 320) * gust * 1.3 + s.noise(280, 700, 3) * gust ** 2 * .9 + s.noise(700, 1300, 3) * np.clip(gust - .45, 0, 1) * .7
    seamless(s, 1.0)


def rain(s):
    s.out += s.noise(900, 9000, 1) * .8 + s.noise(200, 900) * .25 + s.crackle(260, 1400, 6500, 420) * .5
    seamless(s, 1.0)


def fire(s):
    s.out += s.noise(50, 260) * (.75 + .25 * slow(s, 5, .1)) * 1.1 + s.noise(400, 2200) * (.6 + .4 * slow(s, 7, .6)) * .28
    s.out += s.crackle(15, 900, 4200, 230) * 1.6 + s.crackle(3, 300, 900, 90) * 1.2
    seamless(s, 1.0)


def wheel(s):
    s.out += s.noise(50, 300) * .7 * (.8 + .2 * slow(s, 6, 0))
    loop = s.t[-1] - 1.0
    for turn in range(5):
        # Kuru dingil her turda gıcırdar.
        at = turn * loop / 3
        u = np.clip((s.t - at) / .5, 0, 1)
        hz = 480 + 130 * np.sin(np.pi * u) + 14 * np.sin(2 * np.pi * 17 * s.t)
        phase = np.cumsum(hz) / RATE
        creak = np.sign(np.sin(2 * np.pi * phase)) * .5 + np.sin(4 * np.pi * phase) * .4
        s.out += resonator(creak, 1150, 260) * s.hump(at, .5, 1.6, .6) * (1 + .6 * np.sin(2 * np.pi * 46 * s.t)) * .28
        for k in range(2):
            s.out += s.struck(140 + 40 * k, WOOD, 45, at + .62 + .17 * k) * .32
    seamless(s, 1.0)


def drop(s, at, hz, size=1.0):
    """Suya düşen küçük cisim: kapanan hava kabarcığının yükselen perdesi."""
    u = np.maximum(s.t - at, 0)
    pitch = hz * (1 + 1.6 * np.minimum(u * 14, 1))
    s.out += np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * s.fall(at, 32 / size, .003) * .55 * size


def splash(s, at, size=1.0):
    s.out += s.noise(350, 2600) * s.fall(at, 13 / size, .008) * 1.0 * size
    s.out += s.noise(2200, 7500) * s.fall(at + .015, 9 / size, .03) * .45 * size
    for k in range(int(9 * size)):
        drop(s, at + .05 + s.dice.uniform(0, .4 * size), s.dice.uniform(500, 1500), s.dice.uniform(.15, .4))


def reeling(s, start, length, ticks):
    """Makaraya sarılan ip: hafif tıkırtı ve sürtünme."""
    s.out += s.noise(1400, 4200) * s.hump(start, length, 1.2, .4) * .16
    for k in range(ticks):
        s.out += s.struck(s.dice.uniform(820, 980), WOOD, 120, start + length * (k + .3 * s.dice.uniform(0, 1)) / ticks) * .16


def rod_cast(s):
    # Şamandıra .75. saniyede suya değer (FighterView.ROD_LANDS_S).
    s.out += s.noise(500, 1500) * s.hump(0, .3, 2.6, .6) * .8 + s.noise(1800, 5200) * s.hump(.06, .26, 3, .6) * .7
    s.out += s.noise(2600, 6500) * s.hump(.2, .55, 1.3, .3) * .14
    drop(s, .75, 330, 1.0)
    splash(s, .75, .4)


def rod_reel(s):
    drop(s, .02, 420, .6)
    reeling(s, .05, .6, 9)


def fish_bite(s):
    drop(s, 0, 260, 1.3)
    splash(s, .02, .8)
    splash(s, .24, .55)


def fish_pull(s):
    splash(s, 0, 1.3)
    s.out += s.noise(120, 500) * s.fall(0, 12, .01) * .9
    # Çırpınan kuyruk.
    for k in range(4):
        s.out += s.noise(500, 2400) * s.fall(.3 + .085 * k, 48) * (.7 - .12 * k)
    reeling(s, .1, .6, 8)


def skin(s):
    """Bıçağın deriyi ayırması: kuru sıyrık, altında ıslak bir çekiş."""
    long = s.dice.uniform(.3, .38)
    grain = 1 + .7 * np.sign(s.tone(s.dice.uniform(52, 68)))
    s.out += s.noise(1500, 5200) * s.hump(0, long, 1.5, .65) * grain * .5
    s.out += s.noise(280, 1300) * s.hump(.1, long, 1.6, .6) * (1 + .6 * s.tone(31)) * .8
    s.out += s.noise(140, 480) * s.fall(long + .04, 26, .006) * .7


# ad: (işlev, süre, kayıt sayısı, tepe)
SOUNDS = {
    "swing": (swing, .26, 3, .5), "swing_heavy": (swing_heavy, .4, 2, .7), "hit": (hit, .3, 3, .8), "hit_heavy": (hit_heavy, .5, 2, .95),
    "hit_wood": (hit_wood, .28, 2, .75), "critical": (critical, .4, 1, .85), "block": (block, .45, 3, .75), "parry": (parry, 1.1, 2, .85),
    "wall": (wall, .35, 2, .7), "stagger": (stagger, .5, 1, .8), "dodge": (dodge, .32, 2, .5), "step": (step, .16, 4, .45),
    "down": (down, .8, 1, .95), "denied": (denied, .18, 1, .4), "loot": (loot, .4, 2, .5), "drink": (drink, .65, 1, .5),
    "crumble": (crumble, 1.5, 1, .95), "ram": (ram, 1.0, 1, .95),
    "charge": (charge, .46, 1, .5), "cast": (cast, .55, 1, .7), "shot": (shot, .32, 2, .7), "heal": (heal, 1.1, 1, .45),
    "growl": (growl, .55, 3, .75), "howl": (howl, 1.1, 1, .85),
    "rod_cast": (rod_cast, 1.25, 1, .55), "rod_reel": (rod_reel, .75, 1, .4), "fish_bite": (fish_bite, .8, 2, .75), "fish_pull": (fish_pull, 1.0, 1, .7),
    "skin": (skin, .55, 3, .5),
    "wind": (wind, 7.0, 1, .8), "rain": (rain, 5.0, 1, .7), "fire": (fire, 7.0, 1, .85), "wheel": (wheel, 4.0, 1, .7),
}
for _name in VOICES:
    SOUNDS[_name] = (lambda s, name=_name: grunt(s, name), .36, 2, .7)
LOOPS = ("wind", "rain", "fire", "wheel")


def render(name):
    shape, seconds, takes, peak = SOUNDS[name]
    for k in range(takes):
        s = Take(seconds, zlib.crc32(f"{name}{k}".encode()))
        shape(s)
        # Yumuşak doyum tepeyi yuvarlar, sonra kendi tepe düzeyine çekilir.
        made = np.tanh(s.out / np.max(np.abs(s.out)) * 1.5)
        made *= peak / np.max(np.abs(made))
        if name not in LOOPS:
            made[-600:] *= np.linspace(1, 0, 600)
            made[:20] *= np.linspace(0, 1, 20)
        file = OUT / (f"sfx_{name}_{k + 1}.wav" if takes > 1 else f"sfx_{name}.wav")
        with wave.open(str(file), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes((made * 32767).astype("<i2").tobytes())
        rms = 20 * np.log10(np.sqrt(np.mean(made ** 2)))
        print(f"SES {file.name}: {made.size / RATE:.2f} sn, ortalama {rms:.1f} dB")


if __name__ == "__main__":
    for one in sys.argv[1:] or SOUNDS:
        render(one)
