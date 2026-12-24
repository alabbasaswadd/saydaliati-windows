/// صلاحيات المستخدم الحالي — مُستخلَصة من استجابة `/auth/me` (`roleId`,
/// `roleName`, `permissions`)، لا نداء شبكة مستقل: `/auth/me` يحمل كل ما
/// يلزم في استجابة واحدة، فتكرار الطلب هنا زائد.
class CurrentUserPermissions {
  const CurrentUserPermissions({
    required this.roleId,
    required this.roleName,
    required this.codes,
    this.known = true,
  });

  final String? roleId;
  final String? roleName;
  final Set<String> codes;

  /// هل وصلت الصلاحياتُ فعلاً من الخادم؟
  ///
  /// قبل وصولها (إقلاعٌ لم يكتمل جلبُ `/auth/me` فيه، أو تعثّرَ على شبكةٍ
  /// بطيئة) **لا نحجب**: الإخفاءُ تجربةُ استخدامٍ لا أمان — الخادم يفرض
  /// 403 على كل حال — وكانت الصلاحياتُ الفارغةُ العالقةُ تُخفي كلَّ مقيَّدٍ
  /// عن مديرٍ كامل الصلاحيات حتى إعادة تشغيل. وخادمٌ قديم بلا حقل
  /// `permissions` أصلاً يُعامَل كذلك: لا عقدَ صلاحياتٍ عنده فلا حجب.
  final bool known;

  bool has(String code) => !known || codes.contains(code);

  /// «لم تصل بعد» — تسمح بكل شيء ريثما يصل الجواب الحقيقي.
  static const CurrentUserPermissions unknown = CurrentUserPermissions(
      roleId: null, roleName: null, codes: {}, known: false);

  factory CurrentUserPermissions.fromMe(Map<String, dynamic> me) {
    final raw = me['permissions'];
    return CurrentUserPermissions(
      roleId: me['roleId']?.toString(),
      roleName: me['roleName']?.toString(),
      codes: raw is List ? raw.map((e) => e.toString()).toSet() : <String>{},
      // غيابُ الحقل كلِّه خادمٌ أقدم من نظام الصلاحيات — لا قائمةٌ فارغة.
      known: raw is List,
    );
  }
}
