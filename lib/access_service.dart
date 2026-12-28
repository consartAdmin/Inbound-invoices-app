import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

/// Resultado da conferência da chave na abertura do app.
enum AccessCheck { none, ok, offline, revoked }

/// Acesso por chave de aplicativo (API da Consart).
///
/// O cliente informa a chave (`app_<CNPJ>_...`) em Configurar acesso. O app pergunta
/// à API da Consart (POST /v1/apps/activate, cabeçalho x-app-key) qual é a empresa
/// e o endereço do ERP dela, e passa a usar esse endereço. O login do ERP continua
/// obrigatório. Sem chave válida o app não abre (fica na tela da chave).
class AccessService extends ChangeNotifier {
  AccessService._();
  static final AccessService instance = AccessService._();

  static const consartApi = 'https://api.producao.consart.com.br';
  static const _kKey = 'access_key';
  static const _kCompany = 'access_company';
  static const _kLabel = 'access_label';
  static const _kApps = 'access_apps';

  /// Id deste aplicativo nas liberações da Consart (aba Aplicativos do painel).
  /// Também vai no cabeçalho x-app-id: a chave de outro aplicativo é recusada.
  static const appId = 'notas-entrada';

  static final keyPattern = RegExp(r'^app_\d{14}_[0-9a-f]{40}$');

  String? key;
  String? companyName;
  String? keyLabel;

  /// Liberações da empresa, como a Consart mandou na última conferência.
  /// Null: sem chave, ou API antiga que não manda liberações (tudo liberado).
  Map<String, dynamic>? apps;

  bool get hasKey => key != null && key!.isNotEmpty;

  Map<String, dynamic>? get _mine =>
      apps?[appId] is Map ? Map<String, dynamic>.from(apps![appId]) : null;

  /// A Consart ainda não conhece este aplicativo (catálogo sem a entrada dele):
  /// enquanto o painel não for atualizado, o app fica liberado.
  bool get _unknownHere => apps != null && !apps!.containsKey(appId);

  /// O aplicativo está liberado para a empresa.
  bool get released {
    if (!hasKey || apps == null || _unknownHere) return true;
    final mine = _mine;
    return mine != null && mine['enabled'] == true;
  }

  /// Módulo liberado. Módulo que a Consart não mandou fica liberado.
  bool allows(String module) {
    if (!hasKey || apps == null || _unknownHere) return true;
    final mine = _mine;
    if (mine == null || mine['enabled'] != true) return false;
    final modules = mine['modules'];
    if (modules is! Map || !modules.containsKey(module)) return true;
    return modules[module] == true;
  }

  Future<void> _saveApps(Map<String, dynamic>? value) async {
    apps = value;
    final p = await SharedPreferences.getInstance();
    if (value == null) {
      await p.remove(_kApps);
    } else {
      await p.setString(_kApps, jsonEncode(value));
    }
    notifyListeners();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    key = p.getString(_kKey);
    companyName = p.getString(_kCompany);
    keyLabel = p.getString(_kLabel);
    try {
      final raw = p.getString(_kApps);
      final d = raw == null ? null : jsonDecode(raw);
      apps = d is Map<String, dynamic> ? d : null;
    } catch (_) {
      apps = null;
    }
  }

  /// Consulta a chave na API da Consart.
  Future<({String company, String label, String erpUrl, Map<String, dynamic>? apps})> _activate(
      String k) async {
    http.Response res;
    try {
      res = await http.post(Uri.parse('$consartApi/v1/apps/activate'),
          headers: {
            'x-app-key': k,
            'x-app-id': appId,
            'Accept': 'application/json'
          }).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ApiException('A Consart não respondeu. Verifique a conexão.');
    } catch (_) {
      throw ApiException('Sem conexão com a Consart. Verifique a internet.');
    }
    Map<String, dynamic> json = {};
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      if (d is Map<String, dynamic>) json = d;
    } catch (_) {}
    if (res.statusCode == 401) {
      throw ApiException('Chave inválida ou revogada.', 401);
    }
    if (res.statusCode == 403) {
      throw ApiException(
          '${json['message'] ?? 'Empresa inativa na Consart.'}', 403);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException('Erro na Consart (${res.statusCode}).', res.statusCode);
    }
    final company = json['company'] is Map ? json['company'] as Map : const {};
    final erp = json['erp'] is Map ? json['erp'] as Map : const {};
    final trade = '${company['tradeName'] ?? ''}'.trim();
    final label =
        json['key'] is Map ? '${(json['key'] as Map)['label'] ?? ''}' : '';
    return (
      company: trade.isNotEmpty ? trade : '${company['name'] ?? ''}',
      label: label,
      erpUrl: ApiService.normalizeServer('${erp['url'] ?? ''}'),
      apps: json['apps'] is Map<String, dynamic>
          ? json['apps'] as Map<String, dynamic>
          : null,
    );
  }

  /// Configura o acesso com uma chave nova. Troca o endereço do ERP (e sai da
  /// sessão se o endereço mudou).
  Future<void> configure(String rawKey) async {
    final k = rawKey.trim();
    if (!keyPattern.hasMatch(k)) {
      throw ApiException(
          'Chave em formato inválido. Ela começa com "app_" e vem da Consart.');
    }
    final r = await _activate(k);
    if (r.erpUrl.isEmpty) {
      throw ApiException(
          'Chave válida, mas a empresa ainda não tem o endereço do ERP cadastrado na Consart.');
    }
    key = k;
    companyName = r.company;
    keyLabel = r.label;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kKey, k);
    await p.setString(_kCompany, r.company);
    await p.setString(_kLabel, r.label);
    await ApiService.instance.setServer(r.erpUrl);
    await _saveApps(r.apps);
  }

  /// Confere a chave guardada (na abertura do app). Sem internet, segue com o
  /// último endereço. Chave revogada: apaga a chave e sai da sessão.
  Future<AccessCheck> recheck() async {
    if (!hasKey) return AccessCheck.none;
    try {
      final r = await _activate(key!);
      companyName = r.company;
      keyLabel = r.label;
      final p = await SharedPreferences.getInstance();
      await p.setString(_kCompany, r.company);
      await p.setString(_kLabel, r.label);
      await _saveApps(r.apps);
      if (r.erpUrl.isNotEmpty) await ApiService.instance.setServer(r.erpUrl);
      return AccessCheck.ok;
    } on ApiException catch (e) {
      if (e.status == 401 || e.status == 403) {
        await ApiService.instance.logout();
        await clear();
        return AccessCheck.revoked;
      }
      return AccessCheck.offline;
    }
  }

  /// Remove a chave deste aparelho (o endereço do ERP fica como estava).
  Future<void> clear() async {
    key = null;
    companyName = null;
    keyLabel = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kKey);
    await p.remove(_kCompany);
    await p.remove(_kLabel);
    await p.remove(_kApps);
    apps = null;
    notifyListeners();
  }
}
