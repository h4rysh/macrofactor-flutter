#!/usr/bin/env python3
"""Generate Sique's 12 Precision Tactile Instrument WAV assets (48 kHz).

Pure Python stdlib (no numpy/scipy needed). Outputs 48 kHz 16-bit mono PCM WAV
files directly to android/app/src/main/res/raw/sique_*.wav with:
- Unified C Major / A Minor pentatonic pitch palette
- Per-cue attack shaping (preserves percussive transients)
- Missing-fundamental upper harmonics & physical contact transients for
  smartphone micro-speaker audibility
- Post-window 1-pole DC blocker (R=0.995) + final 0.4ms edge taper
- IEC 61672 A-weighted active-RMS calibration with -1.5 dBFS peak ceiling
"""

import cmath
import math
import os
import random
import struct
import wave

SAMPLE_RATE = 48000
MAX_PEAK_LINEAR = 10.0 ** (-1.5 / 20.0)  # -1.5 dBFS true-peak ceiling
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "android",
    "app",
    "src",
    "main",
    "res",
    "raw",
)

# Unified C Major / A Minor Pentatonic frequency palette (Hz)
C5 = 523.25
D5 = 587.33
E5 = 659.25
G5 = 783.99
A5 = 880.00
C6 = 1046.50
E6 = 1318.51
G6 = 1567.98


def dc_block(samples: list[float], r: float = 0.995) -> list[float]:
    """1-pole high-pass DC blocker removing residual offset post-windowing."""
    out = [0.0] * len(samples)
    x_prev = 0.0
    y_prev = 0.0
    for i, x in enumerate(samples):
        y = x - x_prev + r * y_prev
        out[i] = y
        x_prev = x
        y_prev = y
    # Remove any tiny remaining mean
    mean = sum(out) / len(out) if out else 0.0
    return [s - mean for s in out]


def apply_attack_and_release(
    samples: list[float],
    attack_ms: float,
    release_ms: float = 3.0,
) -> list[float]:
    out = list(samples)
    n = len(out)
    a_n = min(max(1, int(SAMPLE_RATE * attack_ms / 1000.0)), n // 3)
    r_n = min(max(1, int(SAMPLE_RATE * release_ms / 1000.0)), n // 3)
    for i in range(a_n):
        w = 0.5 * (1.0 - math.cos(math.pi * i / a_n))
        out[i] *= w
    for i in range(r_n):
        w = 0.5 * (1.0 - math.cos(math.pi * i / r_n))
        out[-1 - i] *= w
    return out


def a_weight_linear(freq: float) -> float:
    """IEC 61672 A-weighting linear magnitude at frequency freq (Hz)."""
    if freq <= 0.0:
        return 0.0
    f2 = freq * freq
    num = (12194.0 ** 2) * (f2 * f2)
    den = (
        (f2 + 20.6 ** 2)
        * math.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))
        * (f2 + 12194.0 ** 2)
    )
    ra = num / den
    # Normalize to 0 dB at 1 kHz (+2.0 dB offset = 1.2589)
    return ra * (10.0 ** (2.0 / 20.0))


def phone_speaker_weight(freq: float) -> float:
    """Typical smartphone micro-speaker 12 dB/oct high-pass below 400 Hz."""
    if freq <= 0.0:
        return 0.0
    ratio = 400.0 / freq
    return 1.0 / math.sqrt(1.0 + ratio ** 4)


