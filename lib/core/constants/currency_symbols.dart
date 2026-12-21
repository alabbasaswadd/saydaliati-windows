/// رموز العملات المعروضة. مصدر واحد يشترك فيه الكاتلوغ والأدوية، فلا ينحرف
/// أحدهما عن الآخر. المجهول يُعرَض برمزه الدولي كما ورد بدل رمز مُختلَق.
String currencySymbolOf(String code) {
  switch (code.trim().toUpperCase()) {
    case 'USD':
      return r'$';
    case 'TRY':
      return '₺';
    case 'SYP':
    case '':
      return 'ل.س';
    default:
      return code.trim().toUpperCase();
  }
}
