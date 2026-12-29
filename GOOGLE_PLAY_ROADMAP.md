# خارطة الطريق: تحويل «طور سيناء: فجر الجاهلية» إلى لعبة متجر Google Play

تم نقل المشروع إلى **محرك Godot 4.3 (Vulkan Mobile)** داخل مجلد [`godot-project/`](godot-project/) لأنه:
- مجاني ومفتوح المصدر تماماً (`MIT`) — **بدون عمولات أو تراخيص مدفوعة** عند النشر على Google Play.
- يدعم التصدير المباشر إلى **`.apk`** (للتجربة) و**`.aab`** (Android App Bundle الرسمي لمتجر Google Play).
- يحتوي على **GitHub Actions CI/CD** لبناء الـ APK تلقائياً مع كل تحديث على GitHub!

---

## المرحلة 1 — الأساس التقني الاحترافي (تم تنفيذها ✅)
- `project.godot` مضبوط على **Vulkan Mobile** + ضغط خامات `ETC2/ASTC` + `ACES Filmic` + `Glow/Bloom` + `Fog`.
- **3 شيدرز مخصصة (`shaders/`):**
  - `red_sea_water.gdshader`: أمواج، Normal متحرك، انعكاس Fresnel، عمق فيروزي، وزبد الشاطئ.
  - `desert_terrain.gdshader`: مزج ارتفاع وميل (`wet sand`، كثبان مموجة، واحة خضراء، طريق القوافل، صخر سيناء الطبقي).
  - `palm_sss.gdshader`: سعف نخيل مقصوص (`Alpha-cut`) + حركة رياح + توهج `Subsurface Scattering`.
- **أنظمة نظيفة وقابلة للتوسع (`scripts/`):**
  - `GameManager` Autoload + **حفظ تلقائي (`user://tor_sinai_save.json`)**.
  - `player_controller.gd`: **`CharacterBody3D`** مع `SpringArm3D`، `Coyote Time`، تفادي (`Dodge Roll` + `i-frames`)، `Combo` سيف 3 ضربات، قوس، وركوب الخيل والجمال والقوارب.
  - `npc_ai.gd`: ذكاء اصطناعي للمدنيين وقطاع الطرق والحراس والفرسان.
  - `world_builder.gd`: عالم كامل بفيزياء حقيقية (`trimesh`) و`MultiMeshInstance3D` للتكرار (GPU Instancing).
  - `mobile_hud.gd`: تحكم باللمس المتعدد (عصا حركة + دوران كاميرا + خريطة + متجر + إعدادات).

---

## المرحلة 2 — الجرافيك الـ AAA والأصول ثلاثية الأبعاد (`.glb` PBR)
للوصول لجودة ألعاب Google Play الكبيرة (`150–400 MB` أمر طبيعي تماماً هنا):
1. **الشخصيات والخيول والجمال بمفاصل حقيقية (`Skeletal Rigging`):**
   - حمّل أو صمّم موديلات `.glb` (من **Blender** / **Mixamo** / **Sketchfab CC0**).
   - استبدل الـ `Mesh` الإجرائي في `player_controller.gd` و`world_builder.gd` بعقد `AnimationTree` + `BlendSpace1D` (وقوف → مشي → جري → قتال → ركوب فرس).
2. **خامات PBR حقيقية (`1024×1024` أو `2048×2048`):**
   - أضف `Albedo + Normal + Roughness + AO` من **ambientCG** / **Poly Haven** (مجانية 100% CC0).
3. **البيئة والصوت:**
   - موديلات بيوت طين وحجر واقعية، خيام شعر، قوارب شراعية عربية (`Dhow`)، صخور جبال سيناء، و**أصوات حقيقية (`.ogg`)** للريح، الموج، صهيل الخيل، السيوف، والربابة.

---

## المرحلة 3 — النشر الرسمي على متجر Google Play
1. **حساب المطور:** افتح حساب **Google Play Console** (رسوم مرة واحدة: **$25**).
2. **مفتاح التوقيع الرسمي (`Upload Keystore`):** أنشئ مفتاح Release خاص واحفظه في مكان آمن (**لا ترفعه أبداً على GitHub!**) وأضفه في `GitHub Secrets`.
3. **تصدير `.aab` (App Bundle):**
   - في `export_presets.cfg` غيّر `gradle_build/use_gradle_build=true` و`gradle_build/export_format=1`.
   - فعّل `Play App Signing` وارفع ملف `.aab`.
4. **متطلبات المتجر:**
   - أيقونة `512×512` (`icon.png` جاهزة ✅) + صورة `Feature Graphic (1024×500)` + **4–8 لقطات شاشة** من اللعبة.
   - سياسة خصوصية (`Privacy Policy` رابط بسيط على GitHub Pages).
   - تقييم المحتوى (`Content Rating`) + اختبار داخلي (`Internal Testing` ثم `Closed Testing` مع 12 مختبر لمدة 14 يوم للحسابات الشخصية الجديدة).
5. **الإطلاق:** انشر **الإصدار التجريبي المفتوح** واجمع آراء اللاعبين ثم انطلق للإنتاج الكامل!
