import 'package:material_ui/material_ui.dart';

enum PressureBand {
  low('Low number', 'Top below 90 or bottom below 60'),
  normal('Normal range', 'Top 90–119 and bottom 60–79'),
  elevated('Elevated', 'Top 120–129 and bottom below 80'),
  high1('High · stage 1', 'Top 130–139 or bottom 80–89'),
  high2('High · stage 2', 'Top 140 or above or bottom 90 or above'),
  severe('Severely high', 'Top above 180 or bottom above 120');

  final String label, threshold;
  const PressureBand(this.label, this.threshold);
}

PressureBand? classify(int top, int bottom) {
  if (top <= 0 || bottom <= 0 || top <= bottom) return null;
  if (top > 180 || bottom > 120) return PressureBand.severe;
  if (top >= 140 || bottom >= 90) return PressureBand.high2;
  if (top >= 130 || bottom >= 80) return PressureBand.high1;
  if (top >= 120) return PressureBand.elevated;
  if (top < 90 || bottom < 60) return PressureBand.low;
  return PressureBand.normal;
}

class PressureGuide extends StatelessWidget {
  final Map<String, Object?>? reading;
  const PressureGuide(this.reading, {super.key});

  @override
  Widget build(BuildContext context) {
    final top = reading?['sys'] as int?, bottom = reading?['dia'] as int?;
    final band = top == null || bottom == null ? null : classify(top, bottom);
    final urgent = top != null && bottom != null && (top > 180 || bottom > 120);
    final guidance = switch (band) {
      PressureBand.low => 'If you feel dizzy, faint, or have repeated unusually low readings, contact your clinician. If you feel well, record the reading and watch for a pattern.',
      PressureBand.normal => 'Keep recording at the times you and your clinician agreed on. Your personal target may differ.',
      PressureBand.elevated => 'Record another measurement after a minute. Bring your log to your next routine visit if this pattern continues.',
      PressureBand.high1 || PressureBand.high2 => 'Sit quietly and recheck after at least one minute. If readings stay in this range, contact your clinician to review your log.',
      PressureBand.severe => 'If this is happening now and you have no emergency symptoms, recheck after at least one minute. If either number is still severely high, contact your clinician immediately.',
      null => 'Check the top and bottom numbers against your monitor and repeat the measurement.',
    };
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Adult range guide',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const Text(
            'For nonpregnant adults. During pregnancy or after delivery, follow your maternity team’s guidance.',
          ),
          if (reading != null) ...[
            const SizedBox(height: 12),
            Text(
              band?.label ?? 'Verify reading',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            if (urgent)
              const Text(
                'Chest pain, trouble breathing, new weakness, vision changes or difficulty speaking now? Call local emergency services immediately.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xffa21e34),
                ),
              ),
            Text(guidance),
            if (band != null && band != PressureBand.low && bottom! < 60)
              const Text(
                'The bottom number is also low. Discuss this combination with your clinician.',
              ),
          ],
          Material(
            color: Colors.white,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('View low-to-high chart'),
              children: [
                for (final level in PressureBand.values)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    selected: band == level,
                    leading: band == level
                        ? const Icon(Icons.check_circle)
                        : null,
                    title: Text(level.label),
                    subtitle: Text('${level.threshold} mmHg'),
                  ),
                const Text(
                  'Use the highest applicable high range. A single measurement cannot diagnose hypertension. Seek emergency help for signs of stroke or heart attack at any reading.',
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sources: American Heart Association adult blood pressure categories and home monitoring guidance; NHS low blood pressure guidance.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
