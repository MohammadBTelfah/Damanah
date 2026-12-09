import 'package:flutter/material.dart';
import '../widgets/ui.dart';

import '../services/project_service.dart';
import '../services/session_service.dart';
import '../i18n/i18n.dart';

class ContractorProjectDetailsPage extends StatefulWidget {
  final String projectId;

  const ContractorProjectDetailsPage({
    super.key,
    required this.projectId,
  });

  @override
  State<ContractorProjectDetailsPage> createState() =>
      _ContractorProjectDetailsPageState();
}

class _ContractorProjectDetailsPageState
    extends State<ContractorProjectDetailsPage> {
  final ProjectService _service = ProjectService();

  bool _loading = true;
  String? _error;

  Map<String, dynamic>? _project;
  Map<String, dynamic>? _me;

  final _offerPriceCtrl = TextEditingController();
  final _offerMsgCtrl = TextEditingController();
  bool _submittingOffer = false;

  Map<String, dynamic>? _myOfferCache;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _offerPriceCtrl.dispose();
    _offerMsgCtrl.dispose();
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
      } else {
        _offerPriceCtrl.clear();
        _offerMsgCtrl.clear();
      }

      setState(() => _project = p);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ---------------- Helpers ----------------

  String _fmtNum(dynamic v) {
    if (v == null) return "-";
    final n = double.tryParse(v.toString());
    if (n == null) return v.toString();
    return n.toStringAsFixed(2);
  }

  Map<String, dynamic> _estimationOf(Map<String, dynamic> p) {
    if (p["estimation"] is Map) return Map<String, dynamic>.from(p["estimation"]);
    if (p["estimate"] is Map) return Map<String, dynamic>.from(p["estimate"]);
    if (p["estimationResult"] is Map) {
      return Map<String, dynamic>.from(p["estimationResult"]);
    }
    return {};
  }

  /// Gets the agreed/accepted price for the project (if the client accepted an offer).
  ///
  /// This is intentionally defensive because different backends name this field differently.
  double? _agreedPriceOf(Map<String, dynamic> p) {
    // 1) Direct fields on the project
    final directCandidates = [
      p["agreedPrice"],
      p["finalPrice"],
      p["projectPrice"],
      p["contractPrice"],
      p["price"],
    ];
    for (final v in directCandidates) {
      final n =
          (v is num) ? v.toDouble() : double.tryParse(v?.toString() ?? "");
      if (n != null && n > 0) return n;
    }

    // 2) Nested acceptedOffer/selectedOffer
    final nested = p["acceptedOffer"] ?? p["selectedOffer"] ?? p["awardedOffer"];
    if (nested is Map) {
      final n = (nested["price"] is num)
          ? (nested["price"] as num).toDouble()
          : double.tryParse((nested["price"] ?? "").toString());
      if (n != null && n > 0) return n;
    }

    // 3) Find accepted offer inside offers list
    final offers = p["offers"];
    if (offers is List) {
      for (final o in offers) {
        if (o is! Map) continue;
        final m = o.cast<String, dynamic>();
        final st =
            (m["status"] ?? m["state"] ?? "").toString().toLowerCase().trim();
        final acceptedFlag = m["accepted"] == true || m["isAccepted"] == true;
        final isAccepted = acceptedFlag ||
            st == "accepted" ||
            st == "approved" ||
            st == "selected";
        if (!isAccepted) continue;

        final n = (m["price"] is num)
            ? (m["price"] as num).toDouble()
            : double.tryParse((m["price"] ?? "").toString());
        if (n != null && n > 0) return n;
      }
    }

    return null;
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
      _snack(tr('This project is not open for offers.'));
      return;
    }

    final priceStr = _offerPriceCtrl.text.trim();
    final price = double.tryParse(priceStr);
    if (price == null || price <= 0) {
      _snack(tr('Enter a valid price.'));
      return;
    }

    setState(() => _submittingOffer = true);
    try {
      // same endpoint (now UPSERT on backend)
      await _service.createOffer(
        projectId: widget.projectId,
        price: price,
        message: _offerMsgCtrl.text.trim(),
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

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DColors.bg,
      appBar: AppBar(
        backgroundColor: DColors.bg,
        elevation: 0,
        iconTheme: const IconThemeData(color: DColors.text),
        title: Text(
          tr('Project Details'),
          style: TextStyle(color: DColors.text, fontWeight: FontWeight.w500),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorView()
              : RefreshIndicator(onRefresh: _load, child: _content()),
    );
  }

  Widget _errorView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 60),
        Icon(Icons.error_outline, size: 46, color: Colors.white.withValues(alpha: 0.7)),
        const SizedBox(height: 12),
        Center(
          child: Text(
            _error!,
            style: const TextStyle(color: DColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _load,
          style: ElevatedButton.styleFrom(
            backgroundColor: DColors.accent,
            foregroundColor: DColors.onAccent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(tr('Retry')),
        ),
      ],
    );
  }

  Widget _content() {
    final p = _project ?? {};
    final title = (p["title"] ?? p["name"] ?? tr('Project')).toString();

    // If the client accepted an offer, we consider that the "project price".
    final agreed = _agreedPriceOf(p);

    final est = _estimationOf(p);
    final total = est["totalCost"] ?? est["total"] ?? est["total_cost"];
    final currency = (est["currency"] ?? "JOD").toString();

    final isUpdate = _myOfferCache != null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Text(
            title,
            style: const TextStyle(
              color: DColors.text,
              fontSize: 20,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 12),

        _card(
          child: Column(
            children: [
              _row(tr('Status'), _statusChip(p["status"])),
              _rowText(tr('Location'), p["location"]),
              _rowText(tr('Area'), p["area"]),
              _rowText(tr('Floors'), p["floors"]),
              _rowText(tr('Finishing'), p["finishingLevel"]),
              _rowText(tr('Building Type'), p["buildingType"]),
              if ((p["description"] ?? "").toString().trim().isNotEmpty)
                _rowText(tr('Description'), p["description"]),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ✅ If an offer was accepted, show the agreed price FIRST.
        if (agreed != null) ...[
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Project Price (Agreed)'),
                  style: TextStyle(color: DColors.text, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.verified, color: DColors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "${_fmtNum(agreed)} $currency",
                        style: const TextStyle(
                          color: DColors.accent,
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // ✅ Keep the program estimate BELOW the agreed price (or show it normally if not agreed yet)
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                agreed != null ? tr('Program Estimate') : tr('Client Estimate'),
                style: const TextStyle(color: DColors.text, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.payments_outlined, color: DColors.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      total == null ? tr('No estimate available.') : "${_fmtNum(total)} $currency",
                      style: const TextStyle(
                        color: DColors.accent,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildEstimationItems(est),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ✅ Hide offer form when project isn't open anymore
        if (((p["status"] ?? "").toString().toLowerCase().trim()) == "open")
          _offerCard(isUpdate: isUpdate),
      ],
    );
  }

  Widget _buildEstimationItems(Map<String, dynamic> est) {
    final items = est["items"];
    if (items is! List || items.isEmpty) {
      return Text(
        tr('No estimate breakdown available.'),
        style: TextStyle(color: DColors.textSecondary),
      );
    }

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 8),
        title: Text(
          tr('Estimate Breakdown ({length} items)', {'length': items.length}),
          style: const TextStyle(color: DColors.text, fontWeight: FontWeight.w500),
        ),
        children: [
          ...items.map((it) {
            if (it is! Map) return const SizedBox.shrink();
            final m = it.cast<String, dynamic>();

            final name = (m["name"] ?? m["materialName"] ?? tr('Item')).toString();
            final qty = m["qty"] ?? m["quantity"];
            final unit = (m["unit"] ?? "").toString();
            final unitPrice = m["unitPrice"] ?? m["pricePerUnit"];
            final total = m["total"] ?? m["totalCost"];

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                        color: DColors.text,
                        fontWeight: FontWeight.w500,
                      )),
                  const SizedBox(height: 6),
                  Text(
                    "${tr('Qty')}: ${qty ?? "-"} ${unit.isEmpty ? "" : unit}",
                    style: const TextStyle(color: DColors.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr('Unit Price: {p1}', {'p1': _fmtNum(unitPrice)}),
                    style: const TextStyle(color: DColors.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr('Item Total: {p1}', {'p1': _fmtNum(total)}),
                    style: const TextStyle(color: DColors.textSecondary),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _offerCard({required bool isUpdate}) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isUpdate ? tr('Update Offer') : tr('Send Offer'),
            style: const TextStyle(color: DColors.text, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _offerPriceCtrl,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: DColors.text),
            decoration: InputDecoration(
              labelText: tr('Offer Price'),
              labelStyle: const TextStyle(color: DColors.textSecondary),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _offerMsgCtrl,
            maxLines: 3,
            style: const TextStyle(color: DColors.text),
            decoration: InputDecoration(
              labelText: tr('Message (optional)'),
              labelStyle: const TextStyle(color: DColors.textSecondary),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
              ),
            ),
          ),
          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submittingOffer ? null : _submitOffer,
              style: ElevatedButton.styleFrom(
                backgroundColor: DColors.accent,
                foregroundColor: DColors.onAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                minimumSize: const Size.fromHeight(48),
              ),
              child: _submittingOffer
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isUpdate ? tr('Update Offer') : tr('Send Offer')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DColors.bg.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(DRadius.card),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: child,
    );
  }

  Widget _row(String label, Widget value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: DColors.textSecondary, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: value),
        ],
      ),
    );
  }

  Widget _rowText(String label, dynamic value) {
    return _row(
      label,
      Text((value ?? "-").toString(), style: const TextStyle(color: DColors.text)),
    );
  }

  Widget _statusChip(dynamic status) {
    final s = status?.toString().toLowerCase().trim() ?? "open";
    final isOpen = s == "open";
    final isProgress = s == "in_progress";

    final bg = isOpen
        ? DColors.positive.withValues(alpha: 0.18)
        : isProgress
            ? DColors.warning.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.12);

    final fg = isOpen
        ? DColors.positive
        : isProgress
            ? DColors.warning
            : DColors.textSecondary;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: fg.withValues(alpha: 0.25)),
        ),
        child: Text(
          s.replaceAll("_", " "),
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
