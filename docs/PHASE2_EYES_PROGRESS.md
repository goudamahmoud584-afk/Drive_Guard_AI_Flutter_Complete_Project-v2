# Phase 2، الشخص الأول ("يشوف"): اللي اتعمل واللي فاضل

آخر تحديث: 15 ديسمبر 2026، الساعة 21:00.

البرانش المحلي `ai/eyes-phase2`، متفرّع من `main` بعد PR #6. فيه 2 commits، بس **لسه متعملهوش push ومفيش PR**.

الموبايل اللي اتجرب عليه: realme RMX3741 (Dimensity، والـ adb serial بتاعه `KFNFTWBQ9LIZV4EM`). كل الأرقام اللي تحت اتقاست عليه وبـ build من نوع release.

---

## 1. اللي اتعمل

### الملفات

| الملف | الحالة | فيه إيه |
|---|---|---|
| `packages/ai_engine/lib/src/phone_detector.dart` | متعدّل | فك موديل الموبايل efficientdet_lite0: الـ 19206 anchor، وبيرجّع أعلى score لـ "cell phone" ومعاه الـ box. ده نفس اللي Python بيعمله: `category_allowlist=["cell phone"]` و `score_threshold=0.1` و `max_results=1`. الـ input من ‎-1 لـ 1، والصورة كلها بتتمط على المربع من غير letterbox |
| `packages/ai_engine/lib/src/camera_frames.dart` | متعدّل | ضفت `Affine.stretch` |
| `packages/ai_engine/lib/src/guard_worker.dart` | جديد | الموديلات شغالة في isolate. `FrameProcessor` بيشغّل الوش و/أو الموبايل، و`GuardWorker` هو الـ isolate نفسه |
| `packages/ai_engine/lib/src/camera_frame_source.dart` | جديد | `CameraFrameSource implements FrameSource`. فيه **اتنين workers شغالين بالتوازي**: واحد للوش بـ 2 threads، وواحد للموبايل بـ thread واحد. نتيجة الموبايل بتتحط على أول frame وش بعدها. والـ `CameraController` الوحيد في التطبيق موجود هنا. **الدقة الأساسية `ResolutionPreset.high` (720x1280)** |
| `packages/ai_engine/lib/src/eye_refiner.dart` | جديد | موديل العين `iris_landmark.tflite`: بيحط 16 نقطة دقيقة لكل عين مكان نقط الجفن في الـ 468 نقطة. بيشتغل على **عين واحدة كل frame**، والعينين بيتبادلوا |
| `packages/ai_engine/assets/models/iris_landmark.tflite` | جديد | موديل العين (2.6 MB). اتنسخ من باكدج mediapipe في Python |
| `packages/ai_engine/lib/src/face_landmarker.dart` | متعدّل | ضفت `fromBuffers` (عشان الـ isolate) ومعاها `iris` اختياري، و`lastEyesMs` |
| `packages/ai_engine/lib/src/face_debug_screen.dart` | متعدّل | الشاشة بقت بتاخد أرقامها من `CameraFrameSource.frames`. بترسم box الموبايل، وبتعرض `max` لأعلى phone score، وبتكتب في الـ log سطر `PHONE t=… score=…`. شلت منها زرار الـ GPU. وفيها إعدادات بالـ dart-define: `AI_RES` و `SHARP_EYES` و `FACE_THREADS` و `PHONE_THREADS` |
| `packages/ai_engine/lib/ai_engine.dart` | متعدّل | exports جديدة |
| `packages/ai_engine/test/phone_detector_test.dart` | جديد | 4 اختبارات: الـ anchors بالمقارنة مع الـ metadata بتاعة الموديل، والفك، و0.1، والـ stretch |
| `packages/ai_engine/tool/phone_check_test.dart` | جديد | بيقارن موديل الموبايل بـ MediaPipe على صورة. محتاج Python |
| `packages/ai_engine/tool/face_check.py` و `face_check_test.dart` | متعدّلين | ضفت نتيجة ObjectDetector، واختبار موديل العين قدام `refine_landmarks=True` |
| `lib/services/ai_session.dart` | متعدّل | الكاميرا الحقيقية بقت الأساسية (`AI_SOURCE=fake` / `off` للباقي)، و`AiSession.camera` (الكنترولر المشترك)، و`AiSession.error`، و`GuardConfig.camera`. الدقة عالية، و`AI_RES=medium` بيرجّعها للعادية. ومع `AI_LOG=true` بيكتب **سطر `AI t=…` في الـ log كل ثانية**: الحالة والـ EAR والـ pitch وعرض الوش والـ FPS والـ profile، وفي آخره وقت كل موديل (`ms total= prep= lm= eyes= det= phone=`) وفريمات الكاميرا (`cam=`) |
| `lib/screens/top_trip_camera_preview.dart` | متعدّل | مع الكاميرا الحقيقية بيعرض كاميرا الـ engine، ومش بيفتح كاميرا لوحده |
| `lib/screens/trip_and_monitoring_flow.dart` | متعدّل | مع الكاميرا الحقيقية بس: (1) أيقونة شاشة "آمن" بتظهر مرة وتثبت، من غير الدواير اللي بتنبض ومن غير الـ breathe. (2) مربع الكاميرا (`_AlertCameraTile`) بقى ظاهر في شاشة التحذير وشاشتين النعاس والتليفون |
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
| 15 FPS أو أكتر والموديلين شغالين | ✅ شاشة الـ debug بموديل العين: 16 بالدقة العالية، و16–17 بالعادية. **التطبيق الكامل** بالدقة العالية: من 15 لـ 16.7 |
| 10 دقايق من غير crash، والموبايل مش بيسخن | ✅ **اتعاد بموديل العين والدقة العالية في التطبيق الكامل:** نفس الـ process طول الوقت، والبطارية من 22.7° لـ 27.4°، والذاكرة 345–363 MB ثابتة، ومفيش errors. (المرة الأولى، قبل موديل العين وبالدقة العادية في شاشة الـ debug: 19–23 FPS و185 MB) |
| كاميرا واحدة بين الرحلة والـ Calibration | ✅ الكاميرا الصغيرة اللي في شاشة الرحلة عرضت كاميرا الـ engine، ومحصلش crash. وبقت ظاهرة في شاشات التنبيه كمان |
| العين المقفولة بتضرب إنذار بعد ثانيتين | ✅ بالدقة العالية: قريب 0.07–0.09، وبعيد (الوش حوالي 208 pixel من 720) 0.13–0.16، والحد 0.234. بالدقة العادية: لو الوش 124 pixel من 480 بيتكشف (0.16–0.19)، ولو 114–118 الـ EAR بيبقى على الحد (0.23–0.28) وفيه قفلات اتفوّتت |

