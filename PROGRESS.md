# Damanah: سجل التحليل والتقدم

آخر تحديث: 2026-12-09

## البنية
- `server/`: Node.js + Express 5 + MongoDB (Mongoose) + Cloudinary + OpenAI (gpt-4o-mini Vision)
- `client/damanah_app/`: Flutter (يتصل بـ `https://damanah.onrender.com`)
- `admin/`: React لوحة تحكم

## 🔴 حرجة (تكسر وظائف أو ثغرات أمنية)
1. ✅ `server/controllers/projectController.js:2`: استيراد `Contractor` داخل تعليق، فبتنهار getAvailableContractors وshareProject وassignContractor بـ ReferenceError.
2. ✅ `server/routes/materialRoutes.js`: كل عمليات المواد (إضافة/تعديل/حذف الأسعار) بدون أي حماية، وأي حدا بيقدر يغيّر الأسعار.
3. ~~تسجيل الأدمن مفتوح~~ تصحيح: محمي بـ `ADMIN_REGISTER_SECRET`، بس القيمة ضعيفة (7 أرقام) ولازم تتغير.
4. ✅ `contractController.createContract`: أي مستخدم مسجل بيقدر ينشئ عقد لأي مشروع بأي سعر وأي أطراف.
5. ✅ `createOffer`: إذا قدّم المقاول عرض ثاني، بينشأ عقد تلقائياً وبيتعيّن هو للمشروع بدون موافقة العميل.
6. ✅ `getProjectById`: ما في تحقق من الملكية، فأي مستخدم بيشوف أي مشروع مع هاتف المالك.
7. ✅ `contractController` (getMyContracts/getContractById): `populate("client")` بدون select، فبيرجع hash الباسورد والهوية.
8. ⏳ ملفات PDF العقود (فيها الرقم الوطني) مرفوعة `public` على Cloudinary. مؤجل للمرحلة 4 لأنه بيحتاج تعديل بـ Flutter.

## 🟠 حساب الكميات (boq.js + plan_vision.js)
### أخطاء ربط البيانات (القيم ما بتوصل أصلاً)
- AI بيرجع `ceilingHeightDefault`، والموديل بخزن `ceilingHeight`، و boq بيقرأ `ceilingHeightDefault || project.ceilingHeight`. النتيجة: الارتفاع دائماً 3.0 وبيتجاهل إدخال المستخدم.
- AI بيرجع `windows.estimatedTotalArea`، و boq بيقرأ `windows.totalArea`، فمساحة الشبابيك من الـ AI ما بتنستخدم أبداً.
- `voidPerimeter` ما بينبعت من Flutter.
- `rooms`/`bathrooms`: boq بيقرأ `project.rooms` (مش موجود بالموديل)، فدائماً 3 غرف وحمام واحد.
- `buildingType` enum بالموديل `["House","villa","commercial"]` بينما boq بيقارن lowercase. الحالي شغّال بالصدفة، لازم توحيد.
- Flutter `estimateProject` بيبعت `selections` بس، فتعديلات المستخدم على المحيط/الارتفاع ما بتوصل للحساب.

### أخطاء هندسية بالمعادلات
- **الإسمنت** `netFloorArea × 0.40 طن/م²`: مبالغ فيه جداً (≈ 8 أضعاف). المعدل الواقعي للعظم تقريباً 0.04–0.06 طن/م² (أو حساب من حجم الخرسانة × 0.35 طن/م³).
- **الحديد** 65 كغ/م²: مقبول للهيكل، لكن بدون فصل بين الأسقف والأعمدة والقواعد.
- **مساحة الجدران**: `المحيط × الارتفاع × wall_factor` بدون خصم الشبابيك والأبواب، فالطوب والدهان والحجر بيطلعوا زيادة.
- **الطوب** 12.5 طوبة/م²: صحيح لطوب 40×20، لكن مطبّق على الجدران الداخلية والخارجية سوا ومع الحجر.
- **الحجر** = 80% من *كل* الجدران (الداخلية ضمنها)، والصحيح الواجهات الخارجية فقط (المحيط الخارجي × الارتفاع − الفتحات).
- **الدهان**: يجب أن يكون وجهين للجدران الداخلية، ومعدل التغطية 25م²/جالون بدون عدد الطبقات.
- **البلاط** ×1.10 ثم ×waste: هدر مضاعف (≈ 15.5%).
- **الأبواب**: ما بتنضرب بعدد الطوابق.
- **الانترلوك** = 35% من مساحة البناء، وهاد مش منطقي. الصحيح من مساحة الأرض الخارجية (مدخل مستخدم).
- **البلاطة** ما بتنحسب الخرسانة الجاهزة (م³) أصلاً.
- أي مادة اسمها ما بيطابق الكلمات المفتاحية بتاخد كمية = 1.
- مطابقة المواد بالاسم (`includes`) هشة، والأفضل حقل `category` بالموديل.

