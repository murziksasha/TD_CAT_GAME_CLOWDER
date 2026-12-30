#!/usr/bin/env python3
"""
Procedural original loopable storybook music generator for Clowder: Alley Siege.
Synthesizes 5 seamless loopable tracks using numpy/scipy and encodes to Ogg Vorbis via ffmpeg.
No external samples or copyrighted material.
"""
import os
import subprocess
import tempfile
import numpy as np
from scipy.io import wavfile

SR = 24000
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "presentation", "audio", "music")


def midi_to_hz(m: float) -> float:
    return 440.0 * (2.0 ** ((m - 69.0) / 12.0))


def wrap_add(buf: np.ndarray, start_idx: int, sig: np.ndarray) -> None:
    """Add sig into buf with circular wrap-around so loops are 100% seamless."""
    n = len(buf)
    m = len(sig)
    idx = start_idx % n
    end = idx + m
    if end <= n:
        buf[idx:end] += sig
    else:
        first = n - idx
        buf[idx:n] += sig[:first]
        rem = m - first
        if rem <= n:
            buf[0:rem] += sig[first:]
        else:
            # very long tail
            pos = first
            while pos < m:
                chunk = min(n, m - pos)
                buf[0:chunk] += sig[pos:pos + chunk]
                pos += chunk


def synth_harp(freq: float, dur: float, amp: float = 0.22) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    env = np.minimum(1.0, t / 0.008) * np.exp(-t * 3.8)
    sig = (
        0.65 * np.sin(2 * np.pi * freq * t)
        + 0.24 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t * 4.5)
        + 0.11 * np.sin(2 * np.pi * freq * 3.0 * t) * np.exp(-t * 7.0)
    )
    return sig * env * amp


def synth_marimba(freq: float, dur: float, amp: float = 0.25) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    env = np.minimum(1.0, t / 0.004) * np.exp(-t * 7.5)
    sig = (
        0.78 * np.sin(2 * np.pi * freq * t)
        + 0.18 * np.sin(2 * np.pi * freq * 4.0 * t) * np.exp(-t * 22.0)
        + 0.04 * np.sin(2 * np.pi * freq * 9.2 * t) * np.exp(-t * 40.0)
    )
    return sig * env * amp


def synth_pizz(freq: float, dur: float, amp: float = 0.28) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    env = np.minimum(1.0, t / 0.005) * np.exp(-t * 6.5)
    sig = (
        0.60 * np.sin(2 * np.pi * freq * t)
        + 0.28 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t * 8.0)
        + 0.12 * np.sin(2 * np.pi * freq * 3.0 * t) * np.exp(-t * 14.0)
    )
    return sig * env * amp


def synth_celesta(freq: float, dur: float, amp: float = 0.18) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    env = np.minimum(1.0, t / 0.006) * np.exp(-t * 2.8)
    sig = (
        0.70 * np.sin(2 * np.pi * freq * t)
        + 0.20 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t * 4.0)
        + 0.10 * np.sin(2 * np.pi * freq * 4.0 * t) * np.exp(-t * 9.0)
    )
    return sig * env * amp


def synth_flute(freq: float, dur: float, amp: float = 0.16) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    attack = np.minimum(1.0, t / 0.045)
    release = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.06))
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
    phase = 2 * np.pi * freq * np.cumsum(vib) / SR
    sig = 0.78 * np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.04 * np.sin(3 * phase)
    return sig * attack * release * amp


def synth_brass(freq: float, dur: float, amp: float = 0.20) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    attack = np.minimum(1.0, t / 0.025)
    release = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.05))
    sig = (
        0.45 * np.sin(2 * np.pi * freq * t)
        + 0.28 * np.sin(2 * np.pi * freq * 2.0 * t)
        + 0.16 * np.sin(2 * np.pi * freq * 3.0 * t) * np.exp(-t * 1.5)
        + 0.08 * np.sin(2 * np.pi * freq * 4.0 * t) * np.exp(-t * 2.5)
        + 0.03 * np.sin(2 * np.pi * freq * 5.0 * t) * np.exp(-t * 3.5)
    )
    return sig * attack * release * amp


def synth_pad(freq: float, dur: float, amp: float = 0.09) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    attack = np.minimum(1.0, t / 0.25)
    release = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.35))
    sig = (
        0.65 * np.sin(2 * np.pi * freq * t)
        + 0.25 * np.sin(2 * np.pi * (freq * 1.003) * t)
        + 0.10 * np.sin(2 * np.pi * freq * 2.0 * t)
    )
    return sig * attack * release * amp


def synth_kick(dur: float = 0.16, amp: float = 0.28) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    freq = 120.0 * np.exp(-t * 22.0) + 48.0
    phase = 2 * np.pi * np.cumsum(freq) / SR
    env = np.exp(-t * 18.0)
    return np.sin(phase) * env * amp


