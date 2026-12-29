import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// كميات شبكةٍ تُكتَب في خلاياها، مع ما يُكتَب **الآن** قبل اعتماده.
///
/// `TrinaGrid` لا يُبلّغ عن القيمة إلا عند مغادرة الخليّة، ولا يُعيد قراءة
/// صفوفه بعد إنشائه — فعمودُ إجماليٍّ يُحسَب عند بناء الصفوف يبقى فارغاً.
/// هنا يُفصَل المعتمَد ([committed]، وهو وحده ما يُرسَل) عن المعروض ([shown]،
/// يتبع الكتابة حرفاً بحرف): كتابةُ «50» تمرّ بـ«5»، ولو اعتُمد كلّ حرفٍ
/// لبقيت «5» حين تُرفَض «50».
class LiveQuantities extends ChangeNotifier {
  final Map<String, double> _committed = {};
  String? _typingId;
  double _typing = 0;
  bool _disposed = false;

  double committed(String id) => _committed[id] ?? 0;

  double shown(String id) => id == _typingId ? _typing : committed(id);

  /// ما في الحقل الآن؛ غيرُ الصالح أو ما يفوق [max] يُعرَض صفراً.
  void type(String id, String text, {required double max}) {
    final v = double.tryParse(text.trim().replaceAll(',', '')) ?? 0;
    final value = v < 0 || v > max ? 0.0 : v;
    if (id == _typingId && value == _typing) return;
    _typingId = id;
    _typing = value;
    _notify();
  }

  void commit(String id, double value) {
    _committed[id] = value;
    _typingId = null;
    _notify();
  }

  /// يعود المعروض إلى آخر ما اعتُمد (رُفضت القيمة المكتوبة).
  void discardTyping() {
    _typingId = null;
    _notify();
  }

  void remove(String id) {
    _committed.remove(id);
    _typingId = null;
    _notify();
  }

  /// الشبكة قد تعتمد القيمة وهي تُزيل خليّةَ التحرير وسط الإطار، ولا يصحّ
  /// طلبُ إعادة بناءٍ حينها — فيُؤجَّل إلى نهايته.
  void _notify() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// يلفّ حقلَ تحرير الخليّة ويُبلّغ بنصّه مع كل حرف — لـ`editCellRenderer`.
class LiveCellInput extends StatefulWidget {
  const LiveCellInput({
    required this.controller,
    required this.onText,
    required this.child,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onText;
  final Widget child;

  @override
  State<LiveCellInput> createState() => _LiveCellInputState();
}

class _LiveCellInputState extends State<LiveCellInput> {
  late final TextEditingController _controller = widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_report);
  }

  @override
  void dispose() {
    _controller.removeListener(_report);
    super.dispose();
  }

  void _report() => widget.onText(_controller.text);

  @override
  Widget build(BuildContext context) => widget.child;
}
