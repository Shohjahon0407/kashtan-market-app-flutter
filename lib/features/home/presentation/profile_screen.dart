import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../auth/domain/uzbek_phone.dart';
import '../../auth/presentation/widgets/delete_account_sheet.dart';
import '../../checkout/presentation/widgets/free_delivery.dart';
import 'home_palette.dart';
import 'widgets/language_picker.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggingOut = ref.watch(logoutBusyProvider);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;
    final locale = ref.watch(localeControllerProvider);
    final fullName = user?.fullName.trim() ?? '';

    return Scaffold(
      backgroundColor: HomePalette.muted,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(l10n.profileTitle),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            key: const PageStorageKey('profile-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              AppSpacing.sm,
              AppSpacing.screenH,
              AppSpacing.xxxl,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xff004936), HomePalette.accent],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x17006346),
                      blurRadius: 12,
                      offset: Offset(0, 5),
                    ),
                  ],
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: const BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: fullName.isEmpty
                            ? const Icon(
                                Icons.person_outline,
                                color: Colors.white,
                                size: 30,
                              )
                            : Text(
                                fullName.characters.first.toUpperCase(),
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 26,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName.isEmpty ? l10n.profileUnnamed : fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (user != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              UzbekPhone.formatFull(user.phoneNumber),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const FreeDeliveryCard(profile: true),
              _ProfileGroup(
                title: l10n.profileSectionAccount,
                children: [
                  _ProfileMenuRow(
                    icon: Icons.location_on_outlined,
                    label: l10n.profileAddresses,
                    onTap: () => context.push(Routes.addresses),
                  ),
                  _ProfileMenuRow(
                    icon: Icons.receipt_long_outlined,
                    label: l10n.ordersTitle,
                    onTap: () => context.go(Routes.allOrders),
                  ),
                  _ProfileMenuRow(
                    icon: Icons.favorite_border,
                    label: l10n.favoritesTitle,
                    onTap: () => context.push(Routes.allFavorites),
                  ),
                  _ProfileMenuRow(
                    icon: Icons.notifications_none,
                    label: l10n.profileNotifications,
                    onTap: () => context.push(Routes.notifications),
                  ),
                  _ProfileMenuRow(
                    icon: Icons.translate,
                    label: l10n.profileLanguage,
                    trailing: locale.nativeName,
                    onTap: () => showAppLanguagePicker(context, ref),
                  ),
                ],
              ),
              _ProfileGroup(
                title: l10n.profileSectionHelp,
                children: [
                  _ProfileMenuRow(
                    icon: Icons.add_shopping_cart_outlined,
                    label: l10n.supportMissingProductTitle,
                    onTap: () => context.push(Routes.missingProductRequest),
                  ),
                  _ProfileMenuRow(
                    icon: Icons.support_agent_outlined,
                    label: l10n.supportCenterTitle,
                    onTap: () => context.push(Routes.requests),
                  ),
                ],
              ),
              _ProfileGroup(
                title: l10n.profileSectionLegal,
                children: [
                  // Play Store talabi: maxfiylik siyosati ilova ichidan ochilsin.
                  _ProfileMenuRow(
                    key: const ValueKey('profile-privacy'),
                    icon: Icons.privacy_tip_outlined,
                    label: l10n.profilePrivacyPolicy,
                    onTap: () => launchUrl(
                      Uri.parse(AppConfig.privacyPolicyUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _ProfileMenuRow(
                    key: const ValueKey('profile-terms'),
                    icon: Icons.description_outlined,
                    label: l10n.ugcTerms,
                    onTap: () => launchUrl(
                      Uri.parse(AppConfig.termsUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _ProfileMenuRow(
                    key: const ValueKey('profile-community-guidelines'),
                    icon: Icons.groups_outlined,
                    label: l10n.ugcCommunityGuidelines,
                    onTap: () => launchUrl(
                      Uri.parse(AppConfig.communityGuidelinesUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _ProfileMenuRow(
                    key: const ValueKey('profile-blocked-users'),
                    icon: Icons.person_off_outlined,
                    label: l10n.ugcBlockedUsers,
                    onTap: () => context.push(Routes.blockedUsers),
                  ),
                ],
              ),
              _ProfileGroup(
                children: [
                  _ProfileMenuRow(
                    key: const ValueKey('profile-logout'),
                    icon: Icons.logout,
                    label: l10n.authLogout,
                    destructive: true,
                    busy: loggingOut,
                    onTap: loggingOut
                        ? () {}
                        : () => ref
                              .read(authControllerProvider.notifier)
                              .logout(),
                  ),
                  // Play Store talabi: foydalanuvchi hisobini ilovadan o'chira olsin.
                  _ProfileMenuRow(
                    key: const ValueKey('profile-delete-account'),
                    icon: Icons.person_remove_outlined,
                    label: l10n.profileDeleteAccount,
                    destructive: true,
                    onTap: () => showDeleteAccountSheet(context),
                  ),
                ],
              ),
              const _AppVersionFooter(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Profil bo'limi: kichik sarlavha va bitta chegarali kartochka ichida
/// qatorlar (avval 13 qator bitta uzun ro'yxat edi — kerakli band qidirilardi).
class _ProfileGroup extends StatelessWidget {
  const _ProfileGroup({required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xs,
                0,
                AppSpacing.xs,
                AppSpacing.sm,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title!,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          Material(
            color: colors.surface,
            shape: HomePalette.cardShape,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 60,
                      color: MarketplaceSurface.outline,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.destructive = false,
    this.busy = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? trailing;
  final bool destructive;

  /// Jarayon ketyapti (masalan chiqish) — chevron o'rniga spinner.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = destructive ? colors.error : colors.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: destructive
                      ? colors.errorContainer.withValues(alpha: .35)
                      : HomePalette.sage,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    icon,
                    size: 20,
                    color: destructive ? colors.error : HomePalette.deepGreen,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (trailing != null)
                // Katta shrift + tor ekranda qiymat (masalan til nomi) qatordan
                // chiqib ketmasin: sig'maganda qisqaradi.
                Flexible(
                  child: Text(
                    trailing!,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(width: AppSpacing.xs),
              if (busy)
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.chevron_right, size: 18, color: colors.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppVersionFooter extends StatelessWidget {
  const _AppVersionFooter();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (context, snapshot) {
          final info = snapshot.data;
          if (info == null) return const SizedBox.shrink();
          return Center(
            child: Text(
              AppLocalizations.of(
                context,
              ).profileAppVersion('${info.version} (${info.buildNumber})'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        },
      ),
    );
  }
}
