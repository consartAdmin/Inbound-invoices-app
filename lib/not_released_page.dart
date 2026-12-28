import 'package:flutter/material.dart';

import 'access_page.dart';
import 'access_service.dart';

/// Mostrada quando a Consart não liberou este aplicativo para a empresa.
class NotReleasedPage extends StatelessWidget {
  const NotReleasedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final access = AccessService.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Notas de Entrada')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline,
                  size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text('Aplicativo não liberado',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Este aplicativo não está liberado para '
                '${access.companyName?.isNotEmpty == true ? access.companyName : 'sua empresa'}. '
                'Fale com a Consart.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AccessPage())),
                icon: const Icon(Icons.settings),
                label: const Text('Configurar acesso'),
              ),
              TextButton(
                onPressed: () => access.recheck(),
                child: const Text('Conferir de novo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