def measure_acoustic_metrics(samples: list[float]) -> tuple[float, float, float, float, float]:
    """Return (peak_dbfs, rms_dbfs, a_weighted_dba, phone_spk_db, dc_offset)."""
    n = len(samples)
    if n == 0:
        return (-120.0, -120.0, -120.0, -120.0, 0.0)
    peak = max(abs(s) for s in samples)
    mean = sum(samples) / n
    rms_sq = sum(s * s for s in samples) / n

    # Zero-pad to power of 2 / fixed resolution DFT bins for short cues
    m = max(512, 1 << (n - 1).bit_length())
    # Coherent Hann-free rectangular energy spectrum (Parseval's theorem)
    # Using direct DFT over <= 2048-point downsampled or exact bins up to 8 kHz
    # For speed in pure Python, evaluate on a 512-point stride when n > 2048.
    if n <= 2048:
        eval_sig = samples
        eval_sr = SAMPLE_RATE
    else:
        step = max(1, n // 2048)
        eval_sig = samples[::step]
        eval_sr = SAMPLE_RATE / step

    L = len(eval_sig)
    # Fast enough for 12 cues: compute power at bins up to Nyquist (<= 160 bins)
    a_pow = 0.0
    p_pow = 0.0
    total_pow = 0.0
    k_max = min(L // 2, int(L * 8000.0 / eval_sr))
    stride = 1 if L <= 1024 else 2
    for k in range(1, k_max + 1, stride):
        freq = k * eval_sr / L
        w_angle = -2.0 * math.pi * k / L
        rot = cmath.exp(1j * w_angle)
        cur = 1.0 + 0j
        acc = 0j
        for x in eval_sig:
            acc += x * cur
            cur *= rot
        mag2 = (acc.real * acc.real + acc.imag * acc.imag) * 2.0 / (L * L)
        aw = a_weight_linear(freq)
        pw = phone_speaker_weight(freq)
        total_pow += mag2
        a_pow += mag2 * (aw * aw)
        p_pow += mag2 * (aw * aw * pw * pw)

    # Scale relative to exact time-domain RMS squared so Parseval matches 100%
    if total_pow > 1e-18:
        scale_fix = rms_sq / total_pow
        a_pow *= scale_fix
        p_pow *= scale_fix

    def db(val: float) -> float:
        return 20.0 * math.log10(max(val, 1e-9))

    return (
        db(peak),
        db(math.sqrt(rms_sq)),
        db(math.sqrt(a_pow)),
        db(math.sqrt(p_pow)),
        mean,
    )


def write_wav_calibrated(
    name: str,
    samples: list[float],
    target_dba: float,
    attack_ms: float,
    release_ms: float = 3.0,
) -> tuple[int, float, float, float, float, float]:
    os.makedirs(OUT_DIR, exist_ok=True)
    # 1. Per-cue attack/release windowing
    shaped = apply_attack_and_release(samples, attack_ms=attack_ms, release_ms=release_ms)
    # 2. Post-window DC blocker + tiny 0.4ms edge taper to guarantee zero click/DC
    cleaned = dc_block(shaped)
    cleaned = apply_attack_and_release(cleaned, attack_ms=0.35, release_ms=0.45)

    # 3. Calibrate gain to target IEC A-weighted RMS (dBA)
    _, _, cur_dba, _, _ = measure_acoustic_metrics(cleaned)
    gain = 10.0 ** ((target_dba - cur_dba) / 20.0)
    peak_after = max((abs(s) for s in cleaned), default=0.0) * gain
    if peak_after > MAX_PEAK_LINEAR:
        gain *= MAX_PEAK_LINEAR / peak_after

    scaled = [max(-1.0, min(1.0, s * gain)) for s in cleaned]
    peak_db, rms_db, a_db, spk_db, dc = measure_acoustic_metrics(scaled)

    path = os.path.join(OUT_DIR, f"{name}.wav")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in scaled:
            frames.extend(struct.pack("<h", int(round(s * 32767.0))))
        wf.writeframes(frames)
    return (os.path.getsize(path), peak_db, rms_db, a_db, spk_db, dc)


def make_buffer(duration_ms: float) -> list[float]:
    return [0.0] * max(1, int(round(SAMPLE_RATE * duration_ms / 1000.0)))


def gen_detent() -> list[float]:
    # 14ms ultra-crisp damped ceramic/wood micro-tick
    buf = make_buffer(14.0)
    rng = random.Random(201)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        imp = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0008) * 0.45
        m1 = math.sin(2.0 * math.pi * 1850.0 * t) * math.exp(-t / 0.0028)
        m2 = math.sin(2.0 * math.pi * 3400.0 * t) * math.exp(-t / 0.0017) * 0.42
        buf[i] = imp + m1 + m2
    return buf


def gen_tick() -> list[float]:
    # 22ms crisp tactile tap tuned to E6
    buf = make_buffer(22.0)
    rng = random.Random(202)
    lp = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        raw = rng.uniform(-1.0, 1.0)
        lp = lp + 0.35 * (raw - lp)
        trans = lp * math.exp(-t / 0.0013) * 0.45
        m1 = math.sin(2.0 * math.pi * E6 * t) * math.exp(-t / 0.0052)
        m2 = math.sin(2.0 * math.pi * (E6 * 2.0) * t) * math.exp(-t / 0.0028) * 0.36
        buf[i] = trans + m1 + m2
    return buf


def gen_nav() -> list[float]:
    # 32ms muted glass tap: G5 -> E5
    buf = make_buffer(32.0)
    phase = 0.0
    rng = random.Random(203)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        freq = E5 + (G5 - E5) * math.exp(-t / 0.011)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        click = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0010) * 0.16
        env = math.exp(-t / 0.010)
        buf[i] = math.sin(phase) * env + 0.22 * math.sin(phase * 2.0) * math.exp(-t / 0.005) + click
    return buf


