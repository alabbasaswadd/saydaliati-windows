/// Central Arabic copy for the app. Keeping user-facing strings here keeps the
/// UI fully Arabic and consistent, and makes a future move to ARB/intl trivial.
///
/// Rule: no English placeholders or button text in the final UI. Use clear,
/// professional Arabic. Feature-specific copy is added here per feature as the
/// feature is built; this foundation ships only the shared/common strings.
abstract final class AppStrings {
  const AppStrings._();

  // App
  static const String appName = 'صيدليتي';
  static const String homeTitle = 'الرئيسية';
  static const String sectionsTitle = 'التقارير';
  static const String homeGreeting = 'أهلاً بك';
  static const String homeSubtitle = 'ابدأ بسرعة أو انتقل إلى ما تريد';

  // Bottom navigation tabs
  static const String tabHome = 'التقارير';
  static const String tabProducts = 'أدويتي';
  static const String tabSales = 'المبيعات';
  static const String tabMore = 'المزيد';

  // Feature section titles (pharmacy domain — placeholders for now)
  static const String products = 'الأدوية والمنتجات';
  static const String sales = 'المبيعات';
  static const String purchases = 'المشتريات';
  static const String inventory = 'المخزون';
  static const String customers = 'الزبائن';
  static const String suppliers = 'الموردون';
  static const String categories = 'الأصناف';
  static const String reports = 'التقارير';
  static const String settings = 'الإعدادات';
  static const String account = 'الحساب الشخصي';
  static const String more = 'المزيد';
  static const String comingSoon = 'قيد الإنشاء';
  // المزيد — الدعم والأسعار
  static const String techSupport = 'الدعم الفني';
  static const String techSupportHint = 'تواصل معنا عبر واتساب';
  static const String pricingAndPlans = 'الأسعار والخطط';
  static const String pricingAndPlansHint = 'عرض الباقات على الموقع الرسمي';

  // Reports hub + period picker
  static const String reportsHubHint = 'اختر الفترة ثم التقرير المطلوب';
  static const String salesReport = 'تقرير المبيعات';
  static const String salesReportHint =
      'الإيرادات وعدد الفواتير وأكثر الأدوية مبيعاً';
  static const String purchasesReport = 'تقرير المشتريات';
  static const String purchasesReportHint =
      'إجمالي التكلفة والفواتير حسب المورّد والدواء';
  static const String inventoryReport = 'تقرير المخزون';
  static const String adjustmentsReport = 'فواتير التسوية';
  static const String inventoryReportHint =
      'الكميات وقيمة المخزون والمنخفض منه';
  static const String stocktakeReport = 'الجرد';
  static const String stocktakeReportHint =
      'كل المواد ووحداتها بأسعار التكلفة/البيع';
  static const String stocktakeValue = 'قيمة الجرد (تكلفة)';
  static const String materialsCount = 'عدد المواد';
  static const String basisCost = 'سعر التكلفة';
  static const String basisSale = 'سعر البيع';
  static const String costCalcHint =
      'التكلفة = تكلفة الوحدة الأساسية × المعامل';
  static const String expiryReport = 'تقرير الصلاحية';
  static const String expiryReportHint = 'الأدوية قريبة الانتهاء والمنتهية';
  static const String period = 'الفترة';
  static const String periodToday = 'اليوم';
  static const String periodWeek = 'هذا الأسبوع';
  static const String periodMonth = 'هذا الشهر';
  static const String periodCustom = 'مخصّص';
  static const String totalRevenue = 'إجمالي الإيراد';
  static const String invoicesCount = 'عدد الفواتير';
  static const String byPaymentMethod = 'حسب طريقة الدفع';
  static const String topSellingMedicines = 'الأكثر مبيعاً';
  static const String noDataForPeriod = 'لا توجد بيانات في هذه الفترة';
  static const String totalCost = 'إجمالي التكلفة';
  static const String topPurchasedMedicines = 'الأكثر شراءً';
  static const String qtyLabel = 'الكمية';
  static const String invoicesSection = 'الفواتير';
  static const String invoiceLabel = 'فاتورة';
  static const String windowAll = 'الكل';
  static const String costOfGoods = 'تكلفة المبيعات';
  static const String grossProfit = 'الربح الإجمالي';
  // Tree-grid reports (sales/purchases)
  static const String unitPriceColumn = 'الإفرادي';
  static const String piecesCountColumn = 'عدد القطع';
  static const String discountShort = 'الحسم';
  static const String marginLabel = 'الهامش';
  static const String estimatedCost = 'كلفة تقديرية';
  static const String cashSale = 'نقدي';
  static const String batchLabel = 'الدفعة';
  static const String stockValue = 'قيمة المخزون';
  static const String medicinesInStock = 'أصناف لها رصيد';
  static const String lowStockCount = 'أصناف منخفضة';
  static const String lowStockBadge = 'منخفض';
  static const String inventoryItems = 'الأصناف';
  static const String medicineName = 'الدواء';
  static const String warehouseColumn = 'المستودع';
  static const String expiryColumn = 'الصلاحية';
  static const String eventLog = 'سجل الأحداث';
  static const String allUsers = 'كل المستخدمين';
  static const String eventUser = 'المستخدم';
  static const String eventLogEmpty = 'لا توجد أحداث بعد';
  static const String eventLogNoMatch = 'لا توجد أحداث تطابق الفلتر';
  static const String eventNoDetails = 'لا توجد تفاصيل محفوظة لهذا الحدث.';
  static const String eventBefore = 'قبل';
  static const String eventAfter = 'بعد';
  static String eventMoreChanges(int count) =>
      'وتغييرات أخرى غير معروضة: $count';
  static const String eventTime = 'الوقت';
  static const String eventAction = 'العملية';
  static const String eventDescription = 'الحدث';
  static const String eventSearchHint =
      'ابحث في هذه الصفحة — وانقر الحدث مرتين لعرض تفاصيله';
  static const String eventNewer = 'الأحدث';
  static const String eventOlder = 'الأقدم';
  static String eventPage(int page) => 'صفحة $page';
  static const String daysLeftColumn = 'المتبقّي';
  static const String unitColumn = 'الوحدة';
  static const String priceColumn = 'السعر';
  static const String subtotalColumn = 'الإجمالي';
  static const String dateColumn = 'التاريخ';
  static const String stockBatchesTitle = 'دفعات المخزون (تواريخ الصلاحية)';
  static const String noBatchesInStock = 'لا توجد دفعات في المخزون';
  static const String stockStatus = 'الحالة';
  static const String costPriceLabel = 'سعر الكلفة';
  static const String profitReportTitle = 'تقرير الأرباح والخسائر';
  static const String todaysProfit = 'أرباح اليوم';
  static const String revenueShort = 'الإيراد';
  static const String costShort = 'التكلفة';
  static const String profitShort = 'الربح';
  static const String allCurrencies = 'كل العملات';
  static const String displayCurrency = 'عملة العرض';
  static const String originalCurrency = 'الأصل';
  static const String byCurrencyTitle = 'حسب العملة';
  static const String invoicesTitle = 'الفواتير';
  static const String profitFormulaHint =
      'الربح = (سعر البيع − سعر الكلفة) لكل بند';
  static const String expensesShort = 'المصاريف';
  static const String netProfit = 'صافي الربح';
  static const String profitReportHint = 'ربح كل فاتورة والإجمالي حسب العملة';
  static const String qtySold = 'المُباع';
  static const String payCash = 'نقد';
  static const String payCreditCard = 'بطاقة ائتمان';
  static const String payDebitCard = 'بطاقة خصم';
  static const String payBankTransfer = 'حوالة بنكية';
  static const String payMobileWallet = 'محفظة إلكترونية';
  // Expiry report
  static const String expiringSoonTab = 'قريبة الانتهاء';
  static const String expiredTab = 'منتهية';
  static const String expiryWindow = 'نافذة التنبيه';
  static const String daysLeftLabel = 'متبقٍ';
  static const String daysAgoLabel = 'منذ';
  static const String daysUnit = 'يوم';
  static const String availableQty = 'المتوفّر';
  static const String noExpiringSoon = 'لا توجد أدوية قريبة الانتهاء';
  static const String noExpired = 'لا توجد أدوية منتهية';

