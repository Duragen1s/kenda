import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../state/settings_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_avatar.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_sheet.dart';
import '../widgets/kenda_toast.dart';

/// Screen 13 — Edit Profile faithful to Google Stitch above the fold:
/// Top drag handle, centered `profile` / `how your friends see you on KENDA`,
/// centered portrait + `change image` pill, `edit name` input w/ clear `×`,
/// `change wallpaper` row card; plus `@username` (live check), status note,
/// vibe color/emoji & accent pickers cleanly below.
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
  late TextEditingController _usernameController;
  late TextEditingController _statusController;
  String? _selectedColor;
  String? _selectedEmoji;
  bool _saving = false;
  bool _checkingUsername = false;
  UsernameCheckResult? _usernameCheck;
  Timer? _debounce;
  bool _usePortrait = true;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentOrDemoUser;
    _nameController = TextEditingController(text: user.displayName);
    _usernameController = TextEditingController(text: user.username ?? '');
    _statusController = TextEditingController(text: user.statusText ?? '');
    _selectedColor = user.avatarColorHex ?? _colorHexes.first;
    _selectedEmoji = user.avatarEmoji ?? _emojis.first;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _nameController.dispose();
    _usernameController.dispose();
    _statusController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String raw) {
    final cleaned = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    if (cleaned != raw) {
      _usernameController.value = TextEditingValue(
        text: cleaned,
        selection: TextSelection.collapsed(offset: cleaned.length),
      );
    }
    _debounce?.cancel();
    if (cleaned.isEmpty) {
      setState(() {
        _usernameCheck = null;
        _checkingUsername = false;
      });
      return;
    }
    setState(() => _checkingUsername = true);
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final res = await context.read<AuthProvider>().checkUsername(cleaned);
      if (!mounted || _usernameController.text != cleaned) return;
      setState(() {
        _usernameCheck = res;
        _checkingUsername = false;
      });
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final auth = context.read<AuthProvider>();
      final user = auth.currentOrDemoUser;
      final newUsername = _usernameController.text.trim();
      final sendUsername =
          newUsername.isNotEmpty && newUsername != (user.username ?? '');
      await auth.updateProfile(
        displayName: _nameController.text,
        username: sendUsername ? newUsername : null,
        statusText: _statusController.text.trim(),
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
          backgroundColor: context.kenda.danger,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openWallpaperSheet() {
    final p = context.kenda;
    final settings = context.read<SettingsProvider>();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => KendaSquircleSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('change wallpaper',
                style: KendaTypography.headlineMd(p.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'shown behind your home screen',
              style: KendaTypography.bodySm(p.textSecondary),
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
                                : p.borderSubtle,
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
                          selected ? KendaColors.secondary : p.textSecondary,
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
              onPressed: () async {
                await settings.setWallpaperPreset('default');
                if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                if (mounted) showKendaToast(context, 'wallpaper reset');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final user = context.watch<AuthProvider>().currentOrDemoUser;
    final settings = context.watch<SettingsProvider>();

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
              // Stitch Top drag handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.borderSubtle,
                  borderRadius: BorderRadius.circular(KendaRadii.full),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      Text('profile',
                          style: KendaTypography.displayLgMobile(p.textPrimary)),
                      const SizedBox(height: 6),
                      Text(
                        'how your friends see you on KENDA',
                        style: KendaTypography.bodyMd(p.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      KendaAvatar(
                        name: _nameController.text.isEmpty
                            ? user.displayName
                            : _nameController.text,
                        assetPath: KendaPortraits.currentUser,
                        usePortrait: _usePortrait,
                        size: 108,
                        colorHex: _selectedColor,
                        emoji: _selectedEmoji,
                        borderColor: p.borderSubtle,
                        borderWidth: 2,
                      ),
                      const SizedBox(height: 14),
                      KendaPillButton(
                        label: _usePortrait
                            ? 'use color badge'
                            : 'use portrait photo',
                        fullWidth: false,
                        height: 40,
                        variant: KendaButtonVariant.dark,
                        onPressed: () =>
                            setState(() => _usePortrait = !_usePortrait),
                      ),
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'edit name',
                          style: KendaTypography.labelMd(p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameController,
                        maxLength: 28,
                        style: KendaTypography.titleLg(p.textPrimary),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          counterStyle:
                              KendaTypography.bodySm(p.textSecondary),
                          suffixIcon: IconButton(
                            icon: Icon(Icons.close_rounded,
                                color: p.textSecondary),
                            onPressed: () {
                              _nameController.clear();
                              setState(() {});
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'change wallpaper',
                          style: KendaTypography.labelMd(p.textSecondary),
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
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.borderSubtle),
                                ),
                                child: const Icon(
                                  Icons.wallpaper_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'wallpaper: ${settings.wallpaperPreset}',
                                      style: KendaTypography.titleMd(
                                          p.textPrimary),
                                    ),
                                    Text(
                                      'shown behind your home screen',
                                      style: KendaTypography.bodySm(
                                          p.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: p.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Phase 6 fields neatly below the fold: @username, status note, vibe colors
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '@username',
                          style: KendaTypography.labelMd(p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('edit_username_input'),
                        controller: _usernameController,
                        maxLength: 24,
                        style: KendaTypography.titleLg(p.textPrimary),
                        onChanged: _onUsernameChanged,
                        decoration: InputDecoration(
                          counterText: '',
                          prefixText: '@',
                          hintText: 'ponkra',
                          suffixIcon: _checkingUsername
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                )
                              : _usernameCheck != null
                                  ? Icon(
                                      _usernameCheck!.available
                                          ? Icons.check_circle_rounded
                                          : Icons.error_rounded,
                                      color: _usernameCheck!.available
                                          ? p.statusOnline
                                          : p.danger,
                                    )
                                  : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'status note',
                          style: KendaTypography.labelMd(p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('edit_status_input'),
                        controller: _statusController,
                        maxLength: 80,
                        style: KendaTypography.bodyLg(p.textPrimary),
                        decoration: const InputDecoration(
                          hintText: 'driving, studying, down to talk...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'vibe color & badge',
                          style: KendaTypography.labelMd(p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _colorHexes.map((hex) {
                          final color = Color(0xFF000000 |
                              int.parse(hex.substring(1), radix: 16));
                          final selected = _selectedColor == hex;
                          return KendaPressScale(
                            onTap: () => setState(() => _selectedColor = hex),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: p.textPrimary, width: 3)
                                    : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _emojis.map((e) {
                          final selected = _selectedEmoji == e;
                          return KendaPressScale(
                            onTap: () => setState(() => _selectedEmoji = e),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: selected ? p.inverseBg : p.bgSurface,
                                shape: BoxShape.circle,
                                border: Border.all(color: p.borderSubtle),
                              ),
                              child: Center(
                                child: Text(e,
                                    style: const TextStyle(fontSize: 19)),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
              KendaPillButton(
                label: 'save changes',
                loading: _saving,
                onPressed: _save,
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: Text(
                  'close',
                  style: KendaTypography.labelLg(p.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
