import 'package:flutter/material.dart';

import '../../theme/broom_style.dart';

/// 주 동작 단추: 그라디언트, 글로우, 올라가는 호버, 눌리면 줄어듦.
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradient = BroomAccent.accent,
    this.large = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final LinearGradient gradient;
  final bool large;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _hover = false, _down = false, _focus = false;

  @override
  void didUpdateWidget(GradientButton old) {
    super.didUpdateWidget(old);
    if (widget.onPressed == null) _down = false; // 누른 채로 꺼지면 떼는 알림이 오지 않는다
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final b = context.broom;
    return BroomPressable(
      onPressed: widget.onPressed,
      onHover: (v) => setState(() => _hover = v),
      onFocus: (v) => setState(() => _focus = v),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _down ? 0.96 : (_hover && enabled ? 1.03 : 1),
          duration: const Duration(milliseconds: 120),
          child: AnimatedOpacity(
            opacity: enabled ? 1 : 0.4,
            duration: const Duration(milliseconds: 150),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: widget.large ? 22 : 16, vertical: widget.large ? 13 : 9),
              decoration: BoxDecoration(
                gradient: widget.gradient,
                borderRadius: BorderRadius.circular(999),
                boxShadow: enabled
                    ? b.glow(widget.gradient.colors.first, blur: _hover ? 30 : 18, alpha: _hover ? 0.6 : 0.4)
                    : null,
              ),
              foregroundDecoration: _focus && enabled ? broomFocusRing(Colors.white) : null,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: widget.large ? 16 : 14, color: Colors.white),
                  const SizedBox(width: 8),
                ],
                Text(widget.label,
                    style: TextStyle(
                      fontSize: widget.large ? 14.5 : 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    )),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// 보조 단추: 글래스 윤곽.
class GhostButton extends StatefulWidget {
  const GhostButton({super.key, required this.label, required this.onPressed, this.icon, this.small = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool small;

  @override
  State<GhostButton> createState() => _GhostButtonState();
}

class _GhostButtonState extends State<GhostButton> {
  bool _hover = false, _focus = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final b = context.broom;
    final fg = Theme.of(context).colorScheme.onSurface;
    return BroomPressable(
      onPressed: widget.onPressed,
      onHover: (v) => setState(() => _hover = v),
      onFocus: (v) => setState(() => _focus = v),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 10 : 14, vertical: widget.small ? 5 : 8),
          decoration: BoxDecoration(
            color: _hover && enabled ? b.glassHover : b.glassBottom,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _hover && enabled ? b.borderStrong : b.border),
          ),
          foregroundDecoration: _focus && enabled ? broomFocusRing(BroomAccent.violet) : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.icon != null) ...[Icon(widget.icon, size: 13, color: fg), const SizedBox(width: 6)],
              Text(widget.label, style: TextStyle(fontSize: widget.small ? 11.5 : 12.5, fontWeight: FontWeight.w600, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 키보드 초점 윤곽. 앞쪽 장식(foregroundDecoration)으로 그려 단추 크기를 바꾸지 않는다.
BoxDecoration broomFocusRing(Color color, {double radius = 999}) =>
    BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: color, width: 2));

/// 직접 그린 단추를 화면 낭독기에 단추로 알리고, Tab 으로 초점을 받아 Enter·Space 로 누를 수 있게 한다.
/// (GestureDetector 만으로는 글자로만 읽히고 키보드로 닿지 않는다.) 여럿 중 하나를 고르는 단추는 [selected]도 알린다.
/// [checked]를 주면 단추가 아니라 체크박스로 알린다 ([mixed]는 일부 선택). 글자가 없는 것은 [label]로 이름을 준다.
class BroomPressable extends StatelessWidget {
  const BroomPressable({
    super.key,
    required this.onPressed,
    required this.onHover,
    required this.onFocus,
    required this.child,
    this.selected,
    this.checked,
    this.mixed,
    this.label,
  });

  final VoidCallback? onPressed;
  final ValueChanged<bool> onHover;
  final ValueChanged<bool> onFocus;
  final Widget child;
  final bool? selected;
  final bool? checked;
  final bool? mixed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      container: true,
      button: checked == null,
      enabled: enabled,
      selected: selected,
      checked: checked,
      mixed: mixed,
      label: label,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: onHover,
        onShowFocusHighlight: onFocus,
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => onPressed?.call())},
        child: child,
      ),
    );
  }
}

