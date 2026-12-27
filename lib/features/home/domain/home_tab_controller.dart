import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/routes.dart';

/// Home shell'ning joriy tabi.
///
/// `StatefulShellRoute` branch almashganda ichki ekranlarga `RouteAware`
/// xabari (`didPushNext`) bormaydi. Videolar shu provider orqali foydalanuvchi
/// boshqa tabga o'tganini biladi va ijroni to'xtatadi.
final homeTabProvider = NotifierProvider<HomeTabController, HomeTab>(
  HomeTabController.new,
);

class HomeTabController extends Notifier<HomeTab> {
  @override
  HomeTab build() => HomeTab.home;

  void set(HomeTab tab) => state = tab;
}
