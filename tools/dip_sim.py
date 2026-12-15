#!/usr/bin/env python3
"""Simulation of the jumper (DIP) auto-detection used by lib/dip.dart.

The device cannot know which reference resistor is physically installed. It
measures a node voltage and converts it with the reference the *app tells it*
(`type`), then recommends a better type if the result falls outside that
type's window (thresholds copied from firmware thermistor.ino::configInput).

The tracker must therefore (a) only trust a measurement after the physical
jumper has really changed, and (b) never accept one taken with the wrong jumper.
This script runs the same decision logic as lib/dip.dart against a model of the
hardware and a user who changes the jumper after a random delay.
"""
import math, random

TYPES = ["P1", "P5", "P10", "N2", "N10", "N20"]
RREF = {"P1": 330, "P5": 1500, "P10": 3300, "N2": 22e3, "N10": 150e3, "N20": 470e3}
VSUP, VMAX = 3.3, 0.99          # firmware: 3.3 V divider, ADC window edge at 0.99 V


NOISE_ABS, NOISE_REL = 0.002, 0.002   # ADC noise: 2 mV + 0.2 %  (12 bit, 16x oversampled)
_rng = random.Random(7)


def measure(r_true, physical, assumed):
    """What the firmware returns for /config/input?type=<assumed>."""
    v = VSUP * r_true / (r_true + RREF[physical])
    v = min(max(v + _rng.gauss(0, NOISE_ABS + NOISE_REL * v), 0.0005), 1.0)   # noisy, ADC saturates at 1 V
    r = RREF[assumed] * v / (VSUP - v)                         # conversion with the ASSUMED reference
    i = TYPES.index(assumed)
    f = VMAX / (VSUP - VMAX)
    rec = i
    if i > 0 and r <= RREF[TYPES[i - 1]] * f:
        rec = i - 1
    elif i < len(TYPES) - 1 and r > RREF[assumed] * f:
        rec = i + 1
    return r, TYPES[rec]


def window_type(r):
    """Type whose measuring window contains r (thresholds as in firmware configInput)."""
    f = VMAX / (VSUP - VMAX)
    for i, t in enumerate(TYPES):
        if r <= RREF[t] * f:
            return i
    return len(TYPES) - 1


class DipTracker:                       # <- mirrored 1:1 in lib/dip.dart
    MOVED_ABS = 0.012                   # node voltage change (V) ...
    MOVED_REL = 0.03                    # ... or fraction that counts as "jumper moved" (> 5 sigma of ADC noise)
    SAT = 0.97                          # node voltage at/above which the ADC is considered saturated
    LOW_V = 0.02                        # below this the resistance estimate is too noisy to jump by more than one step

    def __init__(self):
        self.assumed = "P10"            # firmware's start type
        self.last_v = None
        self.last_sat = False
        self.bound = None               # (R, direction)  +1: R >= bound, -1: R ~= bound
        self.done_r = None
        self.state = "start"

    def feed(self, r, rec, confirmed=False):
        """r: resistance computed by the device for `assumed`; rec: type it recommends.
        confirmed: the user pressed "I have set it". Returns waiting | inconsistent | switch | done."""
        v = VSUP * r / (r + RREF[self.assumed])
        sat = v >= self.SAT
        if self.last_v is not None:
            # both readings saturated: the node voltage cannot show that the jumper moved
            moved = abs(v - self.last_v) > max(self.MOVED_ABS, self.MOVED_REL * max(v, self.last_v)) and not (sat and self.last_sat)
            if not (moved or confirmed):
                return self._set("waiting")
            if not self._consistent(r):
                return self._set("inconsistent")
        if rec == self.assumed:
            self.done_r = r
            return self._set("done")
        i = TYPES.index(self.assumed)
        if sat or TYPES.index(rec) > i:
            nxt = max(i + 1, TYPES.index("N10"))                  # R is above the window: skip ahead
            nxt = min(nxt, len(TYPES) - 1)
            self.bound = (r, 1)
        else:
            nxt = min(window_type(r), i - 1) if v >= self.LOW_V else i - 1
            nxt = max(nxt, 0)
            self.bound = (r, -1)
        self.last_v, self.last_sat, self.assumed = v, sat, TYPES[nxt]
        return self._set("switch")

    def _set(self, s):
        self.state = s
        return s

    def _consistent(self, r):
        if self.bound is None:
            return True
        b, d = self.bound
        return r >= 0.9 * b if d > 0 else (0.5 * b <= r <= 1.5 * b)


def run(r_true, rng, error_rate=0.0):
    t = DipTracker()
    phys = "P10"                        # the user was told to start at P10 (first step: explicit confirm)
    pending = None
    confirms = 0
    waited = 0
    first = True
    for step in range(300):
        if pending is None and t.assumed != phys and not first:
            wrong = rng.random() < error_rate
            target = rng.choice([x for x in TYPES if x != t.assumed]) if wrong else t.assumed
            pending = (step + rng.randint(1, 5), target)
        if pending and step >= pending[0]:
            phys, pending = pending[1], None
        r, rec = measure(r_true, phys, t.assumed)
        confirmed = first                                  # first measurement is always confirmed by the user
        if t.state == "waiting" and phys == t.assumed and waited >= 3:
            confirmed = True                               # user sees "waiting" with the switches set -> presses the button
            confirms += 1
        waited = waited + 1 if t.state == "waiting" else 0
        out = t.feed(r, rec, confirmed)
        first = False
        if out == "done":
            return phys == t.assumed and abs(t.done_r - r_true) <= 0.15 * r_true, t, phys, confirms
        # "inconsistent" is not terminal: the UI warns "values do not match, check the switches" and keeps polling
    return (None if t.state == "inconsistent" else False), t, phys, confirms


for err in (0.0, 0.15):
    rng = random.Random(1)
    n = bad = detected = 0
    total_confirms = total_changes = 0
    wrong = []
    for _ in range(20000):
        r_true = 10 ** rng.uniform(math.log10(40), math.log10(150e3))   # 40 ohm .. 150 kohm
        ok, t, phys, confirms = run(r_true, rng, err)
        n += 1
        total_confirms += confirms
        if ok is None:
            detected += 1
        elif not ok:
            bad += 1
            wrong.append((round(r_true), phys, t.assumed, None if t.done_r is None else round(t.done_r), t.state))
    print(f"user error rate {err:.0%}: {n} runs, {bad} accepted wrong/not converged, {detected} ended warning the user, "
          f"avg manual confirms {total_confirms / n:.2f}")
    for w in wrong[:5]:
        print("   r_true=%s physical=%s assumed=%s accepted_R=%s state=%s" % w)
    # With a correctly operating user the tracker must never accept a wrong jumper.
    # With user mistakes some are only detectable by the final verification measurement (see lib/pages/config/sensor.dart).
    if err == 0 and bad:
        raise SystemExit(1)
