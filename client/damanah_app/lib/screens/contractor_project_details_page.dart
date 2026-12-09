import 'package:flutter/material.dart';
import 'chat_screen.dart';
import '../widgets/auth_layout.dart';
import '../widgets/estimate_view.dart';
import '../widgets/ui.dart';
import 'contract_progress_page.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../services/project_service.dart';
import '../services/session_service.dart';
import '../services/contract_service.dart';
import '../i18n/i18n.dart';

class ContractorProjectDetailsPage extends StatefulWidget {
  final String projectId;

  const ContractorProjectDetailsPage({super.key, required this.projectId});

  @override
  State<ContractorProjectDetailsPage> createState() =>
      _ContractorProjectDetailsPageState();
}

class _ContractorProjectDetailsPageState
    extends State<ContractorProjectDetailsPage> {
  final ProjectService _service = ProjectService();
  final ContractService _contractService = ContractService();

  bool _loading = true;
  String? _error;

  Map<String, dynamic>? _project;
  Map<String, dynamic>? _me;

  final _offerPriceCtrl = TextEditingController();
  final _offerMsgCtrl = TextEditingController();
  final _offerMonthsCtrl = TextEditingController();
  bool _submittingOffer = false;

  Map<String, dynamic>? _myOfferCache;

  // ✅ عقد المشروع الحالي (إذا موجود)
  Map<String, dynamic>? _myContract;
  bool _loadingContract = false;
  bool _creatingContract = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _offerPriceCtrl.dispose();
    _offerMsgCtrl.dispose();
    _offerMonthsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      _me = await SessionService.getUser();

      final res = await _service.getProjectById(widget.projectId);

      final p = (res is Map && res["project"] is Map)
          ? Map<String, dynamic>.from(res["project"])
          : Map<String, dynamic>.from(res as Map);

      // cache my offer + prefill form
      final myOffer = _myOffer(p);
      _myOfferCache = myOffer;
      if (myOffer != null) {
        _offerPriceCtrl.text = (myOffer["price"] ?? "").toString();
        _offerMsgCtrl.text = (myOffer["message"] ?? "").toString();
        _offerMonthsCtrl.text = myOffer["durationMonths"] == null ? '' : '${myOffer["durationMonths"]}';
      } else {
        _offerPriceCtrl.clear();
        _offerMsgCtrl.clear();
        _offerMonthsCtrl.clear();
      }

      setState(() => _project = p);

      await _loadMyContractIfNeeded(p);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMyContractIfNeeded(Map<String, dynamic> p) async {
    final status = (p["status"] ?? "").toString().toLowerCase().trim();

    // إذا المشروع لا يزال مفتوحاً، لا يوجد عقد بعد
    if (status == "open") {
      setState(() => _myContract = null);
      return;
    }

    if (_loadingContract) return;

    setState(() => _loadingContract = true);
    try {
      // نجلب كل عقود المقاول ونبحث عن العقد الخاص بهذا المشروع
      final list = await _contractService.getMyContracts();

      Map<String, dynamic>? found;
      for (final c in list) {
        if (c is! Map) continue;
        final m = (c as Map).cast<String, dynamic>();

        final proj = m["project"];
        final projId = proj is Map
            ? (proj["_id"] ?? proj["id"]).toString()
            : proj?.toString();

        if (projId == widget.projectId) {
          found = m;
          break;
        }
      }

      if (mounted) setState(() => _myContract = found);
    } catch (_) {
      // في حال الفشل، نفترض عدم وجود عقد حالياً
      if (mounted) setState(() => _myContract = null);
    } finally {
      if (mounted) setState(() => _loadingContract = false);
    }
  }

  // ---------------- Helpers ----------------

  Map<String, dynamic> _estimationOf(Map<String, dynamic> p) {
    if (p["estimation"] is Map)
      return Map<String, dynamic>.from(p["estimation"]);
    if (p["estimate"] is Map) return Map<String, dynamic>.from(p["estimate"]);
    if (p["estimationResult"] is Map) {
      return Map<String, dynamic>.from(p["estimationResult"]);
    }
    return {};
  }

  String _myId() {
    final m = _me ?? {};
    return (m["id"] ?? m["_id"] ?? "").toString();
  }

  Map<String, dynamic>? _myOffer(Map<String, dynamic> p) {
    final myId = _myId();
    if (myId.isEmpty) return null;

    final offers = p["offers"];
    if (offers is! List) return null;

    for (final o in offers) {
      if (o is! Map) continue;
      final m = (o as Map).cast<String, dynamic>();
      final c = m["contractor"];
      final cid = c is Map ? (c["_id"] ?? c["id"]).toString() : c?.toString();
      if (cid == myId) return m;
    }
    return null;
  }

  Future<void> _submitOffer() async {
    final p = _project ?? {};
    final status = (p["status"] ?? "").toString().toLowerCase().trim();

    if (status.isNotEmpty && status != "open") {
      _snack(tr('This project is no longer taking offers'));
      return;
    }

    final priceStr = _offerPriceCtrl.text.trim();
    final price = double.tryParse(priceStr);
    if (price == null || price <= 0) {
      _snack(tr('Enter a price above zero'));
      return;
    }
    final monthsText = _offerMonthsCtrl.text.trim();
    final months = monthsText.isEmpty ? null : int.tryParse(monthsText);
    if (monthsText.isNotEmpty && (months == null || months < 1 || months > 120)) {
      _snack(tr('Completion time must be 1 to 120 months'));
      return;
    }

    setState(() => _submittingOffer = true);
    try {
      await _service.createOffer(
        projectId: widget.projectId,
        price: price,
        message: _offerMsgCtrl.text.trim(),
        durationMonths: months,
      );

      final isUpdate = _myOfferCache != null;
      _snack(isUpdate ? tr('Offer updated') : tr('Offer sent'));

      await _load();
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _submittingOffer = false);
    }
  }

  Future<void> _openContractPdf() async {
    final c = _myContract;
    if (c == null) {
      _snack(tr('No contract yet'));
      return;
    }

    final pdfUrl = (c["contractFile"] ?? c["pdfUrl"] ?? "").toString();

    if (pdfUrl.trim().isNotEmpty) {
      final uri = Uri.parse(pdfUrl);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _snack(tr('Could not open the contract'));
      return;
    }
    _snack(tr('The contract file is not ready yet'));
  }

  void _onTapCreateContract() {
    final p = _project ?? {};
    final ownerObj = p["owner"];
    final clientId =
        (ownerObj is Map ? (ownerObj["_id"] ?? ownerObj["id"]) : ownerObj)
            .toString();
    final contractorId = _myId();

    double? initialPrice;
    if (_myOfferCache != null) {
      initialPrice = double.tryParse(_myOfferCache!["price"].toString());
    }

    showDialog(
      context: context,
      builder: (_) => _CreateContractDialog(
        initialPrice: initialPrice,
        onSubmit: (data) async {
          Navigator.pop(context);
          await _createContractApiCall(
            clientId: clientId,
            contractorId: contractorId,
            data: data,
          );
        },
      ),
    );
  }

  Future<void> _createContractApiCall({
    required String clientId,
    required String contractorId,
    required Map<String, dynamic> data,
  }) async {
    setState(() => _creatingContract = true);
    try {
      await _contractService.createContract(
        projectId: widget.projectId,
        clientId: clientId,
        contractorId: contractorId,
        agreedPrice: data['agreedPrice'],
        durationMonths: int.tryParse(data['duration'] ?? "1"),
        paymentTerms: data['paymentTerms'],
        startDate: data['startDate'],
        endDate: data['endDate'],
        terms: data['terms'],
      );

      _snack(tr('Contract created'));
      _load();
    } catch (e) {
      _snack(tr('Failed to create contract: {e}', {'e': e}));
    } finally {
      if (mounted) setState(() => _creatingContract = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    showDSnack(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Project'))),
      body: _loading
          ? const DLoading()
          : _error != null
              ? DErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  color: DColors.accent,
                  backgroundColor: DColors.raised,
                  child: _content(),
                ),
    );
  }

  Widget _content() {
    final p = _project ?? {};
    final title = (p['title'] ?? p['name'] ?? tr('Project')).toString();
    final location = (p['location'] ?? '').toString();
    final est = _estimationOf(p);
    final projectStatus = (p['status'] ?? '').toString().toLowerCase().trim();
    final myOfferStatus = _myOfferCache?['status']?.toString().toLowerCase() ?? '';
    final hasContract = _myContract != null;
    final isOfferAccepted = myOfferStatus == 'accepted';
    final isOfferPending = myOfferStatus == 'pending';
    final noOfferOrRejected = _myOfferCache == null || myOfferStatus == 'rejected';
    final isProjectOpen = projectStatus.isEmpty || projectStatus == 'open';
    final hasEstimate = (est['items'] is List && (est['items'] as List).isNotEmpty) || (est['totalCost'] ?? 0) != 0;
    final owner = p['owner'] is Map ? p['owner'] as Map : const {};
    String cap(dynamic x) {
      final s = (x ?? '').toString().replaceAll('_', ' ');
      return s.isEmpty ? '—' : s[0].toUpperCase() + s.substring(1);
    }

    final desc = (p['description'] ?? '').toString().trim();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
      children: [
        FadeRise(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: DText.title),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x1),
                      Text(location, style: DText.secondary),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DSpace.x3),
              if (projectStatus.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: DStatus(projectStatus)),
            ],
          ),
        ),
        const SizedBox(height: DSpace.x6),

        // What the contractor does next
        FadeRise(
          index: 1,
          child: hasContract || isOfferAccepted
              ? _contractCard()
              : isOfferPending
                  ? _waitingCard()
                  : (noOfferOrRejected && isProjectOpen)
                      ? _offerCard(isUpdate: _myOfferCache != null, status: projectStatus)
                      : const SizedBox.shrink(),
        ),
        if (hasContract || isOfferAccepted || _myOfferCache != null) ...[
          const SizedBox(height: DSpace.x3),
          DSecondaryButton(
            label: tr('Message the client'),
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: () => openProjectChat(context, projectId: widget.projectId),
          ),
        ],

        const SizedBox(height: DSpace.x8),
        DSectionHeader(tr('Client\'s estimate')),
        FadeRise(
          index: 2,
          child: hasEstimate
              ? EstimateView(estimation: est)
              : DCard(child: Text(tr('The client has no estimate on this project'), style: TextStyle(color: DColors.textSecondary))),
        ),

        const SizedBox(height: DSpace.x8),
        DSectionHeader(tr('Details')),
        DCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if ((owner['name'] ?? '').toString().isNotEmpty) DInfoRow(tr('Client'), '${owner['name']}'),
              DInfoRow(tr('Floor area'), p['area'] == null ? '—' : '${p['area']} m²', mono: true),
              DInfoRow(tr('Floors'), '${p['floors'] ?? '—'}', mono: true),
              if (p['plotArea'] != null) DInfoRow(tr('Plot area'), '${p['plotArea']} m²', mono: true),
              DInfoRow(tr('Building type'), cap(p['buildingType'])),
              DInfoRow(tr('Finishing'), cap(p['finishingLevel'])),
              if (desc.isNotEmpty) ...[
                const DDivider(),
                Text(desc, style: DText.secondary.copyWith(height: 1.5)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _waitingCard() {
    final raw = _myOfferCache?['price'];
    final price = raw is num ? raw : num.tryParse('$raw');
    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(tr('Your offer'), style: DText.label),
              const Spacer(),
              const DStatus('pending'),
            ],
          ),
          const SizedBox(height: DSpace.x3),
          Text(formatJod(price), style: DText.figureXL),
          const SizedBox(height: DSpace.x2),
          Text(tr('Waiting for the client to accept or reject it'), style: DText.caption),
        ],
      ),
    );
  }

  Widget _contractCard() {
    final c = _myContract;
    final busy = _loadingContract || _creatingContract;
    final agreed = c == null ? null : (c['agreedPrice'] is num ? c['agreedPrice'] as num : num.tryParse('${c['agreedPrice']}'));
    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(tr('Contract'), style: DText.label),
              const Spacer(),
              if (c != null) DStatus('${c['status'] ?? 'active'}') else const DStatus('accepted'),
            ],
          ),
          const SizedBox(height: DSpace.x3),
          if (_loadingContract)
            const SizedBox(height: 48, child: DLoading())
          else if (c != null) ...[
            DFigure(label: tr('Agreed price'), value: formatJod(agreed, withUnit: false), unit: tr('JOD'), large: true),
            const SizedBox(height: DSpace.x4),
            DPrimaryButton(
              label: tr('Progress and payments'),
              icon: Icons.timeline_rounded,
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => ContractProgressPage(contractId: '${c['_id']}'))),
            ),
            const SizedBox(height: DSpace.x2),
            DSecondaryButton(label: tr('Open contract'), icon: Icons.picture_as_pdf_outlined, onPressed: _openContractPdf),
          ] else ...[
            Text(tr('The client accepted your offer. Write up the contract so work can start'), style: DText.secondary),
            const SizedBox(height: DSpace.x4),
            DPrimaryButton(label: tr('Create contract'), loading: busy, onPressed: busy ? null : _onTapCreateContract),
          ],
        ],
      ),
    );
  }

  Widget _offerCard({required bool isUpdate, required String status}) {
    final est = _estimationOf(_project ?? {});
    final estTotal = (est['grandTotal'] is num && est['grandTotal'] > 0)
        ? est['grandTotal'] as num
        : (est['totalCost'] is num ? est['totalCost'] as num : null);
    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(isUpdate ? tr('Send a new offer') : tr('Send your offer'), style: DText.heading),
          const SizedBox(height: DSpace.x1),
          Text(
            isUpdate ? tr('Your last offer was rejected. You can send another one') : tr('The client compares offers side by side'),
            style: DText.caption,
          ),
          const SizedBox(height: DSpace.x4),
          DField(
            label: tr('Your price, JOD'),
            controller: _offerPriceCtrl,
            hint: estTotal != null ? tr('Estimate is {p1}', {'p1': formatJod(estTotal)}) : '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          DField(
            label: tr('Completion time, months'),
            controller: _offerMonthsCtrl,
            hint: tr('e.g. 10'),
            keyboardType: TextInputType.number,
            helper: tr('Clients compare this with other offers. It goes into the contract'),
          ),
          DField(
            label: tr('Message'),
            controller: _offerMsgCtrl,
            hint: tr('Timeline, what is included, what is not'),
            maxLines: 3,
            textInputAction: TextInputAction.newline,
          ),
          DPrimaryButton(
            label: isUpdate ? tr('Send new offer') : tr('Send offer'),
            loading: _submittingOffer,
            onPressed: _submittingOffer ? null : _submitOffer,
          ),
        ],
      ),
    );
  }
}

