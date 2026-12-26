import 'package:flutter/material.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// Shown while the persisted session is being restored on startup, so the login
/// screen never flashes before the router knows whether the user is signed in.
///
/// نفسُ مؤشّر التحميل الموحَّد (الشعار وتحته «جارٍ التحميل…») — فأوّل ما
/// يراه المستخدم هو ما سيراه في كل انتظارٍ بعده.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: LoadingState(delayed: false),
    );
  }
}
