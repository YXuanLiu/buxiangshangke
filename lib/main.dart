import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'src/screens/exams_screen.dart';
import 'src/screens/grades_screen.dart';
import 'src/screens/home_screen.dart';
import 'src/screens/login_screen.dart';
import 'src/screens/schedule_screen.dart';
import 'src/screens/settings_theme_screen.dart';
import 'src/services/fjut_sync_engine.dart';
import 'src/services/notification_widget_service.dart';
import 'src/services/update_changelog_service.dart';
import 'src/state/app_controller.dart';
import 'src/storage/local_storage_service.dart';
import 'src/theme/app_theme.dart';
import 'src/widgets/dynamic_background.dart';
import 'src/widgets/splash_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final storage = LocalStorageService(prefs);
  final syncEngine = FjutSyncEngine();
  final notifyWidget = NotificationAndWidgetService();
  final appController = AppController(
    storage: storage,
    syncEngine: syncEngine,
    notifyWidget: notifyWidget,
  );
  await appController.initAsync();

  runApp(BuxiangshangkeApp(controller: appController));
}

class BuxiangshangkeApp extends StatelessWidget {
  final AppController controller;

  const BuxiangshangkeApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final settings = controller.themeSettings;
        final seed = settings.effectiveSeedColor;
        controller.updatePlatformBrightness(
          WidgetsBinding.instance.platformDispatcher.platformBrightness,
        );

        return MaterialApp(
          title: '不想上课',
          debugShowCheckedModeBanner: false,
          themeMode: settings.themeMode,
          theme: AppThemes.buildTheme(seed: seed, brightness: Brightness.light),
          darkTheme: AppThemes.buildTheme(
            seed: seed,
            brightness: Brightness.dark,
          ),
          home: Stack(
            children: [
              Positioned(
                left: 0,
                bottom: 0,
                width: 2,
                height: 2,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.01,
                    child: WebViewWidget(
                      controller: controller.syncEngine.webController,
                    ),
                  ),
                ),
              ),
              SplashTransitionHost(
                controller: controller,
                child: DynamicBackgroundScaffold(
                  settings: settings,
                  child: controller.hasSavedData
                      ? MainNavigationShell(controller: controller)
                      : LoginScreen(controller: controller),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  final AppController controller;

  const MainNavigationShell({super.key, required this.controller});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell>
    with WidgetsBindingObserver {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.controller.themeSettings.splashStyle != SplashAnimStyle.none) {
        await Future<void>.delayed(const Duration(milliseconds: 1380));
      }
      if (!mounted) return;
      await AppVersionService.checkAndShowWhatsNewIfNeeded(
        context,
        widget.controller.storage.prefs,
      );
      if (mounted) {
        await AppVersionService.checkGithubUpdate(context, manual: false);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.reloadMemosFromDisk();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerUpdated);
    super.dispose();
  }

  void _onControllerUpdated() {
    final freshGrades = widget.controller.consumePendingNewGrades();
    if (freshGrades.isNotEmpty && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AppVersionService.showNewGradesPopup(context, freshGrades);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardAlpha = widget.controller.themeSettings.cardOpacity;

    final pages = [
      HomeScreen(
        controller: widget.controller,
        onJumpToSchedule: () => setState(() => _tabIndex = 1),
        onJumpToExams: () => setState(() => _tabIndex = 2),
      ),
      ScheduleScreen(controller: widget.controller),
      ExamsScreen(controller: widget.controller),
      GradesScreen(controller: widget.controller),
      SettingsThemeScreen(controller: widget.controller),
    ];

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _tabIndex, children: pages),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF151E24) : Colors.white)
                  .withValues(alpha: (cardAlpha + 0.08).clamp(0.75, 0.96)),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.white.withValues(alpha: 0.78),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.07),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: NavigationBar(
              height: 62,
              backgroundColor: Colors.transparent,
              elevation: 0,
              indicatorColor: scheme.primary.withValues(alpha: 0.16),
              selectedIndex: _tabIndex,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.wb_sunny_outlined),
                  selectedIcon: Icon(Icons.wb_sunny_rounded),
                  label: '主页',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_view_week_outlined),
                  selectedIcon: Icon(Icons.calendar_view_week_rounded),
                  label: '课表',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_note_outlined),
                  selectedIcon: Icon(Icons.event_note_rounded),
                  label: '考试',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_outlined),
                  selectedIcon: Icon(Icons.insights_rounded),
                  label: '成绩',
                ),
                NavigationDestination(
                  icon: Icon(Icons.palette_outlined),
                  selectedIcon: Icon(Icons.palette_rounded),
                  label: '我的',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