class _CreateContractDialog extends StatefulWidget {
  final double? initialPrice;
  final Function(Map<String, dynamic>) onSubmit;

  const _CreateContractDialog({this.initialPrice, required this.onSubmit});

  @override
  State<_CreateContractDialog> createState() => _CreateContractDialogState();
}

class _CreateContractDialogState extends State<_CreateContractDialog> {
  final _priceCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _paymentTermsCtrl = TextEditingController();
  final _termsCtrl = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    if (widget.initialPrice != null) {
      _priceCtrl.text = widget.initialPrice.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DSpace.x5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Create contract'), style: DText.heading),
            const SizedBox(height: DSpace.x1),
            Text(tr('The client gets a PDF of these terms'), style: DText.caption),
            const SizedBox(height: DSpace.x5),
            DField(label: tr('Agreed price, JOD'), controller: _priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            DField(label: tr('Duration, months'), controller: _durationCtrl, keyboardType: TextInputType.number),
            DField(label: tr('Payment terms'), controller: _paymentTermsCtrl, hint: tr('30% upfront, the rest by stage')),
            DField(label: tr('Other terms'), controller: _termsCtrl, maxLines: 3, textInputAction: TextInputAction.newline),
            Row(
              children: [
                Expanded(child: _datePickerBtn(tr('Start'), _startDate, (d) => setState(() => _startDate = d))),
                const SizedBox(width: DSpace.x3),
                Expanded(child: _datePickerBtn(tr('End'), _endDate, (d) => setState(() => _endDate = d))),
              ],
            ),
            const SizedBox(height: DSpace.x6),
            DPrimaryButton(
              label: tr('Create contract'),
              onPressed: () {
                widget.onSubmit({
                  'agreedPrice': double.tryParse(_priceCtrl.text.trim()) ?? 0,
                  'duration': _durationCtrl.text.trim(),
                  'paymentTerms': _paymentTermsCtrl.text.trim(),
                  'terms': _termsCtrl.text.trim(),
                  'startDate': _startDate?.toIso8601String(),
                  'endDate': _endDate?.toIso8601String(),
                });
              },
            ),
            const SizedBox(height: DSpace.x2),
            TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Back'))),
          ],
        ),
      ),
    );
  }

  Widget _datePickerBtn(String label, DateTime? date, Function(DateTime) onPick) {
    return Pressable(
      onTap: () async {
        final now = DateTime.now();
        final d = await showDatePicker(
          context: context,
          initialDate: date ?? now,
          firstDate: now.subtract(const Duration(days: 365)),
          lastDate: now.add(const Duration(days: 365 * 5)),
        );
        if (d != null) onPick(d);
      },
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x3),
        decoration: BoxDecoration(
          color: DColors.raised,
          borderRadius: BorderRadius.circular(DRadius.control),
          border: Border.all(color: DColors.hairline),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: DText.caption.copyWith(fontSize: 12)),
            Text(date == null ? tr('Pick a date') : DateFormat('d MMM yyyy').format(date),
                style: date == null ? DText.secondary.copyWith(fontSize: 14) : DText.meta.copyWith(color: DColors.text)),
          ],
        ),
      ),
    );
  }
}
