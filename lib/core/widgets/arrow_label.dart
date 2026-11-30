import 'package:material_ui/material_ui.dart';

/// Button label with a trailing arrow: "Continue →".
class ArrowLabel extends StatelessWidget {
  const ArrowLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
      const SizedBox(width: 10),
      const Icon(Icons.arrow_forward_rounded),
    ],
  );
}
