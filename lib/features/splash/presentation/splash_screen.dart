import 'package:flutter/material.dart';

import '../../../core/ui/widgets/ornament_loading.dart';
import 'startup_intro.dart';

/// Sessiya tekshirilayotgandagi kutish ekrani.
///
/// QOIDA: bu ekran HECH QACHON o'zi navigatsiya qilmaydi — router
/// `checkingSession` tugashi bilan redirect orqali olib chiqadi.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'BESHKASHTAN',
                    style: TextStyle(
                      inherit: false,
                      color: StartupIntro.brandColor,
                      fontFamily: 'Inter',
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      height: 1,
                      decoration: TextDecoration.none,
                      decorationColor: Colors.transparent,
                    ),
                  ),
                  SizedBox(height: 12),
                  OrnamentLoading(compact: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
