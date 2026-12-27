import 'package:flutter/material.dart';

import 'access_service.dart';
import 'api_service.dart';
import 'access_gate.dart';
import 'login_page.dart';
import 'key_scanner_page.dart';

/// Configurar acesso: chave de aplicativo da Consart. Devolve true
/// (Navigator.pop) se o acesso mudou.
///
/// [required]: primeira tela do app quando não há chave. Sem voltar; com a
/// chave aceita, segue para o login.
class AccessPage extends StatefulWidget {
  const AccessPage({super.key, this.required = false});

  final bool required;

  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> {
  final _access = AccessService.instance;
  final _api = ApiService.instance;
  final _key = TextEditingController();
  bool _loading = false;
  bool _changed = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String ok) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
      _changed = true;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
      if (widget.required) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
              builder: (_) =>
                  _api.isLoggedIn ? homeAfterAccess() : const LoginPage()),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
          builder: (_) => const KeyScannerPage(title: 'Ler QR Code da chave')),
    );
    if (code == null || !mounted) return;
    _key.text = code.trim();
    await _connect();
  }

  Future<void> _connect() => _run(() => _access.configure(_key.text),
      'Conectado a ${_access.companyName ?? 'empresa'}.');

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover chave?'),
        content: const Text(
            'O app deixa de conferir a chave na Consart. Para usar outra empresa, configure uma nova chave.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remover')),
        ],
      ),
    );
    if (ok != true) return;
    // Sem chave o app não abre: watchAccess() volta para a
    // tela da chave assim que ela é removida.
    await _api.logout();
    await _access.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
        appBar: AppBar(
          title: const Text('Configurar acesso'),
          automaticallyImplyLeading: false,
          leading: widget.required
              ? null
              : BackButton(
                  onPressed: () => Navigator.of(context).pop(_changed)),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Cliente não vê nem digita endereço: só a chave da Consart.
            if (_access.hasKey) ...[
              Card(
                child: ListTile(
                  leading: Icon(Icons.verified_outlined,
                      color: theme.colorScheme.primary),
                  title: Text('Conectado a ${_access.companyName ?? ''}'),
                  subtitle: _access.keyLabel?.isNotEmpty == true
                      ? Text(_access.keyLabel!)
                      : null,
                ),
              ),
              const SizedBox(height: 20),
            ],
            Text('Chave do aplicativo', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
                'Peça a chave à Consart. Cole aqui ou leia o QR Code. Depois o login do ERP é pedido.',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: _key,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Chave',
                hintText: 'app_...',
                prefixIcon: Icon(Icons.key_outlined),
              ),
              onSubmitted: (_) => _connect(),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Ler QR Code'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _loading ? null : _connect,
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Text('Conectar'),
                ),
              ),
            ]),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (_access.hasKey) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _loading ? null : _remove,
                icon: const Icon(Icons.link_off),
                label: const Text('Remover chave deste aparelho'),
              ),
            ],
          ],
        ),
    );
  }
}
