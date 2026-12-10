import 'package:material_ui/material_ui.dart';

import '../widgets/plan_sketch.dart';
import '../widgets/ui.dart';
import '../i18n/i18n.dart';

/// Runs [task] once, then pops with true (done) or false (failed).
class EstimateLoadingPage extends StatefulWidget {
  final Future<void> Function() task;
  const EstimateLoadingPage({super.key, required this.task});

  @override
  State<EstimateLoadingPage> createState() => _EstimateLoadingPageState();
}

class _EstimateLoadingPageState extends State<EstimateLoadingPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    var ok = true;
    try {
      await widget.task();
    } catch (_) {
      ok = false;
    }
    if (mounted) Navigator.pop(context, ok);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DSpace.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const DCard(padding: EdgeInsets.zero, child: SizedBox(height: 200, child: PlanSketch())),
              const SizedBox(height: DSpace.x8),
              Text(tr('Calculating quantities and costs'), style: DText.title),
              const SizedBox(height: DSpace.x2),
              Text(tr('Concrete, steel, blocks, finishes and openings for every floor'), style: DText.secondary),
              const SizedBox(height: DSpace.x6),
              const LinearProgressIndicator(),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}
