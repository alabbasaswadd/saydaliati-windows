import 'package:flutter/material.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:url_launcher/url_launcher.dart';

/// يحوّل رقماً محلياً سورياً (`0988693463`) إلى صيغة دولية (`963988693463`)
/// لبناء رابط `wa.me` — واتساب لا يقبل الصفر المحلي بالرابط.
String _toInternational(String localNumber) =>
    localNumber.startsWith('0') ? '963${localNumber.substring(1)}' : localNumber;

/// صيغة عرض مقروءة: `+963 988 693 463`.
String formatWhatsAppNumber(String localNumber) {
  final intl = _toInternational(localNumber);
  return '+$intl';
}

/// يفتح محادثة واتساب مع [localNumber] بالتطبيق الخارجي أو المتصفح.
///
/// [text] رسالةٌ جاهزة تُفتح بها المحادثة. وتعذّرُ الفتح (لا متصفّح، لا
/// واتساب) رسالةٌ لا استثناء.
Future<void> openWhatsApp(
  BuildContext context,
  String localNumber, {
  String? text,
}) async {
  final query = text == null ? '' : '?text=${Uri.encodeComponent(text)}';
  final uri =
      Uri.parse('https://wa.me/${_toInternational(localNumber)}$query');
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    ok = false;
  }
  if (!ok && context.mounted) {
    AppSnackbar.error(context, 'تعذّر فتح واتساب');
  }
}
