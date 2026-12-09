import 'package:flutter/material.dart';
import 'notifications_page.dart';

class ContractorNotificationsPage extends StatelessWidget {
  const ContractorNotificationsPage({super.key});
  @override
  Widget build(BuildContext context) => const NotificationsPage(forContractor: true);
}