  // Exit / back
  static const String exit = 'خروج';
  static const String exitTitle = 'تأكيد الخروج';
  static const String exitMessage = 'هل تريد الخروج من التطبيق؟';

  // Common actions
  static const String save = 'حفظ';
  static const String cancel = 'إلغاء';
  static const String delete = 'حذف';
  static const String edit = 'تعديل';
  static const String add = 'إضافة';
  static const String addNew = 'إضافة جديد';
  static const String confirm = 'تأكيد';
  static const String search = 'بحث';
  static const String retry = 'إعادة المحاولة';
  static const String close = 'إغلاق';
  static const String ok = 'حسناً';
  static const String logout = 'تسجيل الخروج';
  static const String details = 'التفاصيل';

  // CRUD feedback
  static const String saving = 'جاري الحفظ…';
  static const String deleting = 'جاري الحذف…';
  static const String createdSuccess = 'تمت الإضافة بنجاح';
  static const String updatedSuccess = 'تم التعديل بنجاح';
  static const String deletedSuccess = 'تم الحذف بنجاح';

  // Data refresh (local-first)
  static const String refreshData = 'تحديث البيانات';
  static const String refreshingData = 'جاري تحديث البيانات…';
  static const String noInternetToRefresh =
      'لا يوجد اتصال بالإنترنت لتحديث البيانات';
  static const String dataRefreshed = 'تم تحديث البيانات محلياً';
  static const String lastUpdated = 'آخر تحديث';
  static const String neverUpdated = 'لم يُحدَّث بعد';

  // Connectivity & offline sync
  static const String connectivitySection = 'الاتصال والمزامنة';
  static const String workingOffline = 'أنت تعمل دون اتصال';
  static const String offlineMode = 'وضع عدم الاتصال (أوفلاين)';
  static const String offlineModeHint =
      'يعمل التطبيق من البيانات المحفوظة ويؤجّل الإرسال حتى عودة الاتصال';
  static const String syncData = 'تحديث بيانات العمل دون اتصال';
  static const String syncDataHint =
      'تنزيل العملات والأدوية والزبائن والكميات للعمل دون اتصال';
  static const String syncing = 'جارٍ المزامنة…';
  static const String syncDone = 'تمت مزامنة البيانات بنجاح';
  static const String lastSynced = 'آخر مزامنة';
  static const String syncCurrencies = 'العملات';
  static const String syncMedicines = 'الأدوية';
  static const String syncCustomers = 'الزبائن';
  static const String syncStock = 'الكميات';
  static const String syncCategories = 'التصنيفات';
  static const String syncUnits = 'الوحدات';

