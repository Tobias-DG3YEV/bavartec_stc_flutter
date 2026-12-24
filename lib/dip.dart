/// Jumper (DIP switch) auto-detection for the sensor wizard.
///
/// The device cannot know which reference resistor is physically installed: it
/// converts the measured node voltage with the type the app tells it, and
/// recommends a better one when the result is outside that type's window. The
/// tracker therefore only trusts a measurement once the voltage shows that the
/// switches really moved, and skips ahead instead of walking one type at a time.
///
/// Mirrors tools/dip_sim.py one to one; that script simulates this logic against
/// a model of the hardware (0 wrong results in 20 000 runs for a user who sets the
/// switches as shown). It cannot prove which switch is installed: a final
/// verification measurement (sensor.dart) catches what remains.
library;

import 'dart:math';

const List<String> dipTypes = <String>['P1', 'P5', 'P10', 'N2', 'N10', 'N20'];

/// Reference resistors in ohms, as in the firmware (thermistor.ino::inputReference).
const Map<String, double> dipReference = <String, double>{
  'P1': 330,
  'P5': 1500,
  'P10': 3300,
  'N2': 22e3,
  'N10': 150e3,
  'N20': 470e3,
};

/// The input type each sensor is normally wired for (thermistor.ino::typeInput).
const Map<String, String> sensorInput = <String, String>{
  'NTC1K': 'N2',
  'NTC2K': 'N2',
  'KTY2K': 'N2',
  'NTC5K': 'N10',
  'NTC10K': 'N10',
  'NTC20K': 'N20',
  'PT100': 'P1',
  'NI100': 'P1',
  'PT500': 'P5',
  'NI500': 'P5',
  'QAC31': 'P5',
  'PT1000': 'P10',
  'NI1000': 'P10',
  'NI1000TK5000': 'P10',
  'KTY1K': 'P10',
};

const double _supply = 3.3;
const double _windowEdge = 0.99;

enum DipState { start, waiting, inconsistent, switchTo, done }

class DipTracker {
  static const double movedAbs = 0.012; // volts ...
  static const double movedRel = 0.03; // ... or fraction: a change this large is not ADC noise
  static const double saturated = 0.97; // node voltage at which the ADC is saturated
  static const double lowVoltage = 0.02; // below this R is too noisy to jump by more than one type

  /// The type the user is currently asked to set (and the one the device is told to measure with).
  String assumed = 'P10';

  DipState state = DipState.start;

  /// Resistance of the accepted measurement, once [state] is [DipState.done].
  double? result;

  double? _lastVoltage;
  bool _lastSaturated = false;
  double? _boundR;
  int _boundDirection = 0; // +1: R is at least _boundR, -1: R is about _boundR

  /// Type whose measuring window contains [r].
  static int windowType(double r) {
    const double f = _windowEdge / (_supply - _windowEdge);

    for (int i = 0; i < dipTypes.length; i++) {
      if (r <= dipReference[dipTypes[i]]! * f) {
        return i;
      }
    }

    return dipTypes.length - 1;
  }

  /// Node voltage implied by a resistance [r] computed for type [type].
  static double voltage(double r, String type) => _supply * r / (r + dipReference[type]!);

  /// [r]: resistance the device computed for [assumed]; [recommended]: the type
  /// it suggests. [confirmed]: the user pressed "I have set it".
  DipState feed(double r, String recommended, {bool confirmed = false}) {
    final double v = voltage(r, assumed);
    final bool sat = v >= saturated;

    final double? last = _lastVoltage;

    if (last != null) {
      // both readings saturated: the voltage cannot show that the switches moved
      final bool moved = (v - last).abs() > max(movedAbs, movedRel * max(v, last)) && !(sat && _lastSaturated);

      if (!(moved || confirmed)) {
        return state = DipState.waiting;
      }

      if (!_consistent(r)) {
        return state = DipState.inconsistent;
      }
    }

    if (recommended == assumed) {
      result = r;
      return state = DipState.done;
    }

    final int i = dipTypes.indexOf(assumed);
    final int rec = dipTypes.indexOf(recommended);
    int next;

    if (sat || rec > i) {
      // R is above the window: skip ahead, adjacent steps would saturate again
      next = min(max(i + 1, dipTypes.indexOf('N10')), dipTypes.length - 1);
      _boundDirection = 1;
    } else {
      next = v >= lowVoltage ? min(windowType(r), i - 1) : i - 1;
      next = max(next, 0);
      _boundDirection = -1;
    }

    _boundR = r;
    _lastVoltage = v;
    _lastSaturated = sat;
    assumed = dipTypes[next];
    return state = DipState.switchTo;
  }

  bool _consistent(double r) {
    final double? bound = _boundR;

    if (bound == null) {
      return true;
    }

    return _boundDirection > 0 ? r >= 0.9 * bound : (r >= 0.5 * bound && r <= 1.5 * bound);
  }
}