def synth_woodblock(freq: float = 920.0, dur: float = 0.06, amp: float = 0.10) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    env = np.exp(-t * 55.0)
    return (0.7 * np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(2 * np.pi * freq * 1.48 * t)) * env * amp


def add_circular_reverb(buf: np.ndarray, mix: float = 0.18) -> np.ndarray:
    out = buf.copy()
    for delay_ms, gain in [(67, 0.45), (113, 0.32), (179, 0.22), (241, 0.14)]:
        shift = int(delay_ms * SR / 1000)
        out += np.roll(buf, shift) * (gain * mix)
    return out


def normalize_and_save_ogg(buf: np.ndarray, out_path: str) -> None:
    peak = np.max(np.abs(buf))
    if peak > 0:
        buf = buf * (0.82 / peak)
    pcm = np.clip(buf * 32767.0, -32767, 32767).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        wavfile.write(wav_path, SR, pcm)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "3", out_path],
            check=True,
        )
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def build_menu_cozy() -> np.ndarray:
    # 3/4 waltz, 108 BPM, 8 bars = 24 beats
    beat = 60.0 / 108.0
    total_samples = int(round(24 * beat * SR))
    buf = np.zeros(total_samples, dtype=np.float64)
    # Chords: C, G, Am, Em, F, C, Dm, G
    chords = [
        (48, [60, 64, 67]), (43, [59, 62, 67]), (45, [60, 64, 69]), (40, [59, 64, 67]),
        (41, [60, 65, 69]), (48, [60, 64, 67]), (50, [62, 65, 69]), (43, [59, 62, 67]),
    ]
    melody = [
        (0, 72, 1.5), (1.5, 76, 0.5), (2, 79, 1.0),
        (3, 74, 2.0), (5, 71, 1.0),
        (6, 72, 1.5), (7.5, 74, 0.5), (8, 76, 1.0),
        (9, 71, 2.0), (11, 67, 1.0),
        (12, 69, 1.5), (13.5, 72, 0.5), (14, 77, 1.0),
        (15, 76, 2.0), (17, 72, 1.0),
        (18, 74, 1.5), (19.5, 72, 0.5), (20, 69, 1.0),
        (21, 71, 2.0), (23, 74, 1.0),
    ]
    for bar, (bass, notes) in enumerate(chords):
        b0 = bar * 3
        wrap_add(buf, int(b0 * beat * SR), synth_pizz(midi_to_hz(bass), 1.0, 0.24))
        wrap_add(buf, int(b0 * beat * SR), synth_pad(midi_to_hz(notes[0]), 3 * beat, 0.08))
        for k, n in enumerate(notes):
            wrap_add(buf, int((b0 + k) * beat * SR), synth_harp(midi_to_hz(n), 1.1, 0.17))
            wrap_add(buf, int((b0 + k + 0.5) * beat * SR), synth_harp(midi_to_hz(n + 12), 0.7, 0.09))
    for pos, note, dur_b in melody:
        wrap_add(buf, int(pos * beat * SR), synth_celesta(midi_to_hz(note), dur_b * beat * 1.15, 0.20))
    return add_circular_reverb(buf, 0.24)


def build_ward_market() -> np.ndarray:
    # 4/4 sunny bouncy market, 116 BPM, 8 bars = 32 beats
    beat = 60.0 / 116.0
    total_samples = int(round(32 * beat * SR))
    buf = np.zeros(total_samples, dtype=np.float64)
    chords = [
        (43, [55, 59, 62]), (48, [60, 64, 67]), (45, [57, 60, 64]), (50, [62, 66, 69]),
        (43, [55, 59, 62]), (40, [55, 59, 64]), (48, [60, 64, 67]), (50, [62, 66, 69]),
    ]
    melody = [
        (0, 74, 0.75), (0.75, 76, 0.25), (1, 79, 1.0), (2, 78, 0.5), (2.5, 74, 0.5), (3, 71, 1.0),
        (4, 72, 1.0), (5, 76, 0.5), (5.5, 79, 0.5), (6, 76, 1.5), (7.5, 74, 0.5),
        (8, 72, 0.75), (8.75, 74, 0.25), (9, 76, 1.0), (10, 74, 1.0), (11, 72, 1.0),
        (12, 74, 2.0), (14, 78, 1.0), (15, 74, 1.0),
        (16, 79, 1.0), (17, 78, 0.5), (17.5, 76, 0.5), (18, 74, 1.0), (19, 71, 1.0),
        (20, 76, 1.0), (21, 74, 0.5), (21.5, 72, 0.5), (22, 71, 1.5), (23.5, 67, 0.5),
        (24, 72, 1.0), (25, 74, 1.0), (26, 76, 1.0), (27, 79, 1.0),
        (28, 78, 1.5), (29.5, 76, 0.5), (30, 74, 2.0),
    ]
    for bar, (bass, notes) in enumerate(chords):
        b0 = bar * 4
        for step in range(4):
            bs = bass if step % 2 == 0 else bass + 7
            wrap_add(buf, int((b0 + step) * beat * SR), synth_pizz(midi_to_hz(bs), 0.55, 0.24))
            wrap_add(buf, int((b0 + step + 0.5) * beat * SR), synth_marimba(midi_to_hz(notes[step % 3]), 0.35, 0.14))
            if step in (1, 3):
                wrap_add(buf, int((b0 + step) * beat * SR), synth_woodblock(980.0 if step == 1 else 1180.0, 0.05, 0.08))
    for pos, note, dur_b in melody:
        wrap_add(buf, int(pos * beat * SR), synth_marimba(midi_to_hz(note), dur_b * beat * 0.95, 0.22))
        wrap_add(buf, int(pos * beat * SR), synth_flute(midi_to_hz(note), dur_b * beat * 0.85, 0.11))
    return add_circular_reverb(buf, 0.18)