### قرارات اتاخدت بعد القياس

| القرار | السبب |
|---|---|
| مفيش GPU | الـ GPU delegate بيفشل جوه الـ Dart isolate، والـ log بيقول: "GpuDelegate must run on the same thread where it was initialized" |
| الوش والموبايل في isolates منفصلة | في isolate واحد كان 9 FPS، لأن موديل الموبايل بياخد من 150 لـ 300 ms |
| threads 2+1 | جربنا 4+2 وجابت 16 FPS لأن الاتنين بيتزاحموا. و2+1 جابت 21 |
| موديل العين | من غيره العين المقفولة وإنت بعيد كانت 0.19 لـ 0.25، وده فوق الحد، فمكانش فيه إنذار. موديل Python بتاع العين (`face_landmark_with_attention`) محتاج custom ops، و`tflite_flutter` مش بيدعمها |
| عين واحدة كل frame | العينين مع بعض كانوا بياخدوا 24 لـ 46 ms، والـ FPS كان 12 لـ 14. ولما بقت عين واحدة بقوا 13 ms، والـ FPS بقى 16 |
| الدقة العالية هي الأساسية | الـ FPS تقريباً واحد في الدقتين (16 قصاد 16–17)، والعين البعيدة أوضح في العالية. في العادية، العين المقفولة بعيد بتبقى على الحد |
| وقف الأنيميشن المتكرر في شاشة "آمن" | التطبيق كان 11 FPS والـ debug كانت 16. الدواير اللي بتنبض كانت بترسم الشاشة طول الرحلة، وبتاخد الـ CPU من الموديلات (66 ms لكل frame بدل 40). جربنا "إزالة الرسوم المتحركة" على الموبايل، فالـ FPS طلع 15. الـ GuardBrain مش السبب: 0.44 ms لكل frame على الكمبيوتر |
| الكاميرا في التنبيهات مع الكاميرا الحقيقية بس | من غير الـ engine كل مربع بيفتح الكاميرا لوحده، ولما شاشتين يبدّلوا مع بعض الكاميرا هتتفتح مرتين |

---

## 2. اللي فاضل

### للشخص الأول (الشغل ده)

