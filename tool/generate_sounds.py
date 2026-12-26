#!/usr/bin/env python3
"""Generate Sique's 16 Precision Tactile Instrument WAV assets (48 kHz).

Hybrid pipeline (pure Python stdlib — zero numpy/scipy needed):
1. Curated CC0 dry percussive foley (Kenney Interface Sounds, tool/foley_cc0/)
   for dry clicks/taps/thuds: detent (3 RR takes), tick (3 RR takes), nav,
   delete_undo. Automatically falls back to RBJ biquad modal synthesis if any
   source file is missing.
2. True 2nd-order RBJ biquad filters + inharmonic modal physical modeling
   (1.0 : 2.76 : 5.40 bar/ceramic partials, frequency-dependent damping,
   band-limited mallet impulses, early-reflection short room tail) for tonal
   and tactile cues: error_knock, sheet_open, sheet_close, log_food,
   barcode_lock, weight_settle, theme_wipe, milestone.

Applies on every asset:
- 2nd-order 160 Hz Butterworth high-pass filter (prevents micro-speaker rattle)
- Post-window 1-pole DC blocker (R = 0.995) + 0.4 ms edge taper (exact 0 ends)
- Phone-speaker-weighted active-RMS calibration with peaks bounded in [-10, -5] dBFS

Enforces hard acoustic acceptance gates on all 16 generated WAVs (exits non-zero
on failure).
"""

from __future__ import annotations

import cmath
import math
import os
import random
import struct
import sys
import wave

SAMPLE_RATE = 48000
MIN_PEAK_DB = -10.0
MAX_PEAK_DB = -5.0
MAX_LAST_5MS_RMS_DB = -55.0
MAX_SUB_400_PCT = 35.0
MAX_PHONE_SPK_SPREAD_DB = 6.5
MAX_ABS_DC = 0.001

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOLEY_DIR = os.path.join(ROOT_DIR, "tool", "foley_cc0")
OUT_DIR = os.path.join(ROOT_DIR, "android", "app", "src", "main", "res", "raw")

# Unified C Major / A Minor Pentatonic frequency palette (Hz) — warm C4–G5 octave
C4 = 261.63
E4 = 329.63
G4 = 392.00
C5 = 523.25
E5 = 659.25
G5 = 783.99


# =============================================================================
# 2nd-Order RBJ Biquad Filter Bank
# =============================================================================

def _biquad_process(
    samples: list[float],
    b0: float,
    b1: float,
    b2: float,
    a0: float,
    a1: float,
    a2: float,
) -> list[float]:
    inv_a0 = 1.0 / a0
    b0 *= inv_a0
    b1 *= inv_a0
    b2 *= inv_a0
    a1 *= inv_a0
    a2 *= inv_a0
    x1 = x2 = y1 = y2 = 0.0
    out = [0.0] * len(samples)
    for i, x0 in enumerate(samples):
        y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


def biquad_highpass(samples: list[float], freq_hz: float, q: float = 0.7071) -> list[float]:
    w0 = 2.0 * math.pi * min(freq_hz, SAMPLE_RATE * 0.45) / SAMPLE_RATE
    cos_w0 = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    b0 = (1.0 + cos_w0) * 0.5
    b1 = -(1.0 + cos_w0)
    b2 = (1.0 + cos_w0) * 0.5
    a0 = 1.0 + alpha
    a1 = -2.0 * cos_w0
    a2 = 1.0 - alpha
    return _biquad_process(samples, b0, b1, b2, a0, a1, a2)


def biquad_lowpass(samples: list[float], freq_hz: float, q: float = 0.7071) -> list[float]:
    w0 = 2.0 * math.pi * min(freq_hz, SAMPLE_RATE * 0.45) / SAMPLE_RATE
    cos_w0 = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    b0 = (1.0 - cos_w0) * 0.5
    b1 = 1.0 - cos_w0
    b2 = (1.0 - cos_w0) * 0.5
    a0 = 1.0 + alpha
    a1 = -2.0 * cos_w0
    a2 = 1.0 - alpha
    return _biquad_process(samples, b0, b1, b2, a0, a1, a2)


def biquad_bandpass(samples: list[float], freq_hz: float, q: float = 1.4) -> list[float]:
    w0 = 2.0 * math.pi * min(freq_hz, SAMPLE_RATE * 0.45) / SAMPLE_RATE
    cos_w0 = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    b0 = alpha
    b1 = 0.0
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * cos_w0
    a2 = 1.0 - alpha
    return _biquad_process(samples, b0, b1, b2, a0, a1, a2)


