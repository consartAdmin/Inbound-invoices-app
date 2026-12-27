import 'package:flutter/material.dart';

import 'access_page.dart';
import 'access_service.dart';
import 'api_service.dart';
import 'login_page.dart';
import 'not_released_page.dart';
import 'invoices_page.dart';

/// Navegador do app: usado para voltar à tela da chave quando ela é removida
/// ou revogada (conferência na abertura).
final accessNavigator = GlobalKey<NavigatorState>();

/// Sem chave de aplicativo válida o app não abre: fica na tela da chave.
/// Primeira tela: chave → login → início.
Widget startPage() {
  if (!AccessService.instance.hasKey) return const AccessPage(required: true);
  return ApiService.instance.isLoggedIn ? homeAfterAccess() : const LoginPage();
}

/// Tela inicial do app, ou "Aplicativo não liberado" se a Consart não liberou.
Widget homeAfterAccess() => ListenableBuilder(
      listenable: AccessService.instance,
      builder: (context, _) => AccessService.instance.released
          ? const InvoicesPage()
          : const NotReleasedPage(),
    );

bool _hadKey = false;

/// Chave removida ou revogada: volta para a tela da chave, de onde estiver.
void watchAccess() {
  _hadKey = AccessService.instance.hasKey;
  AccessService.instance.addListener(() {
    final hasKey = AccessService.instance.hasKey;
    if (_hadKey && !hasKey) {
      accessNavigator.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AccessPage(required: true)),
        (_) => false,
      );
    }
    _hadKey = hasKey;
  });
}