def gen_sheet_open() -> list[float]:
    # 58ms airy upward silk brush + soft C5 -> G5 whisper
    buf = make_buffer(58.0)
    rng = random.Random(204)
    phase = 0.0
    lp = 0.0
    for i in range(len(buf)):
        u = i / max(1, len(buf) - 1)
        freq = C5 + (G5 - C5) * (u ** 0.72)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        swell = math.sin(math.pi * u) ** 1.35
        raw = rng.uniform(-1.0, 1.0)
        lp = lp + 0.14 * (raw - lp)
        buf[i] = (math.sin(phase) * 0.65 + lp * 0.55) * swell
    return buf


def gen_sheet_close() -> list[float]:
    # 48ms soft downward settle: G5 -> E5 + soft felt transient
    buf = make_buffer(48.0)
    phase = 0.0
    rng = random.Random(205)
    lp = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        u = i / max(1, len(buf) - 1)
        freq = E5 + (G5 - E5) * ((1.0 - u) ** 1.2)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = math.sin(math.pi * u) * math.exp(-t / 0.024)
        lp = lp + 0.20 * (rng.uniform(-1.0, 1.0) - lp)
        felt = lp * math.exp(-t / 0.0022) * 0.22
        buf[i] = math.sin(phase) * env + 0.18 * math.sin(phase * 2.0) * env + felt
    return buf


def gen_log_food() -> list[float]:
    # 78ms tactile ceramic pop (E5 -> C6) + 1.5ms click + subtle G6 shimmer
    buf = make_buffer(78.0)
    phase = 0.0
    rng = random.Random(206)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        freq = C6 - (C6 - E5) * math.exp(-t / 0.011)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        click = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0012) * 0.28
        pop = math.sin(phase) * math.exp(-t / 0.022)
        shimmer = math.sin(2.0 * math.pi * G6 * t) * math.exp(-t / 0.028) * 0.20
        buf[i] = click + pop + shimmer
    return buf


def gen_barcode_lock() -> list[float]:
    # 88ms refined optical double-chirp: C6 (32ms) -> 10ms gap -> G6 (42ms)
    buf = make_buffer(88.0)
    rng = random.Random(207)
    for i in range(len(buf)):
        t_ms = i * 1000.0 / SAMPLE_RATE
        if t_ms < 32.0:
            t = t_ms / 1000.0
            env = (1.0 - math.exp(-t / 0.0012)) * math.exp(-t / 0.018)
            click = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0008) * 0.18
            buf[i] = (math.sin(2.0 * math.pi * C6 * t) * 0.85 + click) * env
        elif 42.0 <= t_ms < 84.0:
            t = (t_ms - 42.0) / 1000.0
            env = (1.0 - math.exp(-t / 0.0012)) * math.exp(-t / 0.018)
            click = rng.uniform(-1.0, 1.0) * math.exp(-t / 0.0008) * 0.16
            buf[i] = (math.sin(2.0 * math.pi * G6 * t) + click) * env
    return buf


