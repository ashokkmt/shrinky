import 'package:go_router/go_router.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/converter/presentation/converter_screen.dart';
import '../../features/compressor/presentation/compressor_screen.dart';
import '../../features/resizer/presentation/resizer_screen.dart';
import '../../features/smart_optimizer/presentation/smart_optimizer_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/converter',
      builder: (context, state) => const ConverterScreen(),
    ),
    GoRoute(
      path: '/compressor',
      builder: (context, state) => const CompressorScreen(),
    ),
    GoRoute(
      path: '/resizer',
      builder: (context, state) => const ResizerScreen(),
    ),
    GoRoute(
      path: '/smart-optimizer',
      builder: (context, state) => const SmartOptimizerScreen(),
    ),
  ],
);
