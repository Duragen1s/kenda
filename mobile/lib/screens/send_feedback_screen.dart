import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../config/env.dart';
import '../services/api_client.dart';
import '../state/auth_provider.dart';
import '../theme/kenda_colors.dart';
import '../theme/kenda_palette.dart';
import '../theme/kenda_theme.dart';
import '../theme/kenda_typography.dart';
import '../widgets/kenda_button.dart';
import '../widgets/kenda_press_scale.dart';
import '../widgets/kenda_toast.dart';
import '../widgets/kenda_toggle_row.dart';
import '../widgets/kenda_top_bar.dart';

/// Screen 16 — Send Feedback (topic chips, note input, diagnostics toggle, submit confirmation).
class SendFeedbackScreen extends StatefulWidget {
  const SendFeedbackScreen({super.key});

  @override
  State<SendFeedbackScreen> createState() => _SendFeedbackScreenState();
}

class _SendFeedbackScreenState extends State<SendFeedbackScreen> {
  static const List<String> _topics = [
    'bug report',
    'feature idea',
    'audio quality',
    'just saying hi',
  ];

  String _selectedTopic = 'audio quality';
  final _noteController = TextEditingController();
  bool _includeDiagnostics = true;
  bool _submitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await context.read<AuthProvider>().submitFeedback(
            topic: _selectedTopic,
            message: _noteController.text,
            includeDiagnostics: _includeDiagnostics,
          );
      if (!mounted) return;
      showKendaToast(
        context,
        'thanks! feedback sent',
        backgroundColor: KendaColors.secondary,
        textColor: Colors.black,
        icon: Icons.check_circle_rounded,
      );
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
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kenda;
    final user = context.watch<AuthProvider>().currentOrDemoUser;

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
              const KendaTopBar(title: 'send feedback'),
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      'tell us what you love or what feels broken',
                      textAlign: TextAlign.center,
                      style: KendaTypography.bodyMd(p.textSecondary),
                    ),
                    const SizedBox(height: 22),
                    Text('topic',
                        style: KendaTypography.labelMd(p.textSecondary)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _topics.map((t) {
                        final selected = _selectedTopic == t;
                        return KendaPressScale(
                          onTap: () => setState(() => _selectedTopic = t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: selected ? p.inverseBg : p.bgSurface,
                              borderRadius:
                                  BorderRadius.circular(KendaRadii.full),
                              border: Border.all(
                                color: selected ? p.inverseBg : p.borderSubtle,
                              ),
                            ),
                            child: Text(
                              t,
                              style: KendaTypography.labelLg(
                                selected ? p.inverseFg : p.textPrimary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 22),
                    Text('your note',
                        style: KendaTypography.labelMd(p.textSecondary)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noteController,
                      maxLines: 5,
                      maxLength: 500,
                      style: KendaTypography.bodyLg(p.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'write your message...',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    KendaToggleRow(
                      icon: Icons.bug_report_rounded,
                      iconColor: p.accentInfo,
                      title: 'include diagnostics',
                      subtitle:
                          'v${KendaEnv.appVersion} (${KendaEnv.buildNumber}) · ${user.displayName}',
                      value: _includeDiagnostics,
                      onChanged: (v) => setState(() => _includeDiagnostics = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              KendaPillButton(
                label: 'send feedback',
                loading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