def gen_weight_settle() -> list[float]:
    # 125ms grounded C-pentatonic settle: G5 -> C6 with felt-mallet attack
    buf = make_buffer(125.0)
    rng = random.Random(208)
    lp = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        raw = rng.uniform(-1.0, 1.0)
        lp = lp + 0.18 * (raw - lp)
        s = 0.0
        # Note 1: G5 at 0ms
        e1 = (1.0 - math.exp(-t / 0.0025)) * math.exp(-t / 0.048)
        m1 = lp * math.exp(-t / 0.0022) * 0.20
        s += (math.sin(2.0 * math.pi * G5 * t) + 0.18 * math.sin(2.0 * math.pi * G5 * 2.0 * t)) * e1 * 0.72 + m1
        # Note 2: C6 at 42ms
        if t >= 0.042:
            t2 = t - 0.042
            e2 = (1.0 - math.exp(-t2 / 0.0025)) * math.exp(-t2 / 0.046)
            m2 = lp * math.exp(-t2 / 0.0022) * 0.18
            s += (math.sin(2.0 * math.pi * C6 * t2) + 0.14 * math.sin(2.0 * math.pi * C6 * 2.0 * t2)) * e2 + m2
        buf[i] = s
    return buf


def gen_theme_wipe() -> list[float]:
    # 135ms silky airy shimmer sweep with soft C5 & G5 harmonics
    buf = make_buffer(135.0)
    rng = random.Random(209)
    lp1 = 0.0
    lp2 = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        u = i / max(1, len(buf) - 1)
        swell = math.sin(math.pi * u) ** 1.3
        raw = rng.uniform(-1.0, 1.0)
        lp1 = lp1 + 0.09 * (raw - lp1)
        lp2 = lp2 + 0.02 * (raw - lp2)
        air = (lp1 - lp2) * 1.8
        h1 = math.sin(2.0 * math.pi * C5 * t) * 0.28
        h2 = math.sin(2.0 * math.pi * G5 * t) * 0.24 * (0.4 + 0.6 * u)
        buf[i] = (air * 0.55 + h1 + h2) * swell
    return buf


def gen_delete_undo() -> list[float]:
    # 78ms missing-fundamental thud: warm 210->115Hz + 2nd/3rd harmonics + woody transient
    buf = make_buffer(78.0)
    phase = 0.0
    rng = random.Random(210)
    lp1 = 0.0
    lp2 = 0.0
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        freq = 115.0 + (210.0 - 115.0) * math.exp(-t / 0.018)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = (1.0 - math.exp(-t / 0.0018)) * math.exp(-t / 0.024)
        # Missing-fundamental overtones for micro-speaker audibility
        body = (
            math.sin(phase) * 0.45
            + math.sin(phase * 2.0) * 0.58 * math.exp(-t / 0.022)
            + math.sin(phase * 3.0) * 0.42 * math.exp(-t / 0.016)
        ) * env
        # Band-passed woody 650-950 Hz impact transient (~4ms)
        raw = rng.uniform(-1.0, 1.0)
        lp1 = lp1 + 0.16 * (raw - lp1)
        lp2 = lp2 + 0.04 * (raw - lp2)
        wood = (lp1 - lp2) * math.exp(-t / 0.0036) * 2.0
        buf[i] = body + wood
    return buf


def gen_error_knock() -> list[float]:
    # 105ms muted wooden double-knock (D4 293.66 & A3 220) + 2nd/3rd harmonics + knock transient
    buf = make_buffer(105.0)
    rng = random.Random(211)
    lp1 = 0.0
    lp2 = 0.0
    for i in range(len(buf)):
        t_ms = i * 1000.0 / SAMPLE_RATE
        raw = rng.uniform(-1.0, 1.0)
        lp1 = lp1 + 0.22 * (raw - lp1)
        lp2 = lp2 + 0.05 * (raw - lp2)
        wood_noise = lp1 - lp2
        s = 0.0
        if t_ms < 32.0:
            t = t_ms / 1000.0
            env = (1.0 - math.exp(-t / 0.0014)) * math.exp(-t / 0.010)
            tone = (
                math.sin(2.0 * math.pi * 293.66 * t) * 0.80
                + math.sin(2.0 * math.pi * 587.33 * t) * 0.38
                + math.sin(2.0 * math.pi * 880.99 * t) * 0.22
            ) * env
            s += tone + wood_noise * math.exp(-t / 0.0024) * 1.35
        elif 46.0 <= t_ms < 102.0:
            t = (t_ms - 46.0) / 1000.0
            env = (1.0 - math.exp(-t / 0.0014)) * math.exp(-t / 0.012)
            tone = (
                math.sin(2.0 * math.pi * 220.0 * t) * 0.80
                + math.sin(2.0 * math.pi * 440.0 * t) * 0.38
                + math.sin(2.0 * math.pi * 660.0 * t) * 0.22
            ) * env
            s += (tone + wood_noise * math.exp(-t / 0.0024) * 1.25) * 0.94
        buf[i] = s
    return buf


