import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/auth_layout.dart';
import '../widgets/estimate_view.dart';
import '../widgets/plan_sketch.dart';
import '../widgets/ui.dart';

import '../services/project_service.dart';
import 'estimate_loading_page.dart';
import '../i18n/i18n.dart';

class CreateProjectFlow extends StatefulWidget {
  final ScrollController? scrollController;
  const CreateProjectFlow({super.key, this.scrollController});

  @override
  State<CreateProjectFlow> createState() => _CreateProjectFlowState();
}

class _CreateProjectFlowState extends State<CreateProjectFlow> {
  final _service = ProjectService();

  int _step = 0;
  bool _loading = false;

  File? _planFile;

  Map<String, dynamic>? _analysis;
  final _areaCtrl = TextEditingController();
  final _floorsCtrl = TextEditingController();
  final _roomsCtrl = TextEditingController();
  final _bathsCtrl = TextEditingController();

  // ✅ الحقول المعمارية الجديدة (Quantity Takeoff) المضافة لضمان دقة الحساب
  final _windowsCountCtrl = TextEditingController();
  final _internalDoorsCtrl = TextEditingController();
  final _perimeterCtrl = TextEditingController(); // إجمالي طول الجدران
  final _heightCtrl = TextEditingController();    // ارتفاع السقف

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _plotCtrl = TextEditingController();
  String _finishing = "basic";

  String _buildingType = tr('House');

  List<dynamic> _materials = [];

  // ✅ منطق الاختيارات الأصلي كما هو
  final Set<String> _checkedMaterials = {};
  final Map<String, String> _selectedVariant = {};

  Map<String, dynamic>? _estimate;
  String? _projectId;

  @override
  void dispose() {
    _areaCtrl.dispose();
    _floorsCtrl.dispose();
    _roomsCtrl.dispose();
    _bathsCtrl.dispose();
    _windowsCountCtrl.dispose();
    _internalDoorsCtrl.dispose();
    _perimeterCtrl.dispose();
    _heightCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _plotCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg, {Color color = DColors.negative}) {
    if (!mounted) return;
    showDSnack(context, msg, tone: color == DColors.positive ? DTone.positive : color == DColors.negative ? DTone.negative : DTone.neutral);
  }


