import 'package:material_ui/material_ui.dart';
import '../../auth_module.dart';
import '../widgets/otp_form.dart';
import '../../../../l10n/l10n.dart';

class OtpMobilePage extends StatelessWidget {
  const OtpMobilePage({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.authOtpTitle),
        leading: IconButton(
          tooltip: context.l10n.authBack,
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.goLogin(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.l10n.authOtpSubtitle(email),
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                OtpForm(email: email),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