def build_ward_rooftops() -> np.ndarray:
    # 4/4 breezy rooftops/harbor, 110 BPM, 8 bars = 32 beats, D major
    beat = 60.0 / 110.0
    total_samples = int(round(32 * beat * SR))
    buf = np.zeros(total_samples, dtype=np.float64)
    chords = [
        (50, [62, 66, 69]), (45, [57, 61, 64]), (47, [59, 62, 66]), (43, [55, 59, 62]),
        (50, [62, 66, 69]), (43, [55, 59, 62]), (45, [57, 61, 64]), (50, [62, 66, 69]),
    ]
    melody = [
        (0, 74, 1.5), (1.5, 78, 0.5), (2, 81, 1.0), (3, 78, 1.0),
        (4, 76, 1.5), (5.5, 73, 0.5), (6, 76, 2.0),
        (8, 74, 1.0), (9, 78, 1.0), (10, 76, 1.0), (11, 74, 1.0),
        (12, 71, 2.0), (14, 74, 1.0), (15, 76, 1.0),
        (16, 78, 1.5), (17.5, 81, 0.5), (18, 83, 1.0), (19, 81, 1.0),
        (20, 79, 1.5), (21.5, 76, 0.5), (22, 74, 2.0),
        (24, 76, 1.0), (25, 78, 1.0), (26, 76, 1.0), (27, 73, 1.0),
        (28, 74, 3.0), (31, 73, 1.0),
    ]
    for bar, (bass, notes) in enumerate(chords):
        b0 = bar * 4
        wrap_add(buf, int(b0 * beat * SR), synth_pad(midi_to_hz(notes[0]), 4 * beat, 0.09))
        for step in range(8):
            tpos = b0 + step * 0.5
            n = notes[step % 3] + (12 if step in (3, 7) else 0)
            wrap_add(buf, int(tpos * beat * SR), synth_harp(midi_to_hz(n), 0.75, 0.14))
        wrap_add(buf, int(b0 * beat * SR), synth_pizz(midi_to_hz(bass), 0.9, 0.22))
        wrap_add(buf, int((b0 + 2.5) * beat * SR), synth_pizz(midi_to_hz(bass + 7), 0.7, 0.18))
    for pos, note, dur_b in melody:
        wrap_add(buf, int(pos * beat * SR), synth_flute(midi_to_hz(note), dur_b * beat * 0.95, 0.17))
    return add_circular_reverb(buf, 0.25)


