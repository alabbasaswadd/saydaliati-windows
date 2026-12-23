import 'package:flutter/widgets.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/errors/exceptions.dart';
import 'package:saydaliati/core/errors/failure.dart';
import 'package:saydaliati/core/errors/failure_mapper.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';

/// Surfaces a [Failure] (or any error object) as an error snackbar, using the
/// failure's localized [Failure.displayMessage] — which carries the backend's
/// message when present.
///
/// **والاستثناءُ يُترجَم كالفشل.** المستودعاتُ تُرجع [Failure]، لكنّ مساراتٍ
/// كثيرة تستدعي الخادمَ مباشرةً فترمي [AppException] — وكان هذا السطرُ يفهم
/// الأولى وحدها، فيسقط كلُّ ما جاء من الثانية إلى «حدث خطأ ما». ورسالةُ
/// الخادم كانت تقول السببَ بعينه («ميزة المبيعات والمخزون غير مفعّلة في
/// اشتراكك») فلا تصل إلى أحد — فيبحث المستخدمُ عن عطلٍ في برنامجٍ سليم.
///
/// Use after an action whose controller returns a bool and stores the failure in
/// its `AsyncValue` state: on failure, pass `ref.read(<controller>Provider).error`
/// here so the message actually reaches the user instead of being swallowed.
void showFailureSnackbar(BuildContext context, Object? error) {
  AppSnackbar.error(context, failureMessageOf(error));
}

/// نصُّ الخطأ كما يُعرض — من [Failure] أو [AppException] أو ما سواهما.
String failureMessageOf(Object? error) => switch (error) {
  Failure() => error.displayMessage,
  AppException() => mapExceptionToFailure(error).displayMessage,
  _ => AppStrings.errorDefault,
};
