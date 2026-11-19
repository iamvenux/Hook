import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

/// Endereço que o usuário salvou com um apelido (Casa, Trabalho...).
class EnderecoSalvo {
  final String id;
  final String apelido;

  /// 'casa', 'trabalho' ou 'outro'
  final String tipo;
  final String endereco;
  final double lat;
  final double lng;

  const EnderecoSalvo({
    required this.id,
    required this.apelido,
    required this.tipo,
    required this.endereco,
    required this.lat,
    required this.lng,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'apelido': apelido,
        'tipo': tipo,
        'endereco': endereco,
        'lat': lat,
        'lng': lng,
      };

  factory EnderecoSalvo.fromJson(Map<String, dynamic> json) {
    return EnderecoSalvo(
      id: json['id'].toString(),
      apelido: (json['apelido'] ?? '').toString(),
      tipo: (json['tipo'] ?? 'outro').toString(),
      endereco: (json['endereco'] ?? '').toString(),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
    );
  }
}

/// Endereço usado recentemente como ponto de encontro.
class EnderecoRecente {
  final String endereco;
  final double lat;
  final double lng;

  const EnderecoRecente({
    required this.endereco,
    required this.lat,
    required this.lng,
  });

  Map<String, dynamic> toJson() => {
        'endereco': endereco,
        'lat': lat,
        'lng': lng,
      };

  factory EnderecoRecente.fromJson(Map<String, dynamic> json) {
    return EnderecoRecente(
      endereco: (json['endereco'] ?? '').toString(),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
    );
  }
}

/// Endereços SALVOS: guardados no banco de dados do servidor, por conta.
/// Assim eles aparecem de novo em qualquer sessão (ou aparelho), e não
/// somem quando o app é reinstalado ou os dados do app são limpos.
///
/// Uma cópia fica também no aparelho (shared_preferences), só para a
/// tela não ficar vazia se abrir sem internet; o servidor é quem manda.
///
/// Os RECENTES continuam só no aparelho (não precisam ir ao servidor).
class EnderecosStore {
  EnderecosStore._();

  static const int _maxRecentes = 8;

  static String get _usuario =>
      (ApiService.instance.usuarioId ?? 0).toString();

  static String get _chaveSalvos => 'enderecos_salvos_$_usuario';
  static String get _chaveRecentes => 'enderecos_recentes_$_usuario';

  // ------------------------------------------------------------
  // SALVOS (servidor, com cache local de reserva)
  // ------------------------------------------------------------

  static Future<List<EnderecoSalvo>> listarSalvos() async {
    try {
      final lista = await ApiService.instance.listarEnderecosSalvos();

      final resultado = lista
          .map((e) => EnderecoSalvo(
                id: e['id'].toString(),
                apelido: (e['apelido'] ?? '').toString(),
                tipo: (e['tipo'] ?? 'outro').toString(),
                endereco: (e['endereco'] ?? '').toString(),
                lat: (e['lat'] as num).toDouble(),
                lng: (e['lng'] as num).toDouble(),
              ))
          .toList();

      await _gravarCache(resultado);

      return resultado;
    } catch (e) {
      debugPrint('Hook: sem servidor para endereços salvos, usando cache: $e');

      return _lerCache();
    }
  }

  static Future<List<EnderecoSalvo>> _lerCache() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto = prefs.getString(_chaveSalvos);

    if (bruto == null || bruto.isEmpty) return [];

    try {
      final lista = jsonDecode(bruto) as List;

      return lista
          .map((e) => EnderecoSalvo.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _gravarCache(List<EnderecoSalvo> lista) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _chaveSalvos,
      jsonEncode(lista.map((e) => e.toJson()).toList()),
    );
  }

  /// Adiciona ou atualiza (pelo id) no servidor. "Casa" e "Trabalho" são
  /// únicos: salvar um novo substitui o anterior do mesmo tipo.
  static Future<void> salvar(EnderecoSalvo novo) async {
    try {
      final idFinal = await ApiService.instance.salvarEnderecoSalvo(
        id: novo.id,
        apelido: novo.apelido,
        tipo: novo.tipo,
        endereco: novo.endereco,
        lat: novo.lat,
        lng: novo.lng,
      );

      final salvo = EnderecoSalvo(
        id: idFinal,
        apelido: novo.apelido,
        tipo: novo.tipo,
        endereco: novo.endereco,
        lat: novo.lat,
        lng: novo.lng,
      );

      final cache = await _lerCache();

      cache.removeWhere((e) =>
          e.id == salvo.id ||
          e.id == novo.id ||
          (salvo.tipo != 'outro' && e.tipo == salvo.tipo));

      cache.add(salvo);

      await _gravarCache(cache);
    } catch (e) {
      debugPrint('Hook: não foi possível salvar o endereço no servidor: $e');

      // Sem servidor agora: guarda só no aparelho, para não perder o
      // que a pessoa digitou. Na próxima vez com internet, o servidor
      // volta a ser a fonte de verdade.
      final cache = await _lerCache();

      cache.removeWhere((e) =>
          e.id == novo.id ||
          (novo.tipo != 'outro' && e.tipo == novo.tipo));

      cache.add(novo);

      await _gravarCache(cache);
    }
  }

  static Future<void> remover(String id) async {
    try {
      await ApiService.instance.removerEnderecoSalvo(id);
    } catch (e) {
      debugPrint('Hook: não foi possível remover o endereço no servidor: $e');
    }

    final cache = await _lerCache();

    cache.removeWhere((e) => e.id == id);

    await _gravarCache(cache);
  }

  // ------------------------------------------------------------
  // RECENTES (só no aparelho)
  // ------------------------------------------------------------

  static Future<List<EnderecoRecente>> listarRecentes() async {
    final prefs = await SharedPreferences.getInstance();
    final bruto = prefs.getString(_chaveRecentes);

    if (bruto == null || bruto.isEmpty) return [];

    try {
      final lista = jsonDecode(bruto) as List;

      return lista
          .map((e) => EnderecoRecente.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> registrarRecente(
    String endereco,
    double lat,
    double lng,
  ) async {
    final texto = endereco.trim();

    if (texto.isEmpty ||
        texto == 'Buscando endereço...' ||
        texto == 'Endereço não encontrado') {
      return;
    }

    final lista = await listarRecentes();

    lista.removeWhere((e) => e.endereco == texto);

    lista.insert(
      0,
      EnderecoRecente(endereco: texto, lat: lat, lng: lng),
    );

    if (lista.length > _maxRecentes) {
      lista.removeRange(_maxRecentes, lista.length);
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _chaveRecentes,
      jsonEncode(lista.map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> limparRecentes() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_chaveRecentes);
  }
}
