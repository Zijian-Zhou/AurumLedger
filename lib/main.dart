import 'package:accounting_app/app/app.dart';
import 'package:accounting_app/app/bootstrap.dart';
import 'package:accounting_app/app/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await openAppDatabase();
  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(database)],
      child: const AurumApp(),
    ),
  );
}
