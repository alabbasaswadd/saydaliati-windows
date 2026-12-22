import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مظهر التطبيق: يتبع النظام، أو فاتح، أو داكن — كما في الموبايل.
///
/// في التفضيلات المحلية لا في الخزنة الآمنة: تفضيلُ عرضٍ لا سرّ، ويُقرأ عند
/// أول إطار. يبدأ بـ«النظام» ثم يُستبدَل بالمحفوظ حين يُقرأ — وهو ما كان
/// التطبيق يفعله قبل وجود الخيار.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    Future.microtask(_load);
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
    if (mode != null && mode != state) state = mode;
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
