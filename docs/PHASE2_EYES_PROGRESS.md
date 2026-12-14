# Phase 2، الشخص الأول ("يشوف"): اللي اتعمل واللي فاضل

آخر تحديث: 15 ديسمبر 2026 (بالليل).

البرانش المحلي `ai/eyes-phase2`، متفرّع من `main` بعد PR #6. الشغل متعمله commit على البرانش ده، بس **لسه متعملهوش push ومفيش PR**.

الموبايل اللي اتجرب عليه: realme RMX3741 (Dimensity، والـ adb serial بتاعه `KFNFTWBQ9LIZV4EM`). كل الأرقام اللي تحت اتقاست عليه وبـ build من نوع release.

---

## 1. اللي اتعمل

### الملفات

| الملف | الحالة | فيه إيه |
|---|---|---|
| `packages/ai_engine/lib/src/phone_detector.dart` | متعدّل | فك موديل الموبايل efficientdet_lite0: الـ 19206 anchor، وبيرجّع أعلى score لـ "cell phone" ومعاه الـ box. ده نفس اللي Python بيعمله: `category_allowlist=["cell phone"]` و `score_threshold=0.1` و `max_results=1`. الـ input من ‎-1 لـ 1، والصورة كلها بتتمط على المربع من غير letterbox |
| `packages/ai_engine/lib/src/camera_frames.dart` | متعدّل | ضفت `Affine.stretch` |
| `packages/ai_engine/lib/src/guard_worker.dart` | جديد | الموديلات شغالة في isolate. `FrameProcessor` بيشغّل الوش و/أو الموبايل، و`GuardWorker` هو الـ isolate نفسه |
| `packages/ai_engine/lib/src/camera_frame_source.dart` | جديد | `CameraFrameSource implements FrameSource`. فيه **اتنين workers شغالين بالتوازي**: واحد للوش بـ 2 threads، وواحد للموبايل بـ thread واحد. نتيجة الموبايل بتتحط على أول frame وش بعدها. والـ `CameraController` الوحيد في التطبيق موجود هنا |
| `packages/ai_engine/lib/src/eye_refiner.dart` | جديد | موديل العين `iris_landmark.tflite`: بيحط 16 نقطة دقيقة لكل عين مكان نقط الجفن في الـ 468 نقطة. بيشتغل على **عين واحدة كل frame**، والعينين بيتبادلوا |
| `packages/ai_engine/assets/models/iris_landmark.tflite` | جديد | موديل العين (2.6 MB). اتنسخ من باكدج mediapipe في Python |
| `packages/ai_engine/lib/src/face_landmarker.dart` | متعدّل | ضفت `fromBuffers` (عشان الـ isolate) ومعاها `iris` اختياري، و`lastEyesMs` |
| `packages/ai_engine/lib/src/face_debug_screen.dart` | متعدّل | الشاشة بقت بتاخد أرقامها من `CameraFrameSource.frames`. بترسم box الموبايل، وبتعرض `max` لأعلى phone score، وبتكتب في الـ log سطر `PHONE t=… score=…`. شلت منها زرار الـ GPU. وفيها إعدادات بالـ dart-define: `AI_RES` و `SHARP_EYES` و `FACE_THREADS` و `PHONE_THREADS` |
| `packages/ai_engine/lib/ai_engine.dart` | متعدّل | exports جديدة |
| `packages/ai_engine/test/phone_detector_test.dart` | جديد | 4 اختبارات: الـ anchors بالمقارنة مع الـ metadata بتاعة الموديل، والفك، و0.1، والـ stretch |
| `packages/ai_engine/tool/phone_check_test.dart` | جديد | بيقارن موديل الموبايل بـ MediaPipe على صورة. محتاج Python |
| `packages/ai_engine/tool/face_check.py` و `face_check_test.dart` | متعدّلين | ضفت نتيجة ObjectDetector، واختبار موديل العين قدام `refine_landmarks=True` |
| `lib/services/ai_session.dart` | متعدّل | ضفت `AI_SOURCE=camera`، و`AiSession.camera` (الكنترولر المشترك)، و`AiSession.error`، و`AI_RES=high`. ومع الكاميرا الحقيقية بيكتب **سطر `AI t=…` في الـ log كل ثانية**: الحالة والـ EAR والـ pitch وعرض الوش والـ FPS والـ profile |
| `lib/screens/top_trip_camera_preview.dart` | متعدّل | مع `AI_SOURCE=camera` بيعرض كاميرا الـ engine، ومش بيفتح كاميرا لوحده |
| `lib/screens/register_permissions_calibration_flow.dart` | متعدّل | نفس الكلام في شاشة الـ Calibration |

