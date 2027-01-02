import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saydaliati/app/router/app_routes.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:saydaliati/features/auth/presentation/widgets/phone_field.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';

/// المحافظات السورية — المحافظة إجبارية عند التسجيل.
const List<String> _kGovernorates = [
  'دمشق',
  'ريف دمشق',
  'حلب',
  'حمص',
  'حماة',
  'اللاذقية',
  'طرطوس',
  'إدلب',
  'درعا',
  'السويداء',
  'القنيطرة',
  'دير الزور',
  'الرقة',
  'الحسكة',
];

/// نصوصُ الشاشة كما في تطبيق الهاتف (`AuthStrings`)، كي يقرأ الصيدلي الشيءَ
/// نفسه على الجهازين.
abstract final class _Strings {
  static const String createPharmacy = 'إنشاء الصيدلية';
  static const String subtitle = 'خطوتان قصيرتان: صيدليتك، ثم بيانات الدخول';
  static const String stepShop = 'الصيدلية';
  static const String stepAccount = 'الحساب';
  static const String pharmacyDataSection = 'بيانات الصيدلية';
  static const String locationSection = 'الموقع';
  static const String accountSection = 'بيانات الدخول';
  static const String requiredFieldsNote = 'الحقول المعلّمة بـ * إجبارية';
  static const String optionalHint = 'اختياري';
  static const String nextStep = 'التالي';
  static const String previousStep = 'السابق';
  static const String emailLabel = 'البريد الإلكتروني';
  static const String userNameLabel = 'اسم المستخدم';
  static const String governorateLabel = 'المحافظة';
  static const String governorateRequired = 'المحافظة مطلوبة';
  static const String cityLabel = 'المدينة';
  static const String addressLabel = 'العنوان';
  static const String passwordTooShort = 'كلمة المرور ٦ أحرف على الأقل';
  static const String confirmPassword = 'تأكيد كلمة المرور';
  static const String confirmPasswordRequired = 'أعد كتابة كلمة المرور';
  static const String passwordsDoNotMatch = 'كلمتا المرور غير متطابقتين';
  static const String currencyNote =
      'الليرة السورية والدولار جاهزان في حسابك. سعر صرف الدولار تضيفه '
      'وتعدّله متى شئت من «العملات».';
}

