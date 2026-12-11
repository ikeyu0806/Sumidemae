import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sumidemae/app/app.dart';
import 'package:sumidemae/features/gauges/widgets/gauge_band.dart';
import 'package:sumidemae/shared/probe/models.dart';
import 'package:sumidemae/shared/probe/probe.dart';

class _FakeProbe extends Probe {
  @override
  Future<Snapshot> snapshot({bool detail = false}) async => Snapshot.empty;

  @override
  Future<List<ListeningPort>> listeningPorts() async => const [];
}

void main() {
  testWidgets('shows the gauges and every tab', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    // Every letter of the test font is a full square, too wide for the table.
    tester.platformDispatcher.textScaleFactorTestValue = 0.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sampler = Sampler(_FakeProbe());
    addTearDown(sampler.dispose);
    await tester.pumpWidget(SumidemaeApp(sampler: sampler));
    await sampler.refresh();
    await tester.pump();

    expect(find.byType(GaugeBand), findsOneWidget);
    expect(find.text('メモリ'), findsWidgets);
    for (final tab in ['プロセス', 'ポート', '概要']) {
      await tester.tap(find.text(tab).first);
      await tester.pump();
    }
  });
}
