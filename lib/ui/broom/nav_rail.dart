import 'package:flutter/material.dart';

import '../../theme/broom_style.dart';
import 'buttons.dart';

class NavItem {
  const NavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// 왼쪽 레일: 아이콘 단추, 활성 항목에는 빛나는 그라디언트 알약. 앱 아이콘과 정보 단추는 앱 바에 있다.
class NavRail extends StatelessWidget {
  const NavRail({
    super.key,
    required this.index,
    required this.onChanged,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final List<NavItem> items;

  /// 단추 좌우 여백. 스크롤바(두께 4 + 끝 여백 2)와 글자 사이가 적어도 11px 떨어지게 한다.
  static const double _gutter = 17;

  @override
  Widget build(BuildContext context) {
    final b = context.broom;
    // 한 묶음으로 두지 않으면 Tab 이 높이 순서로 레일과 본문 사이를 오간다.
    return FocusTraversalGroup(
      child: Container(
        width: 104,
        decoration: BoxDecoration(color: b.rail, border: Border(right: BorderSide(color: b.border))),
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            // 항목이 많아 창 높이(최소 560)를 넘으면 넘치지 않고 스크롤한다.
            Expanded(
              // 스크롤 영역은 레일 전체 폭이어야 한다. 그냥 두면 글자 폭으로 줄어 스크롤바가 아이콘·글자를 덮는다.
              // 스크롤바는 얇게 오른쪽 끝에 붙이고, 단추의 좌우 여백(_gutter) 안에만 그린다.
              child: SizedBox(
                width: double.infinity,
                child: ScrollbarTheme(
                  data: ScrollbarTheme.of(context).copyWith(
                    thickness: const WidgetStatePropertyAll(4),
                    crossAxisMargin: 2,
                  ),
                  child: SingleChildScrollView(
                    child: Column(children: [
                      for (var i = 0; i < items.length; i++)
                        _RailButton(item: items[i], active: i == index, onTap: () => onChanged(i)),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailButton extends StatefulWidget {
  const _RailButton({required this.item, required this.active, required this.onTap});

  final NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_RailButton> createState() => _RailButtonState();
}

class _RailButtonState extends State<_RailButton> {
  static const _fade = Duration(milliseconds: 180);
  bool _hover = false, _focus = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = context.broom;
    final active = widget.active;
    final fg = active
        ? Colors.white
        : (_hover ? scheme.onSurface : scheme.onSurfaceVariant);
    return BroomPressable(
      onPressed: widget.onTap,
      onHover: (v) => setState(() => _hover = v),
      onFocus: (v) => setState(() => _focus = v),
      selected: active,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: NavRail._gutter),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // 활성 알약은 별도 레이어로 페이드한다. 한 BoxDecoration 을 그라디언트와 단색 사이에서
            // 애니메이션하면 양 끝에서 튀어 깜박임으로 보인다.
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(fit: StackFit.expand, children: [
                AnimatedContainer(
                  duration: _fade,
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: _hover && !active ? b.glassHover : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                AnimatedOpacity(
                  duration: _fade,
                  curve: Curves.easeOut,
                  opacity: active ? 1 : 0,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: BroomAccent.accent,
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: b.glow(BroomAccent.violet, blur: 20, alpha: 0.6),
                    ),
                  ),
                ),
                Icon(widget.item.icon, size: 19, color: fg),
                if (_focus)
                  DecoratedBox(decoration: broomFocusRing(active ? Colors.white : BroomAccent.violet, radius: 13)),
              ]),
            ),
            const SizedBox(height: 4),
            // 글자는 알약 밖에 있으므로, 활성일 때도 흰색이 아니라 본문색이어야 라이트 테마에서 보인다.
            Text(widget.item.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: active ? scheme.onSurface : fg)),
          ]),
        ),
      ),
    );
  }
}
