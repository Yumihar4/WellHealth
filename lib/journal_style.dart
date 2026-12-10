import 'package:material_ui/material_ui.dart';

const clinicalRed = Color(0xffb51f36);
const journalInk = Color(0xff172b36);
const journalPaper = Color(0xfff6f3f8);
const journalTitle = TextStyle(
  fontFamily: "serif",
  fontWeight: FontWeight.w700,
  fontSize: 37,
  height: 1.14,
  letterSpacing: -1.4,
  color: journalInk,
);

class JournalHeading extends StatelessWidget {
  final String title;
  final IconData icon;
  const JournalHeading(this.title, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: Text(title, style: journalTitle)),
        const SizedBox(width: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xffffebed),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Icon(icon, color: clinicalRed, size: 24),
          ),
        ),
      ],
    ),
  );
}

AppBar journalBar(
  BuildContext context, {
  String? action,
  VoidCallback? onAction,
  bool close = false,
}) => AppBar(
  backgroundColor: Colors.white,
  surfaceTintColor: Colors.transparent,
  scrolledUnderElevation: 0,
  leading: IconButton(
    tooltip: close
        ? 'Close'
        : MaterialLocalizations.of(context).backButtonTooltip,
    icon: Icon(
      close ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded,
      size: 21,
    ),
    onPressed: () => Navigator.maybePop(context),
  ),
  actions: [
    if (action != null)
      Padding(
        padding: const EdgeInsets.only(right: 16),
        child: FilledButton(
          onPressed: onAction,
          style: FilledButton.styleFrom(
            backgroundColor: clinicalRed,
            minimumSize: const Size(48, 44),
            shape: const StadiumBorder(),
          ),
          child: Text(action),
        ),
      ),
  ],
);