### AI
- gpt-4o-mini ضعيف بقراءة الأبعاد. الأفضل: موديل أقوى + التحقق من النتيجة (مثلاً مجموع مساحات الغرف ≈ المساحة الكلية) + إلزام المستخدم يراجع القيم.
- PDF غير مدعوم (لازم تحويل لصورة).

## 🟡 منطق العروض
- رفض عرض واحد بيلغي المشروع كامل (`rejectOfferAndCancel`).
- `updateProjectStatus`: المقاول بيقدر يحط أي حالة، بدون state machine.
- publish و share: المشاريع "المشاركة" مع مقاول معيّن بتظهر لكل المقاولين إذا كانت open.

## 🟡 أمان عام
- لا rate limit على login، ولا helmet/security headers.
- OTP بـ `Math.random` (استبدال بـ `crypto.randomInt`).
- JWT صالح 30 يوم بدون refresh/revoke.
- لا validation schema (Zod/Joi) على المدخلات.
- Flutter بيخزن التوكن في SharedPreferences (نص عادي)، و `flutter_secure_storage` موجود بالمكتبات بس مش مستخدم.
- رفع الملفات بدون حد للحجم.

## ملاحظات التشغيل المحلي
- قاعدة `Damanah` كانت فاضية. `node scripts/seed.js` (من مجلد server) بيضيف 11 مادة (أسعار تقريبية) و4 حسابات تجريبية (عميل، مقاولين، أدمن)، وكلمات سرها بـ `server/seed-credentials.local.json` (مش مرفوع على git).
- `PUPPETEER_CACHE_DIR` معطّل بالـ `.env` المحلي (خاص بـ Render). محلياً بنستخدم Chrome المنصّب عبر `PUPPETEER_EXECUTABLE_PATH` بالـ `.env`.
- `createContract` صار ياخد السعر والأطراف من المشروع (السعر المتفق عليه)، وبيتجاهل السعر اللي بيدخله المقاول بنافذة العقد.

## Flutter
- تشغيل محلي: `flutter run -d web-server --web-port 3000 --dart-define=API_BASE_URL=http://localhost:5000` (المنفذ 3000 لأنه المسموح بـ CORS).
- ✅ صفحة My Contractors كانت تطلب `/api/projects/clients/my-contractors` (مش موجود)، وصارت `/api/projects/my-contractors`.
- الجلسة ما بتضل بعد ما تعمل refresh للصفحة، والتطبيق بيرجع لشاشة اختيار الدور.
- مثال على خطأ الكميات: بيت 200م² × طابقين طلع فيه إسمنت 168 طن.
- `flutter analyze`: خطأ واحد (`test/widget_test.dart`) + 266 تحذير/info.
- لازم تفعيل **Developer Mode** في Windows لبناء الـ plugins.
- رابط السيرفر ثابت على Render، ويلزم إعداد للتشغيل المحلي.

## خطة العمل
- [~] المرحلة 1: السيرفر شغّال محلياً ✅، الأخطاء 1،2،4–7 ✅، seed ✅، اختبار API كامل 21/21 ✅ (branch `fix/phase1-critical`، بدون commit). إذا فشل PDF العقد، صار العقد ينحذف. باقي: تشغيل Flutter web على السيرفر المحلي
- [~] المرحلة 2: ✅ محرك جديد `server/utils/boq.js` + موحّد `utils/planAnalysis.js` + 10 اختبارات (`npm test`) + prompt جديد للـ AI (افتراضي gpt-4o عبر `OPENAI_VISION_MODEL`). بدون commit. باقي: عرض طريقة الحساب والفرضيات بالتطبيق، وحقل مساحة الأرض
- [x] المرحلة 3: منطق العروض والعقود
- [x] المرحلة 4: الأمان العام
- [ ] المرحلة 5: إعادة التصميم

## محرك الكميات (المرحلة 2)
- النظام الإنشائي المفترض: هيكل خرساني، قواعد منفصلة مع جسور ربط، عقدة هوردي 25+7، جدار خارجي حجر + باطون 15 سم + طوب 10، قواطع طوب 10.
- كل الفرضيات بـ `DEFAULTS` ب `boq.js`، وأي قيمة مفترضة بتطلع بـ `metadata.assumptions`.
- كل بند معه `basis` بيشرح طريقة حسابه.
- الإسمنت: إذا اختار المستخدم باطون جاهز، إسمنت الخرسانة ما بينحسب.
- الكمية بتتحول لوحدة سعر المادة (طن↔كيس 50 كغ، طن↔كغ، جالون↔لتر).
- مواد بدون معادلة ما بتاخد كمية = 1، بتنستثنى مع تحذير.
- مرجع: بيت 200م² × طابقين → باطون 0.53 م³/م²، حديد 35 كغ/م²، تكلفة مواد ≈ 112 دينار/م² (بدون أجور).
- الدقة المتوقعة ±10–15% (مرحلة مخطط معماري)، والكميات النهائية بدها مخططات إنشائية.

