import 'package:material_ui/material_ui.dart';
import 'package:loggy/loggy.dart';
import 'package:pubspec_parse/pubspec_parse.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intiface_central/util/sentry_event_processor.dart';
import 'package:intiface_central/intiface_central_app.dart';
import 'package:flutter/services.dart' show rootBundle;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var spec = Pubspec.parse(await rootBundle.loadString('pubspec.yaml'));
  if (const String.fromEnvironment('SENTRY_DSN').isNotEmpty) {
    final preferences = await SharedPreferences.getInstance();
    await initializeReporting(
      preferences,
      spec.version.toString(),
      IntifaceCentralApp.eventProcessors,
    );
    runApp(await IntifaceCentralApp.create());
  } else {
    try {
      runApp(await IntifaceCentralApp.create());
    } catch (e) {
      logError("Error while running app! $e");
    }
  }
}
