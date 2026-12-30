import 'package:material_ui/material_ui.dart';

/// The frame of every screen: a title, a back button where there is somewhere
/// to go back to, and a body that stays clear of the system bars.
class CommonScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  const CommonScaffold({
    super.key,
    required this.body,
    required this.title,
    this.actions,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      appBar: AppBar(title: Text(title), actions: actions),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