/// إنشاء الصيدلية في خطوتين، كما في تطبيق الهاتف: **أين الصيدلية**، ثم **كيف
/// تدخل**. كلُّ خطوةٍ تدقّق حقولَها، فلا يحمل «التالي» حقلاً إجبارياً فارغاً
/// ليُكتشف في النهاية.
///
/// ولا يُسأل عن سعر الدولار هنا: العملتان تُزرعان في الخادم، والسعرُ يُكتب من
/// «العملات».
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  /// مفتاحٌ لكل خطوة: تدقيقُ النموذج كلِّه من الخطوة الأولى يفشل على كلمة
  /// مرورٍ لم يصلها المستخدم بعد.
  final _shopKey = GlobalKey<FormState>();
  final _accountKey = GlobalKey<FormState>();

  int _step = 0;
  final _pharmacy = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _userName = TextEditingController();
  final _password = TextEditingController();

  /// تأكيد كلمة المرور: كلمةٌ مخفيّة تُكتب مرةً واحدة، وخطأٌ إملائيٌّ واحد
  /// فيها عند إنشاء الحساب يقفل صاحبَ الصيدلية خارج حسابه من أول يوم.
  final _confirmPassword = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  String _fullPhone = '';
  String? _governorate;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _pharmacy.dispose();
    _phone.dispose();
    _email.dispose();
    _userName.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }

  bool _validateShop() => _shopKey.currentState?.validate() ?? false;

  void _goTo(int step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = step);
  }

  void _next() {
    if (_validateShop()) _goTo(1);
  }

  Future<void> _submit() async {
    // الخطوتان معاً: حقلٌ عُدّل في الأولى بعد الرجوع إليها يُدقَّق أيضاً.
    if (!_validateShop()) {
      _goTo(0);
      return;
    }
    if (!(_accountKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(authRemoteDataSourceProvider).register(
            pharmacyName: _pharmacy.text.trim(),
            email: _email.text.trim(),
            phone: _fullPhone,
            userName: _userName.text.trim(),
            password: _password.text,
            governorate: _governorate ?? '',
            city: _city.text.trim(),
            address: _address.text.trim(),
          );
      await ref.read(sessionControllerProvider.notifier).establish(
            token: res['token'] as String,
            userId: res['userId'] as String?,
            tenantId: res['tenantId'] as String?,
          );
      // Actual registration → pull the new pharmacy's data into the cache ONCE
      // (only automatic full sync besides manual refresh; never on app open).
      ref.read(dataSyncControllerProvider.notifier).syncAll();
    } catch (e) {
      if (mounted) showFailureSnackbar(context, mapExceptionToFailure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: _Strings.createPharmacy,
      subtitle: _Strings.subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StepIndicator(
            labels: const [_Strings.stepShop, _Strings.stepAccount],
            current: _step,
            // إلى الخلف فقط: خطوةٌ لاحقة لم تُدقَّق بعد.
            onTapStep: (i) {
              if (i < _step && !_busy) _goTo(i);
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          // الخطوتان في الشجرة معاً: خطوةٌ تُزال تأخذ FormState معها، فتُدقَّق
          // الأولى من الثانية عبر null.
          IndexedStack(
            index: _step,
            children: [
              Form(key: _shopKey, child: _shopStep(context)),
              Form(key: _accountKey, child: _accountStep(context)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextButton(
            onPressed: _busy ? null : () => context.go(AppRoutes.login),
            child: const Text(AppStrings.haveAccountLogin),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, {String? note}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (note != null)
            Text(note,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.hintColor)),
        ],
      ),
    );
  }

  /// الخطوة الأولى — ما الصيدلية وأين هي.
  Widget _shopStep(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(context, _Strings.pharmacyDataSection,
              note: _Strings.requiredFieldsNote),
          TextFormField(
            controller: _pharmacy,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '${AppStrings.pharmacyNameField} *',
              prefixIcon: Icon(Icons.local_pharmacy_outlined),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? AppStrings.requiredField : null,
          ),
          const SizedBox(height: AppSpacing.md),
          // الهاتف (إجباري) مع رمز الدولة — سوريا افتراضياً
          PhoneField(
            controller: _phone,
            onChanged: (full) => _fullPhone = full,
          ),
          const SizedBox(height: AppSpacing.lg),
          _section(context, _Strings.locationSection),
          DropdownButtonFormField<String>(
            initialValue: _governorate,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: '${_Strings.governorateLabel} *',
              prefixIcon: Icon(Icons.map_outlined),
            ),
            items: [
              for (final g in _kGovernorates)
                DropdownMenuItem(value: g, child: Text(g)),
            ],
            onChanged: (v) => setState(() => _governorate = v),
            validator: (v) =>
                (v == null || v.isEmpty) ? _Strings.governorateRequired : null,
          ),
          const SizedBox(height: AppSpacing.md),
          // المدينة والعنوان سؤالٌ واحد («أين؟») فهما صفٌّ واحد.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _city,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: _Strings.cityLabel,
                    hintText: _Strings.optionalHint,
                    prefixIcon: Icon(Icons.location_city_outlined),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextFormField(
                  controller: _address,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: _Strings.addressLabel,
                    hintText: _Strings.optionalHint,
                    prefixIcon: Icon(Icons.home_outlined),
                  ),
                  onFieldSubmitted: (_) => _next(),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: _next,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: const Icon(Icons.arrow_back),
            label: const Text(_Strings.nextStep),
          ),
        ],
      );

  /// الخطوة الثانية — كيف تدخل.
  Widget _accountStep(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(context, _Strings.accountSection,
              note: _Strings.requiredFieldsNote),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: _Strings.emailLabel,
              hintText: _Strings.optionalHint,
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _userName,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: _Strings.userNameLabel,
              hintText: _Strings.optionalHint,
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: '${AppStrings.password} *',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            textInputAction: TextInputAction.next,
            validator: (v) =>
                (v == null || v.length < 6) ? _Strings.passwordTooShort : null,
          ),
          const SizedBox(height: AppSpacing.md),
          // تُدقَّق هنا وحدها: الخادمُ يستلم كلمةً واحدة.
          TextFormField(
            controller: _confirmPassword,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: '${_Strings.confirmPassword} *',
              prefixIcon: Icon(Icons.lock_reset_outlined),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return _Strings.confirmPasswordRequired;
              }
              return v == _password.text ? null : _Strings.passwordsDoNotMatch;
            },
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            _Strings.currencyNote,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _goTo(0),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  child: const Text(_Strings.previousStep),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  child: _busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text(_Strings.createPharmacy),
                ),
              ),
            ],
          ),
        ],
      );
}

/// «١ الصيدلية ── ٢ الحساب»: يقول من أوّل حقلٍ إنّهما خطوتان لا أكثر.
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({
    required this.labels,
    required this.current,
    required this.onTapStep,
  });

  final List<String> labels;
  final int current;
  final ValueChanged<int> onTapStep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                color: i <= current ? primary : theme.dividerColor,
              ),
            ),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onTapStep(i),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor:
                        i <= current ? primary : theme.dividerColor,
                    child: i < current
                        ? const Icon(Icons.check, size: 15, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: i <= current
                                  ? Colors.white
                                  : theme.hintColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    labels[i],
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: i == current ? primary : theme.hintColor,
                      fontWeight:
                          i == current ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
