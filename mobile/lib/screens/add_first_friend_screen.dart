import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/routes.dart';
import '../state/auth_provider.dart';
import '../state/friends_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_qr_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 02 — Add First Friend matching Google Stitch pixel-for-pixel:
/// Top-left gear icon + top-right `PIN: K9X-4M2` pill; centered 2 overlapping mini
/// circular avatars + `add more friends` + `add at least 1 friend to start talking`;
/// **3×3 circular grid** (slot 0 = solid white `+`, slots 1 & 2 = friend portraits
/// with green border ring, slots 3–8 = dark charcoal `+` circles); bottom input pill
/// `tap + or enter a #pin to add more friends` + `person_add` icon.
class AddFirstFriendScreen extends StatefulWidget {
  const AddFirstFriendScreen({super.key});

  @override
  State<AddFirstFriendScreen> createState() => _AddFirstFriendScreenState();
}

class _AddFirstFriendScreenState extends State<AddFirstFriendScreen> {
  final _pinCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuickPin() async {
    final val = _pinCtrl.text.trim();
    if (val.isEmpty) {
      Navigator.pushNamed(context, AppRoutes.addFriendPin);
      return;
    }
    setState(() => _sending = true);
    try {
      final friends = context.read<FriendsProvider>();
      final found = await friends.lookupByQuery(val);
      if (found.relationship == 'none') {
        await friends.sendFriendRequest(found.pin);
      }
      if (!mounted) return;
      _pinCtrl.clear();
      showKendaToast(context, 'sent request to ${found.displayName}!');
    } catch (e) {
      if (mounted) {
        showKendaToast(
          context,
          'enter a valid #pin or @username',
          backgroundColor: context.kenda.danger,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final auth = context.watch<AuthProvider>();
    final friendsState = context.watch<FriendsProvider>();
    final user = auth.currentOrDemoUser;
    final friendsList = friendsState.friends;

    return Scaffold(
      backgroundColor: p.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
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
                      Row(
                        children: [
                          KendaPinBadge(pin: user.pin),
                          const SizedBox(width: 8),
                          KendaIconButton(
                            icon: Icons.qr_code_2_rounded,
                            size: 38,
                            iconSize: 20,
                            tooltip: 'My QR',
                            onPressed: () => showKendaQrSheet(
                              context,
                              myPin: user.pin,
                              displayName: user.displayName,
                              onScannedPin: (pin) async {
                                await friendsState.sendFriendRequest(pin);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  // 2 overlapping mini circular avatars
                  SizedBox(
                    width: 68,
                    height: 40,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          child: KendaAvatar(
                            name: 'Devi',
                            size: 38,
                            borderColor: p.bgCanvas,
                            borderWidth: 2,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          child: KendaAvatar(
                            name: 'Dev',
                            size: 38,
                            borderColor: p.bgCanvas,
                            borderWidth: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'add more friends',
                    style: KendaTypography.displayLgMobile(p.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'add at least 1 friend to start talking',
                    textAlign: TextAlign.center,
                    style: KendaTypography.bodyMd(p.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  // 3x3 circular grid matching Stitch Screen 02
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 9,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 18,
                    ),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return KendaPressScale(
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.addFriendPin,
                          ),
                          semanticLabel: 'Add friend',
                          child: Container(
                            decoration: BoxDecoration(
                              color: p.inverseBg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              size: 36,
                              color: p.inverseFg,
                            ),
                          ),
                        );
                      }
                      final friendIdx = index - 1;
                      if (friendIdx < friendsList.length) {
                        final f = friendsList[friendIdx];
                        return KendaPressScale(
                          onTap: () {
                            friendsState.selectFriendById(f.id);
                            Navigator.pushReplacementNamed(
                              context,
                              AppRoutes.home,
                            );
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Expanded(
                                child: Center(
                                  child: KendaAvatar(
                                    name: f.displayName,
                                    size: 76,
                                    borderColor: KendaColors.secondary,
                                    borderWidth: 3,
                                    isOnline: f.isOnline,
                                    showOnlineDot: f.isOnline,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                f.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KendaTypography.labelSm(p.textPrimary),
                              ),
                            ],
                          ),
                        );
                      }
                      return KendaPressScale(
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.addFriendPin,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: p.bgSurface,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.borderSubtle),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            size: 28,
                            color: p.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                  const Spacer(),
                  if (friendsList.isNotEmpty) ...[
                    TextButton(
                      onPressed: () {
                        auth.ensureDemoSession();
                        Navigator.pushReplacementNamed(context, AppRoutes.home);
                      },
                      child: Text(
                        'go to walkie-talkie home →',
                        style: KendaTypography.labelLg(p.textPrimary),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  // Bottom input pill matching Stitch Screen 02
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: p.bgSurface,
                      borderRadius: BorderRadius.circular(KendaRadii.full),
                      border: Border.all(color: p.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pinCtrl,
                            style: KendaTypography.bodyMd(p.textPrimary),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 10),
                              hintText:
                                  'tap + or enter a #pin to add more friends',
                              hintStyle:
                                  KendaTypography.bodySm(p.textSecondary),
                            ),
                            onSubmitted: (_) => _submitQuickPin(),
                          ),
                        ),
                        KendaIconButton(
                          icon: _sending
                              ? Icons.hourglass_top_rounded
                              : Icons.person_add_alt_1_rounded,
                          backgroundColor: p.bgSurfaceElevated,
                          iconColor: p.textPrimary,
                          size: 40,
                          iconSize: 20,
                          tooltip: 'Add friend',
                          onPressed: _submitQuickPin,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
