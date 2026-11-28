import 'package:flutter/material.dart';

import '../core/strings.dart';

/// A compact HSV picker: a saturation/value field with a hue strip. Drawn from
/// gradients, so there is no package and no asset behind it.
Future<int?> showColorPicker(
  BuildContext context, {
  required Color initial,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ColorPickerSheet(initial: initial),
  );
}

class _ColorPickerSheet extends StatefulWidget {
  const _ColorPickerSheet({required this.initial});

  final Color initial;

  @override
  State<_ColorPickerSheet> createState() => _ColorPickerSheetState();
}

class _ColorPickerSheetState extends State<_ColorPickerSheet> {
  late double _hue;
  late double _sat;
  late double _value;

  @override
  void initState() {
    super.initState();
    final hsv = HSVColor.fromColor(widget.initial);
    _hue = hsv.hue;
    _sat = hsv.saturation;
    _value = hsv.value.clamp(0.35, 1.0);
  }

  Color get _color => HSVColor.fromAHSV(1, _hue, _sat, _value).toColor();

  void _pickSaturation(Offset local, Size size) {
    setState(() {
      _sat = (local.dx / size.width).clamp(0.0, 1.0);
      _value = (1 - local.dy / size.height).clamp(0.0, 1.0);
    });
  }

  void _pickHue(double x, double width) {
    setState(() {
      _hue = (x / width).clamp(0.0, 1.0) * 360;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hex = _color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(S.customColor, style: text.titleMedium),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, 148);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (details) =>
                      _pickSaturation(details.localPosition, size),
                  onPanUpdate: (details) =>
                      _pickSaturation(details.localPosition, size),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      children: [
                        Container(
                          width: size.width,
                          height: size.height,
                          color: HSVColor.fromAHSV(1, _hue, 1, 1).toColor(),
                        ),
                        DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.white, Color(0x00FFFFFF)],
                            ),
                          ),
                          child: SizedBox(
                            width: size.width,
                            height: size.height,
                          ),
                        ),
                        DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00000000), Colors.black],
                            ),
                          ),
                          child: SizedBox(
                            width: size.width,
                            height: size.height,
                          ),
                        ),
                        Positioned(
                          left: _sat * (size.width - 20),
                          top: (1 - _value) * (size.height - 20),
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _color,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.4,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (details) =>
                      _pickHue(details.localPosition.dx, width),
                  onPanUpdate: (details) =>
                      _pickHue(details.localPosition.dx, width),
                  child: SizedBox(
                    height: 30,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 14,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFF44336),
                                Color(0xFFFFEB3B),
                                Color(0xFF4CAF50),
                                Color(0xFF00BCD4),
                                Color(0xFF2196F3),
                                Color(0xFF9C27B0),
                                Color(0xFFF44336),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: (_hue / 360) * (width - 24),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: HSVColor.fromAHSV(
                                1,
                                _hue,
                                1,
                                1,
                              ).toColor(),
                              border: Border.all(
                                color: Colors.white,
                                width: 2.4,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.outline.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '#$hex',
                  textDirection: TextDirection.ltr,
                  style: text.labelMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(S.cancel),
                ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(_color.toARGB32()),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  child: const Text(S.done),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
