import 'package:material_ui/material_ui.dart';
import '../widgets/ui.dart';
import '../i18n/i18n.dart';

class MaterialsScreen extends StatefulWidget {
  final String projectId;
  const MaterialsScreen({super.key, required this.projectId});

  @override
  State<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends State<MaterialsScreen> {
  final selected = <String>{};

  final Map<String, List<String>> materials = {
    tr('Foundation'): [tr('Concrete'), tr('Rebar'), tr('Gravel')],
    tr('Wall'): ["Bricks", tr('Cinder Blocks'), tr('Wood Studs')],
    tr('Flooring'): ["Hardwood", tr('Tile'), tr('Carpet')],
    tr('Roofing'): ["Asphalt Shingles", tr('Metal Roofing'), tr('Tile Roofing')],
    tr('Paint & Finishing'): ["Interior Paint", tr('Exterior Paint'), tr('Wood Stain')],
  };

  @override
  Widget build(BuildContext context) {
    const bg = DColors.bg;
    const card = DColors.raised;
    const green = DColors.accent;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: Text(tr('Materials')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          ...materials.entries.map((cat) {
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(DRadius.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cat.key,
                    style: const TextStyle(
                      color: DColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: cat.value.map((m) {
                      final isOn = selected.contains(m);
                      return InkWell(
                        onTap: () {
                          setState(() {
                            if (isOn) {
                              selected.remove(m);
                            } else {
                              selected.add(m);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: isOn ? green.withValues(alpha: 0.95) : DColors.textMuted,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isOn
                                  ? Colors.transparent
                                  : Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Text(
                            m,
                            style: TextStyle(
                              color: isOn ? Colors.black : DColors.text,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: selected.isEmpty ? null : () {
                // هون بعدين بنعمل Estimate API
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Selected: ${selected.join(', ')}"),
                    backgroundColor: DColors.positive,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: DColors.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(DRadius.card),
                ),
              ),
              child: Text(tr('Continue')),
            ),
          ),
        ],
      ),
    );
  }
}