من غير `--dart-define=AI_SOURCE=...` التطبيق شغال زي ما هو بالظبط.

### الاختبارات (كلها PASS)

| المجموعة | العدد | الأمر |
|---|---|---|
| اختبارات `ai_engine` | 474 | `cd packages/ai_engine && flutter test` |
| اختبارات التطبيق | 32 | `flutter test` |
| الوش والعين قدام MediaPipe | 3 | `cd packages/ai_engine && flutter test tool/face_check_test.dart` |
| الموبايل قدام MediaPipe | 3 | `cd packages/ai_engine && flutter test tool/phone_check_test.dart` |

- `flutter analyze` في الـ package: مفيش ولا issue.
- `flutter analyze lib test` في التطبيق: 50، ودي نفس العدد اللي كان قبل كده.

نتايج المقارنة بـ MediaPipe:
- **موديل الموبايل:** الـ score فرقه حوالي 0.002، والـ box فرقه أقل من 2.5 pixel.
- **حدود العين:** موديل العين فرقه 1.96 pixel عن Python `refine_landmarks=True`، وموديل الوش العادي فرقه 3.23 pixel.

### اللي اتأكد على الموبايل

| الشرط (TEAM_SPLIT.md) | النتيجة |
|---|---|
| كشف الموبايل: الـ score يعلى والـ box يترسم، وينزل لما يتشال | ✅ أعلى score كان 0.55، ومرة تانية 0.74. ولما الموبايل اتشال نزل لأقل من 0.1 |
| `CameraFrameSource` وشاشة الـ debug بتقرا منه | ✅ |
| 15 FPS أو أكتر والموديلين شغالين | ✅ من غير موديل العين: 19 لـ 23. ومع موديل العين والدقة العالية: 16 |
| 10 دقايق من غير crash، والموبايل مش بيسخن | ✅ نفس الـ process طول الوقت، وحرارة البطارية من 32.8° لـ 34.8°، والذاكرة حوالي 185 MB ثابتة، ومفيش errors في الـ log. **ده اتعمل قبل موديل العين** |
| كاميرا واحدة بين الرحلة والـ Calibration | ✅ الكاميرا الصغيرة اللي في شاشة الرحلة عرضت كاميرا الـ engine، ومحصلش crash |
| العين المقفولة بتضرب إنذار بعد ثانيتين | ✅ قريب: EAR من 0.07 لـ 0.09. بعيد (الوش حوالي 208 pixel): من 0.13 لـ 0.16، والحد كان 0.234 |

### قرارات اتاخدت بعد القياس

| القرار | السبب |
|---|---|
| مفيش GPU | الـ GPU delegate بيفشل جوه الـ Dart isolate، والـ log بيقول: "GpuDelegate must run on the same thread where it was initialized" |
| الوش والموبايل في isolates منفصلة | في isolate واحد كان 9 FPS، لأن موديل الموبايل بياخد من 150 لـ 300 ms |
| threads 2+1 | جربنا 4+2 وجابت 16 FPS لأن الاتنين بيتزاحموا. و2+1 جابت 21 |
| موديل العين | من غيره العين المقفولة وإنت بعيد كانت 0.19 لـ 0.25، وده فوق الحد، فمكانش فيه إنذار. موديل Python بتاع العين (`face_landmark_with_attention`) محتاج custom ops، و`tflite_flutter` مش بيدعمها |
| عين واحدة كل frame | العينين مع بعض كانوا بياخدوا 24 لـ 46 ms، والـ FPS كان 12 لـ 14. ولما بقت عين واحدة بقوا 13 ms، والـ FPS بقى 16 |

---

## 2. اللي فاضل

### للشخص الأول (الشغل ده)