  // إعادة تخزين البيانات — تنزيلُ نوعٍ كاملاً من جديد فوق النسخة المحلّية
  static const String restoreData = 'إعادة تخزين البيانات';
  static const String restoreDataHint =
      'تنزيل البيانات من الخادم من جديد وتخزينها محلياً';
  static const String restoreDataIntro =
      'اختر ما تريد إعادةَ تخزينه. يُنزَّل النوعُ كاملاً من الخادم ويحلّ محلّ '
      'النسخة المحلّية — ولا يُمَسّ شيءٌ قبل أن تصل نسخته.';
  static const String restoreAll = 'إعادة تخزين الكل';
  static const String restoreOne = 'إعادة التخزين';
  static const String restoring = 'جارٍ إعادة التخزين…';
  static const String restoreQueued = 'بالانتظار…';
  static const String lastRestored = 'آخر إعادة تخزين';
  static const String neverRestored = 'لم يُعَد تخزينها بعد';
  static const String restoreDone = 'تمّت إعادة التخزين';
  static const String restoreFailed =
      'تعذّرت إعادة التخزين — أُبقيت النسخة المحلّية';
  static const String restoreServerEmpty =
      'الخادم لم يُرجع بيانات — أُبقيت النسخة المحلّية';
  static const String restoreOffline = 'لا اتصال — إعادةُ التخزين تحتاج الخادم';
  static const String restoreMyMedicines = 'أدويتي';
  static const String restoreAccounts = 'الحسابات';
  static const String restoreCatalog = 'الكاتلوغ العام';
  static const String restoreCatalogNote = 'كبير — قد يستغرق دقائق';

  // Un-synced (queued) invoices — the POS "cloud" screen
  static const String pendingInvoices = 'فواتير غير مرحّلة';
  static const String pendingInvoicesEmpty = 'لا توجد فواتير بانتظار الترحيل';
  static const String unsyncedInvoice = 'فاتورة غير مرحّلة';
  static const String queuedStatusPending = 'بانتظار الترحيل';
  static const String queuedStatusFailed = 'فشل الترحيل';
  static const String deleteQueuedConfirm =
      'حذف هذه الفاتورة غير المرحّلة؟ ستُعاد الكميات إلى المخزون.';
  static const String itemsCountLabel = 'عدد الأصناف';
  static const String offlineToggleTooltip =
      'تبديل وضع الاتصال (أونلاين/أوفلاين)';

  // Currency
  static const String baseCurrencyFixedNote =
      'العملة الأساسية ثابتة ولا يمكن تغييرها (تُحدَّد عند إنشاء الحساب)';
  static const String rateEnterPositive = 'أدخل قيمة موجبة';

  // States
  static const String loading = 'جارٍ التحميل…';
  static const String noData = 'لا توجد بيانات';
  static const String emptyDefault = 'لا توجد بيانات لعرضها';
  static const String errorDefault = 'حدث خطأ ما';
  static const String fileAccessFailed =
      'تعذّر الوصول إلى الملف — قد يكون مفتوحاً في برنامج آخر';
  static const String noInternet = 'لا يوجد اتصال بالإنترنت';
  static const String noInternetHint = 'تحقق من اتصالك ثم أعد المحاولة';
  static const String successDefault = 'تمت العملية بنجاح';
  static const String infoDefault = 'معلومة';

  // Auth
  static const String login = 'تسجيل الدخول';
  static const String loginWelcome = 'مرحباً حكيم';
  static const String signIn = 'دخول';
  static const String email = 'البريد الإلكتروني';
  static const String password = 'كلمة المرور';
  static const String appTagline = 'نظام إدارة الصيدلية';
  static const String registerTitle = 'إنشاء حساب';
  static const String registerCta = 'إنشاء الحساب';
  static const String registerWelcome = 'أنشئ حساب صيدليتك';
  static const String emailOrPhone = 'البريد الإلكتروني أو رقم الهاتف';
  static const String phoneField = 'رقم الهاتف';
  static const String pharmacyNameField = 'اسم الصيدلية';
  static const String userNameOptional = 'اسم المستخدم (اختياري)';
  static const String emailOptional = 'البريد الإلكتروني (اختياري)';
  static const String registerSubtitle = 'أنشئ حساب صيدليتك في دقيقة';
  static const String currencyCannotChange =
      'تنبيه: لا يمكن تغيير العملة الأساسية بعد إنشاء الحساب.';
  static const String accountTitle = 'الحساب الشخصي';

  // صفحات التعريف (intro)
  static const String introStart = 'ابدأ الآن';
  static const String intro1Title = 'أهلاً بك في صيدليتي';
  static const String intro1Body =
      'نظام متكامل لإدارة صيدليتك بسهولة ومن مكان واحد.';
  static const String intro2Title = 'نقطة بيع سريعة';
  static const String intro2Body = 'بِع بمسح الباركود وأصدر الفواتير في ثوانٍ.';
  static const String intro3Title = 'مخزون وتقارير ذكية';
  static const String intro3Body =
      'تابع الأدوية والأرباح والصلاحيات لحظة بلحظة.';
  static const String intro4Title = 'يعمل دون اتصال';
  static const String intro4Body =
      'عملياتك محفوظة وتُزامَن تلقائياً عند عودة الإنترنت.';
  static const String noAccountRegister = 'ليس لديك حساب؟ أنشئ حساباً جديداً';
  static const String haveAccountLogin = 'لديك حساب؟ سجّل الدخول';
  static const String logoutConfirm = 'هل تريد تسجيل الخروج؟';

  // Validation
  static const String requiredField = 'هذا الحقل مطلوب';
  static const String invalidEmail = 'أدخل بريداً إلكترونياً صحيحاً';

  // Barcode scanning
  static const String scanBarcode = 'مسح الباركود';
  static const String readyToScan = 'جاهز للمسح — وجّه الماسح نحو الباركود';
  static const String scannedCode = 'الرمز الممسوح';
  static const String noProductForBarcode = 'لا يوجد منتج بهذا الباركود';
  static const String barcodeNotFoundTitle = 'باركود غير موجود';
  static const String barcodeNotFoundBody =
      'لم يُعثر على دواء بهذا الباركود. هل تريد إضافته؟';

