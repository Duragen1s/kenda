import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_pin_pill.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 14 — Edit Profile (avatar color/emoji picker, display name editor, `#PIN` display, save).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const List<String> _emojis = [
    '⚡', '🎧', '🔥', '🌊', '✨', '🎮', '🚀', '😎',
  ];
  static const List<String> _colorHexes = [
    '#7C3AED', '#D80000', '#0A84FF', '#32D74B',
    '#FF9F0A', '#FF375F', '#30B0C7', '#5E5CE6',
  ];

  late TextEditingController _nameController;
  String? _selectedColor;
  String? _selectedEmoji;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentOrDemoUser;
    _nameController = TextEditingController(text: user.displayName);
    _selectedColor = user.avatarColorHex ?? _colorHexes.first;
    _selectedEmoji = user.avatarEmoji ?? _emojis.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AuthProvider>().updateProfile(
            displayName: _nameController.text,
            avatarColorHex: _selectedColor,
            avatarEmoji: _selectedEmoji,
          );
      if (!mounted) return;
      showKendaToast(context, 'profile updated',
          icon: Icons.check_circle_rounded);
      Navigator.maybePop(context);
    } on ApiException catch (e) {
      if (mounted) {
        showKendaToast(
          context,
          e.message,
          backgroundColor: KendaColors.error,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openWallpaperSheet() {
    final settings = context.read<SettingsProvider>();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => KendaSquircleSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('change wallpaper', style: KendaTypography.headlineMd()),
            const SizedBox(height: 4),
            Text(
              'shown behind your home screen',
              style: KendaTypography.bodySm(KendaColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: KendaColors.wallpaperPresets.entries.map((entry) {
                final selected = settings.wallpaperPreset == entry.key;
                return KendaPressScale(
                  onTap: () async {
                    await settings.setWallpaperPreset(entry.key);
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    if (mounted) {
                      showKendaToast(context, 'wallpaper updated');
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: entry.value,
                          ),
                          borderRadius: BorderRadius.circular(KendaRadii.md),
                          border: Border.all(
                            color: selected
                                ? KendaColors.secondary
                                : KendaColors.outlineVariant,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                        child: selected
                            ? const Icon(Icons.check_rounded,
                                color: KendaColors.secondary)
                            : null,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entry.key,
                        style: KendaTypography.labelSm(
                          selected
                              ? KendaColors.secondary
                              : KendaColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            KendaPillButton(
              label: 'reset to default',
              variant: KendaButtonVariant.dark,
              height: 48,
              leading: const Icon(
                Icons.restart_alt_rounded,
                size: 18,
                color: KendaColors.onSurface,
              ),
              onPressed: () async {
                await settings.setWallpaperPreset('default');
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (mounted) showKendaToast(context, 'wallpaper reset');
              },
            ),
            const SizedBox(height: 8),
            KendaPillButton(
              label: 'close',
              variant: KendaButtonVariant.ghost,
              height: 46,
              onPressed: () => Navigator.pop(sheetCtx),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final settings = context.watch<SettingsProvider>();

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
                children: [
                  KendaIconButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Back',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Text('edit profile',
                          style: KendaTypography.displayLgMobile()),
                      const SizedBox(height: 6),
                      Text(
                        'how your friends see you on KENDA',
                        style: KendaTypography.bodyMd(
                          KendaColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      KendaAvatar(
                        name: _nameController.text.isEmpty
                            ? user.displayName
                            : _nameController.text,
                        size: 104,
                        colorHex: _selectedColor,
                        emoji: _selectedEmoji,
                        borderColor: KendaColors.inverseSurface,
                        borderWidth: 3,
                      ),
                      const SizedBox(height: 12),
                      KendaPinBadge(pin: user.pin),
                      const SizedBox(height: 22),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'pick vibe color',
                          style: KendaTypography.labelMd(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _colorHexes.map((hex) {
                          final color = Color(
                              0xFF000000 | int.parse(hex.substring(1), radix: 16));
                          final selected = _selectedColor == hex;
                          return KendaPressScale(
                            onTap: () => setState(() => _selectedColor = hex),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(color: Colors.white, width: 3)
                                    : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'pick avatar badge',
                          style: KendaTypography.labelMd(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _emojis.map((e) {
                          final selected = _selectedEmoji == e;
                          return KendaPressScale(
                            onTap: () => setState(() => _selectedEmoji = e),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: selected
                                    ? KendaColors.inverseSurface
                                    : KendaColors.surfaceContainer,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? Colors.white
                                      : KendaColors.outlineVariant,
                                ),
                              ),
                              child: Center(
                                child: Text(e,
                                    style: const TextStyle(fontSize: 20)),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'edit name',
                          style: KendaTypography.labelMd(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameController,
                        maxLength: 28,
                        style: KendaTypography.titleLg(),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          counterStyle: KendaTypography.bodySm(
                            KendaColors.onSurfaceVariant,
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: KendaColors.onSurfaceVariant),
                            onPressed: () {
                              _nameController.clear();
                              setState(() {});
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'friends will see this name when you talk live',
                          style: KendaTypography.bodySm(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'change wallpaper',
                          style: KendaTypography.labelMd(
                            KendaColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      KendaPressScale(
                        onTap: _openWallpaperSheet,
                        child: KendaSquircleCard(
                          key: const Key('edit_wallpaper_btn'),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: KendaColors.wallpaperPresets[
                                            settings.wallpaperPreset] ??
                                        KendaColors.wallpaperPresets['default']!,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(KendaRadii.sm),
                                  border: Border.all(
                                      color: KendaColors.outlineVariant),
                                ),
                                child: const Icon(
                                  Icons.wallpaper_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'wallpaper: ${settings.wallpaperPreset}',
                                      style: KendaTypography.titleMd(),
                                    ),
                                    Text(
                                      'shown behind your home screen',
                                      style: KendaTypography.bodySm(
                                        KendaColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: KendaColors.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              KendaPillButton(
                label: 'save changes',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