1. ~~أنهي دقة كاميرا~~ ✅ العالية (شوف القرارات).
2. ~~إعادة اختبار الـ 10 دقايق~~ ✅ اتعمل في التطبيق الكامل (شوف الجدول).
3. **push و PR** للبرانش `ai/eyes-phase2`. الـ commits اتعملت خلاص.
   - **متضفش** ملفات `linux/` و `macos/` و `windows/` (generated_plugin_registrant). دي فرق line endings بس.
   - في الـ PR، اكتب قسم لتيم الفلاتر عن التعديل في `top_trip_camera_preview.dart` و `register_permissions_calibration_flow.dart` و `ai_session.dart` و `trip_and_monitoring_flow.dart`. **قول السبب والأرقام بتاعة وقف الأنيميشن** (11 → 15 FPS)، عشان محدش يرجّعه.
4. ~~قول لأحمد~~ مش محتاج: الشغل ده هيكمّل فيه صاحب البرانش ده.

### للشخص التاني (من Phase 2، لسه على الموبايل)

اتعملوا كلهم على الموبايل يوم 15 ديسمبر بـ `AI_SOURCE=fake`:

5. ✅ الملخص: رحلة 33 ثانية جابت "عين 2.5 ث، تليفون 4.1 ث، عين 3.0 ث"، وبعدهم "عين 2.5 ث" لأن السيناريو (29.5 ث) بدأ يعيد نفسه. الأنواع والترتيب والمدد والـ severity صح.
6. ✅ التطبيق اتقفل بعد 20 ثانية من غير "Hold to stop"، والرحلة لقيناها في الـ History ومعاها 2 alerts (عين وتليفون). الرحلة دي ملهاش مدة لأنها فضلت ACTIVE، وده محتاج قرار في Phase 3: نقفلها لوحدها لما التطبيق يتفتح؟
7. ✅ بعد الـ Calibration والتطبيق اتقفل واتفتح، مطلبش Calibration تاني. ونفس الكلام في نسخة الكاميرا.
8. الفيديوهات: `adb shell screenrecord` ممنوع على الموبايل ده ("Permission denied")، فبتتسجّل بمسجّل الشاشة اللي في الموبايل.

خلي بالك: الـ Calibration الوهمية اتحفظت تحت "guest"، فلازم تعمل Calibration جديدة قبل أي تجربة بالكاميرا.

### اتلاحظ، ومكانه ضبط Phase 3

- ✅ **كشف التليفون (اتعمل في Phase 3، يوم 15 ديسمبر):**
  - **السبب:** الصورة طولية (720x1280) وكانت بتتمط في مربع 320، فالتليفون بيبان صغير ومضغوط.
  - **الحل الأول:** الموديل بقى بيشتغل بالتبادل على `letterbox` و`square`، وبناخد أعلى رقم من آخر قراءة لكل واحد (`CameraFrameSource.phoneViews`). التليفون في الإيد طلع 0.37–0.62 بدل 0.15–0.27.
  - **الحل التاني:** مع الكاميرا الحقيقية بس (`GuardConfig.camera`)، العدّ بيبدأ عند 0.30 وبيكمّل طول ما الـ score فوق 0.15، ومتوسط ثانية، وبيستحمل نزلات لحد ثانيتين. ده منع إن التنبيه يرجع safe والتليفون لسه في الإيد.
  - **النتيجة في التطبيق الكامل:** إنذار للتليفون قدام الوش، وعلى الودن، وعند الصدر، ومفيش إنذار لإيد فاضية.
  - **فاضل:** الودن بيوصل 0.30 متأخر، والإنذار جه بعد حوالي 11 ثانية. ممكن ننزّل حد البداية لـ 0.20، بس الأول تجربة في عربية حقيقية. والإنذار بيفضل ثانيتين بعد ما التليفون يتشال.
- **الكاميرا بتبعت 20 frame بس في أوضة ضلمة** (الـ debug كانت 27–30). ده سقف للـ FPS حوالي 16–17. لازم يتجرب في العربية بالنهار.
- **شاشات التنبيه خلفيتها بتنبض** (`_FullScreenAlert`)، والـ FPS بينزل لحوالي 14 وقتها. سبناها لأن النبض هو الإنذار نفسه.
- **التسطيب بالـ adb بيعلّق** عند "Performing Streamed Install" لحد ما حد يدوس Install على شاشة الموبايل.
- **الـ log بتاع الموبايل بيتملي** من الـ camera driver (حوالي 20 سطر في الثانية). سجّل `AI t=` على الكمبيوتر وإنت شغال: `adb logcat -v time | grep "AI t="`، وكبّر الـ buffer بـ `adb logcat -G 16M`.
- **الموبايل في الإيد بيعمل "ميل الرأس" كاذب:** الـ Calibration بتحفظ الزاوية بتاعة لحظتها بس، فلما الموبايل نفسه بيتحرك، الـ pitch بيتغير 20 لـ 30 درجة. على حامل ثابت المشكلة دي مش المفروض تحصل. لازم تتجرب على حامل.
- **PERCLOS:** بعد قفلتين طوال للعين في أقل من دقيقة، الحالة بتفضل "تحذير" حوالي 30 ثانية. ده نفس منطق Python، فمش غلط. بس خلي بالك منه وإنت بتجرب.
- **الـ EAR بموديل العين أعلى:** العين المفتوحة بقت حوالي 0.30 بدل 0.25. أي profile اتحفظ قبل موديل العين **لازم يتعمله Calibration من جديد**.
- ✅ ~~سطر `AI t=…`~~ بقى ورا `--dart-define=AI_LOG=true`، وفيه كمان الـ latency.

