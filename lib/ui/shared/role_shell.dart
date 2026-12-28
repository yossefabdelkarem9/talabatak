import 'package:flutter/material.dart';

class ShellTab {
  const ShellTab(this.label, this.icon, this.build);

  final String label;
  final IconData icon;
  final WidgetBuilder build;
}

/// Tabs for the work roles: a bar at the bottom on phones, a rail on wide
/// screens. Each tab opens its data the first time it is shown.
class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.tabs, this.title, this.banner});

  final List<ShellTab> tabs;
  final String? title;
  final Widget? banner;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  int _index = 0;
  final _opened = {0};

  void _select(int i) => setState(() {
        _opened.add(i);
        _index = i;
      });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final body = Column(
      children: [
        ?widget.banner,
        Expanded(
          child: IndexedStack(
            index: _index,
            children: [
              for (final (i, t) in widget.tabs.indexed)
                _opened.contains(i) ? Builder(builder: t.build) : const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? widget.tabs[_index].label)),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: _select,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final t in widget.tabs)
                        NavigationRailDestination(icon: Icon(t.icon), label: Text(t.label)),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: body),
                ],
              )
            : body,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                for (final t in widget.tabs) NavigationDestination(icon: Icon(t.icon), label: t.label),
              ],
            ),
    );
  }
}
