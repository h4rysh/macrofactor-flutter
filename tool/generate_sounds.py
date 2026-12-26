#!/usr/bin/env python3
"""Generate Sique's 13 Precision Tactile Instrument WAV assets.

Pure Python stdlib (no numpy/scipy needed). Outputs 44.1 kHz 16-bit mono PCM
WAV files directly to android/app/src/main/res/raw/sique_*.wav with smooth
cosine fade-in/fade-out envelopes and zero DC offset.
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 44100
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "android",
    "app",
    "src",
    "main",
    "res",
    "raw",
)


def write_wav(name: str, samples: list[float], target_peak: float) -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    # Remove DC offset
    mean = sum(samples) / len(samples) if samples else 0.0
    centered = [s - mean for s in samples]

    # Smooth 2.5ms cosine fade-in / fade-out to prevent clicks
    fade_n = min(int(SAMPLE_RATE * 0.0025), len(centered) // 4)
    for i in range(fade_n):
        w = 0.5 * (1.0 - math.cos(math.pi * i / fade_n))
        centered[i] *= w
        centered[-1 - i] *= w

    # Peak normalize to tasteful target peak
    peak = max((abs(s) for s in centered), default=1.0)
    scale = (target_peak / peak) if peak > 1e-9 else 0.0

    path = os.path.join(OUT_DIR, f"{name}.wav")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in centered:
            val = max(-1.0, min(1.0, s * scale))
            frames.extend(struct.pack("<h", int(round(val * 32767.0))))
        wf.writeframes(frames)
    return os.path.getsize(path)


def make_buffer(duration_ms: float) -> list[float]:
    return [0.0] * max(1, int(round(SAMPLE_RATE * duration_ms / 1000.0)))


def gen_detent() -> list[float]:
    # ~14ms ultra-short damped ceramic/wood micro-tick
    buf = make_buffer(14.0)
    rng = random.Random(101)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        imp = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0009) * 0.35
        m1 = math.sin(2.0 * math.pi * 1850.0 * t) * math.exp(-t / 0.0028)
        m2 = math.sin(2.0 * math.pi * 3400.0 * t) * math.exp(-t / 0.0017) * 0.45
        buf[i] = imp + m1 + m2
    return buf


def gen_tick() -> list[float]:
    # ~22ms crisp tactile tap for steppers, chips, segments
    buf = make_buffer(22.0)
    rng = random.Random(102)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        trans = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0012) * 0.25
        m1 = math.sin(2.0 * math.pi * 1200.0 * t) * math.exp(-t / 0.0055)
        m2 = math.sin(2.0 * math.pi * 2600.0 * t) * math.exp(-t / 0.0030) * 0.40
        buf[i] = trans + m1 + m2
    return buf


def gen_nav() -> list[float]:
    # ~32ms subtle low-mid muted glass tap (680 -> 540 Hz)
    buf = make_buffer(32.0)
    phase = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        freq = 540.0 + (680.0 - 540.0) * math.exp(-t / 0.012)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = math.exp(-t / 0.010)
        buf[i] = math.sin(phase) * env + 0.18 * math.sin(phase * 2.0) * math.exp(-t / 0.005)
    return buf


def gen_sheet_open() -> list[float]:
    # ~58ms airy upward ceramic/silk brush + 520 -> 880 Hz whisper sine
    buf = make_buffer(58.0)
    rng = random.Random(104)
    phase = 0.0
    lp = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        u = i / max(1, len(buf) - 1)
        freq = 520.0 + (880.0 - 520.0) * (u ** 0.7)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        swell = math.sin(math.pi * u) ** 1.4
        # Soft pink-ish filtered noise
        raw = rng.uniform(-1.0, 1.0)
        lp = lp + 0.12 * (raw - lp)
        buf[i] = (math.sin(phase) * 0.65 + lp * 0.55) * swell
    return buf


def gen_sheet_close() -> list[float]:
    # ~48ms soft downward settle (720 -> 420 Hz)
    buf = make_buffer(48.0)
    phase = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        u = i / max(1, len(buf) - 1)
        freq = 420.0 + (720.0 - 420.0) * ((1.0 - u) ** 1.2)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = math.sin(math.pi * u) * math.exp(-t / 0.024)
        buf[i] = math.sin(phase) * env + 0.12 * math.sin(phase * 1.5) * env
    return buf


def gen_log_food() -> list[float]:
    # ~78ms tactile ceramic pop (660 -> 990 Hz) + subtle 1320 Hz shimmer tail
    buf = make_buffer(78.0)
    phase = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        freq = 990.0 - (990.0 - 660.0) * math.exp(-t / 0.011)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        pop = math.sin(phase) * math.exp(-t / 0.022)
        shimmer = math.sin(2.0 * math.pi * 1320.0 * t) * math.exp(-t / 0.032) * 0.24
        buf[i] = pop + shimmer
    return buf


def gen_water_drop() -> list[float]:
    # ~90ms authentic damped water droplet (exponential chirp 580 -> 1420 Hz)
    buf = make_buffer(90.0)
    phase = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        u = min(1.0, t / 0.055)
        freq = 580.0 * ((1420.0 / 580.0) ** (u ** 0.75))
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        attack = 1.0 - math.exp(-t / 0.004)
        decay = math.exp(-t / 0.026)
        buf[i] = math.sin(phase) * attack * decay
    return buf


def gen_barcode_lock() -> list[float]:
    # ~95ms precision optical scanner double-chirp: 35ms @ 1760, 12ms gap, 45ms @ 2349
    buf = make_buffer(95.0)
    for i in range(len(buf)):
        t_ms = i * 1000.0 / SAMPLE_RATE
        if t_ms < 35.0:
            u = t_ms / 35.0
            env = math.sin(math.pi * u) ** 0.55
            buf[i] = math.sin(2.0 * math.pi * 1760.0 * (t_ms / 1000.0)) * env * 0.85
        elif 47.0 <= t_ms < 92.0:
            u = (t_ms - 47.0) / 45.0
            env = (math.sin(math.pi * u) ** 0.45) * math.exp(-u * 0.8)
            buf[i] = math.sin(2.0 * math.pi * 2349.32 * ((t_ms - 47.0) / 1000.0)) * env
    return buf


def gen_weight_settle() -> list[float]:
    # ~125ms grounded two-note harmonic settle (D5 587.33 -> A5 880)
    buf = make_buffer(125.0)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        s = 0.0
        # Note 1: D5 at 0ms
        e1 = (1.0 - math.exp(-t / 0.003)) * math.exp(-t / 0.048)
        s += (math.sin(2.0 * math.pi * 587.33 * t) + 0.18 * math.sin(2.0 * math.pi * 1174.66 * t)) * e1 * 0.72
        # Note 2: A5 at 42ms
        if t >= 0.042:
            t2 = t - 0.042
            e2 = (1.0 - math.exp(-t2 / 0.003)) * math.exp(-t2 / 0.045)
            s += (math.sin(2.0 * math.pi * 880.0 * t2) + 0.14 * math.sin(2.0 * math.pi * 1760.0 * t2)) * e2
        buf[i] = s
    return buf


def gen_theme_wipe() -> list[float]:
    # ~135ms silky airy shimmer sweep with soft C5 & G5 harmonics
    buf = make_buffer(135.0)
    rng = random.Random(110)
    lp1 = 0.0
    lp2 = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        u = i / max(1, len(buf) - 1)
        swell = math.sin(math.pi * u) ** 1.3
        # Gentle band-passed air noise
        raw = rng.uniform(-1.0, 1.0)
        lp1 = lp1 + 0.08 * (raw - lp1)
        lp2 = lp2 + 0.02 * (raw - lp2)
        air = (lp1 - lp2) * 1.6
        h1 = math.sin(2.0 * math.pi * 523.25 * t) * 0.30
        h2 = math.sin(2.0 * math.pi * 783.99 * t) * 0.22 * (0.4 + 0.6 * u)
        buf[i] = (air * 0.55 + h1 + h2) * swell
    return buf


def gen_delete_undo() -> list[float]:
    # ~75ms muted low acoustic thud (210 -> 115 Hz)
    buf = make_buffer(75.0)
    phase = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        freq = 115.0 + (210.0 - 115.0) * math.exp(-t / 0.018)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = (1.0 - math.exp(-t / 0.003)) * math.exp(-t / 0.022)
        buf[i] = math.sin(phase) * env
    return buf


def gen_error_knock() -> list[float]:
    # ~105ms gentle muted wooden double-knock (280 Hz & 220 Hz)
    buf = make_buffer(105.0)
    for i in range(len(buf)):
        t_ms = i * 1000.0 / SAMPLE_RATE
        s = 0.0
        if t_ms < 30.0:
            t = t_ms / 1000.0
            env = (1.0 - math.exp(-t / 0.002)) * math.exp(-t / 0.009)
            s += (math.sin(2.0 * math.pi * 280.0 * t) + 0.25 * math.sin(2.0 * math.pi * 560.0 * t)) * env
        elif 46.0 <= t_ms < 100.0:
            t = (t_ms - 46.0) / 1000.0
            env = (1.0 - math.exp(-t / 0.002)) * math.exp(-t / 0.011)
            s += (math.sin(2.0 * math.pi * 220.0 * t) + 0.22 * math.sin(2.0 * math.pi * 440.0 * t)) * env * 0.92
        buf[i] = s
    return buf


def gen_milestone() -> list[float]:
    # ~340ms warm 3-note acoustic marimba/bell bloom (C5, E5, G5 + quiet C6)
    buf = make_buffer(340.0)
    notes = [
        (0.000, 523.25, 0.78, 0.095),
        (0.070, 659.25, 0.86, 0.105),
        (0.140, 783.99, 0.95, 0.130),
        (0.140, 1046.50, 0.28, 0.115),
    ]
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        s = 0.0
        for onset, freq, amp, tau in notes:
            if t >= onset:
                dt = t - onset
                env = (1.0 - math.exp(-dt / 0.0035)) * math.exp(-dt / tau)
                tone = math.sin(2.0 * math.pi * freq * dt)
                warm = 0.12 * math.sin(2.0 * math.pi * freq * 2.0 * dt) * math.exp(-dt / (tau * 0.45))
                s += (tone + warm) * env * amp
        buf[i] = s
    return buf


def main() -> None:
    specs = [
        ("sique_detent", gen_detent, 0.38),
        ("sique_tick", gen_tick, 0.45),
        ("sique_nav", gen_nav, 0.40),
        ("sique_sheet_open", gen_sheet_open, 0.38),
        ("sique_sheet_close", gen_sheet_close, 0.36),
        ("sique_log_food", gen_log_food, 0.55),
        ("sique_water_drop", gen_water_drop, 0.52),
        ("sique_barcode_lock", gen_barcode_lock, 0.50),
        ("sique_weight_settle", gen_weight_settle, 0.55),
        ("sique_theme_wipe", gen_theme_wipe, 0.42),
        ("sique_delete_undo", gen_delete_undo, 0.48),
        ("sique_error_knock", gen_error_knock, 0.48),
        ("sique_milestone", gen_milestone, 0.62),
    ]
    total = 0
    for name, fn, peak in specs:
        size = write_wav(name, fn(), peak)
        total += size
        print(f"  {name}.wav: {size:,} bytes")
    print(f"Total: {len(specs)} files, {total:,} bytes ({total / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
