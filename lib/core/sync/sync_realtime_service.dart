import 'dart:async';

import 'package:signalr_netcore/signalr_client.dart';

/// القناةُ المفتوحة التي تُعلِم الجهازَ أنّ بياناتِ الصيدلية تحرّكت على جهازٍ
/// آخر — وهي ما يجعل بيعاً على ويندوز يظهر على الموبايل في لحظته.
///
/// **إشارةٌ لا حمولة.** الرسالة أسماءُ الأنواع التي تحرّكت لا صفوفُها، ثم يسحب
/// الجهاز فرقَه من مؤشّره هو. فلا ترتيبَ رسائلَ يُخشى عليه، ولا رسالةَ تكبر
/// بكِبر الدفعة، ورسالةٌ ضاعت لا تترك ثقباً: السحبُ التالي — عند الفتح أو
/// الاستئناف أو أوّلِ إعلانٍ بعدها — يجدها.
///
/// **والقناةُ تسريعٌ لا مصدرُ حقيقة.** الصحّةُ كلُّها في المؤشّر والفرق؛
/// فشبكةٌ تحجب WebSocket تُبطئ الظهور إلى أوّل فتحةٍ أو استئناف، ولا تُفسد
/// شيئاً.
class SyncRealtimeService {
  SyncRealtimeService({
    required this._baseUrl,
    required this._tokenProvider,
    required this._onCacheChanged,
    this._onReconnected,
  });

  /// مسارُ القناة على الخادم. يقابل `JwtAuthenticationExtensions.SyncHubRoute`.
  static const String hubPath = '/pharmacy-api/hubs/sync';

  /// اسمُ الدالة التي يستدعيها الخادم. يقابل `SyncHub.CacheChangedEvent`.
  static const String _event = 'cacheChanged';

  /// مُهَل إعادة الاتصال (مللي ثانية) ثم ثباتٌ على الأخيرة. الأولى فورية
  /// لانقطاعةٍ عابرة، والأخيرة دقيقةٌ كي لا يطرق جهازٌ خلف شبكةٍ تحجب القناة
  /// بابَ الخادم كلَّ ثانية إلى الأبد.
  static const List<int> _retryDelays = [0, 2000, 5000, 10000, 30000, 60000];

  final String _baseUrl;
  final Future<String?> Function() _tokenProvider;
  final void Function(SyncAnnouncement announcement) _onCacheChanged;
  final void Function()? _onReconnected;

  HubConnection? _connection;
  bool _starting = false;
  bool _disposed = false;

  bool get isConnected => _connection?.state == HubConnectionState.Connected;

  /// يفتح القناة. استدعاؤها وهي مفتوحةٌ أو قيدَ الفتح لا يفعل شيئاً.
  Future<void> connect() async {
    if (_disposed || _starting || _connection != null) return;
    _starting = true;
    try {
      final connection = HubConnectionBuilder()
          .withUrl(
            '$_baseUrl$hubPath',
            options: HttpConnectionOptions(
              // تُقرأ عند كل اتصالٍ وإعادةِ اتصال، لا مرّةً عند البناء: توكنٌ
              // التُقط هنا يلبث أن ينتهي، فتعود القناةُ بعد ساعاتٍ بتوكنٍ ميت.
              accessTokenFactory: () async => await _tokenProvider() ?? '',
            ),
          )
          .withAutomaticReconnect(retryDelays: _retryDelays)
          .build();

      connection.on(_event, _handle);
      connection.onreconnected(({connectionId}) => _onReconnected?.call());

      await connection.start();
      if (_disposed) {
        await connection.stop();
        return;
      }
      _connection = connection;

      // قناةٌ عادت بعد انقطاع فاتها ما جرى أثناءه، فيُسحب الفرقُ عند أوّل
      // اتصالٍ أيضاً لا عند إعادة الاتصال وحدها.
      _onReconnected?.call();
    } catch (_) {
      // لا قناة: التطبيق يعمل على الفتح والاستئناف وحدهما حتى تنجح محاولةٌ
      // لاحقة. و`withAutomaticReconnect` لا يعمل قبل أوّلِ اتصالٍ ناجح، فتبقى
      // إعادةُ المحاولة على المستدعي.
      _connection = null;
    } finally {
      _starting = false;
    }
  }

  Future<void> disconnect() async {
    final connection = _connection;
    _connection = null;
    if (connection == null) return;
    try {
      await connection.stop();
    } catch (_) {
      // قناةٌ ميتة أصلاً.
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
  }

  void _handle(List<Object?>? arguments) {
    final payload = arguments?.isNotEmpty == true ? arguments!.first : null;
    if (payload is! Map) return;
    final types =
        (payload['types'] as List?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (types.isEmpty) return;
    // صفوفُ المخزون المرفقة (إن صغُر التغيير): تُطبَّق محليّاً بلا سحبة.
    final stockUpserts = (payload['stocks'] as List?)
            ?.whereType<Map<dynamic, dynamic>>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList() ??
        const <Map<String, dynamic>>[];
    final stockDeletes = (payload['stocksDeleted'] as List?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    _onCacheChanged(SyncAnnouncement(
      types: types,
      stockUpserts: stockUpserts,
      stockDeletes: stockDeletes,
    ));
  }
}

/// إعلانُ تغيّرٍ وارد من القناة الحيّة: أسماءُ الأنواع، ومعها — حين يكون
/// تغييرُ المخزون صغيراً — صفوفُه نفسُها بشكل صفوف القائمة والدلتا سواء،
/// فيطبّقها المستقبِل محليّاً بلا أيّ طلب شبكة. الحمولةُ تحسينٌ لا عقد:
/// غيابُها يعني «اسحب الدلتا» كما كان.
class SyncAnnouncement {
  const SyncAnnouncement({
    required this.types,
    this.stockUpserts = const [],
    this.stockDeletes = const [],
  });

  final List<String> types;
  final List<Map<String, dynamic>> stockUpserts;
  final List<String> stockDeletes;

  bool get hasStockPayload =>
      stockUpserts.isNotEmpty || stockDeletes.isNotEmpty;
}
