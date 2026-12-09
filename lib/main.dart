import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';

import 'data/food_rescue_api.dart';
import 'screens/home_page.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  LicenseRegistry.addLicense(() async* {
    for (final family in ['Nunito', 'Unbounded', 'Silkscreen']) {
      final license = await rootBundle.loadString(
        'assets/fonts/$family-OFL.txt',
      );
      yield LicenseEntryWithLineBreaks([family], license);
    }
  });
  final cookies = kIsWeb
      ? null
      : PersistCookieJar(
          storage: FileStorage(
            '${(await getApplicationSupportDirectory()).path}/cookies',
          ),
        );
  runApp(
    FoodRescueApp(api: FoodRescueApi(FoodRescueApi.defaultBaseUrl, cookies)),
  );
}

class FoodRescueApp extends StatelessWidget {
  const FoodRescueApp({super.key, required this.api});

  final FoodRescueApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Food Rescue',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: HomePage(api: api),
    );
  }
}
