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
- [ ] المرحلة 2: إعادة كتابة boq.js + توحيد حقول التحليل + اختبارات للمعادلات
- [ ] المرحلة 3: منطق العروض والعقود
- [ ] المرحلة 4: الأمان العام
- [ ] المرحلة 5: إعادة التصميم
