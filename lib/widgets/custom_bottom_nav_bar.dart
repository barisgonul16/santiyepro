import 'package:flutter/material.dart';
import '../theme/theme_colors.dart';

class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;
  final List<BottomNavItem> items;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    // Açık sayfa kısayollarda yoksa (currentIndex -1) hiçbiri seçili görünmez.
    final secimVar = currentIndex >= 0 && currentIndex < items.length;
    final koyu = ThemeColors.isDark(context);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Container(
        height: 74,
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        decoration: BoxDecoration(
          color: koyu ? const Color(0xFF262626) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: koyu ? const Color(0xFF444444) : const Color(0xFFDADDE1)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: koyu ? 0.55 : 0.16), blurRadius: 18, offset: const Offset(0, 6)),
          ],
        ),
        padding: const EdgeInsets.all(5),
        child: LayoutBuilder(
          builder: (context, kutu) {
            final en = kutu.maxWidth / items.length;
            return Stack(
              children: [
                // Turuncu zemin, sayfa değişince yeni yerine kayar.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: en * (secimVar ? currentIndex : 0),
                  top: 0,
                  bottom: 0,
                  width: en,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: secimVar ? Colors.orange : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (int i = 0; i < items.length; i++) Expanded(child: _oge(context, i, secimVar && i == currentIndex)),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _oge(BuildContext context, int i, bool secili) {
    final renk = secili ? Colors.black : ThemeColors.textSecondary(context);
    return Semantics(
      button: true,
      selected: secili,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onTap(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(items[i].icon, size: 25, color: renk),
                const SizedBox(height: 3),
                // Uzun ad ve büyük yazı boyutu tek satıra sığdırılır.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      items[i].label,
                      maxLines: 1,
                      style: TextStyle(
                          color: renk,
                          fontSize: 12.5,
                          letterSpacing: 0,
                          fontWeight: secili ? FontWeight.w700 : FontWeight.w500),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BottomNavItem {
  final IconData icon;
  final String label;
  final Color color;

  const BottomNavItem({
    required this.icon,
    required this.label,
    required this.color,
  });
}

