import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../shared/themes/shad_theme.dart';

class OtpInputComponent extends StatefulWidget {
  const OtpInputComponent({
    super.key,
    required this.onChanged,
    this.enabled = true,
  });

  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  State<OtpInputComponent> createState() => _OtpInputComponentState();
}

class _OtpInputComponentState extends State<OtpInputComponent> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_controller, _focus]),
      builder: (context, _) {
        final code = _controller.text;
        return Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: Row(
                children: [
                  for (var index = 0; index < 6; index++) ...[
                    if (index > 0) const SizedBox(width: StitchSpace.xs),
                    Expanded(
                      child: Container(
                        alignment: Alignment.center,
                        constraints: const BoxConstraints(
                          minHeight: StitchSpace.touchTarget,
                        ),
                        decoration: BoxDecoration(
                          color: palette[StitchColor.surfaceContainerLow],
                          borderRadius: StitchRadius.md,
                          border: Border.all(
                            color:
                                palette[_focus.hasFocus && index == code.length
                                    ? StitchColor.primary
                                    : StitchColor.outlineVariant],
                          ),
                        ),
                        child: Text(
                          index < code.length ? code[index] : '',
                          style: StitchText.monoMd,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Positioned.fill(
              child: Semantics(
                label: 'Six-digit verification code',
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  showCursor: false,
                  style: StitchText.monoMd.copyWith(color: Colors.transparent),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  onChanged: widget.onChanged,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
