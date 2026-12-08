import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'ui/shop_page.dart';

class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Shop',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: ShopColors.violet,
          scaffoldBackgroundColor: ShopColors.background,
          useMaterial3: true,
        ),
        home: const ShopPage(),
      );
}
