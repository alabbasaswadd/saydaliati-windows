import 'package:flutter/material.dart';
import 'package:saydaliati/features/subscription/presentation/subscription_strings.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:url_launcher/url_launcher.dart';

const String _kSalesWhatsApp = '963985311971';

/// يفتح واتساب الدعم برسالةٍ جاهزة: لا دفعَ داخل التطبيق، والتفعيلُ من لوحة الإدارة.
Future<void> requestPlan(
  BuildContext context, {
  required String planName,
  required bool yearly,
  required String pharmacyName,
}) async {
  final message = SubscriptionStrings.requestMessage(
    planName,
    yearly ? SubscriptionStrings.yearly : SubscriptionStrings.monthly,
    pharmacyName,
  );
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(
          'https://wa.me/$_kSalesWhatsApp?text=${Uri.encodeComponent(message)}'),
      mode: LaunchMode.externalApplication,
    );
  } on Object {
    opened = false;
  }
  if (!opened && context.mounted) {
    AppSnackbar.error(context, SubscriptionStrings.openWhatsAppFailed);
  }
}
