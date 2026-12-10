import 'package:material_ui/material_ui.dart';

import '../widgets/plan_sketch.dart';
import '../widgets/ui.dart';
import 'auth_choice_screen.dart';
import '../i18n/i18n.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  void _go(BuildContext context, String role) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AuthChoiceScreen(role: role)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x4, DSpace.page, DSpace.x6),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight - DSpace.x10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Image.asset('assets/images/logo.png', height: 30, filterQuality: FilterQuality.medium),
                      const SizedBox(height: DSpace.x8),

                      // The moment: a plan being measured and priced
                      FadeRise(
                        child: DCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              const AspectRatio(aspectRatio: 1.45, child: PlanSketch()),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.all(DSpace.x4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(tr('Sample estimate'), style: DText.caption),
                                          const SizedBox(height: DSpace.x1),
                                          Text(tr('{area} m² · {floors} floors', {'area': 240, 'floors': 2}), style: DText.figureSmall),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(tr('Materials'), style: DText.caption),
                                        const SizedBox(height: DSpace.x1),
                                        Text(tr('{n} JOD / m²', {'n': 112}), style: DText.figureSmall.copyWith(color: DColors.accent)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: DSpace.x8),

                      FadeRise(
                        index: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('Price your house plan, then hire a verified contractor'), style: DText.display.copyWith(fontSize: 28)),
                            const SizedBox(height: DSpace.x3),
                            Text(
                              tr('Upload a plan, get quantities and costs, and compare offers from contractors in one place'),
                              style: DText.secondary.copyWith(fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: DSpace.x8),

                      FadeRise(
                        index: 3,
                        child: Column(
                          children: [
                            DPrimaryButton(label: tr('Continue as client'), onPressed: () => _go(context, 'client')),
                            const SizedBox(height: DSpace.x3),
                            DSecondaryButton(label: tr('Continue as contractor'), onPressed: () => _go(context, 'contractor')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
