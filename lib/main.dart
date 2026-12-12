import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/audio_handler.dart';
import 'services/storage_service.dart';
import 'state/vesper_controller.dart';
import 'theme/vesper_theme.dart';
import 'ui/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  final storage = await StorageService.init();

  VesperAudioHandler audioHandler;
  try {
    audioHandler = await AudioService.init<VesperAudioHandler>(
      builder: VesperAudioHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.vesper.vesper_player.playback',
        androidNotificationChannelName: '暮音播放控制',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (_) {
    // 非 Android 或测试环境回退直连处理器
    audioHandler = VesperAudioHandler();
  }

  final controller = VesperController(
    storage: storage,
    audioHandler: audioHandler,
  );
  await controller.initialize();

  runApp(VesperApp(controller: controller));
}

class VesperApp extends StatelessWidget {
  const VesperApp({super.key, required this.controller});

  final VesperController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isDark = controller.themeMode == ThemeMode.dark;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: isDark
                ? VesperColors.dark.background
                : VesperColors.light.background,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          ),
        );

        return MaterialApp(
          title: '暮音',
          debugShowCheckedModeBanner: false,
          theme: VesperTheme.build(Brightness.light),
          darkTheme: VesperTheme.build(Brightness.dark),
          themeMode: controller.themeMode,
          home: HomeShell(controller: controller),
        );
      },
    );
  }
}
