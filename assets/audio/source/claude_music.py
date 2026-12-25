"""Oyunun müziği (Claude besteledi ve üretti): 44,1 kHz iki kanal OGG Vorbis. Kayıt ve örnek kullanılmaz, her çalgı hesaplanır.

Çalıştırma: python claude_music.py [parça ...]; numpy, scipy ve ffmpeg ister. Aynı parça her zaman aynı notaları verir.

Bütün parçaların ekseni re'dir ki biri ötekine karışırken perdeler çatışmasın. Ana ezgi (THEME) hepsinde başka kılıkta geçer.
Nota yazımı: "A3:1.5 D4:.5 F4 | r:4"; süre vuruş cinsindendir ve yazılmazsa 1'dir, r susmadır, | ölçü çizgisidir.
"""
import subprocess
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.fft import irfft, next_fast_len, rfft
from scipy.signal import butter, iirpeak, lfilter, sosfilt

OUT = Path(__file__).resolve().parent.parent
RATE = 44100
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# Döngü olmayan parçanın son yankısı için bırakılan süre, sn.
TAIL = 7.0


def pitch(name):
    """Nota adını MIDI numarasına çevirir: A4 = 69, Bb3, C#4."""
    shift = name.count("#") - name[1:].count("b")
    return 12 * (int(name[-1]) + 1) + STEPS[name[0]] + shift


def hertz(note):
    return 440.0 * 2 ** (((pitch(note) if isinstance(note, str) else note) - 69) / 12)


def score(text, beats=4):
    """Nota yazımını (başlangıç, süre, nota) üçlülerine açar; ölçü tutmuyorsa durur."""
    made, now = [], 0.0
    for bar in text.split("|"):
        begun = now
        for word in bar.split():
            name, _, length = word.partition(":")
            length = float(length or 1)
            if name != "r":
                made.append((now, length, name))
            now += length
        if abs((now - begun) % beats) > 1e-6:
            raise ValueError(f"ölçü {beats} vuruş değil: {bar}")
    return made


# --- Ses kaynakları -------------------------------------------------------------------------------------------------

def low(x, hz, order=2):
    return sosfilt(butter(order, min(hz, RATE * .45), fs=RATE, output="sos"), x)


def high(x, hz, order=2):
    return sosfilt(butter(order, hz, "highpass", fs=RATE, output="sos"), x)


def band(x, a, b, order=2):
    return sosfilt(butter(order, [a, min(b, RATE * .45)], "bandpass", fs=RATE, output="sos"), x)


def peak(x, hz, q):
    b, a = iirpeak(hz, q, fs=RATE)
    return lfilter(b, a, x)


def saw(hz):
    """Örtüşmesi yumuşatılmış testere dişi (polyBLEP); hz her örnek için ayrıdır."""
    step = hz / RATE
    p = np.cumsum(step) % 1.0
    y = 2 * p - 1
    near, far = p < step, p > 1 - step
    u = p[near] / step[near]
    y[near] -= u + u - u * u - 1
    u = (p[far] - 1) / step[far]
    y[far] -= u * u + u + u + 1
    return y


def curve(n, *points):
    """(sn, değer) noktalarından geçen yumuşak zarf."""
    at, value = np.array(points, dtype=float).T
    t = np.arange(n) / RATE
    i = np.clip(np.searchsorted(at, t, "right") - 1, 0, len(at) - 2)
    u = np.clip((t - at[i]) / np.maximum(at[i + 1] - at[i], 1e-9), 0, 1)
    return value[i] + (value[i + 1] - value[i]) * u * u * (3 - 2 * u)


def wander(dice, n, hz):
    """Yavaşça gezinen rastgelelik, yaklaşık -1..1."""
    knots = dice.uniform(-1, 1, int(n / RATE * hz) + 3)
    return np.interp(np.arange(n) / RATE * hz, np.arange(knots.size), knots)