## دورة حياة المشروع (المرحلة 3) — server/controllers/projectFlowController.js
- draft → publish → open (عام: أي مقاول موثّق يقدّم عرض)
- draft → طلب مقاول محدد (assign) → open (فقط هذا المقاول يقدّم عرض)
- open → قبول عرض → in_progress (باقي العروض المعلّقة تُرفض ويُبلَّغ أصحابها)
- open → رفض عرض → يبقى open (طلب مباشر: يرجع draft ويُلغى تعيين المقاول) — **ما عاد يلغي المشروع**
- العميل يلغي (draft/open/in_progress) → cancelled + رفض العروض المعلّقة + إلغاء العقد
- المقاول المعيّن: in_progress → completed (يتطلب عقد، والعقد يصير completed) أو cancelled
- completed و cancelled نهائيات
- العرض: سعر 0 < x ≤ 100M، رسالة ≤ 1000 حرف، المقاول لازم verified، تعديل العرض فقط وهو pending
- الاختبار: `node tests/flow.e2e.js` (يحتاج السيرفر شغّال محلياً + `npm run seed`) — 38/38 ناجح

## الأمان (المرحلة 4)
- helmet: CSP و HSTS و X-Frame-Options و nosniff، وإخفاء X-Powered-By. حد حجم JSON = 1MB، والأخطاء ترجع JSON بدون stack.
- Rate limits: كل الـ API (600 طلب/15 دقيقة لكل IP)، الدخول (10 محاولات فاشلة/15 دقيقة لكل IP+إيميل)، التسجيل، إيميلات التحقق، تحليل المخططات بالـ AI (20/ساعة لكل مستخدم).
- الرفع: حدود حجم (صور 5MB، مستندات 10MB، مخططات 15MB) وفحص الامتداد قبل Cloudinary.
- الهويات ورخص المقاولين وعقود PDF: صارت خاصة على Cloudinary (type: authenticated)، وبتنعطى روابط تنتهي بعد 30 دقيقة (utils/privateAsset.js). الملفات القديمة بتضل عامة.
- OTP صار من crypto.randomInt، وإعادة كلمة السر بتطلب الإيميل. بعد 5 محاولات غلط الكود بيبطل.
- JWT: مدته 7 أيام (JWT_EXPIRES_IN)، HS256 بس، وبيبطل إذا تغيّرت كلمة السر.
- تسجيل الأدمن: مقفل إلا إذا ADMIN_REGISTER_SECRET طوله ≥ 24 حرف، والفحص قبل رفع الصورة.
- التحقق من المدخلات بـ zod: الدخول، إعادة كلمة السر، العروض، العقود، الحالة، assign/share (middleware/validate.js).
- التطبيق: التوكن صار في flutter_secure_storage، والجلسات القديمة بتنتقل تلقائياً.
- اختبار: `node tests/security.e2e.js` (محلي فقط) — 18/18.
- **مطلوب على Render:** ADMIN_REGISTER_SECRET عشوائي طويل، وتغيير الأسرار اللي ظهرت (OpenAI، Mongo، Cloudinary، JWT_SECRET، الإيميل).

## إعادة التصميم (المرحلة 5) — client/damanah_app
- نظام تصميم موحد: `lib/theme/tokens.dart` (ألوان، مسافات 4px، زوايا، حركة) و `lib/theme/app_theme.dart` (ثيم داكن كامل).
- خطوط IBM Plex Sans Arabic + IBM Plex Mono للأرقام (`assets/fonts`, رخصة OFL).
- مكونات مشتركة: `widgets/ui.dart`, `auth_layout.dart`, `project_card.dart`, `estimate_view.dart`, `plan_sketch.dart`.
- الحركة: FadeTransition/Transform فقط، بدون ظلال أو blur، CustomPaint داخل RepaintBoundary (بدون drop frames).
- صفحة المشروع تعرض "How this was calculated": أساس الحساب والافتراضات والتحذيرات من `estimation.metadata`.
- حقل مساحة الأرض (plotArea) في إنشاء المشروع ويُرسل للسيرفر.
- صفحات موحدة للدورين: الإشعارات والعقود.
- الجلسة تبقى بعد تحديث الصفحة (splash).
- ملفات غير مستخدمة: `contractor_projects_page.dart`, `materials_screen.dart`.
