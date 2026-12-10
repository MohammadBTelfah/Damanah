import 'package:material_ui/material_ui.dart';

import '../widgets/ui.dart';
import 'login_screen.dart';
import 'client_register_screen.dart';
import 'contractor_register_screen.dart';
import '../i18n/i18n.dart';

class AuthChoiceScreen extends StatelessWidget {
  final String role;

  const AuthChoiceScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final isClient = role == 'client';
    final title = isClient ? tr('Build with a contract you can trust') : tr('Find priced projects near you');
    final body = isClient
        ? tr('Keep your plan, estimate, offers and contract together, from the first drawing to handover')
        : tr('See projects with full quantities, send your offer and sign the contract in the app');
    final points = isClient
        ? [
            (Icons.architecture_rounded, tr('Quantities and costs from your plan')),
            (Icons.verified_user_outlined, tr('Contractors checked by the Damanah team')),
            (Icons.description_outlined, tr('A signed contract with the agreed price')),
          ]
        : [
            (Icons.list_alt_rounded, tr('Bill of quantities attached to every project')),
            (Icons.payments_outlined, tr('Offers in JOD, updated until accepted')),
            (Icons.description_outlined, tr('Contract PDF generated for both sides')),
          ];

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x6),
              children: [
                FadeRise(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isClient ? tr('For home owners') : tr('For contractors'), style: DText.label.copyWith(color: DColors.accent)),
                      const SizedBox(height: DSpace.x2),
                      Text(title, style: DText.display.copyWith(fontSize: 28)),
                      const SizedBox(height: DSpace.x3),
                      Text(body, style: DText.secondary.copyWith(fontSize: 15)),
                    ],
                  ),
                ),
                const SizedBox(height: DSpace.x8),
                FadeRise(
                  index: 1,
                  child: DCard(
                    padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x2),
                    child: Column(
                      children: [
                        for (var i = 0; i < points.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: DSpace.x3),
                            child: Row(
                              children: [
                                DIconBox(points[i].$1, size: 36),
                                const SizedBox(width: DSpace.x3),
                                Expanded(child: Text(points[i].$2, style: DText.body.copyWith(fontSize: 14))),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: DSpace.x8),
                FadeRise(
                  index: 2,
                  child: Column(
                    children: [
                      DPrimaryButton(
                        label: tr('Log in'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => LoginScreen(role: role)),
                        ),
                      ),
                      const SizedBox(height: DSpace.x3),
                      DSecondaryButton(
                        label: tr('Create an account'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => isClient ? const ClientRegisterScreen() : const ContractorRegisterScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
