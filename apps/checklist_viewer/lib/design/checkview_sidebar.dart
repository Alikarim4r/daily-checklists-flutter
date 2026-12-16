import 'package:flutter/material.dart';
import 'checkview_tokens.dart';

class CvSidebarItem {
  const CvSidebarItem(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// CheckView-only premium rail; indices and navigation callbacks are retained.
class CvPremiumSidebar extends StatelessWidget {
  const CvPremiumSidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.expanded,
  });
  final List<CvSidebarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: CvMotion.of(context, CvMotion.spatial),
      curve: CvMotion.glide,
      width: expanded ? 242 : 82,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF223B59), Color(0xFF142538)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 25),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.asset(
                      'assets/branding/app_icon_simple.png',
                      width: 40,
                      height: 40,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.fact_check, color: Colors.white),
                    ),
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 12),
                    const Text(
                      'CheckView',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: expanded ? 13 : 9,
                  vertical: 4,
                ),
                child: _CvNavItem(
                  item: items[i],
                  expanded: expanded,
                  selected: i == selectedIndex,
                  onTap: () => onSelected(i),
                ),
              ),
            const Spacer(),
            if (expanded)
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'CHECKVIEW  /  INSPECTIONS',
                  style: TextStyle(
                    color: Color(0xFFADC0D3),
                    letterSpacing: 1.2,
                    fontSize: 10,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CvNavItem extends StatefulWidget {
  const _CvNavItem({
    required this.item,
    required this.expanded,
    required this.selected,
    required this.onTap,
  });
  final CvSidebarItem item;
  final bool expanded;
  final bool selected;
  final VoidCallback onTap;
  @override
  State<_CvNavItem> createState() => _CvNavItemState();
}

class _CvNavItemState extends State<_CvNavItem> {
  bool hovered = false;
  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final color = selected || hovered ? Colors.white : const Color(0xFFB7C8DA);
    return Tooltip(
      message: widget.expanded ? '' : widget.item.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: widget.item.label,
        child: MouseRegion(
          onEnter: (_) => setState(() => hovered = true),
          onExit: (_) => setState(() => hovered = false),
          child: AnimatedContainer(
            duration: CvMotion.of(context, CvMotion.standard),
            curve: CvMotion.glide,
            height: 49,
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF445C76)
                  : hovered
                  ? const Color(0xFF304B67)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected ? const Color(0xFF66809B) : Colors.transparent,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: widget.onTap,
                child: Row(
                  mainAxisAlignment: widget.expanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    SizedBox(width: widget.expanded ? 17 : 0),
                    Icon(
                      selected ? widget.item.selectedIcon : widget.item.icon,
                      color: color,
                      size: 21,
                    ),
                    if (widget.expanded) ...[
                      const SizedBox(width: 13),
                      Flexible(
                        child: Text(
                          widget.item.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color,
                            fontSize: 13.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
