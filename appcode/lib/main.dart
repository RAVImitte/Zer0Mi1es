import 'app/bootstrap.dart';
import 'features/home_widget/widget_background.dart';

Future<void> main() => bootstrap();

/// Started by the home-screen widget, without the app on screen.
@pragma('vm:entry-point')
Future<void> widgetMain() => runWidgetEngine();
