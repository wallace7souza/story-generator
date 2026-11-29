import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart';
import 'package:window_manager/window_manager.dart';

/// Configuração da janela nativa: sem moldura do sistema e com o material
/// Mica do Windows 11 por trás do conteúdo (equivalente ao "vibrancy" do macOS).
abstract final class AppWindow {
  static bool _micaEnabled = false;

  /// `true` quando o efeito translúcido está ativo; os fundos devem ser
  /// parcialmente transparentes.
  static bool get micaEnabled => _micaEnabled;

  static Future<void> initialize() async {
    await windowManager.ensureInitialized();

    if (_supportsMica()) {
      try {
        await Window.initialize();
        await Window.setEffect(effect: WindowEffect.mica, dark: true);
        _micaEnabled = true;
      } catch (_) {
        _micaEnabled = false;
      }
    }

    const options = WindowOptions(
      title: 'Story Generator',
      size: Size(1440, 900),
      minimumSize: Size(1100, 700),
      center: true,
      titleBarStyle: TitleBarStyle.hidden,
      backgroundColor: Colors.transparent,
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.setPreventClose(true);
      await windowManager.show();
      await windowManager.focus();
    });
  }

  /// Ajusta o Mica para o tema atual.
  static Future<void> setDark(bool dark) async {
    if (!_micaEnabled) return;
    try {
      await Window.setEffect(effect: WindowEffect.mica, dark: dark);
    } catch (_) {}
  }

  /// Mica existe a partir do Windows 11 (build 22000).
  static bool _supportsMica() {
    if (!Platform.isWindows) return false;
    final match = RegExp(
      r'Build (\d+)',
    ).firstMatch(Platform.operatingSystemVersion);
    final build = int.tryParse(match?.group(1) ?? '') ?? 0;
    return build >= 22000;
  }
}
