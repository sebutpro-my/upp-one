
import 'package:material_ui/material_ui.dart';

import '../core/responsive/app_responsive.dart';

class AppResponsiveGrid extends StatelessWidget {
  final List<Widget> children;

  const AppResponsiveGrid({
    super.key,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (!width.isFinite || width <= 0) {
          return const SizedBox.shrink();
        }

        final columns =
            AppResponsive.dashboardColumns(width);

        final spacing =
            AppResponsive.sectionSpacing(width);

        final cardWidth =
            (width - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(
                width: cardWidth,
                child: child,
              ),
          ],
        );
      },
    );
  }
}