  // --- Helpers ---
  int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is String) return double.tryParse(v.trim());
    return null;
  }

  Map<String, dynamic>? _sanitizePlanAnalysis(Map<String, dynamic>? analysis) {
    if (analysis == null) return null;
    final a = Map<String, dynamic>.from(analysis);
    if (a.containsKey("totalArea")) {
      final d = _toDouble(a["totalArea"]);
      if (d != null) a["totalArea"] = d;
    }
    if (a.containsKey("floors")) {
      final n = _toInt(a["floors"]);
      if (n != null) a["floors"] = n;
    }
    
    // ربط الحقول المعمارية الجديدة
    a["windowsCount"] = _toInt(_windowsCountCtrl.text);
    a["internalDoorsCount"] = _toInt(_internalDoorsCtrl.text);
    a["wallPerimeter"] = _toDouble(_perimeterCtrl.text);
    a["ceilingHeight"] = _toDouble(_heightCtrl.text);

    final roomsVal = a["rooms"];
    if (roomsVal is List) {
      a["roomsDetails"] = roomsVal;
      a["rooms"] = roomsVal.length;
    } else if (roomsVal is Map) {
      a["roomsDetails"] = [roomsVal];
      a["rooms"] = 1;
    } else {
      final n = _toInt(roomsVal);
      if (n != null) a["rooms"] = n;
    }
    final bathsVal = a["bathrooms"];
    if (bathsVal is List) {
      a["bathroomsDetails"] = bathsVal;
      a["bathrooms"] = bathsVal.length;
    } else if (bathsVal is Map) {
      a["bathroomsDetails"] = [bathsVal];
      a["bathrooms"] = 1;
    } else {
      final n = _toInt(bathsVal);
      if (n != null) a["bathrooms"] = n;
    }
    return a;
  }

  // --- Logic Steps ---

  Future<void> _pickPlan() async {
    if (_loading) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'pdf'],
    );
    if (result == null || result.files.single.path == null) return;
    setState(() {
      _planFile = File(result.files.single.path!);
    });
  }

  void _goManualReview({String? msg}) {
    if (msg != null) _snack(msg, color: DColors.warning);
    setState(() {
      _analysis = {};
      if (_floorsCtrl.text.trim().isEmpty) _floorsCtrl.text = "1";
      if (_heightCtrl.text.trim().isEmpty) _heightCtrl.text = "3.0";
      _step = 1;
      _loading = false;
    });
  }

  Future<void> _analyzePlan() async {
    if (_loading) return;

    if (_planFile == null) {
      _goManualReview(msg: tr('Enter the figures yourself'));
      return;
    }

    setState(() => _loading = true);

    try {
      final data = await _service.analyzePlan(filePath: _planFile!.path);
      final analysis = (data["analysis"] is Map)
          ? Map<String, dynamic>.from(data["analysis"])
          : <String, dynamic>{};

      final area = (analysis["totalArea"] ?? analysis["area"] ?? "").toString();
      final floors = (analysis["floors"] ?? "1").toString();
      final roomsVal = analysis["bedrooms"] ?? analysis["rooms"];
      final bathsVal = analysis["bathrooms"];

      String roomsText = "";
      if (roomsVal is List) {
        roomsText = roomsVal.length.toString();
      } else {
        roomsText = (roomsVal ?? "").toString();
      }

      String bathsText = "";
      if (bathsVal is List) {
        bathsText = bathsVal.length.toString();
      } else {
        bathsText = (bathsVal ?? "").toString();
      }

      final loc = (analysis["locationGuess"] ?? "").toString();

      _areaCtrl.text = area;
      _floorsCtrl.text = floors;
      _roomsCtrl.text = roomsText;
      _bathsCtrl.text = bathsText;
      if (loc.trim().isNotEmpty) _locationCtrl.text = loc;

      // ✅ تعبئة البيانات المعمارية المتقدمة من الـ AI
      _windowsCountCtrl.text = (analysis["openings"]?["windows"]?["count"] ?? "0").toString();
      _internalDoorsCtrl.text = (analysis["openings"]?["internalDoors"]?["count"] ?? "0").toString();
      _perimeterCtrl.text = (analysis["wallPerimeterLinear"] ?? "").toString();
      _heightCtrl.text = (analysis["ceilingHeightDefault"] ?? "3.0").toString();

      setState(() {
        _analysis = analysis;
        _step = 1;
      });
    } catch (e) {
      _goManualReview(msg: tr('Could not read the plan. Enter the figures yourself'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _goProjectInfo() async {
    if (_loading) return;
    final area = double.tryParse(_areaCtrl.text.trim());
    final floors = int.tryParse(_floorsCtrl.text.trim());

    if (area == null || area <= 0) {
      _snack(tr('Area must be a valid number'));
      return;
    }
    if (floors == null || floors <= 0) {
      _snack(tr('Floors must be a valid integer'));
      return;
    }

    _analysis ??= {};
    _analysis!["totalArea"] = area;
    _analysis!["floors"] = floors;
    _analysis!["wallPerimeter"] = double.tryParse(_perimeterCtrl.text.trim());
    _analysis!["ceilingHeight"] = double.tryParse(_heightCtrl.text.trim());
    _analysis!["windowsCount"] = int.tryParse(_windowsCountCtrl.text.trim());
    _analysis!["internalDoorsCount"] = int.tryParse(_internalDoorsCtrl.text.trim());

    final rooms = int.tryParse(_roomsCtrl.text.trim());
    final baths = int.tryParse(_bathsCtrl.text.trim());
    if (rooms != null) _analysis!["rooms"] = rooms;
    if (baths != null) _analysis!["bathrooms"] = baths;

    setState(() => _step = 2);
  }

  Future<void> _createProjectThenLoadMaterials() async {
    if (_loading) return;

    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      _snack(tr('Title is required'));
      return;
    }

    final area = double.tryParse(_areaCtrl.text.trim());
    final floors = int.tryParse(_floorsCtrl.text.trim());
    if (area == null || area <= 0) return _snack(tr('Invalid area'));
    if (floors == null || floors <= 0) return _snack(tr('Invalid floors'));

    final sanitizedAnalysis = _sanitizePlanAnalysis(_analysis);

    setState(() => _loading = true);

    try {
      final id = await _service.createProjectAndReturnId(
        title: title,
        description: _descCtrl.text.trim(),
        location: _locationCtrl.text.trim(),
        area: area,
        floors: floors,
        finishingLevel: _finishing,
        buildingType: _buildingType,
        planAnalysis: sanitizedAnalysis,
        plotArea: double.tryParse(_plotCtrl.text.trim()),
      );

      final mats = await _service.getMaterials();

      setState(() {
        _projectId = id;
        _materials = mats;
        _step = 3;
      });
    } catch (e) {
      _snack(tr('Create/load failed: {p1}', {'p1': e.toString()}));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _runEstimate() async {
    if (_loading) return;
    if (_projectId == null || _projectId!.isEmpty) {
      _snack("No projectId");
      return;
    }

    if (_checkedMaterials.isEmpty) {
      _snack(tr('Choose at least one material'), color: DColors.warning);
      return;
    }

    final List<Map<String, String>> selections = [];

    for (String id in _checkedMaterials) {
      final variantKey = _selectedVariant[id];
      if (variantKey == null) {
        final m = _materials.firstWhere((e) => e["_id"] == id, orElse: () => {});
        final name = m["name"] ?? tr('Selected Material');
        _snack(tr('Choose a grade for {name}', {'name': name}), color: DColors.warning);
        return;
      }
      selections.add({"materialId": id, "variantKey": variantKey});
    }

    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EstimateLoadingPage(
          task: () async {
            final data = await _service.estimateProject(
              projectId: _projectId!,
              selections: selections,
            );
            _estimate = data;
            _step = 4;
          },
        ),
      ),
    );

    if (ok == true) {
      if (mounted) setState(() {});
    } else {
      _snack(tr('Estimate failed'));
    }
  }

  Future<void> _downloadEstimate() async {
    if (_projectId == null) return _snack("No projectId");
    setState(() => _loading = true);
    try {
      await _service.openEstimateExcel(projectId: _projectId!);
    } catch (e) {
      _snack(tr('Download failed: {e}', {'e': e}));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _publishProject() async {
    if (_projectId == null) return _snack("No projectId");
    setState(() => _loading = true);
    try {
      await _service.publishProject(projectId: _projectId!);
      if (!mounted) return;
      _snack(tr('Published. Contractors can now send offers'), color: DColors.positive);
      Navigator.pop(context, true);
    } catch (e) {
      _snack(tr('Publish failed: {e}', {'e': e}));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showContractorPicker() async {
    if (_loading) return;
    setState(() => _loading = true);

    try {
      final contractors = await _service.getContractors();

      if (!mounted) return;
      setState(() => _loading = false);

      if (contractors.isEmpty) {
        _snack(tr('No active contractors found.'), color: DColors.warning);
        return;
      }

      showModalBottomSheet(
        context: context,
        builder: (ctx) {
          return Container(
            padding: const EdgeInsets.all(20),
            height: MediaQuery.of(context).size.height * 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Choose a contractor'), style: DText.heading),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: contractors.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1),
                    itemBuilder: (ctx, index) {
                      final c = contractors[index];
                      final name = c["name"] ?? tr('Unknown');
                      final id = c["_id"];

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: DAvatar(name: name.toString(), size: 36),
                        title: Text(name,
                            style: const TextStyle(color: DColors.text)),
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: DColors.textSecondary),
                        onTap: () {
                          Navigator.pop(ctx);
                          _confirmAssign(id, name);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    } catch (e) {
      _snack(tr('Failed to load contractors: {e}', {'e': e}));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmAssign(String contractorId, String name) async {
    final ok = await confirmDialog(context,
        title: tr('Send to {name}?', {'name': name}),
        message: tr('Only this contractor will see the project.'),
        confirm: tr('Send'));
    if (ok) await _assignContractorApi(contractorId);
  }

  Future<void> _assignContractorApi(String contractorId) async {
    if (_projectId == null) return;
    setState(() => _loading = true);
    try {
      await _service.assignContractor(
          projectId: _projectId!, contractorId: contractorId);

      if (!mounted) return;
      _snack(tr('Sent to the contractor'), color: DColors.positive);
      Navigator.pop(context, true);
    } catch (e) {
      _snack(tr('Assign failed: {e}', {'e': e}));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static List<String> get _stepNames => [tr('Plan'), tr('Takeoff'), tr('Details'), tr('Materials'), tr('Estimate')];

  @override
  Widget build(BuildContext context) {
    final sc = widget.scrollController;
    return Container(
      decoration: const BoxDecoration(
        color: DColors.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DRadius.panel)),
        border: Border(top: BorderSide(color: DColors.hairlineStrong)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: DSpace.x2),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: DColors.hairlineStrong, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(DSpace.x2, DSpace.x2, DSpace.x2, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: tr('Close'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                  Expanded(child: Text(tr('New project'), textAlign: TextAlign.center, style: DText.heading)),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x2),
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++) ...[
                    if (i > 0) const SizedBox(width: DSpace.x1),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedContainer(
                            duration: DMotion.base,
                            curve: DMotion.curve,
                            height: 3,
                            decoration: BoxDecoration(
                              color: i <= _step ? DColors.accent : DColors.hairlineStrong,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: DSpace.x2),
                          Text(
                            _stepNames[i],
                            style: DText.meta.copyWith(
                              fontSize: 11,
                              color: i == _step ? DColors.text : DColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: DMotion.base,
                switchInCurve: DMotion.curve,
                switchOutCurve: DMotion.curve,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: ListView(
                  key: ValueKey(_step),
                  controller: sc,
                  padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x4, DSpace.page, DSpace.x8),
                  children: [
                    if (_step == 0) _buildStepUpload(),
                    if (_step == 1) _buildStepReview(),
                    if (_step == 2) _buildStepProjectInfo(),
                    if (_step == 3) _buildStepMaterials(),
                    if (_step == 4) _buildStepEstimate(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepTitle(String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: DSpace.x6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: DText.title),
            const SizedBox(height: DSpace.x1),
            Text(subtitle, style: DText.secondary),
          ],
        ),
      );

  Widget _navRow({VoidCallback? onBack, required String next, required VoidCallback onNext}) => Padding(
        padding: const EdgeInsets.only(top: DSpace.x4),
        child: Row(
          children: [
            if (onBack != null) ...[
              Expanded(child: DSecondaryButton(label: tr('Back'), onPressed: _loading ? null : onBack)),
              const SizedBox(width: DSpace.x3),
            ],
            Expanded(
              flex: 2,
              child: DPrimaryButton(label: next, loading: _loading, onPressed: _loading ? null : onNext),
            ),
          ],
        ),
      );

  Widget _numField(String label, TextEditingController c, {String? hint, String? helper, bool decimal = false}) => DField(
        label: label,
        controller: c,
        hint: hint,
        helper: helper,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      );

  Widget _pair(Widget a, Widget b) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(child: a), const SizedBox(width: DSpace.x3), Expanded(child: b)],
      );

  // ---------- Step 1 ----------
  Widget _buildStepUpload() {
    final name = _planFile?.path.split(RegExp(r'[\\/]')).last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepTitle(tr('Upload your floor plan'), tr('An image or PDF of one floor. We read the area, walls, rooms and openings from it')),
        DCard(
          onTap: _loading ? null : _pickPlan,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              const SizedBox(height: 160, child: PlanSketch()),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(DSpace.x4),
                child: Row(
                  children: [
                    DIconBox(name == null ? Icons.upload_file_rounded : Icons.check_rounded,
                        size: 36, color: name == null ? DColors.textSecondary : DColors.accent),
                    const SizedBox(width: DSpace.x3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name ?? tr('Choose a file'), style: DText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(name == null ? tr('PNG, JPG, WEBP or PDF') : tr('Tap to choose another'), style: DText.caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DSpace.x6),
        DPrimaryButton(label: tr('Read the plan'), loading: _loading, onPressed: _planFile == null || _loading ? null : _analyzePlan),
        const SizedBox(height: DSpace.x2),
        TextButton(
          onPressed: _loading ? null : () => _goManualReview(),
          child: Text(tr('I will enter the figures myself')),
        ),
      ],
    );
  }

  // ---------- Step 2 ----------
  Widget _buildStepReview() {
    final fromAi = _analysis != null && _analysis!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepTitle(
          tr('Check the takeoff'),
          fromAi ? tr('Read from your plan. Correct anything that looks off') : tr('Enter what you know. Blank fields are estimated from the area'),
        ),
        DFormSection(tr('Size'), first: true),
        _pair(_numField(tr('Floor area, m²'), _areaCtrl, hint: '240', decimal: true), _numField(tr('Floors'), _floorsCtrl, hint: '2')),
        _pair(_numField(tr('Rooms per floor'), _roomsCtrl), _numField(tr('Bathrooms per floor'), _bathsCtrl)),
        DFormSection(tr('Walls and openings')),
        _pair(_numField(tr('Wall length, m'), _perimeterCtrl, decimal: true), _numField(tr('Ceiling height, m'), _heightCtrl, hint: '3.0', decimal: true)),
        _pair(_numField(tr('Windows'), _windowsCountCtrl), _numField(tr('Internal doors'), _internalDoorsCtrl)),
        _navRow(onBack: () => setState(() => _step = 0), next: tr('Continue'), onNext: _goProjectInfo),
      ],
    );
  }

  // ---------- Step 3 ----------
  Widget _buildStepProjectInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepTitle(tr('Project details'), tr('Contractors see these when you publish')),
        DField(label: tr('Title'), controller: _titleCtrl, hint: tr('House in Khalda')),
        DField(label: tr('Location'), controller: _locationCtrl, hint: tr('Amman, Khalda')),
        _numField(tr('Plot area, m²'), _plotCtrl,
            hint: tr('Optional'), helper: tr('Used to price the yard paving. Leave blank if you do not know it'), decimal: true),
        DField(label: tr('Notes'), controller: _descCtrl, hint: tr('Optional'), maxLines: 3, textInputAction: TextInputAction.newline),
        DFormSection(tr('Building type')),
        _Segmented(
          options: [(tr('House'), tr('House')), ('villa', tr('Villa')), ('commercial', tr('Commercial'))],
          value: _buildingType,
          onChanged: (v) => setState(() => _buildingType = v),
        ),
        DFormSection(tr('Finishing')),
        _Segmented(
          options: [('basic', tr('Basic')), ('medium', tr('Medium')), ('premium', tr('Premium'))],
          value: _finishing,
          onChanged: (v) => setState(() => _finishing = v),
        ),
        const SizedBox(height: DSpace.x4),
        _navRow(onBack: () => setState(() => _step = 1), next: tr('Continue'), onNext: _createProjectThenLoadMaterials),
      ],
    );
  }

  // ---------- Step 4 ----------
  Widget _buildStepMaterials() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepTitle(tr('Choose materials'), tr('Pick what goes into the estimate and the grade of each')),
        if (_materials.isEmpty)
          DEmptyState(
            icon: Icons.inventory_2_outlined,
            title: tr('No materials loaded'),
            action: tr('Try again'),
            onAction: _createProjectThenLoadMaterials,
          )
        else ...[
          Row(
            children: [
              Text('${_checkedMaterials.length} of ${_materials.length} selected', style: DText.meta),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() {
                  final all = _checkedMaterials.length == _materials.length;
                  if (all) {
                    _checkedMaterials.clear();
                    _selectedVariant.clear();
                  } else {
                    for (final m in _materials.whereType<Map>()) {
                      final id = '${m['_id']}';
                      _checkedMaterials.add(id);
                      final vs = m['variants'] is List ? m['variants'] as List : const [];
                      if (!_selectedVariant.containsKey(id) && vs.isNotEmpty) {
                        _selectedVariant[id] = '${(vs.first as Map)['key']}';
                      }
                    }
                  }
                }),
                child: Text(_checkedMaterials.length == _materials.length ? tr('Clear all') : tr('Select all')),
              ),
            ],
          ),
          const SizedBox(height: DSpace.x2),
          DCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _materials.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _materialRow(_materials[i] is Map ? Map<String, dynamic>.from(_materials[i]) : <String, dynamic>{}),
                ],
              ],
            ),
          ),
        ],
        _navRow(onBack: () => setState(() => _step = 2), next: tr('Calculate estimate'), onNext: _runEstimate),
      ],
    );
  }

  Widget _materialRow(Map<String, dynamic> mat) {
    final id = '${mat['_id'] ?? ''}';
    final name = '${mat['name'] ?? tr('Material')}';
    final unit = '${mat['unit'] ?? 'unit'}';
    final variants = (mat['variants'] is List ? mat['variants'] as List : const [])
        .whereType<Map>()
        .toList();
    final list = variants.isNotEmpty
        ? variants
        : [
            {'key': 'basic', 'label': tr('Basic'), 'pricePerUnit': 0},
            {'key': 'medium', 'label': tr('Medium'), 'pricePerUnit': 0},
            {'key': 'premium', 'label': tr('Premium'), 'pricePerUnit': 0},
          ];
    final checked = _checkedMaterials.contains(id);
    final current = _selectedVariant[id];

    void toggle() => setState(() {
          if (checked) {
            _checkedMaterials.remove(id);
            _selectedVariant.remove(id);
          } else {
            _checkedMaterials.add(id);
            _selectedVariant[id] ??= '${list.first['key']}';
          }
        });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: toggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(DSpace.x2, DSpace.x2, DSpace.x4, DSpace.x2),
            child: Row(
              children: [
                Checkbox(value: checked, onChanged: (_) => toggle()),
                Expanded(
                  child: Text(name, style: DText.body.copyWith(color: checked ? DColors.text : DColors.textSecondary)),
                ),
                Text(tr('per {unit}', {'unit': unit}), style: DText.meta.copyWith(fontSize: 11)),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: DMotion.base,
          curve: DMotion.curve,
          alignment: Alignment.topCenter,
          child: !checked
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(DSpace.x4, 0, DSpace.x4, DSpace.x3),
                  child: Wrap(
                    spacing: DSpace.x2,
                    runSpacing: DSpace.x2,
                    children: [
                      for (final v in list)
                        _VariantChip(
                          label: '${v['label'] ?? v['key']}',
                          price: v['pricePerUnit'] is num ? v['pricePerUnit'] as num : num.tryParse('${v['pricePerUnit']}'),
                          selected: current == '${v['key']}',
                          onTap: () => setState(() => _selectedVariant[id] = '${v['key']}'),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  // ---------- Step 5 ----------
  Widget _buildStepEstimate() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stepTitle(tr('Your estimate'), tr('Saved to the project. Publish it so contractors can send offers, or send it to one contractor')),
        if (_estimate == null)
          DEmptyState(icon: Icons.calculate_outlined, title: tr('No estimate yet'))
        else
          EstimateView(estimation: _estimate!, onDownload: _loading ? null : _downloadEstimate),
        const SizedBox(height: DSpace.x6),
        DPrimaryButton(label: tr('Publish to all contractors'), loading: _loading, onPressed: _loading ? null : _publishProject),
        const SizedBox(height: DSpace.x3),
        DSecondaryButton(label: tr('Send to one contractor'), onPressed: _loading ? null : _showContractorPicker),
        const SizedBox(height: DSpace.x2),
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, true),
          child: Text(tr('Keep as draft')),
        ),
      ],
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.options, required this.value, required this.onChanged});
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DSpace.x1),
      decoration: BoxDecoration(
        color: DColors.card,
        borderRadius: BorderRadius.circular(DRadius.control + DSpace.x1),
        border: Border.all(color: DColors.hairline),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: DMotion.fast,
                  curve: DMotion.curve,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: v == value ? DColors.raised : Colors.transparent,
                    borderRadius: BorderRadius.circular(DRadius.control),
                    border: Border.all(color: v == value ? DColors.hairlineStrong : Colors.transparent),
                  ),
                  child: Text(label, style: DText.label.copyWith(color: v == value ? DColors.text : DColors.textSecondary)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VariantChip extends StatelessWidget {
  const _VariantChip({required this.label, this.price, required this.selected, required this.onTap});
  final String label;
  final num? price;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: DMotion.fast,
        curve: DMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x3, vertical: DSpace.x2),
        decoration: BoxDecoration(
          color: selected ? DColors.accentSoft : DColors.raised,
          borderRadius: BorderRadius.circular(DRadius.control),
          border: Border.all(color: selected ? DColors.accent.withValues(alpha: 0.5) : DColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: DText.label.copyWith(color: selected ? DColors.text : DColors.textSecondary)),
            if (price != null && price! > 0)
              Text(formatJod(price), style: DText.meta.copyWith(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
