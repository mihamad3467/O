import Foundation

/// Single source of truth for what actually runs natively on iOS vs. what requires
/// an API integration or is restricted by iOS sandbox / code-signing / JIT policies.
public enum CompatibilityMatrix {
    public static func defaultPackages() -> [PackageEntry] {
        [
            // Local Native (truly implemented inside TERMIUX MAJOR)
            PackageEntry(
                id: "termiux-coreutils",
                name: "termiux-coreutils",
                description: "أوامر الطرفية المحلية الأساسية (ls, cd, cp, mv, rm, grep, find, tree, wc, sort, uniq, cat, head, tail).",
                version: "1.0.0",
                category: "النظام",
                sizeLabel: "Built-in",
                source: "TERMIUX MAJOR Native",
                tier: .localNative,
                reason: "منفذة مباشرة بـ Swift داخل Sandbox عبر FileManager.",
                isInstalled: true,
                installLog: "Bundled natively in TERMIUX MAJOR binary."
            ),
            PackageEntry(
                id: "curl",
                name: "curl",
                description: "أداة طلبات HTTP/HTTPS المحلية عبر URLSession (GET / HEAD).",
                version: "Native URLSession",
                category: "الشبكة",
                sizeLabel: "Built-in",
                source: "Apple URLSession",
                tier: .localNative,
                reason: "تنفذ طلبات شبكة حقيقية باستخدام URLSession داخل iOS.",
                isInstalled: true,
                installLog: "Enabled via URLSession adapter."
            ),
            PackageEntry(
                id: "http-server",
                name: "local-http-server",
                description: "خادم HTTP محلي لتشغيل مشاريع HTML/CSS/JS داخل الواجهة الأمامية.",
                version: "Network.framework",
                category: "الشبكة",
                sizeLabel: "Built-in",
                source: "Apple Network.framework",
                tier: .localNative,
                reason: "يعمل فعليًا عبر NWListener أثناء فتح التطبيق في الواجهة الأمامية.",
                isInstalled: true,
                installLog: "Ready on ports 3000-9999."
            ),
            PackageEntry(
                id: "javascript-jscore",
                name: "JavaScript (JSCore)",
                description: "محرك JavaScriptCore المدمج في iOS لتشغيل سكربتات JS المحلية (بدون Node APIs).",
                version: "iOS JavaScriptCore",
                category: "لغات البرمجة",
                sizeLabel: "Built-in",
                source: "Apple JavaScriptCore",
                tier: .localNative,
                reason: "يعمل محليًا داخل التطبيق بدون JIT خارجي وبأمان تام.",
                isInstalled: true,
                installLog: "JSContext runtime verified."
            ),

            // Local Compatible (possible via embedded runtime / xcframework in future builds)
            PackageEntry(
                id: "python3",
                name: "Python 3",
                description: "يتطلب دمج إطار عمل CPython لـ iOS ARM64 أو محرك Pyodide/WASM.",
                version: "Not Bundled",
                category: "لغات البرمجة",
                sizeLabel: "~42 MB",
                source: "PythonKit / CPython XCFramework",
                tier: .localCompatible,
                dependencies: ["libssl", "libffi"],
                reason: "iOS يمنع استدعاء ملف تنفيذي خارجي؛ يحتاج ربط المكتبة كـ XCFramework موقع."
            ),
            PackageEntry(
                id: "lua",
                name: "Lua",
                description: "لغة سكربت خفيفة قابلة للتضمين الكامل داخل تطبيق iOS.",
                version: "Not Bundled",
                category: "لغات البرمجة",
                sizeLabel: "~1.2 MB",
                source: "Embedded C source",
                tier: .localCompatible,
                reason: "تُدمج كمكتبة C ثابتة بسهولة بدون أي قيود JIT."
            ),
            PackageEntry(
                id: "git",
                name: "Git (libgit2)",
                description: "إدارة مستودعات Git محليًا عبر مكتبة libgit2 (clone/status/commit/log).",
                version: "Not Bundled",
                category: "أدوات التطوير",
                sizeLabel: "~6 MB",
                source: "libgit2 XCFramework",
                tier: .localCompatible,
                dependencies: ["libssl", "zlib"],
                reason: "يتطلب ربط libgit2 كمكتبة Swift/C داخل المشروع بدلًا من git CLI."
            ),
            PackageEntry(
                id: "wget",
                name: "wget",
                description: "تحميل ملفات مباشرة إلى مجلد downloads عبر URLSession.",
                version: "Optional Pack",
                category: "الشبكة",
                sizeLabel: "Built-in Alias",
                source: "TERMIUX Registry",
                tier: .localCompatible,
                reason: "يمكن تفعيلها كحزمة مساعدة فوق محرك curl المدمج."
            ),

            // API Integration (real AI agent workflows using iOS Keychain)
            PackageEntry(
                id: "gemini-cli",
                name: "Gemini CLI",
                description: "تكامل عبر Gemini REST API مع حفظ المفتاح بأمان داخل Keychain.",
                version: "API Adapter",
                category: "الذكاء الاصطناعي",
                sizeLabel: "API",
                source: "Google Gemini API",
                tier: .apiIntegration,
                reason: "الحزمة الأصلية تتطلب Node.js + child_process غير المتاحة على iOS؛ يعمل عبر محول API.",
                isInstalled: true,
                installLog: "API adapter registered. Configure key in Settings -> Keychain Vault."
            ),
            PackageEntry(
                id: "claude-code",
                name: "Claude Code",
                description: "تكامل API اختياري عند إضافة مفتاح API في Keychain.",
                version: "API Adapter",
                category: "الذكاء الاصطناعي",
                sizeLabel: "API",
                source: "Anthropic API",
                tier: .apiIntegration,
                reason: "الملف التنفيذي الأصلي يعتمد على Node.js وعمليات shell غير مسموح بها داخل Sandbox."
            ),
            PackageEntry(
                id: "hermes-agent",
                name: "Hermes Agent",
                description: "تكامل عن بُعد مع خادم Hermes الخاص بك أو عبر API.",
                version: "API Adapter",
                category: "الذكاء الاصطناعي",
                sizeLabel: "API",
                source: "Custom Endpoint",
                tier: .apiIntegration,
                reason: "يتطلب Python + بيئة خلفية 24/7؛ يتم ربطه عبر API دون ادعاء تشغيله محليًا."
            ),

            // Unsupported natively on non-jailbroken iOS
            PackageEntry(
                id: "nodejs",
                name: "Node.js",
                description: "بيئة تشغيل JavaScript المعتمدة على V8 JIT و libuv.",
                version: "Unsupported",
                category: "لغات البرمجة",
                sizeLabel: "—",
                source: "nodejs.org",
                tier: .unsupported,
                reason: "iOS يمنع JIT الديناميكي (MAP_JIT) والتنفيذ الحر للعمليات الفرعية fork/exec."
            ),
            PackageEntry(
                id: "apt",
                name: "APT / Ubuntu 24.04",
                description: "مدير حزم Debian/Ubuntu وتشغيل نواة Linux 6.x.",
                version: "Unsupported",
                category: "النظام",
                sizeLabel: "—",
                source: "Ubuntu",
                tier: .unsupported,
                reason: "لا يمكن تشغيل نواة Linux أو ملفات ELF أصلية على iOS بدون Jailbreak أو محاكي بطيء جدًا."
            ),
            PackageEntry(
                id: "gcc-clang",
                name: "GCC / Clang / C / C++",
                description: "مترجمات الشيفرة الأصلية وإنتاج ملفات تنفيذية على الجهاز.",
                version: "Unsupported",
                category: "أدوات التطوير",
                sizeLabel: "—",
                source: "LLVM / GNU",
                tier: .unsupported,
                reason: "نظام iOS يمنع تشغيل أي كود تنفيذي غير موقع بشهادة Apple داخل التطبيق."
            ),
            PackageEntry(
                id: "rust-go-java",
                name: "Rust / Go / Java",
                description: "أدوات بناء ولغات تتطلب توليد وتنفيذ ملفات ثنائية أو JVM JIT.",
                version: "Unsupported",
                category: "لغات البرمجة",
                sizeLabel: "—",
                source: "Upstream",
                tier: .unsupported,
                reason: "ممنوعة بسبب سياسة توقيع الكود وعدم السماح بـ JIT في تطبيقات iOS القياسية."
            ),
            PackageEntry(
                id: "php-ruby-perl",
                name: "PHP / Ruby / Perl",
                description: "مفسرات غير مضمنة حاليًا؛ تتطلب ترجمة ثابتة مخصصة لـ ARM64 iOS.",
                version: "Unsupported",
                category: "لغات البرمجة",
                sizeLabel: "—",
                source: "Upstream",
                tier: .unsupported,
                reason: "غير مضمنة في هذه النسخة، وتحتاج بناء XCFramework مخصص لكل لغة."
            ),
            PackageEntry(
                id: "make-cmake",
                name: "Make / CMake",
                description: "أنظمة بناء المشاريع الأصلية المعتمدة على استدعاء مترجمات خارجية.",
                version: "Unsupported",
                category: "أدوات التطوير",
                sizeLabel: "—",
                source: "GNU / Kitware",
                tier: .unsupported,
                reason: "تعتمد على fork/exec ومترجمات C/C++ غير المتاحة داخل iOS Sandbox."
            )
        ]
    }
}
