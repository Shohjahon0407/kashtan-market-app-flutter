import 'package:flutter/widgets.dart';

/// Ilova HAQIQATAN fonda bo'lib qaytganini aniqlaydi.
///
/// `resumed` faqat fondan emas, tizim oynalaridan keyin ham keladi:
/// joylashuv ruxsati, "GPS'ni yoqish", aniq joylashuv so'rovi, bildirishnoma
/// pardasi. Ular `inactive` → `resumed` beradi. Har biridan keyin butun
/// sahifani serverdan qayta yuklash (savat + manzillar + narx + buyurtmalar)
/// sekin internetda ekranni qotirib qo'yardi — ayniqsa manzil tanlashda,
/// ruxsat oynasi yopilgan zahoti.
///
/// Shuning uchun yangilash faqat `hidden`/`paused` (ilova haqiqatan yopilgan,
/// masalan Payme yoki sozlamalar ochilgan) dan keyingi `resumed` da qilinadi.
class BackgroundResume {
  bool _wasInBackground = false;

  /// [state] ni qayd qiladi; `true` — fondan qaytildi, yangilash kerak.
  bool shouldRefresh(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _wasInBackground = true;
        return false;
      case AppLifecycleState.resumed:
        final refresh = _wasInBackground;
        _wasInBackground = false;
        return refresh;
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        return false;
    }
  }
}