1. **أنهي دقة كاميرا تبقى الإعداد الأساسي؟** الدقة العادية (480x720) مع موديل العين لسه متقاستش.
   - قيس الـ FPS بالأمر ده:
     `flutter build apk --release -t packages/ai_engine/tool/face_debug_main.dart` ثم سطّب.
   - جرّب العين المقفولة وإنت بعيد في التطبيق، وابنيه **من غير** `AI_RES`.
   - لو البعيد اتكشف: الدقة العادية تبقى الأساسية.
   - لو متكشفش: خلي `ResolutionPreset.high` هي الأساسية في `CameraFrameSource`، والمكان ده بيتحدد في `AiSession._resolution`.
2. **إعادة اختبار الـ 10 دقايق بموديل العين وبالدقة اللي هتختارها.** السكريبت كان بياخد صورة للشاشة كل دقيقة، ويقرا حرارة البطارية بـ `dumpsys battery`، والـ PID، والذاكرة بـ `dumpsys meminfo`.
3. **push و PR** للبرانش `ai/eyes-phase2`. الـ commit اتعمل خلاص.
   - **متضفش** ملفات `linux/` و `macos/` و `windows/` (generated_plugin_registrant). دي فرق line endings بس.
   - في الـ PR، اكتب قسم لتيم الفلاتر عن التعديل في `top_trip_camera_preview.dart` و `register_permissions_calibration_flow.dart` و `ai_session.dart`.
4. **قول لأحمد** إن الشغل ده اتعمل، عشان محدش يعمله مرتين. البرانش بتاعه `ai/phase1update` مبقاش موجود على GitHub.

### للشخص التاني (من Phase 2، لسه على الموبايل)

5. سيناريو فيه عين مقفولة مرتين وموبايل مرة، والملخص لازم يعرض 3 events بالأنواع والأوقات الصح.
6. اقفل التطبيق في نص الرحلة وافتحه، ولازم الرحلة تكون في الـ history ومعاها الـ events.
7. اقفل التطبيق بعد الـ Calibration وافتحه، ولازم ميطلبش Calibration تاني.
8. فيديو قصير لكل سيناريو. ممكن تسجّله بـ `adb shell screenrecord`.

### اتلاحظ، ومكانه ضبط Phase 3

- **الـ phone score مش ثابت:** أطول فترة فوق 0.30 كانت حوالي 2.7 ثانية، وشاشة الموبايل محتاجة 3 ثواني. ولحد دلوقتي مطلعش ولا event موبايل في أي رحلة. محتاج ضبط الـ threshold.
- **الموبايل في الإيد بيعمل "ميل الرأس" كاذب:** الـ Calibration بتحفظ الزاوية بتاعة لحظتها بس، فلما الموبايل نفسه بيتحرك، الـ pitch بيتغير 20 لـ 30 درجة. على حامل ثابت المشكلة دي مش المفروض تحصل. لازم تتجرب على حامل.
- **PERCLOS:** بعد قفلتين طوال للعين في أقل من دقيقة، الحالة بتفضل "تحذير" حوالي 30 ثانية. ده نفس منطق Python، فمش غلط. بس خلي بالك منه وإنت بتجرب.
- **الـ EAR بموديل العين أعلى:** العين المفتوحة بقت حوالي 0.30 بدل 0.25. أي profile اتحفظ قبل موديل العين **لازم يتعمله Calibration من جديد**.
- **قبل Phase 3:** امسح سطر `AI t=…` من `AiSession._log` بعد الضبط، أو خليه ورا flag.

---

## 3. أوامر سريعة

```bash
# التطبيق بالكاميرا الحقيقية، من غير login (السيرفر واقع)
flutter build apk --release -t tool/ai_screens_main.dart --dart-define=AI_SOURCE=camera
#   أضف --dart-define=AI_RES=high للدقة العالية

# شاشة الـ debug
flutter build apk --release -t packages/ai_engine/tool/face_debug_main.dart

ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
"$ADB" install -r build/app/outputs/flutter-apk/app-release.apk
"$ADB" logcat -c                                     # قبل التجربة
"$ADB" logcat -d | grep "AI t="                      # أرقام الـ engine كل ثانية
"$ADB" logcat -d | grep "PHONE t="                   # قراءات الموبايل (شاشة الـ debug)
```

**لو الموبايل فصل:** انزل قايمة الإشعارات، واختار USB ثم **File transfer**. وبعدها شغّل `adb kill-server` ثم `adb start-server`.
