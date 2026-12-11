import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'history.dart';
import 'models.dart';

/// Talks to `SystemProbe.swift`.
class Probe {
  static const _channel = MethodChannel('dev.ikeyu.sumidemae/probe');

  /// With [detail], also energy impact and the like, which are dearer to read.
  Future<Snapshot> snapshot({bool detail = false}) async {
    final m = await _channel.invokeMapMethod<Object?, Object?>('snapshot', {
      'detail': detail,
    });
    return m == null ? Snapshot.empty : Snapshot.fromMap(m);
  }

  Future<List<ListeningPort>> listeningPorts() async {
    final list = await _channel.invokeListMethod<Object?>('listeningPorts');
    final ports = [
      for (final p in list ?? const <Object?>[])
        ListeningPort.fromMap(p as Map<Object?, Object?>),
    ]..sort((a, b) => a.port.compareTo(b.port));
    return ports;
  }

  /// Sends [signal] (15 = SIGTERM, 9 = SIGKILL) to [pid]. Throws a
  /// [PlatformException] with the reason when it fails.
  Future<void> signal(int pid, int signal) =>
      _channel.invokeMethod<void>('signal', {'pid': pid, 'signal': signal});
}

const int sigterm = 15;
const int sigkill = 9;

/// Polls the probe and keeps the latest readings.
class Sampler extends ChangeNotifier {
  Sampler(this.probe, {this.interval = const Duration(seconds: 2)});

  final Probe probe;
  final Duration interval;

  Snapshot snapshot = Snapshot.empty;
  List<ListeningPort> ports = const [];
  final History history = History();

  /// Whether the process list is on screen, and needs all its columns.
  bool detail = false;
  DateTime? updatedAt;
  Object? error;

  Timer? _timer;
  bool _busy = false;
  int _tick = 0;

  void start() {
    _sample();
    _timer ??= Timer.periodic(interval, (_) => _sample());
  }

  /// Samples now (after sending a signal, for example).
  Future<void> refresh() => _sample(force: true);

  Future<void> _sample({bool force = false}) async {
    if (_busy) return;
    _busy = true;
    try {
      snapshot = await probe.snapshot(detail: detail);
      history.add(snapshot, DateTime.now());
      // lsof is slower; every other tick is plenty for ports.
      if (force || _tick.isEven) ports = await probe.listeningPorts();
      _tick++;
      updatedAt = DateTime.now();
      error = null;
    } catch (e) {
      error = e;
    } finally {
      _busy = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