/// 그라디언트 체크박스. [value]가 null이면 일부 선택, [onChanged]가 null이면 꺼진 것(마우스와 키보드 모두).
/// [label]은 화면에 보이지 않고 화면 낭독기가 무엇의 체크박스인지 읽는 이름이다.
class BroomCheckbox extends StatefulWidget {
  const BroomCheckbox({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool? value;
  final ValueChanged<bool>? onChanged;

  @override
  State<BroomCheckbox> createState() => _BroomCheckboxState();
}

class _BroomCheckboxState extends State<BroomCheckbox> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final on = value != false;
    final b = context.broom;
    final onChanged = widget.onChanged;
    final toggle = onChanged == null ? null : () => onChanged(value != true);
    return BroomPressable(
      onPressed: toggle,
      onHover: (_) {},
      onFocus: (v) => setState(() => _focus = v),
      label: widget.label,
      checked: value == true,
      mixed: value == null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: toggle,
        // 상자가 작아 윤곽선을 안에 그리면 묻힌다: 자리를 차지하지 않게 바깥에 두른다.
        child: Stack(clipBehavior: Clip.none, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              gradient: on ? BroomAccent.accent : null,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: on ? Colors.transparent : b.borderStrong, width: 1.5),
              boxShadow: on ? b.glow(BroomAccent.violet, blur: 10, alpha: 0.5) : null,
            ),
            child: on
                ? Center(
                    child: value == null
                        ? Container(width: 8, height: 2, color: Colors.white)
                        : CustomPaint(size: const Size(10, 8), painter: _CheckPainter()),
                  )
                : null,
          ),
          if (_focus && toggle != null)
            Positioned.fill(
              left: -4,
              top: -4,
              right: -4,
              bottom: -4,
              child: IgnorePointer(child: DecoratedBox(decoration: broomFocusRing(BroomAccent.violet, radius: 10))),
            ),
        ]),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(0.5, size.height * 0.55)
        ..lineTo(size.width * 0.38, size.height - 0.5)
        ..lineTo(size.width - 0.5, 0.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}

/// 여럿 중 하나를 고르는 알약 단추 (디스크 고르기 등). [GhostButton]처럼 호버에 반응하고,
/// 고른 것은 그라디언트로 채우고 체크 표시를 붙인다 (색만으로 구분하지 않도록).
class SelectChip extends StatefulWidget {
  const SelectChip({super.key, required this.label, required this.selected, required this.onSelected});

  final String label;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  State<SelectChip> createState() => _SelectChipState();
}

class _SelectChipState extends State<SelectChip> {
  static const _anim = Duration(milliseconds: 140);
  bool _hover = false, _down = false, _focus = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onSelected != null;
    final sel = widget.selected;
    final b = context.broom;
    final light = Theme.of(context).brightness == Brightness.light;
    final hover = _hover && enabled;
    final fg = sel ? Colors.white : Theme.of(context).colorScheme.onSurface;
    // 호버는 보조 단추(GhostButton)보다 확실히 드러나게: 보라 틴트 배경 + 보라 윤곽 + 글로우 + 살짝 떠오름.
    // 라이트 테마는 글로우가 약하게 그려지므로(glowScale) 틴트와 윤곽이 대부분을 맡는다.
    final Color background;
    final Color borderColor;
    if (sel) {
      background = Colors.transparent;
      borderColor = hover ? Colors.white.withValues(alpha: 0.7) : Colors.transparent;
    } else if (hover) {
      background = BroomAccent.violet.withValues(alpha: light ? 0.14 : 0.24);
      borderColor = BroomAccent.violet.withValues(alpha: light ? 0.85 : 0.95);
    } else {
      background = b.glassBottom;
      borderColor = b.border;
    }
    return BroomPressable(
      onPressed: widget.onSelected,
      onHover: (v) => setState(() => _hover = v),
      onFocus: (v) => setState(() => _focus = v),
      selected: sel,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onSelected,
        child: AnimatedScale(
          scale: _down ? 0.96 : (hover ? 1.05 : 1),
          duration: _anim,
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: _anim,
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              gradient: sel ? BroomAccent.accent : null,
              color: sel ? null : background,
              borderRadius: BorderRadius.circular(999),
              // 두께는 늘 1.5 로 둔다 — 호버 때 두께가 바뀌면 글자가 밀린다.
              border: Border.all(color: borderColor, width: 1.5),
              boxShadow: sel
                  ? b.glow(BroomAccent.violet, blur: hover ? 28 : 12, alpha: hover ? 0.75 : 0.4)
                  : (hover ? b.glow(BroomAccent.violet, blur: 18, alpha: 0.5) : null),
            ),
            foregroundDecoration: _focus && enabled ? broomFocusRing(sel ? Colors.white : BroomAccent.violet) : null,
            child: Opacity(
              opacity: enabled ? 1 : 0.4,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (sel) ...[Icon(Icons.check_rounded, size: 14, color: fg), const SizedBox(width: 6)],
                // 굵기는 바꾸지 않는다 — 글자 폭이 바뀌면 옆 칩이 밀린다.
                Text(widget.label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