  // Settings — main warehouse (resolved automatically from the backend)
  static const String defaultWarehouse = 'المستودع الرئيسي';
  static const String defaultWarehouseHelp =
      'يعمل النظام بمستودع رئيسي واحد يُحدَّد تلقائياً من الخادم. لا حاجة لأي '
      'إعداد يدوي — تُسجَّل كل عمليات البيع والمخزون والمشتريات فيه.';
  static const String warehouseIdLabel = 'معرّف المستودع';
  static const String warehouseNotSet =
      'تعذّر تحديد المستودع الرئيسي — تأكّد من الاتصال بالخادم ثم أعد المحاولة.';
  static const String settingsSaved = 'تم حفظ الإعدادات';
  static const String saveFailed = 'تعذّر حفظ الإعداد — حاول مرة أخرى.';

  // Settings — general section
  static const String generalSettings = 'إعدادات عامة';
  static const String pharmacyName = 'اسم الصيدلية';
  static const String notSet = 'غير محدد';

  // صفحة الحساب — الدور والصلاحيات ولافتة وضع الاشتراك (نظير الموبايل).
  static const String accountAndPermissions = 'الحساب والصلاحيات';
  static const String roleLabel = 'الدور';
  static const String permissionsLabel = 'الصلاحيات';
  static String permissionsEnabled(String count) => '$count مفعّلة';
  static const String catalogOnlyModeTitle = 'وضع الكاتلوغ فقط';
  static const String catalogOnlyModeBody =
      'المبيعات والمخزون غير مفعّلة في اشتراكك الحالي — البحث والأسعار والبدائل تعمل كالمعتاد.';
  static const String changeWarehouse = 'تغيير المستودع';
  static const String warehouseFixedHint =
      'المستودع الرئيسي يُحدَّد من الخادم لكل صيدلية';

  // Sales / POS
  static const String selectCurrency = 'اختر العملة';
  static const String paymentMethod = 'طريقة الدفع';
  // تسميات مختصرة لشريط أدوات الفاتورة: تُعرض فوق الحقل كتسمية صغيرة،
  // فصيغة «اختر …» تطول بلا فائدة بعد أن تصير القيمة ظاهرة داخل الحقل.
  static const String currencyLabel = 'العملة';

  /// سببُ تجميد حقل العملة في تعديل فاتورةٍ محفوظة.
  static const String currencyLockedOnEdit =
      'عملة فاتورة محفوظة لا تُبدَّل — مبالغها مخزَّنة بالعملة الأساسية. '
      'لإصدارها بعملة أخرى: احذفها وأنشئها من جديد.';

  /// تنويهُ أقلامٍ لم يُعثَر على أدويتها في الكاتلوغ عند فتح فاتورة للتعديل.
  static const String missingLinesTitle = 'أقلامٌ لا يمكن تحميلها';
  static const String missingLinesBody =
      'لم يُعثَر على أدوية الأقلام التالية في الكاتلوغ، فلم تُعرَض. '
      'الحفظ الآن يحذفها من الفاتورة نهائياً ويُعيد حساب إجماليها بدونها:';
  static const String missingLinesBanner =
      'قلمٌ أو أكثر لم يُحمَّل — الحفظ سيحذفه من الفاتورة';
  static const String saveAnyway = 'احفظ رغم ذلك';

  /// طريقةُ الدفع لا تتغيّر بتعديل فاتورة شراء — الخادم يُبقي الأصلية.
  static const String paymentMethodLockedOnEdit =
      'طريقة دفع فاتورة محفوظة لا تتغيّر بالتعديل.';

  /// تعديلُ الفواتير وحذفها يجريان على الخادم مباشرةً — لا طابور لهما.
  static const String editNeedsOnline =
      'تعديل فاتورة محفوظة يحتاج اتصالاً بالخادم — لا يُصَفّ في الطابور.';
  static const String deleteNeedsOnline =
      'حذف فاتورة محفوظة يحتاج اتصالاً بالخادم — لا يُصَفّ في الطابور.';

  // ── تأكيدات تشرح أثرها بدل «هل أنت متأكد؟» الجافّة ──────────────
  static const String deleteSaleBody =
      'تُرَدّ الكميات إلى المخزون ويُلغى قيدُ الفاتورة المحاسبيّ، ولا يمكن '
      'التراجع. وفاتورةٌ لها مرتجعٌ أو دفعاتٌ مقبوضة يرفض الخادمُ حذفَها — '
      'سوِّها بمرتجعٍ بدل حذفها.';
  static const String deletePurchaseBody =
      'يُسحَب المخزون الذي أضافته الفاتورة ويُلغى قيدُها، ويُعاد حساب متوسّط '
      'كلفة أصنافها. ولا تُحذَف إن بِيع شيءٌ من دفعاتها — سوِّها بمرتجع.';
  static const String deleteOpeningBalanceBody =
      'يُسحَب المخزون الافتتاحيّ الذي أضافته ويُلغى قيدُها مقابل رأس المال، '
      'فتتغيّر قيمةُ المخزون في الداشبورد. ولا تُحذَف إن بِيع شيءٌ من دفعاتها.';

  static const String editStockTitle = 'تعديل دفعة مخزون';
  static const String editStockBody =
      'تعديلُ الكمية أو سعر الشراء يُرحّل قيدَ فرقِ قيمةٍ على حساب فروقات '
      'تسوية المخزون، ويُغيّر كلفةَ ما سجّلته فاتورةُ الشراء بلا أن تُمَسّ '
      'الفاتورة. وتغييرُ تاريخ الصلاحية يُعيد ترتيبَ خروج الدفعات (FEFO) في '
      'كلّ بيعةٍ قادمة.';

