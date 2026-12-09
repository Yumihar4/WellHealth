import 'package:flutter_test/flutter_test.dart';
import 'package:wellhealth/pressure_guide.dart';

void main() {
  test('adult ranges use either component and give severe values priority', () {
    for (final (top, bottom, expected) in [
      (89, 60, PressureBand.low),
      (100, 59, PressureBand.low),
      (90, 60, PressureBand.normal),
      (119, 79, PressureBand.normal),
      (120, 79, PressureBand.elevated),
      (129, 59, PressureBand.elevated),
      (129, 80, PressureBand.high1),
      (130, 70, PressureBand.high1),
      (140, 59, PressureBand.high2),
      (130, 90, PressureBand.high2),
      (180, 120, PressureBand.high2),
      (181, 75, PressureBand.severe),
      (150, 121, PressureBand.severe),
      (80, 120, null),
    ]) {
      expect(classify(top, bottom), expected, reason: '$top/$bottom');
    }
  });
}
