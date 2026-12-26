import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_empty_state.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_top_bar.dart';

/// Screen 10 — Tabbed Friend Requests Hub (`incoming` / `outgoing`)
/// with accept, decline, cancel outgoing, and theme-aware empty state.
class IncomingFriendRequestScreen extends StatefulWidget {
  const IncomingFriendRequestScreen({super.key});

  @override
  State<IncomingFriendRequestScreen> createState() =>
      _IncomingFriendRequestScreenState();
}

class _IncomingFriendRequestScreenState
    extends State<IncomingFriendRequestScreen> {
  int _tab = 0; // 0 = incoming, 1 = outgoing

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final friendsState = context.watch<FriendsProvider>();
    final incoming = friendsState.incomingRequests;
    final outgoing = friendsState.outgoingRequests;

    return Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KendaSpacing.pageMargin,
            vertical: KendaSpacing.md,
          ),
          child: Column(
            children: [
              const KendaTopBar(title: 'friend requests'),
              const SizedBox(height: 16),
              // Segmented Incoming / Outgoing tabs
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.bgSurface,
                  borderRadius: BorderRadius.circular(KendaRadii.full),
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        key: const Key('requests_tab_incoming'),
                        onTap: () => setState(() => _tab = 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _tab == 0 ? p.inverseBg : Colors.transparent,
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                          ),
                          child: Text(
                            'incoming (${incoming.length})',
                            textAlign: TextAlign.center,
                            style: KendaTypography.labelMd(
                              _tab == 0 ? p.inverseFg : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        key: const Key('requests_tab_outgoing'),
                        onTap: () => setState(() => _tab = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _tab == 1 ? p.inverseBg : Colors.transparent,
                            borderRadius:
                                BorderRadius.circular(KendaRadii.full),
                          ),
                          child: Text(
                            'outgoing (${outgoing.length})',
                            textAlign: TextAlign.center,
                            style: KendaTypography.labelMd(
                              _tab == 1 ? p.inverseFg : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: _tab == 0
                    ? (incoming.isEmpty
                        ? Center(
                            child: KendaEmptyState(
                              icon: Icons.inbox_rounded,
                              title: 'all caught up!',
                              subtitle: 'no pending incoming friend requests',
                              ctaLabel: 'add friend',
                              onCta: () => Navigator.pushNamed(
                                context,
                                AppRoutes.addFriendPin,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: incoming.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, i) {
                              final req = incoming[i];
                              return KendaSquircleCard(
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  children: [
                                    KendaAvatar(
                                      name: req.displayName,
                                      size: 84,
                                      borderColor: p.borderSubtle,
                                      borderWidth: 2,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      req.displayName,
                                      style: KendaTypography.headlineLgMobile(
                                        p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      req.username != null
                                          ? '@${req.username} · #${req.pin}'
                                          : 'PIN: ${req.pin}',
                                      style: KendaTypography.monoMd(
                                        p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'wants to be your friend',
                                      style: KendaTypography.bodyMd(
                                        p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    KendaPillButton(
                                      label: 'accept',
                                      onPressed: () async {
                                        await friendsState
                                            .acceptRequest(req.id);
                                        if (!context.mounted) return;
                                        showKendaToast(
                                          context,
                                          '${req.displayName} added!',
                                          backgroundColor:
                                              KendaColors.secondary,
                                          textColor: Colors.black,
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    KendaPillButton(
                                      label: 'decline',
                                      variant: KendaButtonVariant.dark,
                                      onPressed: () async {
                                        await friendsState
                                            .declineRequest(req.id);
                                        if (context.mounted) {
                                          showKendaToast(
                                              context, 'request declined');
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ))
                    : (outgoing.isEmpty
                        ? Center(
                            child: KendaEmptyState(
                              icon: Icons.send_rounded,
                              title: 'no sent requests',
                              subtitle:
                                  'look up someone by #pin or @username to invite them',
                              ctaLabel: 'add friend',
                              onCta: () => Navigator.pushNamed(
                                context,
                                AppRoutes.addFriendPin,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: outgoing.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final req = outgoing[i];
                              return KendaSquircleCard(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    KendaAvatar(name: req.displayName, size: 46),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            req.displayName,
                                            style: KendaTypography.titleMd(
                                              p.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            'pending · #${req.pin}',
                                            style: KendaTypography.bodySm(
                                              p.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        await friendsState
                                            .cancelOutgoingRequest(req.id);
                                        if (context.mounted) {
                                          showKendaToast(
                                              context, 'request cancelled');
                                        }
                                      },
                                      child: Text(
                                        'cancel',
                                        style:
                                            KendaTypography.labelMd(p.danger),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
