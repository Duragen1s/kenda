import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';

/// Screen 02 — Add First Friend (own PIN copy, 8-slot waiting grid, skip to home).
class AddFirstFriendScreen extends StatelessWidget {
  const AddFirstFriendScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final friendsState = context.watch<FriendsProvider>();
    final user = auth.currentOrDemoUser;

    // Combine outgoing requests & demo friends for the 8-slot grid preview.
    final slots = List<({String? label, String? sublabel, bool filled})>.generate(
      8,
      (i) {
        if (i < friendsState.outgoingRequests.length) {
          final req = friendsState.outgoingRequests[i];
          return (label: req.displayName, sublabel: 'WAITING FOR', filled: true);
        }
        final offset = i - friendsState.outgoingRequests.length;
        if (offset < friendsState.friends.length) {
          final f = friendsState.friends[offset];
          return (label: f.displayName, sublabel: 'FRIEND', filled: true);
        }
        return (label: null, sublabel: null, filled: false);
      },
    );

    return Scaffold(
      backgroundColor: KendaColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KendaIconButton(
                    icon: Icons.settings_rounded,
                    tooltip: 'Settings',
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.settings),
                  ),
                  KendaPinBadge(pin: user.pin),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'add more friends',
                style: KendaTypography.displayLgMobile(),
              ),
              const SizedBox(height: 8),
              Text(
                'you need at least 1 friend to accept your request',
                textAlign: TextAlign.center,
                style: KendaTypography.bodyMd(KendaColors.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: GridView.builder(
                  itemCount: slots.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                  ),
                  itemBuilder: (context, index) {
                    final slot = slots[index];
                    if (slot.filled && slot.label != null) {
                      return KendaPressScale(
                        onTap: () => Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.home,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: KendaColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(KendaRadii.lg),
                            border: Border.all(
                              color: slot.sublabel == 'FRIEND'
                                  ? KendaColors.secondary.withValues(alpha: 0.5)
                                  : KendaColors.outlineVariant,
                            ),
                          ),
                          child: Row(
                            children: [
                              KendaAvatar(
                                name: slot.label!,
                                size: 42,
                                showOnlineDot: slot.sublabel == 'FRIEND',
                                isOnline: slot.sublabel == 'FRIEND',
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      slot.sublabel ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: KendaTypography.labelSm(
                                        slot.sublabel == 'FRIEND'
                                            ? KendaColors.secondary
                                            : KendaColors.accentYellow,
                                      ).copyWith(fontSize: 10),
                                    ),
                                    Text(
                                      slot.label!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: KendaTypography.titleMd(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return KendaPressScale(
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.addFriendPin),
                      child: Container(
                        decoration: BoxDecoration(
                          color: KendaColors.surfaceLow,
                          borderRadius: BorderRadius.circular(KendaRadii.lg),
                          border: Border.all(color: KendaColors.outlineVariant),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_rounded,
                                size: 26, color: KendaColors.onSurface),
                            const SizedBox(height: 4),
                            Text(
                              'add',
                              style: KendaTypography.labelLg(
                                KendaColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              KendaPillButton(
                label: 'add friends by #pin',
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.addFriendPin),
              ),
              const SizedBox(height: 10),
              KendaPressScale(
                onTap: () {
                  auth.ensureDemoSession();
                  Navigator.pushReplacementNamed(context, AppRoutes.home);
                },
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: KendaColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(KendaRadii.full),
                    border: Border.all(color: KendaColors.outlineVariant),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          friendsState.friends.isNotEmpty
                              ? 'skip to walkie-talkie home →'
                              : 'waiting for a friend to accept... ⏳',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KendaTypography.bodyMd(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