def voice(dice, n, hz, cents, vibrato, bloom=.5, rate=5.2, slide=0.0):
    """Tek icracı: kendi akordu, titremesi ve kayması olan testere dişi. slide, önceki notadan kaç yarım ton gelindiğidir."""
    t = np.arange(n) / RATE
    shake = vibrato * np.clip((t - .15) / bloom, 0, 1) * np.sin(2 * np.pi * np.cumsum(rate + .4 * wander(dice, n, 2)) / RATE + dice.uniform(0, 6))
    glide = slide * 100 * np.exp(-t / .045)
    bend = dice.uniform(-cents, cents) + cents * .5 * wander(dice, n, 1.2) + shake + glide
    skip = int(dice.integers(0, RATE // 20))
    return saw(np.concatenate([np.full(skip, hz), hz * 2 ** (bend / 1200)]))[skip:]


def spread(parts, width):
    """İcracıları soldan sağa dizer, iki kanal döndürür."""
    made = np.zeros((2, parts[0].size))
    for k, part in enumerate(parts):
        angle = (.5 + width * ((k + .5) / len(parts) - .5)) * np.pi / 2
        made += np.array([[np.cos(angle)], [np.sin(angle)]]) * part
    return made / np.sqrt(len(parts))


def strings(dice, hz, length, force, attack=.5, release=.9, players=4, bright=1.0):
    """Yaylı topluluğu."""
    n = int((length + release) * RATE)
    env = curve(n, (0, 0), (attack, .85), (max(length * .7, attack + .01), 1), (max(length, attack + .02), .85), (length + release, 0))
    parts = []
    for _ in range(players):
        raw = voice(dice, n, hz, 6, 9)
        soft, loud = low(raw, hz * 2 + 350), low(raw, (hz * 4 + 1800) * bright)
        mix = np.clip(env * force, 0, 1)
        parts.append(soft * (1 - mix * .7) + loud * mix * .7)
    made = spread(parts, .9)
    made += .35 * peak(made, 290, 2) + .3 * peak(made, 520, 2.5)
    return high(made, 60) * env * force * .32


def cello(dice, hz, length, force, slide=0.0, attack=.12, release=.35):
    """Yalnız çalan yaylı; ezgiyi taşır."""
    n = int((length + release) * RATE)
    env = curve(n, (0, 0), (attack, .8), (max(length * .55, attack + .01), 1), (max(length, attack + .02), .7), (length + release, 0))
    raw = voice(dice, n, hz, 2, 16, .6, 5.4, slide) + .25 * voice(dice, n, hz, 6, 12)
    made = low(raw, hz * 3 + 500) * (1 - env * .5) + low(raw, hz * 5 + 2600) * env * .5
    made += .7 * peak(made, 240, 3) + .5 * peak(made, 430, 3) + .35 * peak(made, 1150, 3)
    made += band(dice.standard_normal(n), 900, 3800) * .012 * (.4 + env)
    return high(made, 60) * env * force * .3


def brass(dice, hz, length, force, attack=.07, release=.3, players=3):
    """Boru ve trombon arası: güç arttıkça parlar."""
    n = int((length + release) * RATE)
    env = curve(n, (0, 0), (attack, 1), (attack + .25, .8), (max(length, attack + .26), .85), (length + release, 0))
    parts = []
    for _ in range(players):
        raw = voice(dice, n, hz, 5, 5, slide=-.4)
        mix = np.clip(env * force, 0, 1) ** 1.5
        parts.append(low(raw, hz * 2 + 200) * (1 - mix) + low(raw, hz * 5 + 1400) * mix)
    return np.tanh(spread(parts, .6) * 1.4) * env * force * .34


VOWELS = {"a": ((680, 5, 1.0), (1080, 7, .5), (2550, 9, .16)), "o": ((400, 5, 1.0), (760, 7, .35), (2400, 9, .05)),
          "u": ((300, 4, 1.0), (640, 6, .2), (2200, 9, .025))}


def choir(dice, hz, length, force, vowel="o", attack=.8, release=1.3, players=5):
    n = int((length + release) * RATE)
    env = curve(n, (0, 0), (attack, .9), (max(length * .75, attack + .01), 1), (max(length, attack + .02), .8), (length + release, 0))
    parts = []
    for _ in range(players):
        raw = low(voice(dice, n, hz, 11, 18, .7, dice.uniform(4.6, 5.6)), 1600, 1) + .05 * dice.standard_normal(n)
        parts.append(sum(gain * peak(raw, f * dice.uniform(.96, 1.04), q) for f, q, gain in VOWELS[vowel]) + low(raw, hz * 1.5) * .25)
    return high(spread(parts, 1.0), 80) * env * force * .55


def string(dice, hz, length, force, soft=.12, decay=3.0, at=.18):
    """Çekilen tel (Karplus-Strong). soft tizlerin sönme payı, decay 60 dB'lik sönüş süresi, at mızrabın teldeki yeri."""
    n = int(length * RATE)
    period = RATE / hz - 1
    whole = int(period)
    part = period - whole
    size = whole + 1
    pick = low(dice.uniform(-1, 1, size), 1800 + 6000 * force, 1)
    pick -= pick.mean()
    pick = pick - np.roll(pick, max(1, int(size * at)))
    burst = np.zeros(n)
    burst[:min(size, n)] = pick[:n]
    taps = np.convolve([soft, 1 - 2 * soft, soft], [1 - part, part]) * 10 ** (-3 / (hz * decay))
    a = np.zeros(whole + 4)
    a[0] = 1
    a[whole:whole + 4] = -taps
    made = lfilter([1], a, burst)
    return made * np.minimum(1, (n - np.arange(n)) / (.08 * RATE))


def lute(dice, hz, length, force):
    """Çift telli, tahta gövdeli mızraplı saz."""
    ring = max(length, 1.6) + .8
    made = string(dice, hz * 1.0009, ring, force) + .8 * string(dice, hz * .9988, ring, force)
    made += .4 * peak(made, 210, 3) + .35 * peak(made, 460, 4) - .25 * peak(made, 2800, 1)
    return high(made, 70) * force * .3


def harp(dice, hz, length, force):
    made = string(dice, hz, max(length, 2.5) + 1.5, force * .6, .06, 4.5, .35)
    return high(made + .5 * peak(made, 330, 2), 50) * force * .42


def ney(dice, hz, length, force, slide=0.0, attack=.14, release=.28):
    """Nefesli kamış: az perde, çok nefes."""
    n = int((length + release) * RATE)
    t = np.arange(n) / RATE
    env = curve(n, (0, 0), (attack, .85), (max(length * .5, attack + .01), 1), (max(length, attack + .02), .7), (length + release, 0))
    sway = np.clip((t - .35) / .7, 0, 1) * np.sin(2 * np.pi * 4.7 * t + dice.uniform(0, 6))
    bend = 14 * sway + 5 * wander(dice, n, 1.5) + slide * 100 * np.exp(-t / .05) - 35 * np.exp(-t / .03)
    phase = 2 * np.pi * np.cumsum(hz * 2 ** (bend / 1200)) / RATE
    made = np.sin(phase) + env * (.32 * np.sin(2 * phase + .4) + .2 * np.sin(3 * phase + 1.1) + .06 * np.sin(4 * phase))
    air = dice.standard_normal(n)
    breath = peak(air, hz, 9) * 1.3 + peak(air, hz * 2, 7) * .9 + band(air, 1500, 6500) * .1
    return (made * (1 + .12 * sway) + breath * (.35 + np.exp(-t / .06))) * env * force * .24


def bell(dice, hz, length, force, ratios=(1, 2, 2.4, 3, 4.1, 5.3, 6.7), decay=1.0):
    n = int(max(length, 5.0 * decay) * RATE)
    t = np.arange(n) / RATE
    made = np.zeros(n)
    for k, ratio in enumerate(ratios):
        if hz * ratio < 12000:
            made += .62 ** k * np.sin(2 * np.pi * hz * ratio * t + dice.uniform(0, 6)) * np.exp(-t * (.9 + .75 * k) / decay)
    return made * np.minimum(1, t / .003) * np.minimum(1, (n - np.arange(n)) / (.3 * RATE)) * force * .26


def drum(dice, force, hz=58, length=1.3, skin=1.0, drop=1.5):
    """Kös: derin gövde, tokmak ve deri."""
    n = int(length * RATE)
    t = np.arange(n) / RATE
    tone = hz * (1 + drop * np.exp(-t * 38))
    made = np.sin(2 * np.pi * np.cumsum(tone) / RATE) * np.exp(-t * 4.6 / length * 1.2)
    made += .35 * np.sin(2 * np.pi * np.cumsum(tone * 1.59) / RATE) * np.exp(-t * 13)
    made += skin * band(dice.standard_normal(n), 160, 900) * np.exp(-t * 26) * .9
    made += skin * band(dice.standard_normal(n), 1500, 5000) * np.exp(-t * 90) * .4 * force
    return high(np.tanh(made * 1.3), 42) * np.minimum(1, t / .0015) * np.minimum(1, (n - np.arange(n)) / (.05 * RATE)) * force * .6


def frame(dice, force, is_rim=False):
    """Bendir: ortası 'düm', kenarı 'tek'."""
    if not is_rim:
        return drum(dice, force, 92, .55, .5, .5) * .8
    n = int(.22 * RATE)
    t = np.arange(n) / RATE
    made = band(dice.standard_normal(n), 900, 5200) * np.exp(-t * 55) + .5 * np.sin(2 * np.pi * 410 * t) * np.exp(-t * 45)
    return made * force * .35


def swell(dice, length, force, a=200, b=2400):
    """Vuruşa doğru kabaran uğultu."""
    n = int(length * RATE)
    u = np.arange(n) / n
    made = np.array([band(dice.standard_normal(n), a, b) for _ in range(2)])
    return made * u ** 3 * np.minimum(1, (1 - u) / .02) * force * .5


# --- Parça ----------------------------------------------------------------------------------------------------------

class Piece:
    """Çalınan notaların toplandığı bant. Döngüyse sondan taşan başa eklenir, dikiş duyulmaz."""

    def __init__(self, name, tempo, bars, beats=4, is_loop=True, room=3.0, wet=.35, air=1.0):
        self.beat = 60 / tempo
        self.beats = beats
        self.is_loop = is_loop
        self.room, self.wet, self.air = room, wet, air
        length = bars * beats * self.beat
        self.size = int(round((length if is_loop else length + TAIL) * RATE))
        self.dry = np.zeros((2, self.size))
        self.send = np.zeros((2, self.size))
        self.dice = np.random.default_rng(zlib.crc32(name.encode()))

    def put(self, sound, beat, pan=0.0, gain=1.0, send=1.0, loose=.008):
        """Sesi vuruşuna koyar; loose, insan elinin sapmasıdır (sn)."""
        if sound.ndim == 1:
            angle = (pan + 1) * np.pi / 4
            sound = np.array([[np.cos(angle)], [np.sin(angle)]]) * sound
        elif pan:
            sound = sound * np.array([[min(1, 1 - pan)], [min(1, 1 + pan)]])
        start = int(round((beat * self.beat + self.dice.normal(0, loose)) * RATE))
        if not self.is_loop:
            start = max(start, 0)
            sound = sound[:, :max(0, self.size - start)]
        # Parçadan uzun ses de döngünün üstüne katlanır.
        done = 0
        while done < sound.shape[1]:
            at = (start + done) % self.size
            take = min(sound.shape[1] - done, self.size - at)
            chunk = sound[:, done:done + take] * gain
            self.dry[:, at:at + take] += chunk
            self.send[:, at:at + take] += chunk * send
            done += take

    def line(self, tool, text, bar=0, gain=1.0, pan=0.0, shift=0, send=1.0, force=.7, legato=1.0, **more):
        """Tek sesli ezgi; slide alan çalgıda nota öncekinden kayarak gelir."""
        last = None
        notes = score(text, self.beats)
        for i, (at, length, name) in enumerate(notes):
            note = pitch(name) + shift
            # Cümlenin ortasına doğru güçlenir, sonunda çekilir.
            swell_ = .82 + .18 * np.sin(np.pi * (i + .5) / len(notes)) + self.dice.uniform(-.05, .05)
            extra = dict(more)
            if tool in (cello, ney) and last is not None and abs(last[0] - note) <= 5 and at - last[1] < .01:
                extra["slide"] = float(np.clip(last[0] - note, -2, 2)) * .5
            sound = tool(self.dice, hertz(note), length * self.beat * legato, force * swell_, **extra)
            self.put(sound, bar * self.beats + at, pan, gain, send)
            last = (note, at + length)

    def chords(self, tool, rows, bar=0, gain=1.0, send=1.0, force=.6, **more):
        """rows: (ölçü sayısı, "D2 A2 F3") sırası."""
        for bars, names in rows:
            notes = names.split()
            for name in notes:
                sound = tool(self.dice, hertz(name), bars * self.beats * self.beat, force, **more)
                self.put(sound, bar * self.beats, 0, gain / np.sqrt(len(notes)), send, .02)
            bar += bars
        return bar

    def pick(self, tool, rows, pattern, bar=0, gain=1.0, pan=0.0, force=.6, send=1.0, step=.5):
        """Kırık akor: pattern, akorun kaçıncı sesinin sırayla çalınacağıdır; None susar."""
        for bars, names in rows:
            notes = names.split()
            for k in range(int(round(bars * self.beats / step))):
                which = pattern[k % len(pattern)]
                if which is None:
                    continue
                touch = force * self.dice.uniform(.8, 1.05) * (1.12 if k % len(pattern) == 0 else 1)
                self.put(tool(self.dice, hertz(notes[which % len(notes)]), step * self.beat, touch), bar * self.beats + k * step,
                         pan + self.dice.uniform(-.12, .12), gain, send)
            bar += bars

    def beat_line(self, make, marks, bars, bar=0, gain=1.0, pan=0.0, step=.5, send=.7):
        """Vurmalı satırı: 'X' güçlü, 'x' orta, '.' hafif, '-' sus. Boşluk sayılmaz."""
        marks = marks.replace(" ", "")
        for k in range(int(round(bars * self.beats / step))):
            force = {"X": 1.0, "x": .68, ".": .36, "-": 0}[marks[k % len(marks)]]
            if force:
                self.put(make(force * self.dice.uniform(.9, 1.05)), bar * self.beats + k * step, pan, gain, send, .005)

    def finish(self):
        n = int(self.room * 1.4 * RATE)
        t = np.arange(n) / RATE
        noise = self.dice.standard_normal((2, n))
        # Pesler uzun, tizler kısa yankılanır.
        tail = (band(noise, 120, 900, 1) * np.exp(-6.9 * t / self.room) + band(noise, 900, 3500, 1) * np.exp(-6.9 * t / (self.room * .7))
                + band(noise, 3500, 9000, 1) * np.exp(-6.9 * t / (self.room * .35)) * .6)
        tail *= np.minimum(1, t / .012)
        tail /= np.sqrt((tail ** 2).sum(1, keepdims=True))
        delay = int(.028 * RATE)
        size = self.size if self.is_loop else next_fast_len(self.size + n + delay)
        # Döngüde evrişim de döngüseldir: sondaki yankı başta duyulur.
        room = np.zeros((2, size))
        for start in range(0, n, size):
            chunk = tail[:, start:start + size]
            room[:, :chunk.shape[1]] += chunk
        room = np.roll(room, delay, 1)
        wet = irfft(rfft(high(self.send, 110), size) * rfft(room), size)[:, :self.size]
        made = self.dry + wet * self.wet
        made = self._shape(made)
        if not self.is_loop:
            fade = int(3 * RATE)
            made[:, -fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
        return made

    def _shape(self, made):
        """30 Hz altını keser, 2,5 kHz üstünü air kadar açar. Frekansta yapılır ki döngünün dikişi bozulmasın."""
        spectrum = rfft(made)
        hz = np.arange(spectrum.shape[1]) * RATE / self.size
        gain = 1 / (1 + (30 / np.maximum(hz, 1e-3)) ** 6) * (1 + self.air * hz ** 2 / (hz ** 2 + 2500.0 ** 2))
        return irfft(spectrum * gain, self.size)


# --- Besteler -------------------------------------------------------------------------------------------------------

# Ana ezgi: yükselip yarıda kalan bir soru, re'ye ağır ağır inen bir yanıt.
THEME = "A3:1.5 D4:.5 F4 E4 | D4:3 C4:.5 D4:.5 | Bb3:2 D4 C4 | A3:4"
REPLY = "A3:1.5 D4:.5 F4 G4 | A4:2.5 G4:.5 F4 | E4:1.5 F4:.5 D4 C#4 | D4:4"


def menu():
    """Giriş: ateş başında saz, sonra yalnız yaylı ve uzakta koro."""
    p = Piece("menu", 63, 32, room=3.6, wet=.42)
    a = [(1, "D3 A3 D4 F4"), (1, "D3 A3 D4 E4"), (1, "Bb2 F3 Bb3 D4"), (1, "A2 E3 A3 C4"),
         (1, "D3 A3 D4 F4"), (1, "F2 C3 A3 C4"), (1, "G2 D3 Bb3 E4"), (1, "D3 A3 D4 F4")]
    b = [(1, "G2 D3 G3 Bb3"), (1, "D3 A3 D4 F4"), (1, "Eb3 Bb3 Eb4 G4"), (1, "Bb2 F3 Bb3 D4"),
         (1, "G2 D3 Bb3 D4"), (1, "F2 C3 A3 C4"), (1, "Eb3 Bb3 Eb4 G4"), (1, "A2 E3 A3 C#4")]
    walk = [0, 1, 2, 3, 2, 1, 2, 1]
    for bar, rows, force in ((0, a, .5), (8, a, .6), (16, b, .62), (24, a, .48)):
        p.pick(lute, rows, walk, bar, .8, -.22, force)
    pads = [(2, "D2 A2 D3"), (1, "Bb1 F2 D3"), (1, "A1 E2 C3"), (1, "D2 A2 F3"), (1, "F2 C3 A3"), (1, "G2 D3 Bb3"), (1, "D2 A2 F3")]
    lift = [(1, "G2 D3 Bb3 G4"), (1, "D2 A2 F3 F4"), (1, "Eb2 Bb2 G3 G4"), (1, "Bb1 F2 D3 F4"),
            (1, "G2 D3 Bb3 D4"), (1, "F2 C3 A3 C4"), (1, "Eb2 Bb2 G3 Bb3"), (1, "A1 E2 A2 C#4")]
    p.chords(strings, pads, 0, .5, force=.35, attack=1.4)
    p.chords(strings, pads, 8, .75, force=.5, attack=1.0)
    p.chords(strings, lift, 16, 1.0, force=.65, attack=.7)
    p.chords(strings, pads, 24, .55, force=.35, attack=1.0)
    p.line(cello, THEME, 4, .8, .15, force=.6)
    p.line(cello, THEME, 8, 1.0, .15, force=.75)
    p.line(cello, REPLY, 12, 1.0, .15, force=.8)
    p.line(cello, "Bb3:1.5 D4:.5 G4 F4 | F4:2.5 E4:.5 D4 | Eb4:1.5 G4:.5 Bb4 G4 | F4:3 D4 | Bb3:1.5 D4:.5 G4 Bb4 | A4:2.5 G4:.5 F4 "
                  "| G4:1.5 F4:.5 Eb4 D4 | C#4:4", 16, 1.0, .15, force=.88)
    p.line(ney, THEME, 24, .75, .3, 12, 1.4, .5)
    p.line(cello, REPLY, 28, .75, .15, force=.55)
    p.chords(choir, [(2, "D3 A3"), (1, "Bb2 F3"), (1, "A2 E3"), (1, "D3 A3 F4"), (1, "F3 C4"), (1, "G3 Bb3"), (1, "D3 A3")], 8, .5, 1.4, .45, vowel="u")
    p.chords(choir, [(n, " ".join(names.split()[1:])) for n, names in lift], 16, .8, 1.4, .6, vowel="o")
    for bar in range(16, 24):
        p.put(drum(p.dice, .5, 52, 1.8, .3), bar * 4, gain=.7)
    for bar, note in ((0, "D5"), (8, "A4"), (16, "G4"), (24, "D5"), (31, "A4")):
        p.put(bell(p.dice, hertz(note), 6, .35), bar * 4, -.45, .6, 1.5)
    return p, -20


def town():
    """Kasaba: sazın yürüyüşü, bendir ve ney. Re dor; ezgi ana ezginin güneşli hâlidir."""
    p = Piece("town", 88, 48, 3, False, 1.9, .28)
    a = [(1, "D3 A3 D4 F4"), (1, "D3 A3 D4 F4"), (1, "C3 G3 C4 E4"), (1, "C3 G3 C4 E4"), (1, "G2 D3 B3 D4"), (1, "G2 D3 B3 D4"), (1, "A2 E3 A3 C4"), (1, "D3 A3 D4 F4")]
    b = [(1, "F2 C3 A3 C4"), (1, "F2 C3 A3 C4"), (1, "C3 G3 C4 E4"), (1, "C3 G3 C4 E4"), (1, "G2 D3 B3 D4"), (1, "G2 D3 B3 G4"), (1, "A2 E3 A3 C4"), (1, "A2 E3 A3 E4")]
    step = [0, 2, 1, 3, 2, 1]
    for bar, rows, force in ((0, a, .5), (8, a, .6), (16, b, .6), (24, a, .62), (32, b, .6), (40, a, .48)):
        p.pick(lute, rows, step, bar, .85, -.28, force)
        p.chords(strings, [(2, "D2 A2"), (2, "C2 G2"), (2, "G2 D3"), (1, "A2 E3"), (1, "D2 A2")] if rows is a else
                 [(2, "F2 C3"), (2, "C2 G2"), (2, "G2 D3"), (2, "A2 E3")], bar, .5, force=.35, attack=.6, players=3)
    song = "D5:1 F5:.5 E5:.5 D5 | A4:2 C5 | E5:1 G5:.5 F5:.5 E5 | C5:3 | B4:1 D5:.5 C5:.5 B4 | G4:2 B4 | C5 B4:.5 A4:.5 G4 | A4:3"
    close = "D5:1 F5:.5 E5:.5 D5 | A4:2 C5 | E5:1 G5:.5 F5:.5 E5 | C5:2 E5 | D5:1 B4:.5 C5:.5 D5 | B4:2 G4 | A4 C5:.5 B4:.5 C5 | D5:3"
    turn = "A4:1.5 C5:.5 F5 | E5:2 C5 | G4:1.5 C5:.5 E5 | D5:3 | B4:1.5 D5:.5 G5 | F5:1 E5 D5 | C5:1.5 B4:.5 A4 | E4:3"
    p.line(ney, song, 8, .85, .3, force=.62)
    p.line(ney, turn, 16, .85, .3, force=.66)
    p.line(ney, close, 24, .9, .3, force=.7)
    p.line(cello, turn, 32, .7, .1, -12, force=.6)
    p.line(lute, close, 40, 1.0, .25, force=.6)
    for bar, bars in ((8, 32),):
        p.beat_line(lambda f: frame(p.dice, f), "x-----  x--.--", bars, bar, .5, .12)
        p.beat_line(lambda f: frame(p.dice, f, True), "--.-x.  --.-.x", bars, bar, .4, .2)
    return p, -23


def wild_green():
    """Orman ve bozkır: arp, uzun yaylılar, araya giren ney. Boşluk bol."""
    p = Piece("wild_green", 58, 26, 4, False, 4.2, .45)
    rows = [(2, "D2 A2 D3 E4"), (2, "C2 G2 E3 D4"), (2, "G2 D3 B3 A4"), (2, "D2 A2 F3 E4")]
    far = [(2, "Bb1 F2 D3 C4"), (2, "F2 C3 A3 G4"), (2, "G2 D3 Bb3 A4"), (2, "A2 E3 G3 D4")]
    for bar, chosen, force in ((0, rows, .34), (8, far, .42), (16, rows, .38)):
        p.chords(strings, chosen, bar, .8, 1.2, force, attack=2.4, release=2.5)
    harps = [(2, "D3 A3 D4 E4 A4"), (2, "C3 G3 E4 G4 D5"), (2, "G3 B3 D4 A4 B4"), (2, "D3 A3 E4 F4 A4")]
    p.pick(harp, harps, [0, 1, 2, 3, 4, None, None, None, None, None, 3, None, None, None, None, None], 0, .75, -.3, .5, 1.3)
    p.pick(harp, [(2, "Bb2 F3 D4 F4 C5"), (2, "F3 A3 C4 G4 A4"), (2, "G2 D3 Bb3 D4 A4"), (2, "A2 E3 G3 D4 E4")],
           [0, 1, 2, 3, 4, None, 3, None, 2, None, None, None, None, None, 4, None], 8, .75, -.3, .52, 1.3)
    p.pick(harp, harps, [0, None, 2, 3, 4, None, None, None, None, None, None, None, None, None, None, None], 16, .75, -.3, .45, 1.3)
    p.line(ney, "r:2 A4:1.5 D5:.5 | F5:1 E5 D5:2 | r:4 | r:2 B4 A4 | G4:3 A4 | r:4", 2, .75, .35, force=.5, send=1.6)
    p.line(cello, "D4:3 C4 | Bb3:4 | r:1 C4:1.5 A3:.5 G3 | A3:4 | r:1 D4:1.5 Bb3:.5 A3 | G3:3 A3 | E3:4", 8, .75, .1, force=.5, send=1.3)
    p.line(ney, "r:2 A4:1.5 D5:.5 | F5:1 E5 D5 C5 | D5:4", 17, .7, .35, force=.45, send=1.6)
    p.line(harp, "D3 A3 D4 A4 | D5:4", 24, .7, -.2, force=.4)
    return p, -24


def wild_high():
    """Dağ: açık beşliler, soğuk koro, tek tük çan."""
    p = Piece("wild_high", 50, 22, 4, False, 5.5, .55)
    p.chords(strings, [(4, "D2 A2 E3"), (3, "G2 D3 A3"), (3, "Bb1 F2 C3"), (4, "D2 A2 E3"), (3, "C2 G2 D3"), (4, "D2 A2 D3")], 0, .8, 1.1, .36, attack=3, release=3)
    p.chords(strings, [(4, "E5 A5"), (3, "D5 A5"), (3, "C5 F5"), (4, "E5 A5"), (3, "D5 G5"), (4, "D5 A5")], 0, .28, 1.5, .3, attack=4, release=3.5)
    p.chords(choir, [(3, "D3 A3"), (3, "Bb2 F3 C4"), (4, "D3 A3 E4"), (3, "C3 G3 D4"), (3, "D3 A3")], 4, .65, 1.6, .42, vowel="u", attack=2.5, release=3)
    p.line(cello, "A3:2.5 D4:1.5 | F4:1.5 E4:2.5 | D4:4 | r:4 | C4:2.5 D4:1.5 | Bb3:4", 5, .7, .15, force=.5, send=1.6)
    p.line(ney, "A4:3 D5 | E5:4 | r:2 D5 C5 | A4:4", 13, .55, .35, force=.42, send=2)
    for bar, note in ((0, "D5"), (3.5, "A5"), (7, "G5"), (10, "F5"), (12.5, "E5"), (17, "D5"), (18, "A4")):
        p.put(bell(p.dice, hertz(note), 6, .3), bar * 4, p.dice.uniform(-.6, .6), .55, 1.8)
    return p, -24


def wild_waste():
    """Bataklık ve yanardağ: mi bemolün gerginliği, uzakta davul, kayan yaylı."""
    p = Piece("wild_waste", 54, 24, 4, False, 4.0, .42)
    p.chords(strings, [(4, "D2 A2 D3"), (4, "D2 A2 Eb3"), (4, "C2 G2 Eb3"), (4, "D2 Ab2 D3"), (4, "Bb1 F2 D3"), (3, "D2 A2 D3")], 0, 1.0, .9, .42, attack=2.5, release=2.5, bright=.6)
    p.chords(strings, [(4, "Eb4 D4"), (4, "F4 E4"), (4, "Eb4 D4")], 6, .3, 1.5, .35, attack=4, release=3, bright=.7)
    p.line(cello, "D3:3 Eb3 | D3:2.5 C3:1.5 | r:4 | A2:1.5 D3:.5 F3 Eb3 | D3:4 | r:4 | G3:1.5 F3:.5 Eb3:2 | F3:1.5 Eb3:.5 D3:2 | C3:2 Eb3:2 | D3:4",
           3, .9, .1, force=.6, send=1.2)
    p.line(lute, "D3:.5 A3:.5 Eb4 D4:2 | r:4 | D3:.5 Ab3:.5 D4 C4:2 | r:4", 14, .6, -.4, force=.45, send=1.5)
    p.line(ney, "r:1 D4:2 Eb4 | D4:4 | r:1 F4:1.5 Eb4:.5 D4 | D4:4", 18, .5, .4, force=.45, send=1.8)
    for bar in (1, 3, 5, 9, 11, 13, 17, 19, 21):
        p.put(drum(p.dice, .5, 46, 2.2, .4), bar * 4, p.dice.uniform(-.4, .4), .7, 1.6)
        p.put(drum(p.dice, .32, 46, 2.2, .4), bar * 4 + .75, p.dice.uniform(-.4, .4), .6, 1.6)
    return p, -24


def night():
    """Gece: alçak dem, tek tük arp ve çan, uzaktan gelen ana ezgi."""
    p = Piece("night", 48, 20, 4, False, 5.0, .5)
    p.chords(strings, [(4, "D2 A2"), (4, "Bb1 F2 D3"), (4, "G1 D2 Bb2"), (3, "A1 E2 C3"), (4, "D2 A2 D3")], 0, .9, 1, .34, attack=3, release=3, bright=.7)
    p.chords(choir, [(4, "D3 F3"), (4, "Bb2 D3"), (3, "A2 C3"), (3, "D3 A3")], 4, .4, 1.6, .36, vowel="u", attack=3, release=3)
    p.line(harp, "D4:1.5 A4:2.5 | r:4 | F4:1.5 E4:2.5 | r:4 | D4:1.5 Bb4:2.5 | r:4 | A4:1.5 F4:2.5 | r:4 | Bb3:1.5 G4:2.5 | r:4 | D4:1.5 A4:2.5 | r:4 "
                  "| C4:1.5 E4:2.5 | r:4 | A3:1.5 C5:2.5 | D4:1.5 A4:2.5 | r:4 | D4:4", 0, .7, -.3, force=.4, send=1.6)
    p.line(ney, THEME, 9, .6, .35, 0, 2, .42)
    for bar, note in ((2, "D5"), (6, "F5"), (10.5, "D5"), (14, "E5"), (17, "A5")):
        p.put(bell(p.dice, hertz(note), 6, .24), bar * 4, p.dice.uniform(-.6, .6), .5, 2)
    return p, -26


def deep():
    """Mağara ve zindan: ezgi yok; dem, yaklaşan uğultu, akordu bozuk çanlar, fısıltıya yakın koro."""
    p = Piece("deep", 46, 24, 4, False, 6.0, .6)
    p.chords(strings, [(6, "D1 D2 A2"), (6, "D1 D2 Ab2"), (6, "Bb0 Bb1 F2"), (5, "D1 D2 A2")], 0, 1.0, .7, .45, attack=4, release=4, bright=.5)
    p.chords(choir, [(3, "D3 Eb3"), (3, "C3 D3"), (3, "Ab2 D3"), (3, "Bb2 Eb3"), (3, "D3 Eb3")], 4, .45, 1.8, .4, vowel="u", attack=4, release=4)
    p.chords(strings, [(3, "Eb5 D5"), (3, "Ab4 A4"), (3, "D5 Eb5")], 9, .16, 2, .3, attack=5, release=4)
    odd = (1, 1.47, 2.09, 2.56, 3.39, 4.08)
    for bar, note in ((1.5, "D3"), (5, "Ab3"), (8.25, "D3"), (11.5, "Eb3"), (15, "A3"), (18.5, "D3"), (21, "D3")):
        p.put(bell(p.dice, hertz(note), 8, .5, odd, 1.6), bar * 4, p.dice.uniform(-.7, .7), .6, 2)
    for bar in (3, 7.5, 13, 18):
        p.put(swell(p.dice, 5, .3, 90, 700), bar * 4, gain=.8, send=1.5)
        p.put(drum(p.dice, .6, 38, 3.0, .25), bar * 4 + 5 / p.beat, gain=.9, send=1.6)
    p.line(cello, "D2:3 Eb2 | D2:4 | r:4 | F2:2 Eb2:2 | D2:4", 14, .8, 0, 0, 1.4, .5, attack=.5)
    return p, -25


def home():
    """Inner Domain: çan ve koro, ana ezginin aydınlık hâli. Güvenli tek yer olduğu duyulsun."""
    p = Piece("home", 60, 24, 4, True, 5.0, .5)
    rows = [(2, "D3 A3 D4 F#4"), (2, "B2 F#3 D4 E4"), (2, "G2 D3 B3 F#4"), (2, "A2 E3 A3 D4")]
    for bar in (0, 8, 16):
        p.chords(strings, rows, bar, .7, 1.2, .36, attack=2, release=2.2, bright=.8)
        p.chords(choir, [(n, " ".join(names.split()[1:])) for n, names in rows], bar, .55 if bar else .35, 1.5, .42, vowel="u", attack=1.8, release=2.2)
        p.pick(harp, [(2, "D3 A3 D4 F#4 A4"), (2, "B2 F#3 D4 E4 F#4"), (2, "G3 B3 D4 F#4 B4"), (2, "A2 E3 A3 D4 E4")],
               [0, None, 1, None, 2, None, 3, None, 4, None, 3, None, 2, None, None, None], bar, .7, -.25, .42, 1.2)
    song = "A4:1.5 D5:.5 F#5 E5 | D5:3 r | B4:1.5 D5:.5 F#5 E5 | D5:2 B4:2 | B4:1.5 D5:.5 A5 F#5 | E5:3 r | E5:1.5 D5:.5 B4 C#5 | D5:3 r"
    for at, length, name in score(song):
        p.put(bell(p.dice, hertz(name), 4, .42, (1, 2, 3, 4.2), .7), 32 + at, .2, .7, 1.4)
    p.line(ney, song, 16, .6, .3, force=.42, send=1.6)
    return p, -24


def fight():
    """Dövüş: kısa yaylı koşusu, kös ve boru. Frigyen (mi bemol) keskinliği."""
    p = Piece("fight", 138, 40, 4, True, 1.8, .24, 2.0)

    def run(bar, bars, names, force=.75, gain=.9):
        notes = names.split()
        for k in range(bars * 8):
            accent = 1.2 if k % 8 in (0, 3, 6) else .8
            p.put(strings(p.dice, hertz(notes[k % len(notes)]), .13, min(1, force * accent), .012, .09, 3, 2.2), bar * 4 + k * .5, 0, gain * accent, .8, .004)

    d, e, f, c = "D2 D2 D3 D2 D2 Eb3 D2 D3", "Eb2 Eb2 Eb3 Eb2 Eb2 D3 Eb2 Eb3", "F2 F2 F3 F2 F2 Eb3 F2 F3", "C2 C2 C3 C2 C2 Eb3 C2 C3"
    b, g, a = "Bb1 Bb1 Bb2 Bb1 Bb1 D3 Bb1 Bb2", "G1 G1 G2 G1 G1 Bb2 G1 G2", "A1 A1 A2 A1 A1 C#3 A1 A2"
    for bar, names in enumerate([d, d, e, d, d, d, f, e] + [d, d, e, d, b, c, d, d] + [g, g, b, b, e, e, a, a] + [d, d, f, e, d, d, b, a]):
        run(bar + (8 if bar >= 24 else 0), 1, names)
    # 24-31: koşu susar, davul ve dem kalır; döngü nefes alır.
    p.chords(strings, [(4, "D2 A2 D3"), (2, "Eb2 Bb2 G3"), (2, "A1 E2 C#3")], 24, 1.2, 1, .7, attack=.4)
    p.beat_line(lambda x: drum(p.dice, x, 56, 1.1), "X--x--X-  X--x-xx-", 24, 0, .7)
    p.beat_line(lambda x: drum(p.dice, x, 56, 1.1), "X-------  x-----x-", 6, 24, .85)
    p.beat_line(lambda x: drum(p.dice, x, 56, 1.1), "X-x-x-x-  XxXxXXXX", 2, 30, .85)
    p.beat_line(lambda x: drum(p.dice, x, 56, 1.1), "X--x--X-  X--x-xx-", 8, 32, .75)
    p.beat_line(lambda x: drum(p.dice, x, 104, .5, 1.3, .7), "--.-x-.-  --.-x-xx", 40, 0, .5, .35)
    p.beat_line(lambda x: frame(p.dice, x, True), ".x.. x.x.", 24, 8, .45, -.4)
    horn = "D3:3 F3:.5 Eb3:.5 | D3:4 | A2:1.5 D3:.5 F3 Eb3 | D3:3 r | Bb2:1.5 D3:.5 F3 D3 | Eb3:2 C3:2 | D3:4 | r:4"
    p.line(brass, horn, 8, 1.0, -.1, force=.8)
    rise = "G3:1.5 Bb3:.5 D4:2 | D4:1 C4 Bb3 A3 | Bb3:1.5 D4:.5 F4:2 | F4 Eb4 D4 C4 | Eb4:1.5 G4:.5 Bb4:2 | Bb4 A4 G4 F4 | E4:4 | C#4:4"
    for shift, gain in ((0, 1.0), (-12, .6)):
        p.line(strings, rise, 16, gain * 1.3, .1, shift, force=.9, attack=.05, release=.2)
    p.line(brass, "A2:1.5 D3:.5 F3 E3 | D3:3 C3:.5 D3:.5 | F3:2 Eb3:2 | Eb3:2 G3:2 | A3:1.5 D4:.5 F4 E4 | D4:4 | D4:2 Bb3:2 | A3:4", 32, 1.0, -.1, force=.9)
    for bar in (0, 8, 16, 24, 32):
        p.put(swell(p.dice, 1.6, .5, 400, 6000), bar * 4 - 1.6 / p.beat, gain=.7)
        p.put(drum(p.dice, 1, 46, 2.4, .8), bar * 4, gain=1.0, send=1.4)
    return p, -19


def boss():
    """Efsanevi düşman: ağır kös, koro ve ana ezginin borulardaki gölgesi."""
    p = Piece("boss", 104, 40, 4, True, 2.8, .34, 1.8)
    rows = [(2, "D3 A3 D4 F4"), (1, "Bb2 F3 Bb3 D4"), (1, "A2 E3 A3 C#4")]
    dark = [(1, "D3 A3 D4 F4"), (1, "Eb3 Bb3 Eb4 G4"), (1, "D3 A3 D4 F4"), (1, "C3 G3 C4 Eb4")]
    lift = [(1, "G3 Bb3 D4 G4"), (1, "D3 A3 D4 F4"), (1, "Eb3 Bb3 Eb4 G4"), (1, "Bb2 F3 Bb3 F4"), (1, "G3 Bb3 D4 G4"), (1, "F3 A3 C4 F4"), (1, "Eb3 Bb3 Eb4 G4"), (1, "A2 E3 C#4 E4")]

    def pulse(bar, rows_, force=.8):
        for bars, names in rows_:
            root = pitch(names.split()[0]) - 12
            for k in range(bars * 8):
                # 3+3+2: ağır ama aksak.
                accent = 1.2 if k % 8 in (0, 3, 6) else .7
                note = root + (12 if k % 8 in (3, 6) else 0)
                p.put(strings(p.dice, hertz(note), .2, min(1, force * accent), .015, .14, 3, 1.9), bar * 4 + k * .5, 0, accent, .8, .005)
            bar += bars

    pulse(0, dark * 2)
    pulse(8, rows * 2)
    pulse(16, lift, .85)
    pulse(32, rows + dark, .9)
    p.chords(choir, dark * 2, 0, .8, 1.2, .7, vowel="o", attack=.35, release=.6)
    p.chords(choir, rows * 2, 8, .9, 1.2, .8, vowel="a", attack=.3, release=.6)
    p.chords(choir, lift, 16, 1.1, 1.2, .9, vowel="a", attack=.25, release=.6)
    p.chords(choir, [(4, "D3 Eb3 A3"), (4, "C3 D3 Ab3")], 24, .7, 1.6, .5, vowel="u", attack=2, release=1.5)
    p.chords(choir, rows + dark, 32, 1.1, 1.2, .9, vowel="a", attack=.25, release=.6)
    p.chords(strings, [(4, "D2 A2 Eb3"), (4, "D2 Ab2 D3")], 24, 1.2, 1, .6, attack=1)
    p.line(brass, THEME, 8, 1.1, -.1, -12, force=.85)
    p.line(brass, "A3:1.5 D4:.5 F4 G4 | A4:2.5 G4:.5 F4 | F4:1.5 G4:.5 F4 D4 | C#4:4", 12, 1.1, -.1, -12, force=.9)
    p.line(strings, "Bb4:1.5 D5:.5 G5 F5 | F5:2.5 E5:.5 D5 | Eb5:1.5 G5:.5 Bb5 G5 | F5:3 D5 | Bb4:1.5 D5:.5 G5 Bb5 | A5:2.5 G5:.5 F5 | G5:1.5 F5:.5 Eb5 D5 | C#5:4",
           16, .9, .1, force=.9, attack=.08, release=.25)
    p.line(cello, "A2:1.5 D3:.5 F3 Eb3 | D3:4 | r:4 | D3:1.5 Eb3:.5 D3 C3 | Ab2:4 | r:4", 25, 1.0, .1, force=.8)
    for shift in (0, -12):
        p.line(brass, THEME, 32, .9, -.1, shift, force=.95)
    p.line(brass, "D4:2 F4:2 | G4:2 Eb4:2 | A3:1.5 D4:.5 F4 E4 | Eb4:2 C4:2", 36, 1.0, -.1, force=.95)
    p.beat_line(lambda x: drum(p.dice, x, 54, 1.7), "X--x--x-  X--x--xx", 24, 0, .8)
    p.beat_line(lambda x: drum(p.dice, x, 54, 2.0), "X-------  --------", 6, 24, 1.0)
    p.beat_line(lambda x: drum(p.dice, x, 54, 1.7), "X-x-X-x-  XxXxXXXX", 2, 30, .9)
    p.beat_line(lambda x: drum(p.dice, x, 54, 1.7), "X--x--x-  X--x--xx", 8, 32, .85)
    p.beat_line(lambda x: drum(p.dice, x, 96, .6, 1.2, .7), "--x-x--x", 24, 0, .5, .35)
    p.beat_line(lambda x: drum(p.dice, x, 96, .6, 1.2, .7), "--x-x--x", 8, 32, .55, .35)
    for bar in (0, 8, 16, 24, 32):
        p.put(swell(p.dice, 2.2, .5, 300, 5000), bar * 4 - 2.2 / p.beat, gain=.7)
        p.put(drum(p.dice, 1, 42, 3.2, .8), bar * 4, gain=1.1, send=1.5)
        p.put(bell(p.dice, hertz("D3"), 7, .5, decay=1.3), bar * 4, -.2, .6, 1.5)
    return p, -18


def fall():
    """Yere düşünce bir kez çalınan kısa ağıt: ana ezginin sönen yanıtı."""
    p = Piece("fall", 56, 2, 4, False, 4.5, .5)
    p.put(drum(p.dice, .8, 40, 3.0, .4), 0, gain=.9, send=1.5)
    p.put(bell(p.dice, hertz("D3"), 7, .5, decay=1.4), 0, 0, .7, 1.5)
    p.chords(strings, [(1, "D2 A2 F3"), (1, "D2 A2 D3")], 0, .9, 1.2, .5, attack=.3, release=2.5)
    p.line(cello, "F4:1.5 E4:.5 D4 C4 | D4:4", 0, .9, .1, -12, 1.4, .65)
    p.chords(choir, [(1, "D3 F3"), (1, "D3 A3")], 0, .4, 1.6, .4, vowel="u", attack=.8, release=2.5)
    return p, -21


PIECES = {f.__name__: f for f in (menu, town, wild_green, wild_high, wild_waste, night, deep, home, fight, boss, fall)}


def loudness(path):
    said = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
    return float(said.rsplit("I:", 1)[1].split("LUFS")[0])


def make(name):
    piece, target = PIECES[name]()
    sound = piece.finish()
    raw = OUT / f"mus_{name}.tmp.wav"
    ogg = OUT / f"mus_{name}.ogg"

    def encode(data, *options):
        feed = ["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", *options]
        subprocess.run(feed, input=data.T.astype("<f4").tobytes(), check=True)

    sound /= np.abs(sound).max()
    try:
        encode(sound, "-c:a", "pcm_f32le", str(raw))
        sound *= 10 ** ((target - loudness(str(raw))) / 20)
    finally:
        raw.unlink(missing_ok=True)
    # Yalnızca tepeleri yuvarlar; .7'nin altı olduğu gibi kalır.
    over = np.abs(sound) > .7
    sound[over] = np.sign(sound[over]) * (.7 + .18 * np.tanh((np.abs(sound[over]) - .7) / .18))
    encode(sound, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "4", str(ogg))
    return f"{name}: {sound.shape[1] / RATE:.1f} sn, {ogg.stat().st_size / 1e6:.2f} MB, tepeye değen %{over.mean() * 100:.2f}"


if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:
        for line in pool.map(make, sys.argv[1:] or PIECES):
            print(line, flush=True)