  /// حذفُ الدواء تعطيلٌ لا إزالة — راجع `Medicine.IsActive` على الخادم.
  static const String deleteMedicineTitle = 'إخفاء دواء';
  static const String deleteMedicineBody =
      'يختفي الدواء من قائمتك ومن نقطة البيع، وتبقى فواتيره وحركاته وتقاريره كما هي — فلا تتغيّر أرقام الماضي. وإعادةُ إضافته لاحقاً (بالباركود أو بالاسم نفسه، يدوياً أو من الكاتلوغ) تُعيده بمخزونه وتاريخه، لا نسخةً جديدة فارغة.';
  static const String deleteMedicineConfirm = 'إخفاء';
  static const String medicineHidden = 'أُخفي الدواء — إعادة إضافته تُعيده';

  /// سعر النت — سعر السوق المرجعي من النشرة، غير كلفة الشراء المحسوبة.
  static const String netPriceLabel = 'سعر النت';

  /// فرزُ قوائم الفواتير. الافتراضي بالتاريخ — وهو الأصحّ محاسبياً: ترتيبُ
  /// الأحداث لا ترتيبُ الإدخال. والأرقام قد لا تُسايره لأنها تُمنح لحظةَ
  /// الإنشاء بينما التاريخ يختاره المستخدم، فيُتاح الفرزُ بالرقم لمن أراده.
  static const String sortByDate = 'الأحدث تاريخاً';
  static const String sortByNumber = 'الأعلى رقماً';
  static const String sortLabel = 'الفرز';

  /// شكل جرعة خارج القائمة المغلقة.
  static const String customDosageFormToggle = 'شكل جرعة غير موجود بالقائمة';
  static const String customDosageFormLabel = 'شكل الجرعة المخصّص';
  static const String customDosageFormHint = 'مثال: لصاقة، رذاذ أنفي، فوّار';

  static const String editExpiryTitle = 'تصحيح تاريخ صلاحية';
  static const String editExpiryBody =
      'تاريخُ الصلاحية مفتاحُ ترتيب خروج الدفعات (FEFO): تغييرُه يُقدّم هذه '
      'الدفعةَ أو يُؤخّرها في كلّ بيعةٍ قادمة لهذا الدواء، ويُغيّر موضعَها في '
      'تقرير الصلاحيات.';

  static const String accountLabel = 'الحساب';
  static const String dateLabel = 'التاريخ';
  static const String saleEmptyHint = 'امسح دواءً أو أضِفه للبدء';
  static const String addLine = 'إضافة دواء';
  static const String noPricedUnitForProduct = 'لا يوجد سعر لهذا الدواء';
  static const String productAdded = 'تمت الإضافة';
  static const String itemCountLabel = 'عدد الأصناف';
  static const String quantity = 'الكمية';
  static const String price = 'السعر';
  static const String unitLabel = 'الوحدة';
  static const String expiryDateLabel = 'تاريخ الصلاحية';
  static const String editLineTitle = 'تعديل السطر';
  static const String subtotalLabel = 'المجموع';
  static const String total = 'الإجمالي';
  static const String invoiceNote = 'بيان الفاتورة';
  static const String lineNote = 'بيان الصنف';
  static const String noteHint = 'اكتب بياناً (اختياري)';
  static const String newSale = 'فاتورة بيع';
  static const String saleDetails = 'تفاصيل الفاتورة';
  static const String editSale = 'تعديل الفاتورة';
  static const String customer = 'العميل';
  static const String noCustomer = 'بدون عميل';
  static const String saleSavedSuccess = 'تم حفظ الفاتورة';
  static const String salesList = 'فواتير المبيعات';
  static const String noSales = 'لا توجد فواتير';
  static const String invoiceNumberPrefix = 'فاتورة #';
  static const String searchMedicineHint = 'ابحث بالاسم أو الباركود';

  // Catalog CRUD (categories / manufacturers / units / currencies)
  static const String name = 'الاسم';
  static const String description = 'الوصف';
  static const String categoryName = 'اسم الصنف';
  static const String addCategory = 'إضافة صنف';
  static const String editCategory = 'تعديل صنف';
  static const String noCategories = 'لا توجد أصناف';
  static const String medicinesUnit = 'دواء';
  static const String manufacturers = 'الشركات الصانعة';
  static const String manufacturerName = 'اسم الشركة';
  static const String location = 'الموقع';
  static const String addManufacturer = 'إضافة شركة';
  static const String editManufacturer = 'تعديل شركة';
  static const String noManufacturers = 'لا توجد شركات';
  // Suppliers & Customers
  static const String contactPerson = 'جهة الاتصال';
  static const String addSupplier = 'إضافة مورّد';
  static const String editSupplier = 'تعديل مورّد';
  static const String noSuppliers = 'لا يوجد موردون';
  static const String addCustomer = 'إضافة عميل';
  static const String editCustomer = 'تعديل عميل';
  static const String noCustomers = 'لا يوجد عملاء';
  static const String firstName = 'الاسم الأول';
  static const String lastName = 'الكنية';
  static const String phone = 'الهاتف';
  static const String address = 'العنوان';
  static const String unitsList = 'الوحدات';
  static const String unitName = 'اسم الوحدة';
  static const String addUnit = 'إضافة وحدة';
  static const String editUnit = 'تعديل وحدة';
  static const String noUnits = 'لا توجد وحدات';
  static const String currenciesList = 'العملات';
  static const String currencyCode = 'الرمز (Code)';
  static const String currencyName = 'اسم العملة';
  static const String currencySymbol = 'الرمز المختصر';
  static const String exchangeRateLabel = 'سعر الصرف';
  static const String isBaseCurrency = 'العملة الأساسية';
  static const String addCurrency = 'إضافة عملة';
  static const String editCurrency = 'تعديل عملة';
  static const String noCurrencies = 'لا توجد عملات';
  static const String setAsBase = 'تعيين كأساسية';
  static const String baseBadge = 'أساسية';
  static const String editRate = 'تعديل سعر الصرف';
  static const String setRate = 'حدّد سعر الصرف';
  static const String rateUnset = 'سعر الصرف غير محدّد';
  static const String baseCurrencyLabel = 'العملة الأساس';
  static const String exchangeRateHint =
      'كم تساوي وحدة من هذه العملة بعملة الأساس';
  static const String rateHistory = 'سجلّ أسعار الصرف';
  static const String noRateHistory = 'لا يوجد سجلّ لأسعار الصرف';