def gen_milestone() -> list[float]:
    # 340ms warm C-pentatonic marimba/bell bloom (C5, E5, G5 + quiet C6) + felt attacks
    buf = make_buffer(340.0)
    rng = random.Random(212)
    lp = 0.0
    notes = [
        (0.000, C5, 0.78, 0.095),
        (0.070, E5, 0.86, 0.105),
        (0.140, G5, 0.95, 0.130),
        (0.140, C6, 0.30, 0.115),
    ]
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        lp = lp + 0.16 * (rng.uniform(-1.0, 1.0) - lp)
        s = 0.0
        for onset, freq, amp, tau in notes:
            if t >= onset:
                dt = t - onset
                env = (1.0 - math.exp(-dt / 0.0030)) * math.exp(-dt / tau)
                tone = math.sin(2.0 * math.pi * freq * dt)
                warm = 0.14 * math.sin(2.0 * math.pi * freq * 2.0 * dt) * math.exp(-dt / (tau * 0.45))
                felt = lp * math.exp(-dt / 0.0022) * 0.16
                s += ((tone + warm) * env + felt) * amp
        buf[i] = s
    return buf


def main() -> None:
    specs = [
        ("sique_detent", gen_detent, -23.5, 0.35, 1.5),
        ("sique_tick", gen_tick, -22.5, 0.40, 2.0),
        ("sique_nav", gen_nav, -23.0, 0.60, 2.5),
        ("sique_sheet_open", gen_sheet_open, -22.5, 2.50, 3.0),
        ("sique_sheet_close", gen_sheet_close, -23.0, 1.50, 3.0),
        ("sique_log_food", gen_log_food, -19.5, 0.60, 3.0),
        ("sique_barcode_lock", gen_barcode_lock, -19.5, 0.80, 3.0),
        ("sique_weight_settle", gen_weight_settle, -17.0, 1.50, 4.0),
        ("sique_theme_wipe", gen_theme_wipe, -22.0, 2.50, 4.0),
        ("sique_delete_undo", gen_delete_undo, -19.0, 0.60, 3.0),
        ("sique_error_knock", gen_error_knock, -19.0, 0.50, 3.0),
        ("sique_milestone", gen_milestone, -16.5, 1.50, 6.0),
    ]
    total = 0
    spk_vals = []
    print(f"{'Asset':<22} {'Bytes':>7} {'Peak':>7} {'RMS':>7} {'A-Wtd':>7} {'PhSpk':>7} {'DC':>10}")
    print("-" * 74)
    for name, fn, target_dba, atk, rel in specs:
        size, peak_db, rms_db, a_db, spk_db, dc = write_wav_calibrated(
            name, fn(), target_dba=target_dba, attack_ms=atk, release_ms=rel
        )
        total += size
        spk_vals.append(spk_db)
        print(f"{name:<22} {size:>7,} {peak_db:>7.2f} {rms_db:>7.2f} {a_db:>7.2f} {spk_db:>7.2f} {dc:>+10.6f}")
    spread = max(spk_vals) - min(spk_vals)
    print("-" * 74)
    print(f"Total: {len(specs)} files, {total:,} bytes ({total / 1024:.1f} KB) | PhoneSpk spread: {spread:.2f} dB")


if __name__ == "__main__":
    main()