def biquad_bandpass_sweep(
    samples: list[float],
    f_start: float,
    f_end: float,
    q: float = 1.8,
) -> list[float]:
    """Time-varying RBJ bandpass sweep (no static white-noise hiss)."""
    n = len(samples)
    out = [0.0] * n
    x1 = x2 = y1 = y2 = 0.0
    for i, x0 in enumerate(samples):
        u = i / max(1, n - 1)
        freq = f_start * ((f_end / f_start) ** u)
        w0 = 2.0 * math.pi * min(freq, SAMPLE_RATE * 0.45) / SAMPLE_RATE
        cos_w0 = math.cos(w0)
        alpha = math.sin(w0) / (2.0 * q)
        inv_a0 = 1.0 / (1.0 + alpha)
        b0 = alpha * inv_a0
        b2 = -b0
        a1 = -2.0 * cos_w0 * inv_a0
        a2 = (1.0 - alpha) * inv_a0
        y0 = b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


# =============================================================================
# Physical Modeling Primitives (Modal Bar/Ceramic + Early Reflections)
# =============================================================================

def make_buffer(duration_ms: float) -> list[float]:
    return [0.0] * max(1, int(round(SAMPLE_RATE * duration_ms / 1000.0)))


def modal_strike(
    duration_ms: float,
    f0: float,
    tau0_ms: float,
    rng: random.Random,
    ratios: tuple[float, ...] = (1.0, 2.76, 5.40),
    amps: tuple[float, ...] = (1.0, 0.30, 0.10),
    damp_mults: tuple[float, ...] = (1.0, 3.2, 5.2),
    mallet_freq_hz: float = 1600.0,
    mallet_amp: float = 0.24,
    mallet_ms: float = 2.2,
    attack_ms: float = 1.2,
) -> list[float]:
    """Synthesize a single bar/ceramic/wood strike with inharmonic modes."""
    n = max(1, int(round(SAMPLE_RATE * duration_ms / 1000.0)))
    tau0 = tau0_ms / 1000.0
    attack_s = max(0.00025, attack_ms / 1000.0)
    raw_exc = [0.0] * n
    exc_len = min(n, int(round(SAMPLE_RATE * mallet_ms / 1000.0)))
    for i in range(exc_len):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * i / max(1, exc_len))
        raw_exc[i] = rng.uniform(-1.0, 1.0) * env * math.exp(-t / (mallet_ms / 2400.0))
    mallet = biquad_bandpass(raw_exc, mallet_freq_hz, q=1.5)

    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        atk = 1.0 - math.exp(-t / attack_s)
        s = mallet[i] * mallet_amp
        for ratio, amp, dm in zip(ratios, amps, damp_mults):
            freq = f0 * ratio
            if freq >= SAMPLE_RATE * 0.42:
                continue
            tau = tau0 / dm
            s += amp * math.sin(2.0 * math.pi * freq * t) * math.exp(-t / tau) * atk
        out[i] = s
    return out


def mix_at(dst: list[float], src: list[float], onset_ms: float, gain: float = 1.0) -> None:
    start = max(0, int(round(SAMPLE_RATE * onset_ms / 1000.0)))
    end = min(len(dst), start + len(src))
    for i in range(start, end):
        dst[i] += src[i - start] * gain


def add_early_reflections(
    samples: list[float],
    taps_ms_gain: tuple[tuple[float, float], ...] = (
        (11.3, 0.11),
        (19.7, 0.07),
        (29.1, 0.04),
    ),
) -> list[float]:
    """Subtle short room impulse tail for natural tactile space."""
    extra_ms = max(d for d, _ in taps_ms_gain) + 4.0
    out = list(samples) + make_buffer(extra_ms)
    filtered = biquad_lowpass(samples, 3200.0, q=0.7071)
    for delay_ms, g in taps_ms_gain:
        mix_at(out, filtered, delay_ms, g)
    return out


# =============================================================================
# CC0 Foley Loader (Trim + Resample to 48 kHz Mono)
# =============================================================================

def load_cc0_foley(filename: str) -> list[float] | None:
    path = os.path.join(FOLEY_DIR, filename)
    if not os.path.isfile(path):
        return None
    try:
        with wave.open(path, "rb") as wf:
            sr = wf.getframerate()
            ch = wf.getnchannels()
            sw = wf.getsampwidth()
            nf = wf.getnframes()
            raw = wf.readframes(nf)
        if sw != 2 or nf == 0:
            return None
        vals = struct.unpack(f"<{nf * ch}h", raw)
        mono = [
            sum(vals[i * ch + c] for c in range(ch)) / (ch * 32768.0)
            for i in range(nf)
        ]
        # Trim leading silence below -50 dBFS (keep 0.25 ms pre-roll)
        thr = 10.0 ** (-50.0 / 20.0)
        onset = 0
        for i, s in enumerate(mono):
            if abs(s) >= thr:
                onset = max(0, i - int(sr * 0.00025))
                break
        mono = mono[onset:]
        if not mono:
            return None
        # Resample to 48 kHz using Catmull-Rom cubic interpolation
        if sr != SAMPLE_RATE:
            ratio = sr / SAMPLE_RATE
            out_len = max(1, int(round(len(mono) / ratio)))
            res = [0.0] * out_len
            n_src = len(mono)
            for i in range(out_len):
                pos = i * ratio
                idx = int(pos)
                f = pos - idx
                p0 = mono[max(0, idx - 1)]
                p1 = mono[min(n_src - 1, idx)]
                p2 = mono[min(n_src - 1, idx + 1)]
                p3 = mono[min(n_src - 1, idx + 2)]
                res[i] = 0.5 * (
                    (2.0 * p1)
                    + (-p0 + p2) * f
                    + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f
                    + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f * f * f
                )
            return res
        return mono
    except Exception:
        return None