  // Medicine form
  static const String addMedicine = 'إضافة دواء';
  static const String editMedicine = 'تعديل دواء';
  static const String brandName = 'الاسم التجاري';
  static const String genericName = 'الاسم العلمي';
  static const String strength = 'التركيز';
  static const String expirationDate = 'تاريخ انتهاء الصلاحية';
  static const String selectCategory = 'اختر الصنف';
  static const String selectManufacturer = 'اختر الشركة (اختياري)';
  static const String selectUnit = 'اختر الوحدة';
  static const String pricedUnits = 'الوحدات والأسعار';
  static const String addPricedUnit = 'إضافة وحدة';
  static const String medicineSavedSuccess = 'تم حفظ الدواء';
  static const String atLeastOneUnit = 'أضِف وحدة واحدة على الأقل';
  static const String conversionFactor = 'معامل التحويل';
  static const String conversionFactorHint = 'كم وحدة أساسية داخل هذه الوحدة';
  static const String baseUnit = 'أساسية';
  static const String defaultUnit = 'افتراضية';
  static const String baseUnitHelp =
      'حدّد وحدة أساسية واحدة (معاملها = 1). تُحسب باقي الوحدات نسبةً إليها.';
  static const String selectOneBaseUnit = 'يجب تحديد وحدة أساسية واحدة';
  static const String purchaseCostLabel = 'تكلفة الشراء (للوحدة الأساسية)';
  static const String editOnlineOnly = 'تعديل الكاتلوغ يتطلب اتصالاً بالإنترنت';

  // Stock / inventory
  static const String stockTitle = 'المخزون';
  static const String addStock = 'إضافة مخزون';
  static const String receiveStock = 'استلام مخزون';
  static const String noStock = 'لا يوجد مخزون';
  static const String selectMedicine = 'اختر الدواء';
  static const String stockSavedSuccess = 'تم حفظ المخزون';
  static const String available = 'المتوفر';
  static const String expiry = 'الصلاحية';
  static const String stockMovements = 'حركات المخزون';
  static const String noMovements = 'لا توجد حركات';
  static const String movementIn = 'وارد';
  static const String movementOut = 'صادر';
  static const String all = 'الكل';
  static const String filterByMedicine = 'تصفية حسب الدواء';
  static const String filterByCategory = 'تصفية حسب الصنف';
  static const String filterByCustomer = 'تصفية حسب العميل';
  static const String filterByCurrency = 'تصفية حسب العملة';
  // فلترة عامة (قائمة جانبية)
  static const String filters = 'تصفية';
  static const String clearFilters = 'مسح الفلاتر';
  static const String periodYear = 'هذه السنة';
  static const String periodAll = 'كل الفترات';

  // Expenses
  static const String expenses = 'المصاريف';
  static const String expenseCategories = 'تصنيفات المصاريف';
  static const String addExpense = 'مصروف جديد';
  static const String editExpense = 'تعديل مصروف';
  static const String noExpenses = 'لا توجد مصاريف بعد';
  static const String addExpenseCategory = 'إضافة تصنيف';
  static const String editExpenseCategory = 'تعديل تصنيف';
  static const String noExpenseCategories = 'لا توجد تصنيفات مصاريف';
  static const String expenseCategoryName = 'اسم التصنيف';
  static const String expenseCategoryColumn = 'التصنيف';
  static const String expenseAmount = 'المبلغ';
  static const String expenseDate = 'التاريخ';
  static const String expenseNote = 'البيان';
  static const String expensePaymentSource = 'مصدر الدفع';
  static const String selectAccount = 'اختر الحساب';

  // Purchases
  static const String purchasesTitle = 'المشتريات';
  static const String newPurchase = 'فاتورة شراء';
  static const String editPurchase = 'تعديل فاتورة الشراء';
  static const String noPurchases = 'لا توجد فواتير شراء';
  static const String purchaseSavedSuccess = 'تم حفظ فاتورة الشراء';
  static const String supplier = 'المورّد';
  static const String unitCost = 'سعر التكلفة';
  static const String purchaseEmptyHint = 'أضِف دواءً لبدء فاتورة الشراء';
  static const String purchaseDetails = 'تفاصيل فاتورة الشراء';
  // نفس نص تحقّق الخادم حرفياً (CreatePurchaseHandler.ValidatePurchase) —
  // تُظهَر فوراً بلا انتظار جولة شبكة لسطرٍ لا كمية مدفوعة له ولا بونص.
  static const String purchasePriceHint = 'اكتب السعر';
  static String purchasePriceMissing(String name) =>
      'اكتب سعر شراء «$name» أولاً';
  static const String purchaseLineNeedsQtyOrBonus =
      'السطر بلا كمية ولا بونص — أدخل كميةً مدفوعة أو بونصاً';
  // شارة على بطاقة الفاتورة وعمود في تفاصيلها — تُظهر أيّ فاتورة فيها بونص
  // بلمحة بلا فتحها، والبيانات محفوظة أصلاً (PurchaseItem.BonusQuantity)؛
  // كانت القراءة وحدها مفقودة.
  static const String bonusLabel = 'بونص';
  // رسالة عند محاولة تسعير سطرٍ بلا كمية مدفوعة (قلم بونص) — كلفته صفر
  // دائماً بحكم عدم دفع مقابل له.
  static const String bonusLineHasNoCost =
      'قلم البونص بلا كلفة — كلفته صفر دائماً';

