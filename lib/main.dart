import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'probe/probe.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final sampler = Sampler(Probe())..start();
  runApp(SumidemaeApp(sampler: sampler));
}
