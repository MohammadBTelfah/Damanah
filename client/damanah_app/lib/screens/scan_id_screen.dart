import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../i18n/i18n.dart';

// ✅ التعديل 1: حذفنا confidence لأنه لم يعد مطلوباً في الـ API
class ScanIdResult {
  final File imageFile;
  final String nationalId;
  final String fullName; // ✅ الاسم الإنجليزي

  ScanIdResult({
    required this.imageFile,
    required this.nationalId,
    required this.fullName,
  });
}

class ScanIdScreen extends StatefulWidget {
  const ScanIdScreen({super.key});

  @override
  State<ScanIdScreen> createState() => _ScanIdScreenState();
}

class _ScanIdScreenState extends State<ScanIdScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _fullNameCtrl = TextEditingController();
  final TextEditingController _nationalIdCtrl = TextEditingController();

  File? _image;
  bool _loading = false;

  /// ✅ استخراج الرقم الوطني الأردني
  String? _extractJordanNationalId(String text) {
    // يبحث عن أي رقم يبدأ بـ 1 أو 2 ويتكون من 10 خانات
    final regex = RegExp(r'\b[12]\d{9}\b');
    final match = regex.firstMatch(text);
    return match?.group(0);
  }

  Future<void> _pickAndScan() async {
    try {
      final xfile = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90, // جودة جيدة للـ OCR
      );

      if (xfile == null) return;

      setState(() {
        _loading = true;
        _image = File(xfile.path);
        // _rawText = "";
        _nationalIdCtrl.clear();
      });

      final inputImage = InputImage.fromFile(_image!);

      // استخدام Script Latin كافٍ للأرقام الإنجليزية المستخدمة في الهوية
      final textRecognizer = TextRecognizer(
        script: TextRecognitionScript.latin,
      );

      final recognizedText = await textRecognizer.processImage(inputImage);
      await textRecognizer.close();

      final text = recognizedText.text;
      final extracted = _extractJordanNationalId(text);

      setState(() {
        // _rawText = text;
        if (extracted != null) {
          _nationalIdCtrl.text = extracted;
        }
        _loading = false;
      });

      if (extracted == null && mounted) {
        showDSnack(context, tr('Could not read the number. Type it below'), tone: DTone.negative);
      }
    } catch (e) {
      setState(() => _loading = false);
      if (!mounted) return;
      showDSnack(context, tr('Scan failed: {e}', {'e': e}), tone: DTone.negative);
    }
  }

  void _confirm() {
    if (_image == null) {
      showDSnack(context, tr('Scan your ID first'), tone: DTone.negative);
      return;
    }

    final nid = _nationalIdCtrl.text.trim();
    final fullName = _fullNameCtrl.text.trim();

    // ✅ التحقق من الطول (10 أرقام)
    if (!RegExp(r'^[0-9]{10}$').hasMatch(nid)) {
      showDSnack(context, tr('National ID must be exactly 10 digits'), tone: DTone.negative);
      return;
    }
    // ✅ التحقق من الاسم الكامل
    if (fullName.isEmpty || fullName.length < 5) {
      showDSnack(context, tr('Enter your full name in English'), tone: DTone.negative);
      return;
    }

    // ✅ إرجاع النتيجة (الصورة + الرقم)
    Navigator.pop(
      context,
      ScanIdResult(
        imageFile: _image!,
        nationalId: nid,
        fullName: _fullNameCtrl.text.trim(), // ✅ الاسم الإنجليزي
      ),
    );
  }

  @override
  void dispose() {
    _nationalIdCtrl.dispose();
    _fullNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: tr('Scan your ID'),
      subtitle: tr('Photograph the front of your national ID in good light. Check the number and name before you confirm'),
      children: [
        AspectRatio(
          aspectRatio: 1.586, // ID-1 card
          child: DCard(
            padding: EdgeInsets.zero,
            onTap: _loading ? null : _pickAndScan,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DRadius.card - 1),
              child: _image == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const DIconBox(Icons.photo_camera_outlined, size: 48),
                        const SizedBox(height: DSpace.x3),
                        Text(tr('Tap to open the camera'), style: DText.secondary),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(_image!, fit: BoxFit.cover, cacheWidth: 1200),
                        if (_loading)
                          const ColoredBox(color: Color(0x99141415), child: DLoading()),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: DSpace.x3),
        if (_image != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _loading ? null : _pickAndScan,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(tr('Scan again')),
            ),
          ),
        const SizedBox(height: DSpace.x4),
        DField(
          label: tr('National ID number'),
          controller: _nationalIdCtrl,
          hint: tr('10 digits'),
          keyboardType: TextInputType.number,
        ),
        DField(
          label: tr('Full name in English'),
          controller: _fullNameCtrl,
          hint: tr('As written on the ID'),
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: DSpace.x4),
        DPrimaryButton(label: tr('Use this ID'), onPressed: _loading ? null : _confirm),
      ],
    );
  }
}