  // Reports — medicine report
  static const String medicineReport = 'تقرير الدواء';
  static const String noMedicineForBarcode = 'لا يوجد دواء بهذا الباركود';
  static const String viewReport = 'عرض التقرير';
  static const String stockQuantity = 'الرصيد (المخزون)';
  static const String soldQuantity = 'المُباع';
  static const String reservedQuantity = 'المحجوز';
  static const String totalSales = 'إجمالي المبيعات';
  static const String transactionsCount = 'عدد العمليات';
  static const String unitPriceLabel = 'سعر الوحدة';
  static const String nearExpiry = 'قرب انتهاء الصلاحية';
  static const String lowStockFlag = 'مخزون منخفض';
  static const String code = 'الرمز';
  static const String notes = 'ملاحظات';

  // Medicines
  static const String medicinesList = 'الأدوية';
  static const String noMedicines = 'لا توجد أدوية';
  static const String medicineDetails = 'تفاصيل الدواء';
  static const String barcode = 'الباركود';
  static const String dosageForm = 'شكل الجرعة';
  static const String category = 'الصنف';
  static const String manufacturer = 'الشركة الصانعة';
  static const String salePrice = 'سعر البيع';
  static const String purchasePrice = 'سعر الشراء';
  static const String units = 'الوحدات';

  // Offline / pending queue
  static const String offlineNotice =
      'وضع عدم الاتصال — تُحفظ العمليات وتُرحّل لاحقاً';
  static const String pendingOperations = 'عمليات بانتظار الترحيل';
  static const String syncNow = 'ترحيل الآن';
  static const String syncingNow = 'جاري الترحيل…';

  // إعدادات المبيعات
  static const String salesSettings = 'إعدادات المبيعات';
  static const String allowNegativeSale = 'السماح بالبيع في السالب';
  static const String allowNegativeSaleHint =
      'إتمام البيع حتى لو كان المخزون غير كافٍ (يصبح الرصيد سالباً)';

  // تنويه سعر البيع أقل من الكلفة (نموذج الدواء)
  static const String priceBelowCostTitle = 'سعر أقل من الكلفة';
  static const String priceBelowCostBody =
      'سعر البيع لبعض الوحدات أقل من سعر الكلفة. هل تريد المتابعة؟';

  // نقطة البيع: وصفة طبية / ربح سالب / بيع في السالب
  static const String prescriptionLabel = 'وصفة طبية';
  static const String prescriptionNeedsCustomer =
      'الوصفة الطبية تتطلب اختيار عميل';
  static const String creditSaleNeedsCustomer = 'البيع الآجل يتطلب اختيار عميل';
  static const String creditPurchaseNeedsSupplier =
      'الشراء الآجل يتطلب اختيار مورّد';
  static const String actionsColumn = 'الإجراءات';
  static const String saleReturnAction = 'مرتجع مبيعات';
  static const String purchaseReturnAction = 'مرتجع مشتريات';
  static const String negativeProfitTitle = 'ربح سالب';
  static const String negativeProfitBody =
      'سعر البيع أقل من الكلفة لبعض الأصناف وسيصبح الربح سالباً. هل تريد المتابعة؟';
  static const String negativeStockTitle = 'بيع في السالب';
  static const String negativeStockBody =
      'المخزون غير كافٍ وسيصبح سالباً للأصناف التالية:';
  static const String insufficientStockTitle = 'المخزون غير كافٍ';
  static const String insufficientStockBody =
      'المخزون غير كافٍ للأصناف التالية (البيع في السالب غير مسموح):';
  static const String continueLabel = 'متابعة';

  // تصدير الفاتورة PDF
  static const String exportPdf = 'تصدير PDF';
  static const String invoiceDocTitle = 'فاتورة مبيعات';

  // تقرير الوصفات الطبية
  static const String prescriptionsReport = 'تقرير الوصفات الطبية';
  static const String prescriptionsReportHint = 'الوصفات الطبية مع العملاء';
  static const String noPrescriptions = 'لا توجد وصفات طبية';

  // الجرد: أساس التسعير
  static const String priceBasis = 'أساس التسعير';

  // إضافة وحدة سريعة من نموذج الدواء
  static const String addNewUnit = 'وحدة جديدة';
  static const String unitNameLabel = 'اسم الوحدة (علبة، شريط، حبة…)';
  static const String unitCreated = 'تمت إضافة الوحدة';

  // تفاصيل الفاتورة: الكلفة والربح
  static const String costLabel = 'الكلفة';
  static const String profitLabel = 'الربح';

  // تسعير سريع
  static const String quickPricing = 'تسعير سريع';
  static const String quickPricingHint = 'عدّل أسعار البيع لكل وحدة بسرعة.';
  static const String pricesSaved = 'تم حفظ الأسعار';
  static const String costPerUnit = 'الكلفة/الوحدة';

  // معلومات عنا (About)
  static const String aboutApp = 'معلومات عنا';
  static const String aboutWhoTitle = 'من نحن';
  static const String aboutBody =
      '«صيدليتي» تطبيق عربي صُمّم خصيصاً لتسهيل إدارة الصيدلية: بيع أسرع، مخزون '
      'دقيق، وقرارات أوضح. نطوّره باستمرار بالإنصات لاحتياجات الصيادلة.';
  static const String aboutPartnerWith = 'بالشراكة مع';
  static const String aboutPartnerBody =
      'نفخر بشراكتنا مع CodeTech، شركة متخصّصة في تطوير البرمجيات والحلول الرقمية.';
  static const String aboutFollowUs = 'تابعنا';
  static const String officialSite = 'الموقع الرسمي';
  static const String telegramLabel = 'تيليجرام';
  static const String facebookLabel = 'فيسبوك';
  static const String versionLabel = 'الإصدار';
  static const String linkOpenFailed = 'تعذّر فتح الرابط';

