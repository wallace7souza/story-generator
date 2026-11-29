import 'dart:async';

enum SaveStatus {
  /// Tudo gravado em disco.
  saved,

  /// Há alterações aguardando o fim do debounce.
  pending,

  /// Gravação em andamento.
  saving,

  /// A última gravação falhou; uma nova alteração tentará de novo.
  error,
}

/// Agenda gravações com debounce: grava [delay] após a última alteração.
///
/// Gravações nunca se sobrepõem. Se houver alterações durante uma gravação,
/// outra é executada logo em seguida, garantindo que o estado final chegue
/// ao disco.
class AutosaveService {
  AutosaveService({
    required Future<void> Function() save,
    this.delay = const Duration(milliseconds: 500),
    void Function(SaveStatus status, Object? error)? onStatusChanged,
  }) : _save = save,
       _onStatusChanged = onStatusChanged;

  final Future<void> Function() _save;
  final void Function(SaveStatus status, Object? error)? _onStatusChanged;
  final Duration delay;

  Timer? _timer;
  Future<void>? _inFlight;
  bool _dirty = false;
  bool _disposed = false;
  SaveStatus _status = SaveStatus.saved;
  Object? _lastError;

  SaveStatus get status => _status;
  Object? get lastError => _lastError;
  bool get hasPendingChanges => _dirty || _inFlight != null;

  /// Registra uma alteração e reinicia o debounce.
  void markDirty() {
    if (_disposed) return;
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(_run()));
    if (_inFlight == null) _setStatus(SaveStatus.pending);
  }

  /// Grava imediatamente o que estiver pendente e aguarda a conclusão.
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    while (_inFlight != null || _dirty) {
      if (_inFlight != null) {
        await _inFlight;
      } else {
        await _run();
      }
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }

  Future<void> _run() {
    final running = _inFlight;
    if (running != null) return running; // a gravação atual relança ao final
    if (!_dirty) return Future.value();
    final future = _saveLoop();
    _inFlight = future;
    return future;
  }

  Future<void> _saveLoop() async {
    try {
      while (_dirty) {
        _dirty = false;
        _setStatus(SaveStatus.saving);
        try {
          await _save();
          _lastError = null;
        } catch (e) {
          _lastError = e;
          _setStatus(SaveStatus.error);
          return; // não insiste em loop; a próxima alteração tenta de novo
        }
        // Alterações feitas durante a gravação: se o timer ainda está
        // contando, deixa o debounce terminar; senão grava de novo já.
        if (_dirty && (_timer?.isActive ?? false)) break;
      }
      _setStatus(_dirty ? SaveStatus.pending : SaveStatus.saved);
    } finally {
      _inFlight = null;
    }
  }

  void _setStatus(SaveStatus status) {
    if (_disposed) return;
    _status = status;
    _onStatusChanged?.call(status, _lastError);
  }
}
