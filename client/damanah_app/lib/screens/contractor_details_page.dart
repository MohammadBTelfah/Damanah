import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../widgets/ui.dart';

class ContractorDetailsPage extends StatelessWidget {
  final Map<String, dynamic> contractor;
  final String? baseUrl;
  const ContractorDetailsPage({super.key, required this.contractor, this.baseUrl});

  /// Jordan numbers in wa.me form: 0778… -> 962778…
  String _toWhatsAppPhone(String phone) {
    var p = phone.replaceAll(RegExp(r'[\s-]+'), '');
    if (p.startsWith('0')) p = '962${p.substring(1)}';
    return p;
  }

  @override
  Widget build(BuildContext context) {
    final c = contractor;
    final name = (c['name'] ?? 'Contractor').toString();
    final phone = (c['phone'] ?? '').toString().trim();
    final email = (c['email'] ?? '').toString().trim();
    final specialty = (c['specialty'] ?? c['type'] ?? '').toString();
    final city = (c['city'] ?? '').toString().trim();
    final raw = (c['profileImageUrl'] ?? c['profileImage'] ?? '').toString().trim();
    final img = raw.isEmpty ? null : (raw.startsWith('http') ? raw : ApiConfig.join(raw));

    return Scaffold(
      appBar: AppBar(title: const Text('Contractor')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
        children: [
          FadeRise(
            child: Row(
              children: [
                DAvatar(name: name, imageUrl: img, size: 64),
                const SizedBox(width: DSpace.x4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: DText.title),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.verified_outlined, size: 14, color: DColors.accent),
                          const SizedBox(width: DSpace.x1),
                          Text('Licence checked by Damanah', style: DText.caption.copyWith(fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DSpace.x6),
          FadeRise(
            index: 1,
            child: DCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DInfoRow('Phone', phone.isEmpty ? '—' : phone, mono: true),
                  if (email.isNotEmpty) DInfoRow('E-mail', email),
                  if (city.isNotEmpty) DInfoRow('City', city),
                  if (specialty.isNotEmpty) DInfoRow('Specialty', specialty),
                ],
              ),
            ),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: DSpace.x6),
            DPrimaryButton(
              label: 'Call',
              icon: Icons.call_outlined,
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone), mode: LaunchMode.externalApplication),
            ),
            const SizedBox(height: DSpace.x3),
            Row(
              children: [
                Expanded(
                  child: DSecondaryButton(
                    label: 'WhatsApp',
                    icon: Icons.chat_outlined,
                    onPressed: () => launchUrl(Uri.parse('https://wa.me/${_toWhatsAppPhone(phone)}'),
                        mode: LaunchMode.externalApplication),
                  ),
                ),
                const SizedBox(width: DSpace.x3),
                Expanded(
                  child: DSecondaryButton(
                    label: 'Copy number',
                    icon: Icons.copy_rounded,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: phone));
                      if (context.mounted) showDSnack(context, 'Number copied');
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