---

## Phase 3: اللي اتعمل لحد دلوقتي (15 ديسمبر)

| مهمة `TEAM_SPLIT.md` | الحالة |
|---|---|
| الكاميرا الحقيقية هي الأساسية، والـ fake للاختبارات بس | ✅ من غير `AI_SOURCE` التطبيق بيشتغل بالكاميرا. `AI_SOURCE=fake` للأرقام الوهمية، و`AI_SOURCE=off` يقفل الـ engine. و`flutter test` بيشغّل الـ engine مقفول لوحده (مفيش كاميرا هناك) |
| شيل الـ EAR المؤقت من شاشة الـ debug | ✅ الشاشة بقت بتشغّل `GuardBrain` الحقيقي، وبتعرض EAR والحد والحالة ونسبة الـ Calibration والـ latency. والـ EAR بيتحسب في `measurements.dart` بس |
| ضبط الـ phone threshold | ✅ شوف "كشف التليفون" فوق |
| رحلة كاملة: Calibration، ورحلة، وملخص | ✅ العين المقفولة: drowsy بصوت بعد 2.8 ث. التليفون: شاشة التليفون بصوت بعد 3 ث. الملخص فيه 2 events صح |
| latency الإنذار أقل من 2000 ms | ✅ **38 ms** للعين، و**258 ms** للتليفون |
| ضبط حجم الوش والـ pitch والـ MAR | ⬜ أهمها "ميل الرأس" الغلط والموبايل في الإيد. لازم تجربة على حامل أو في عربية |
| الـ PR يتدمج في `main` | ⬜ الـ PR محتاج يتفتح من الموقع (`gh` مش متسطب) |
| الـ APK على موبايل تاني | ⬜ |

**قرارات Phase 3 (مع الكاميرا الحقيقية بس، `GuardConfig.camera`):**
- **التليفون في الإيد + الرأس لتحت أو لجنب = بيبص في التليفون:** شاشة التليفون وصوته، ومفيش إنذار رأس، ومفيش HEAD_NOD في الوقت ده. اتجرب: 11 ثانية رأس لتحت والتليفون في الإيد، والشاشة فضلت "تليفون" طول الوقت. والرأس لتحت من غير تليفون لسه بيضرب critical.
- **العين المقفولة لسه ليها الأولوية على التليفون** (قرار صاحب البرانش: السواق ممكن ينام وهو ماسك التليفون). العيب: لما السواق بيبص لتحت في التليفون، العين بتبان مقفولة (EAR 0.16–0.27 والحد 0.276)، فالشاشة بتنط بين "تليفون" و"عين مقفولة"، والـ PERCLOS بيعلى. اقتراح اترفض لحد دلوقتي: حد أشد للعين (75%) والتليفون في الإيد.

---

## 3. أوامر سريعة

```bash
# التطبيق بالكاميرا الحقيقية (الأساسي)، من غير login (السيرفر واقع)
flutter build apk --release -t tool/ai_screens_main.dart --dart-define=AI_LOG=true
#   AI_LOG=true عشان سطر "AI t=" في الـ log. الدقة عالية؛ أضف --dart-define=AI_RES=medium للعادية
#   --dart-define=AI_SOURCE=fake للأرقام الوهمية، و AI_SOURCE=off من غير engine

# شاشة الـ debug (أضف --dart-define=PHONE_VIEW=cycle لمقارنة طرق إدخال الصورة لموديل التليفون)
flutter build apk --release -t packages/ai_engine/tool/face_debug_main.dart

ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
"$ADB" install -r build/app/outputs/flutter-apk/app-release.apk
"$ADB" logcat -c                                     # قبل التجربة
"$ADB" logcat -d | grep "AI t="                      # أرقام الـ engine كل ثانية
"$ADB" logcat -d | grep "PHONE t="                   # قراءات الموبايل (شاشة الـ debug)
```

**لو الموبايل فصل:** انزل قايمة الإشعارات، واختار USB ثم **File transfer**. وبعدها شغّل `adb kill-server` ثم `adb start-server`.
