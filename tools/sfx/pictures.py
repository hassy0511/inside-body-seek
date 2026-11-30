"""Pictures of the effects: waveform over spectrogram, old above new.

sheet(new_dir, old_dir, out_png): one cell per cue (names sorted), each cell
the old file (if there was one) above the new one, both on the same time axis
(0 - 1.5 s) and the same frequency axis (0 - 11 kHz, log scale), with the
harsh 2 - 5 kHz band marked.
"""
from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from scipy import signal  # noqa: E402

from . import measure as M  # noqa: E402

T_MAX = 1.5
F_MAX = 11000


def _draw(ax_w, ax_s, x, sr, label, color, xlabels=True):
    t = np.arange(len(x)) / sr
    ax_w.plot(t, x, color=color, lw=0.4)
    ax_w.set_xlim(0, T_MAX)
    ax_w.set_ylim(-1, 1)
    ax_w.set_yticks([])
    ax_w.set_xticks([])
    ax_w.text(0.995, 0.92, label, transform=ax_w.transAxes, ha="right", va="top", fontsize=6.5)
    nper = 512 if sr > 30000 else 256
    f, tt, S = signal.spectrogram(np.concatenate([x, np.zeros(nper)]), sr, nperseg=nper,
                                  noverlap=nper * 3 // 4, window="hann")
    S = 10 * np.log10(S + 1e-14)
    ax_s.pcolormesh(tt, f, S, vmin=S.max() - 70, vmax=S.max(), cmap="magma", shading="auto",
                    rasterized=True)
    ax_s.set_xlim(0, T_MAX)
    ax_s.set_ylim(100, F_MAX)
    ax_s.set_yscale("log")
    ax_s.axhspan(2000, 5000, xmin=0.985, xmax=1.0, color="#3fd0ff")
    ax_s.set_yticks([200, 1000, 5000])
    ax_s.set_yticklabels(["200", "1k", "5k"], fontsize=5)
    ax_s.set_xticks([0, 0.5, 1.0, 1.5])
    # time labels only under the lowest spectrogram of a cell: under the old one they ran
    # into the new waveform's label
    ax_s.set_xticklabels(["0", ".5", "1", "1.5 s"] if xlabels else [], fontsize=5)
    ax_s.tick_params(length=1.5, pad=1)


def sheet(names: list[str], new_dir: Path, old_dir: Path | None, out_png: Path, cols: int = 6):
    rows = int(np.ceil(len(names) / cols))
    fig = plt.figure(figsize=(cols * 2.7, rows * 2.45), dpi=110)
    gs = fig.add_gridspec(rows, cols, hspace=0.32, wspace=0.18, left=0.02, right=0.99,
                          top=1 - 0.35 / rows, bottom=0.02)
    for i, n in enumerate(names):
        cell = gs[i // cols, i % cols].subgridspec(4, 1, height_ratios=[0.45, 1, 0.45, 1], hspace=0.08)
        old = (old_dir / f"{n}.wav") if old_dir else None
        axes = [fig.add_subplot(cell[k]) for k in range(4)]
        if old is not None and old.exists():
            x, sr = M.read(old)
            mm = M.measure(x, sr)
            _draw(axes[0], axes[1], x, sr, f"old {mm['seconds']:.2f} s  {mm['mpeak']:.0f} LUFS  {sr // 1000} kHz", "#888",
                  xlabels=False)
        else:
            for a in axes[:2]:
                a.axis("off")
            axes[0].text(0.5, 0.0, "(new cue)", transform=axes[0].transAxes, ha="center", fontsize=7, color="#888")
        x, sr = M.read(new_dir / f"{n}.wav")
        mm = M.measure(x, sr)
        _draw(axes[2], axes[3], x, sr, f"new {mm['seconds']:.2f} s  {mm['mpeak']:.0f} LUFS", "#1b6fd0")
        axes[0].set_title(n, fontsize=9, fontweight="bold", loc="left", pad=2)
    fig.suptitle("Sound effects: old (grey, numpy 22 kHz) above new (blue, tools/sfx). "
                 "Spectrogram 100 Hz - 11 kHz, log; the blue tick marks 2 - 5 kHz.", fontsize=10, y=1 - 0.08 / rows)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png)
    plt.close(fig)


def one(x: np.ndarray, sr: int, out_png: Path, title: str = ""):
    """A larger picture of one cue (for looking while designing)."""
    fig, (a, b) = plt.subplots(2, 1, figsize=(7, 4), dpi=100, gridspec_kw={"height_ratios": [1, 2]})
    _draw(a, b, x, sr, title, "#1b6fd0")
    b.set_xlim(0, max(0.3, len(x) / sr))
    a.set_xlim(0, max(0.3, len(x) / sr))
    fig.tight_layout()
    fig.savefig(out_png)
    plt.close(fig)