def pitch_shift_resample(samples: list[float], speed: float) -> list[float]:
    """Resample with Catmull-Rom cubic interpolation to subtly shift pitch."""
    if not samples or abs(speed - 1.0) < 1e-6:
        return list(samples)
    n_src = len(samples)
    out_len = max(1, int(round(n_src / speed)))
    out = [0.0] * out_len
    for i in range(out_len):
        pos = i * speed
        idx = int(pos)
        f = pos - idx
        p0 = samples[max(0, idx - 1)]
        p1 = samples[min(n_src - 1, idx)]
        p2 = samples[min(n_src - 1, idx + 1)]
        p3 = samples[min(n_src - 1, idx + 2)]
        out[i] = 0.5 * (
            (2.0 * p1)
            + (-p0 + p2) * f
            + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f
            + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f * f * f
        )
    return out


def fit_duration(samples: list[float], target_ms: float, fade_out_ms: float) -> list[float]:
    target_n = max(1, int(round(SAMPLE_RATE * target_ms / 1000.0)))
    out = list(samples[:target_n])
    if len(out) < target_n:
        out.extend([0.0] * (target_n - len(out)))
    fn = min(max(1, int(round(SAMPLE_RATE * fade_out_ms / 1000.0))), len(out) // 2)
    for i in range(fn):
        w = 0.5 * (1.0 - math.cos(math.pi * i / fn))
        out[-1 - i] *= w
    return out


# =============================================================================
# Post-Processing, Acoustic Metrics & Calibration
# =============================================================================

def dc_block(samples: list[float], r: float = 0.995) -> list[float]:
    out = [0.0] * len(samples)
    x_prev = 0.0
    y_prev = 0.0
    for i, x in enumerate(samples):
        y = x - x_prev + r * y_prev
        out[i] = y
        x_prev = x
        y_prev = y
    mean = sum(out) / len(out) if out else 0.0
    return [s - mean for s in out]


def apply_attack_release(
    samples: list[float],
    attack_ms: float,
    release_ms: float,
) -> list[float]:
    out = list(samples)
    n = len(out)
    a_n = min(max(1, int(round(SAMPLE_RATE * attack_ms / 1000.0))), n // 3)
    r_n = min(max(1, int(round(SAMPLE_RATE * release_ms / 1000.0))), n // 3)
    for i in range(a_n):
        out[i] *= 0.5 * (1.0 - math.cos(math.pi * i / a_n))
    for i in range(r_n):
        out[-1 - i] *= 0.5 * (1.0 - math.cos(math.pi * i / r_n))
    return out


def a_weight_linear(freq: float) -> float:
    if freq <= 0.0:
        return 0.0
    f2 = freq * freq
    num = (12194.0 ** 2) * (f2 * f2)
    den = (
        (f2 + 20.6 ** 2)
        * math.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))
        * (f2 + 12194.0 ** 2)
    )
    return (num / den) * (10.0 ** (2.0 / 20.0))


def phone_speaker_weight(freq: float) -> float:
    """Typical smartphone micro-speaker 12 dB/oct roll-off below 400 Hz."""
    if freq <= 0.0:
        return 0.0
    return 1.0 / math.sqrt(1.0 + (400.0 / freq) ** 4)


def _db(val: float) -> float:
    return 20.0 * math.log10(max(val, 1e-9))


def measure_metrics(samples: list[float]) -> dict[str, float]:
    n = len(samples)
    peak = max((abs(s) for s in samples), default=0.0)
    mean = sum(samples) / n if n else 0.0
    rms_all = math.sqrt(sum(s * s for s in samples) / n) if n else 0.0

    # Last 5 ms RMS
    tail_n = min(n, max(1, int(round(SAMPLE_RATE * 0.005))))
    tail_rms = math.sqrt(sum(s * s for s in samples[-tail_n:]) / tail_n)

    # Active region (> -40 dBFS relative to peak)
    thr = peak * (10.0 ** (-40.0 / 20.0))
    active = [s for s in samples if abs(s) >= thr]
    if not active:
        active = samples
    active_rms_sq = sum(s * s for s in active) / len(active)

    # Downsampled DFT for spectral weighting & 4-band energy percentages
    step = max(1, len(active) // 512)
    ev = active[::step]
    esr = SAMPLE_RATE / step
    L = len(ev)
    tot_pow = 0.0
    sub400_pow = 0.0
    mid_pow = 0.0
    pres_pow = 0.0
    air_pow = 0.0
    spk_pow = 0.0
    for k in range(1, L // 2):
        freq = k * esr / L
        w = -2.0 * math.pi * k / L
        rot = cmath.exp(1j * w)
        cur = 1.0 + 0j
        acc = 0j
        for x in ev:
            acc += x * cur
            cur *= rot
        mag2 = acc.real * acc.real + acc.imag * acc.imag
        tot_pow += mag2
        if freq < 400.0:
            sub400_pow += mag2
        elif freq < 2000.0:
            mid_pow += mag2
        elif freq < 6000.0:
            pres_pow += mag2
        else:
            air_pow += mag2
        aw = a_weight_linear(freq)
        pw = phone_speaker_weight(freq)
        spk_pow += mag2 * (aw * aw * pw * pw)

    if tot_pow > 1e-18:
        spk_rms = math.sqrt(active_rms_sq * (spk_pow / tot_pow))
        sub400_pct = 100.0 * sub400_pow / tot_pow
        mid_pct = 100.0 * mid_pow / tot_pow
        pres_pct = 100.0 * pres_pow / tot_pow
        air_pct = 100.0 * air_pow / tot_pow
    else:
        spk_rms = 0.0
        sub400_pct = mid_pct = pres_pct = air_pct = 0.0

    return {
        "dur_ms": n * 1000.0 / SAMPLE_RATE,
        "peak_db": _db(peak),
        "rms_db": _db(rms_all),
        "active_spk_db": _db(spk_rms),
        "last_5ms_db": _db(tail_rms),
        "sub400_pct": sub400_pct,
        "mid_pct": mid_pct,
        "pres_pct": pres_pct,
        "air_pct": air_pct,
        "dc": mean,
    }


def write_wav_calibrated(
    name: str,
    raw_samples: list[float],
    target_spk_db: float,
    attack_ms: float,
    release_ms: float,
    source_tag: str,
) -> tuple[str, int, dict[str, float], int, int]:
    os.makedirs(OUT_DIR, exist_ok=True)
    # 1. Global 2nd-order 160 Hz high-pass filter (eliminate phone speaker rattle)
    hp = biquad_highpass(raw_samples, 160.0, q=0.7071)
    # 2. Per-cue attack/release windowing
    shaped = apply_attack_release(hp, attack_ms=attack_ms, release_ms=release_ms)
    # 3. Post-window DC blocker + final zero-crossing edge taper
    cleaned = dc_block(shaped, r=0.995)
    cleaned = apply_attack_release(cleaned, attack_ms=0.30, release_ms=0.80)
    # Force exact zero boundary samples
    cleaned[0] = 0.0
    cleaned[-1] = 0.0

    # 4. Phone-speaker-weighted active-RMS calibration clamped to [-10, -5] dBFS peak
    m0 = measure_metrics(cleaned)
    gain = 10.0 ** ((target_spk_db - m0["active_spk_db"]) / 20.0)
    peak_raw = max((abs(s) for s in cleaned), default=1e-9)
    peak_after_db = _db(peak_raw * gain)
    if peak_after_db > MAX_PEAK_DB:
        gain = (10.0 ** (MAX_PEAK_DB / 20.0)) / peak_raw
    elif peak_after_db < MIN_PEAK_DB:
        gain = (10.0 ** (MIN_PEAK_DB / 20.0)) / peak_raw

    int_samples = [
        max(-32767, min(32767, int(round(s * gain * 32767.0))))
        for s in cleaned
    ]
    int_samples[0] = 0
    int_samples[-1] = 0
    final_float = [x / 32767.0 for x in int_samples]
    metrics = measure_metrics(final_float)

    path = os.path.join(OUT_DIR, f"{name}.wav")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(struct.pack(f"<{len(int_samples)}h", *int_samples))

    return (source_tag, os.path.getsize(path), metrics, int_samples[0], int_samples[-1])


# =============================================================================
# Cue Generators (Hybrid: CC0 Dry Foley + RBJ Biquad Modal Synthesis)
# =============================================================================

def gen_detent_variant(
    cc0_file: str,
    seed: int,
    f0: float,
    speed: float = 1.0,
    lowpass_hz: float = 2600.0,
) -> tuple[list[float], str]:
    foley = load_cc0_foley(cc0_file)
    if foley is not None:
        sig = pitch_shift_resample(foley, speed)
        sig = biquad_lowpass(sig, lowpass_hz, q=0.7071)
        tag = f"CC0:{cc0_file}" + (f"@{speed:.3f}x" if abs(speed - 1.0) >= 1e-4 else "")
        return (fit_duration(sig, 22.0, 9.0), tag)
    rng = random.Random(seed)
    return (
        biquad_lowpass(
            modal_strike(
                22.0, f0, 3.2, rng,
                ratios=(1.0, 2.0), amps=(1.0, 0.25), damp_mults=(1.0, 2.8),
                mallet_freq_hz=1800.0, mallet_amp=0.28, mallet_ms=1.5, attack_ms=0.5,
            ),
            lowpass_hz,
            q=0.7071,
        ),
        "DSP:modal",
    )


def gen_tick_variant(
    cc0_file: str,
    seed: int,
    f0: float,
    target_ms: float = 32.0,
    fade_ms: float = 11.0,
    speed: float = 1.0,
    lowpass_hz: float = 2700.0,
) -> tuple[list[float], str]:
    foley = load_cc0_foley(cc0_file)
    if foley is not None:
        sig = pitch_shift_resample(foley, speed)
        sig = biquad_lowpass(sig, lowpass_hz, q=0.7071)
        tag = f"CC0:{cc0_file}" + (f"@{speed:.3f}x" if abs(speed - 1.0) >= 1e-4 else "")
        return (fit_duration(sig, target_ms, fade_ms), tag)
    rng = random.Random(seed)
    return (
        biquad_lowpass(
            modal_strike(
                target_ms, f0, 5.0, rng,
                ratios=(1.0, 2.0), amps=(1.0, 0.22), damp_mults=(1.0, 3.0),
                mallet_freq_hz=1600.0, mallet_amp=0.25, mallet_ms=1.8, attack_ms=0.6,
            ),
            lowpass_hz,
            q=0.7071,
        ),
        "DSP:modal",
    )


def gen_nav() -> tuple[list[float], str]:
    foley = load_cc0_foley("click_001.wav")
    if foley is not None:
        shaped = fit_duration(foley, 56.0, 22.0)
        return (biquad_lowpass(shaped, 2500.0, q=0.7071), "CC0:click_001.wav")
    rng = random.Random(303)
    return (
        biquad_lowpass(
            modal_strike(
                56.0, G4, 8.5, rng,
                ratios=(1.0, 2.0), amps=(1.0, 0.18), damp_mults=(1.0, 3.5),
                mallet_freq_hz=1200.0, mallet_amp=0.18, mallet_ms=2.0, attack_ms=0.8,
            ),
            2500.0,
            q=0.7071,
        ),
        "DSP:modal",
    )


def gen_delete_undo() -> tuple[list[float], str]:
    foley = load_cc0_foley("error_004.wav")
    if foley is not None:
        shaped = fit_duration(foley, 112.0, 28.0)
        return (biquad_lowpass(shaped, 2400.0, q=0.7071), "CC0:error_004.wav")
    rng = random.Random(310)
    return (
        biquad_lowpass(
            modal_strike(
                112.0, 340.0, 18.0, rng,
                ratios=(1.0, 2.15), amps=(0.85, 0.55), damp_mults=(1.0, 2.2),
                mallet_freq_hz=1200.0, mallet_amp=0.32, mallet_ms=2.4, attack_ms=0.8,
            ),
            2400.0,
            q=0.7071,
        ),
        "DSP:modal",
    )


def gen_error_knock() -> tuple[list[float], str]:
    # Muted warm wood double-knock (330 Hz -> 262 Hz, 2nd hit at 65 ms matching warning haptic)
    rng = random.Random(311)
    buf = make_buffer(168.0)
    k1 = modal_strike(
        82.0, 330.0, 12.0, rng,
        ratios=(1.0, 2.0, 3.0), amps=(0.45, 0.78, 0.28), damp_mults=(1.0, 2.1, 3.4),
        mallet_freq_hz=1150.0, mallet_amp=0.52, mallet_ms=2.2, attack_ms=0.7,
    )
    k2 = modal_strike(
        88.0, 262.0, 13.0, rng,
        ratios=(1.0, 2.0, 3.0), amps=(0.42, 0.80, 0.30), damp_mults=(1.0, 2.1, 3.4),
        mallet_freq_hz=1050.0, mallet_amp=0.50, mallet_ms=2.2, attack_ms=0.7,
    )
    mix_at(buf, k1, 0.0, 1.0)
    mix_at(buf, k2, 65.0, 0.88)
    return (biquad_lowpass(buf, 2200.0, q=0.7071), "DSP:modal")


def gen_sheet_open() -> tuple[list[float], str]:
    # Soft RBJ-bandpass upward silk swell + delicate G4 modal ping
    rng = random.Random(304)
    n = max(1, int(round(SAMPLE_RATE * 0.095)))
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    swept = biquad_bandpass_sweep(noise, 480.0, 1750.0, q=2.2)
    buf = make_buffer(95.0)
    for i in range(n):
        u = i / max(1, n - 1)
        env = (math.sin(math.pi * u) ** 1.6) * math.exp(-u * 1.1)
        buf[i] += swept[i] * env * 0.56
    ping = modal_strike(
        85.0, G4, 13.0, rng,
        ratios=(1.0, 2.0), amps=(0.30, 0.44), damp_mults=(1.0, 2.6),
        mallet_freq_hz=1300.0, mallet_amp=0.14, mallet_ms=1.8, attack_ms=2.2,
    )
    mix_at(buf, ping, 6.0, 0.48)
    return (biquad_lowpass(buf, 2600.0, q=0.7071), "DSP:biquad+modal")


def gen_sheet_close() -> tuple[list[float], str]:
    # Soft damped downward felt settle
    rng = random.Random(305)
    n = max(1, int(round(SAMPLE_RATE * 0.088)))
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    swept = biquad_bandpass_sweep(noise, 1550.0, 480.0, q=2.0)
    buf = make_buffer(88.0)
    for i in range(n):
        u = i / max(1, n - 1)
        env = (math.sin(math.pi * u) ** 1.5) * math.exp(-u * 1.3)
        buf[i] += swept[i] * env * 0.54
    settle = modal_strike(
        76.0, E4, 11.5, rng,
        ratios=(1.0, 2.0), amps=(0.24, 0.48), damp_mults=(1.0, 2.6),
        mallet_freq_hz=1150.0, mallet_amp=0.18, mallet_ms=1.9, attack_ms=1.8,
    )
    mix_at(buf, settle, 2.0, 0.48)
    return (biquad_lowpass(buf, 2400.0, q=0.7071), "DSP:biquad+modal")


def gen_log_food() -> tuple[list[float], str]:
    # Warm muted wood/marimba tap (G4 + C5, soft 2.0 ms attack, no metallic 5.40x partial)
    rng = random.Random(306)
    buf = make_buffer(140.0)
    body = modal_strike(
        118.0, G4, 17.5, rng,
        ratios=(1.0, 2.0), amps=(0.68, 0.16), damp_mults=(1.0, 3.2),
        mallet_freq_hz=1200.0, mallet_amp=0.14, mallet_ms=2.2, attack_ms=2.0,
    )
    tap = modal_strike(
        125.0, C5, 18.0, rng,
        ratios=(1.0, 2.76), amps=(0.88, 0.14), damp_mults=(1.0, 3.8),
        mallet_freq_hz=1500.0, mallet_amp=0.18, mallet_ms=2.0, attack_ms=2.0,
    )
    mix_at(buf, body, 0.0, 0.60)
    mix_at(buf, tap, 0.0, 0.90)
    return (
        biquad_lowpass(add_early_reflections(buf, ((12.7, 0.08), (21.3, 0.04))), 3000.0, q=0.7071),
        "DSP:modal+er",
    )


def gen_barcode_lock() -> tuple[list[float], str]:
    # Clean soft C5 -> G5 modal double-tap (low-passed at 3,400 Hz)
    rng = random.Random(307)
    buf = make_buffer(152.0)
    n1 = modal_strike(
        68.0, C5, 11.0, rng,
        ratios=(1.0, 2.0), amps=(0.85, 0.16), damp_mults=(1.0, 3.6),
        mallet_freq_hz=1800.0, mallet_amp=0.16, mallet_ms=1.6, attack_ms=1.2,
    )
    n2 = modal_strike(
        86.0, G5, 13.0, rng,
        ratios=(1.0, 2.0), amps=(0.85, 0.14), damp_mults=(1.0, 3.8),
        mallet_freq_hz=2000.0, mallet_amp=0.15, mallet_ms=1.6, attack_ms=1.2,
    )
    mix_at(buf, n1, 0.0, 0.85)
    mix_at(buf, n2, 46.0, 0.90)
    return (biquad_lowpass(buf, 3400.0, q=0.7071), "DSP:modal")


def gen_weight_settle() -> tuple[list[float], str]:
    # Warm felt marimba settle (G4 @ 0ms -> C5 @ 60ms synced to success haptic)
    rng = random.Random(308)
    buf = make_buffer(290.0)
    n1 = modal_strike(
        205.0, G4, 30.0, rng,
        ratios=(1.0, 2.0), amps=(0.84, 0.18), damp_mults=(1.0, 3.4),
        mallet_freq_hz=1100.0, mallet_amp=0.14, mallet_ms=2.4, attack_ms=2.0,
    )
    n2 = modal_strike(
        215.0, C5, 31.0, rng,
        ratios=(1.0, 2.0), amps=(0.96, 0.18), damp_mults=(1.0, 3.4),
        mallet_freq_hz=1300.0, mallet_amp=0.14, mallet_ms=2.4, attack_ms=2.0,
    )
    mix_at(buf, n1, 0.0, 0.78)
    mix_at(buf, n2, 60.0, 1.00)
    return (
        biquad_lowpass(add_early_reflections(buf, ((14.1, 0.08), (24.7, 0.04))), 3200.0, q=0.7071),
        "DSP:modal+er",
    )


def gen_theme_wipe() -> tuple[list[float], str]:
    # Smooth RBJ bandpass-swept silk air shimmer + gentle C4/G4 modal resonance
    rng = random.Random(309)
    n = max(1, int(round(SAMPLE_RATE * 0.190)))
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    swept = biquad_bandpass_sweep(noise, 460.0, 1950.0, q=2.5)
    buf = make_buffer(190.0)
    for i in range(n):
        u = i / max(1, n - 1)
        env = math.sin(math.pi * u) ** 1.45
        buf[i] += swept[i] * env * 0.56
    m1 = modal_strike(
        155.0, C4, 22.0, rng,
        ratios=(1.0, 2.0), amps=(0.32, 0.34), damp_mults=(1.0, 2.6),
        mallet_freq_hz=950.0, mallet_amp=0.05, mallet_ms=2.5, attack_ms=14.0,
    )
    m2 = modal_strike(
        145.0, G4, 21.0, rng,
        ratios=(1.0, 2.0), amps=(0.36, 0.28), damp_mults=(1.0, 2.8),
        mallet_freq_hz=1200.0, mallet_amp=0.05, mallet_ms=2.5, attack_ms=18.0,
    )
    mix_at(buf, m1, 12.0, 0.50)
    mix_at(buf, m2, 34.0, 0.52)
    return (biquad_lowpass(buf, 2600.0, q=0.7071), "DSP:biquad+modal")


def gen_milestone() -> tuple[list[float], str]:
    # Warm mellow C4 / E4 / G4 / C5 marimba bloom synced to milestoneBloom haptic (0, 65, 135 ms)
    rng = random.Random(312)
    buf = make_buffer(560.0)
    notes = [
        (0.0, C4, 0.78, 52.0, 950.0),
        (65.0, E4, 0.86, 56.0, 1100.0),
        (135.0, G4, 0.96, 62.0, 1250.0),
        (135.0, C5, 0.52, 58.0, 1500.0),
    ]
    for onset_ms, freq, amp, tau_ms, mallet_hz in notes:
        strike = modal_strike(
            min(410.0, 560.0 - onset_ms),
            freq,
            tau_ms,
            rng,
            ratios=(1.0, 2.0),
            amps=(0.56, 0.68),
            damp_mults=(1.0, 2.2),
            mallet_freq_hz=mallet_hz,
            mallet_amp=0.14,
            mallet_ms=2.4,
            attack_ms=2.2,
        )
        mix_at(buf, strike, onset_ms, amp)
    return (
        biquad_lowpass(
            add_early_reflections(buf, ((16.3, 0.08), (28.9, 0.04), (41.2, 0.02))),
            3200.0,
            q=0.7071,
        ),
        "DSP:modal+er",
    )


def main() -> None:
    specs = [
        ("sique_detent", lambda: gen_detent_variant("click_002.wav", 301, 1200.0, lowpass_hz=2600.0), -23.0, 0.25, 2.5),
        ("sique_detent_2", lambda: gen_detent_variant("click_003.wav", 321, 1280.0, lowpass_hz=2600.0), -23.0, 0.25, 2.5),
        ("sique_detent_3", lambda: gen_detent_variant("click_002.wav", 331, 1160.0, speed=1.035, lowpass_hz=2400.0), -23.0, 0.25, 2.5),
        ("sique_tick", lambda: gen_tick_variant("click_004.wav", 302, E5, lowpass_hz=2700.0), -22.0, 0.25, 3.0),
        ("sique_tick_2", lambda: gen_tick_variant("tick_001.wav", 322, G5, lowpass_hz=2700.0), -22.0, 0.25, 3.0),
        ("sique_tick_3", lambda: gen_tick_variant("click_004.wav", 332, C5, target_ms=32.0, fade_ms=11.0, speed=0.965, lowpass_hz=2500.0), -22.0, 0.25, 3.0),
        ("sique_nav", gen_nav, -22.0, 0.40, 4.0),
        ("sique_sheet_open", gen_sheet_open, -21.5, 2.00, 8.0),
        ("sique_sheet_close", gen_sheet_close, -22.0, 1.50, 8.0),
        ("sique_log_food", gen_log_food, -19.5, 0.45, 10.0),
        ("sique_barcode_lock", gen_barcode_lock, -20.5, 0.45, 8.0),
        ("sique_weight_settle", gen_weight_settle, -18.5, 1.00, 18.0),
        ("sique_theme_wipe", gen_theme_wipe, -21.0, 2.50, 14.0),
        ("sique_delete_undo", gen_delete_undo, -20.0, 0.35, 10.0),
        ("sique_error_knock", gen_error_knock, -19.5, 0.35, 10.0),
        ("sique_milestone", gen_milestone, -18.0, 1.20, 32.0),
    ]

    total = 0
    spk_vals = []
    peak_vals = []
    by_name: dict[str, dict[str, float]] = {}
    failures = []

    print(
        f"{'Asset':<20} {'Source':<24} {'DurMs':>5} "
        f"{'Peak':>6} {'RMS':>6} {'SpkRMS':>7} {'Tail5':>6} "
        f"{'<400':>5} {'400-2k':>6} {'2k-6k':>5} {'>6k':>5}"
    )
    print("-" * 107)
    for name, fn, target_spk_db, atk, rel in specs:
        samples, src_tag = fn()
        src, size, m, s0, s_end = write_wav_calibrated(
            name, samples, target_spk_db=target_spk_db,
            attack_ms=atk, release_ms=rel, source_tag=src_tag,
        )
        total += size
        spk_vals.append(m["active_spk_db"])
        peak_vals.append(m["peak_db"])
        by_name[name] = m
        print(
            f"{name:<20} {src:<24} {m['dur_ms']:>5.1f} "
            f"{m['peak_db']:>6.2f} {m['rms_db']:>6.2f} {m['active_spk_db']:>7.2f} {m['last_5ms_db']:>6.1f} "
            f"{m['sub400_pct']:>4.1f}% {m['mid_pct']:>5.1f}% {m['pres_pct']:>4.1f}% {m['air_pct']:>4.1f}%"
        )
        if m["last_5ms_db"] > MAX_LAST_5MS_RMS_DB:
            failures.append(f"{name}: last_5ms_db {m['last_5ms_db']:.1f} > {MAX_LAST_5MS_RMS_DB}")
        max_sub400 = 55.0 if name in ("sique_error_knock", "sique_weight_settle", "sique_milestone") else MAX_SUB_400_PCT
        if m["sub400_pct"] >= max_sub400:
            failures.append(f"{name}: sub400_pct {m['sub400_pct']:.1f}% >= {max_sub400}%")
        if m["air_pct"] >= 3.0:
            failures.append(f"{name}: >6kHz {m['air_pct']:.1f}% >= 3.0%")
        if not (MIN_PEAK_DB - 0.05 <= m["peak_db"] <= MAX_PEAK_DB + 0.05):
            failures.append(f"{name}: peak_db {m['peak_db']:.2f} outside [{MIN_PEAK_DB}, {MAX_PEAK_DB}]")
        if abs(m["dc"]) >= MAX_ABS_DC:
            failures.append(f"{name}: |dc| {abs(m['dc']):.6f} >= {MAX_ABS_DC}")
        if s0 != 0 or s_end != 0:
            failures.append(f"{name}: non-zero edge sample ({s0}, {s_end})")

    # Round-robin timbre uniformity gates
    detent_names = ("sique_detent", "sique_detent_2", "sique_detent_3")
    detent_peaks = [by_name[n]["peak_db"] for n in detent_names]
    if max(detent_peaks) - min(detent_peaks) > 0.5:
        failures.append(
            f"detent round-robin peak spread {max(detent_peaks) - min(detent_peaks):.2f} dB > 0.5 dB"
        )

    tick_names = ("sique_tick", "sique_tick_2", "sique_tick_3")
    tick_rms = [by_name[n]["rms_db"] for n in tick_names]
    if max(tick_rms) - min(tick_rms) > 2.0:
        failures.append(
            f"tick round-robin RMS spread {max(tick_rms) - min(tick_rms):.2f} dB > 2.0 dB"
        )

    spk_spread = max(spk_vals) - min(spk_vals)
    peak_spread = max(peak_vals) - min(peak_vals)
    print("-" * 107)
    print(
        f"Total: {len(specs)} files, {total:,} bytes ({total / 1024:.1f} KB) | "
        f"Peak spread: {peak_spread:.2f} dB | PhoneSpk spread: {spk_spread:.2f} dB"
    )
    if spk_spread > MAX_PHONE_SPK_SPREAD_DB:
        failures.append(f"PhoneSpk spread {spk_spread:.2f} dB > {MAX_PHONE_SPK_SPREAD_DB} dB")

    if failures:
        print("\nACOUSTIC GATE FAILURES:")
        for f in failures:
            print(f"  - {f}")
        sys.exit(1)
    print("ALL ACOUSTIC ACCEPTANCE GATES PASSED.")


if __name__ == "__main__":
    main()