def build_ward_night() -> np.ndarray:
    # 4/4 mysterious cozy night market / sewers, 96 BPM, 8 bars = 32 beats, E minor
    beat = 60.0 / 96.0
    total_samples = int(round(32 * beat * SR))
    buf = np.zeros(total_samples, dtype=np.float64)
    chords = [
        (40, [52, 55, 59]), (48, [55, 60, 64]), (45, [57, 60, 64]), (47, [54, 59, 63]),
        (40, [52, 55, 59]), (43, [55, 59, 62]), (45, [57, 60, 64]), (47, [54, 59, 63]),
    ]
    melody = [
        (0, 76, 1.5), (1.5, 79, 0.5), (2, 78, 1.0), (3, 76, 1.0),
        (4, 72, 2.0), (6, 74, 1.0), (7, 76, 1.0),
        (8, 72, 1.5), (9.5, 71, 0.5), (10, 69, 2.0),
        (12, 71, 2.5), (14.5, 74, 0.5), (15, 75, 1.0),
        (16, 76, 1.5), (17.5, 79, 0.5), (18, 83, 1.0), (19, 79, 1.0),
        (20, 78, 1.5), (21.5, 76, 0.5), (22, 74, 2.0),
        (24, 72, 1.5), (25.5, 74, 0.5), (26, 76, 1.0), (27, 72, 1.0),
        (28, 71, 3.0), (31, 75, 1.0),
    ]
    for bar, (bass, notes) in enumerate(chords):
        b0 = bar * 4
        wrap_add(buf, int(b0 * beat * SR), synth_pad(midi_to_hz(notes[0]), 4 * beat, 0.10))
        wrap_add(buf, int(b0 * beat * SR), synth_pizz(midi_to_hz(bass), 1.0, 0.25))
        wrap_add(buf, int((b0 + 2.0) * beat * SR), synth_pizz(midi_to_hz(bass + 7), 0.9, 0.20))
        for step in range(4):
            wrap_add(buf, int((b0 + step + 0.5) * beat * SR), synth_harp(midi_to_hz(notes[step % 3] + 12), 0.9, 0.11))
    for pos, note, dur_b in melody:
        wrap_add(buf, int(pos * beat * SR), synth_celesta(midi_to_hz(note), dur_b * beat * 1.1, 0.21))
    return add_circular_reverb(buf, 0.28)


def build_boss_siege() -> np.ndarray:
    # 4/4 dramatic playful boss siege, 132 BPM, 8 bars = 32 beats, D minor
    beat = 60.0 / 132.0
    total_samples = int(round(32 * beat * SR))
    buf = np.zeros(total_samples, dtype=np.float64)
    chords = [
        (38, [50, 53, 57]), (38, [50, 53, 57]), (46, [53, 58, 62]), (45, [52, 57, 61]),
        (38, [50, 53, 57]), (43, [55, 58, 62]), (46, [53, 58, 62]), (45, [52, 57, 61]),
    ]
    melody = [
        (0, 74, 0.75), (0.75, 74, 0.25), (1, 77, 1.0), (2, 81, 1.0), (3, 79, 1.0),
        (4, 77, 1.5), (5.5, 76, 0.5), (6, 74, 2.0),
        (8, 70, 1.0), (9, 74, 1.0), (10, 77, 1.0), (11, 74, 1.0),
        (12, 76, 1.5), (13.5, 73, 0.5), (14, 69, 2.0),
        (16, 74, 0.75), (16.75, 76, 0.25), (17, 77, 1.0), (18, 79, 1.0), (19, 81, 1.0),
        (20, 82, 1.5), (21.5, 79, 0.5), (22, 77, 2.0),
        (24, 77, 1.0), (25, 76, 1.0), (26, 74, 1.0), (27, 70, 1.0),
        (28, 73, 2.0), (30, 76, 1.0), (31, 73, 1.0),
    ]
    for bar, (bass, notes) in enumerate(chords):
        b0 = bar * 4
        for eighth in range(8):
            tpos = b0 + eighth * 0.5
            n = bass if eighth % 2 == 0 else bass + 12
            wrap_add(buf, int(tpos * beat * SR), synth_pizz(midi_to_hz(n), 0.28, 0.23))
            if eighth % 2 == 0:
                wrap_add(buf, int(tpos * beat * SR), synth_kick(0.15, 0.24 if eighth in (0, 4) else 0.16))
            else:
                wrap_add(buf, int(tpos * beat * SR), synth_woodblock(1150.0, 0.04, 0.09))
        wrap_add(buf, int(b0 * beat * SR), synth_brass(midi_to_hz(notes[0]), 2.0 * beat, 0.12))
        wrap_add(buf, int((b0 + 2) * beat * SR), synth_brass(midi_to_hz(notes[2]), 1.8 * beat, 0.12))
    for pos, note, dur_b in melody:
        wrap_add(buf, int(pos * beat * SR), synth_brass(midi_to_hz(note), dur_b * beat * 0.92, 0.21))
    return add_circular_reverb(buf, 0.16)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    tracks = {
        "menu_cozy.ogg": build_menu_cozy,
        "ward_market.ogg": build_ward_market,
        "ward_rooftops.ogg": build_ward_rooftops,
        "ward_night.ogg": build_ward_night,
        "boss_siege.ogg": build_boss_siege,
    }
    for filename, fn in tracks.items():
        path = os.path.join(OUT_DIR, filename)
        buf = fn()
        normalize_and_save_ogg(buf, path)
        sz = os.path.getsize(path)
        print(f"Generated {filename}: {len(buf)/SR:.2f}s, {sz/1024:.1f} KB")


if __name__ == "__main__":
    main()
