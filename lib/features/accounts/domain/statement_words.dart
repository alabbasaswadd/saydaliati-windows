import 'package:saydaliati/features/accounts/domain/entities/account.dart';

/// معنى «مدين» و«دائن» و«الرصيد» بكلام الصيدلي، بحسب الحساب: ما يدخل الصندوق
/// مدين، وما للمورّد عندك دائن.
class StatementWords {
  const StatementWords._({
    required this.debit,
    required this.credit,
    required this.positive,
    required this.negative,
  });

  factory StatementWords.of(Account account) {
    // العملاء تحت 1103 والموردون تحت 2101 في دليل الحسابات المبذور.
    if (account.code.startsWith('1103') || account.code.startsWith('2101')) {
      return const StatementWords._(
        debit: 'عليه',
        credit: 'له',
        positive: 'لك عنده',
        negative: 'له عندك',
      );
    }
    return switch (account.accountType) {
      AccountType.asset => const StatementWords._(
          debit: 'دخل',
          credit: 'خرج',
          positive: 'الموجود في الحساب',
          negative: 'خرج أكثر مما دخل بمقدار',
        ),
      AccountType.expense => const StatementWords._(
          debit: 'صُرف',
          credit: 'استُرجع',
          positive: 'مجموع المصروف',
          negative: 'استُرجع أكثر مما صُرف بمقدار',
        ),
      AccountType.revenue => const StatementWords._(
          debit: 'نقص',
          credit: 'إيراد',
          positive: 'نقص الإيراد بمقدار',
          negative: 'مجموع الإيراد',
        ),
      AccountType.liability => const StatementWords._(
          debit: 'سدّدت',
          credit: 'زاد عليك',
          positive: 'دفعت زيادةً بمقدار',
          negative: 'المطلوب منك',
        ),
      AccountType.equity || AccountType.contraAsset => const StatementWords._(
          debit: 'نقص',
          credit: 'زاد',
          positive: 'الرصيد مدين بمقدار',
          negative: 'رصيد الحساب',
        ),
    };
  }

  final String debit;
  final String credit;
  final String positive;
  final String negative;

  String get debitTitle => 'مدين ($debit)';
  String get creditTitle => 'دائن ($credit)';

  /// ما يقوله الرصيدُ الختامي، بلا إشارة سالب: «له عندك».
  String meaningOf(double balance) => balance == 0
      ? 'الحساب مُصفّى'
      : balance > 0
          ? positive
          : negative;
}