  // الجولة التعليمية (onboarding)
  static const String help = 'المساعدة';
  static const String skip = 'تخطّي';
  static const String next = 'التالي';
  static const String replayTour = 'إعادة الجولة التعليمية';
  static const String onbSalesTitle = 'المبيعات';
  static const String onbSalesText = 'من هنا تُنشئ فواتير البيع (نقطة البيع).';
  static const String onbProductsTitle = 'الأدوية';
  static const String onbProductsText =
      'كاتلوغ الأدوية. سنبدأ بإضافة أول دواء — اضغط «الأدوية».';
  static const String onbReportsTitle = 'التقارير';
  static const String onbReportsText =
      'تقارير المبيعات والأرباح والمخزون، ومنها تدخل إلى المشتريات.';
  static const String onbMoreTitle = 'المزيد';
  static const String onbMoreText = 'الموردون والعملاء والعملات والإعدادات.';
  static const String onbAddMedicineTitle = 'إضافة دواء';
  static const String onbAddMedicineText = 'اضغط زر + لإضافة دواء جديد.';
  static const String onbMedNameTitle = 'اسم الدواء';
  static const String onbMedNameText = 'أدخل الاسم التجاري أو العلمي للدواء.';
  static const String onbMedCategoryTitle = 'الصنف';
  static const String onbMedCategoryText = 'اختر صنف الدواء من القائمة.';
  static const String onbMedUnitsTitle = 'الوحدات والأسعار';
  static const String onbMedUnitsText =
      'حدّد الوحدة الأساسية وسعر البيع. يمكنك إضافة وحدات أخرى بمعاملات.';
  static const String onbMedSaveTitle = 'حفظ الدواء';
  static const String onbMedSaveText =
      'احفظ الدواء، ثم اذهب إلى «التقارير» ← «المشتريات» لإضافة أول فاتورة.';
  static const String onbAddPurchaseTitle = 'فاتورة مشتريات';
  static const String onbAddPurchaseText =
      'اضغط لإضافة أول فاتورة مشتريات: اختر المورد والأصناف ثم احفظ.';

  // نقطة البيع: سحب للحذف + تراجع
  static const String lineDeleted = 'تم حذف الصنف';
  static const String undo = 'تراجع';

  // الداشبورد الرئيسي
  static const String dashSalesToday = 'مبيعات اليوم';
  static const String dashInvoicesToday = 'عدد الفواتير اليوم';
  static const String dashPurchasesThisMonth = 'مشتريات هذا الشهر';
  static const String dashTotalMedicines = 'إجمالي الأصناف';
  static const String dashTotalCustomers = 'العملاء';
  static const String dashTotalSuppliers = 'الموردّون';
  static const String dashSalesTrendTitle = 'مبيعات آخر 7 أيام';
  static const String dashTopMedicinesTitle = 'الأكثر مبيعاً (آخر 30 يوماً)';
  static const String dashLowStockAlertTitle = 'تنبيه المخزون المنخفض';
  static const String dashExpiringAlertTitle = 'أدوية قريبة من الانتهاء';
  static const String dashNoLowStock = 'لا توجد أدوية منخفضة المخزون';
  static const String dashNoExpiring = 'لا توجد أدوية قريبة من الانتهاء حالياً';
  static const String dashViewAll = 'عرض الكل';
  static const String dashCapital = 'قيمة المخزون';
  static const String dashCapitalInfo =
      'قيمة المخزون = الكمية المتاحة × سعر الشراء، لكل الأدوية في كل '
      'المستودعات.';
  static const String dashProfitTitle = 'الربح';
  static const String dashPeriodDay = 'اليوم';
  static const String dashPeriodWeek = 'الأسبوع';
  static const String dashPeriodMonth = 'الشهر';
  static const String dashPeriodYear = 'السنة';
  static const String dashNoProfitData = 'لا توجد مبيعات لهذه الفترة';
  static const String dashPayablesTitle = 'ديون الموردين';
  static const String dashNoPayables = 'لا توجد ديون مستحقة للموردين';
  static const String dashCashBoxTitle = 'رصيد الصندوق حسب العملة';
  static const String dashNoCashBox = 'لا رصيد بعد';

  // ── الإبلاغ عن دواء ناقص أو بيان خاطئ ─────────────────────────────────────
  static const String reportMissing = 'أبلغ عن دواء ناقص';
  static const String reportMissingSubtitle =
      'أخبرنا بالدواء الذي لم تجده لنضيفه إلى الكتالوج';
  static const String reportIssue = 'أبلغ عن خطأ في هذا الدواء';
  static const String reportWhatIsWrong = 'ما الخطأ؟';
  static const String reportCorrectValue = 'القيمة الصحيحة (اختياري)';
  static const String reportCorrectValueHint = 'مثال: السعر الصحيح 12000';
  static const String reportName = 'اسم الدواء';
  static const String reportBarcode = 'الباركود (إن وُجد)';
  static const String reportNote = 'ملاحظة (اختياري)';
  static const String reportMissingNoteHint = 'الشركة، التركيب، السعر…';
  static const String reportSend = 'إرسال البلاغ';
  static const String reportSent = 'وصلنا بلاغك، شكراً لك. سنراجعه ونصحّح البيانات';
}
