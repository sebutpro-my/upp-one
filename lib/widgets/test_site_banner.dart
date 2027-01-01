import 'package:material_ui/material_ui.dart';

/// The staging site looks identical to the real one. Any address containing
/// "staging" carries a permanent strip; the production address never does.
bool isTestSite(Uri uri) => uri.host.toLowerCase().contains('staging');

class TestSiteBanner extends StatelessWidget {
  final bool isVisible;
  final Widget child;

  const TestSiteBanner({
    super.key, required this.isVisible, required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return child;
    return Column(
      children: [
        const Material(
          color: Color(0xFFB45309),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Text(
                  'LAMAN UJIAN — bukan data sebenar',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 13,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
              context: context, removeTop: true, child: child),
        ),
      ],
    );
  }
}
