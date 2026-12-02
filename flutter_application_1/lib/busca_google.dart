import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'busca_endereco.dart' show ResultadoEndereco;
import 'config_google.dart';

class BuscaGoogle {
  BuscaGoogle._();

  static const Duration _tempoLimite = Duration(seconds: 8);

  static const double _raioMetros = 30000;

  static bool _novaIndisponivel = false;
  static bool _legadaIndisponivel = false;

  static bool get temChave =>
      chaveGoogle.isNotEmpty && chaveGoogle.startsWith('AIza');

  static Future<List<ResultadoEndereco>?> buscar(
    String consulta, {
    ({double lat, double lng})? perto,
  }) async {
    final texto = consulta.trim();

    if (texto.isEmpty || !temChave) return null;

    if (!_novaIndisponivel) {
      final r = await _apiNova(texto, perto);

      if (r != null) return r;
    }

    if (!_legadaIndisponivel) {
      final r = await _apiLegada(texto, perto);

      if (r != null) return r;
    }

    return null;
  }

  static Future<List<ResultadoEndereco>?> _apiNova(
    String texto,
    ({double lat, double lng})? perto,
  ) async {
    try {
      final corpo = <String, dynamic>{
        'textQuery': texto,
        'languageCode': 'pt-BR',
        'regionCode': 'BR',
        'maxResultCount': 8,
        if (perto != null)
          'locationBias': {
            'circle': {
              'center': {
                'latitude': perto.lat,
                'longitude': perto.lng,
              },
              'radius': _raioMetros,
            },
          },
      };

      final resposta = await http
          .post(
            Uri.parse('https://places.googleapis.com/v1/places:searchText'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': chaveGoogle,
              'X-Goog-FieldMask':
                  'places.displayName,places.formattedAddress,places.location',
            },
            body: jsonEncode(corpo),
          )
          .timeout(_tempoLimite);

      if (resposta.statusCode != 200) {
        debugPrint(
          'Hook: Places API (New) recusou (${resposta.statusCode}). '
          'Confira se ela está ativada no Google Cloud e se a chave '
          'não está restrita a "Apps Android".',
        );

        _novaIndisponivel = true;

        return null;
      }

      final dados = jsonDecode(resposta.body);

      if (dados is! Map || dados['places'] is! List) {

        return <ResultadoEndereco>[];
      }

      final lista = <ResultadoEndereco>[];

      for (final p in dados['places'] as List) {
        if (p is! Map) continue;

        final local = p['location'];

        if (local is! Map) continue;

        final lat = (local['latitude'] as num?)?.toDouble();
        final lng = (local['longitude'] as num?)?.toDouble();

        if (lat == null || lng == null) continue;

        final nome = p['displayName'] is Map
            ? (p['displayName']['text'] ?? '').toString()
            : '';

        lista.add(
          montarResultado(
            nome: nome,
            formatado: (p['formattedAddress'] ?? '').toString(),
            lat: lat,
            lng: lng,
          ),
        );
      }

      return lista;
    } catch (e) {
      debugPrint('Hook: falha na Places API (New): $e');

      return null;
    }
  }

  static Future<List<ResultadoEndereco>?> _apiLegada(
    String texto,
    ({double lat, double lng})? perto,
  ) async {
    try {
      final params = <String, String>{
        'query': texto,
        'language': 'pt-BR',
        'region': 'br',
        'key': chaveGoogle,
        if (perto != null) 'location': '${perto.lat},${perto.lng}',
        if (perto != null) 'radius': _raioMetros.toStringAsFixed(0),
      };

      final uri = Uri.https(
        'maps.googleapis.com',
        '/maps/api/place/textsearch/json',
        params,
      );

      final resposta = await http.get(uri).timeout(_tempoLimite);

      if (resposta.statusCode != 200) return null;

      final dados = jsonDecode(resposta.body);

      if (dados is! Map) return null;

      final status = (dados['status'] ?? '').toString();

      if (status == 'ZERO_RESULTS') return <ResultadoEndereco>[];

      if (status != 'OK') {
        debugPrint(
          'Hook: Places legada respondeu $status '
          '(${dados['error_message'] ?? 'sem detalhes'}).',
        );

        if (status == 'REQUEST_DENIED') _legadaIndisponivel = true;

        return null;
      }

      final resultados = dados['results'];

      if (resultados is! List) return <ResultadoEndereco>[];

      final lista = <ResultadoEndereco>[];

      for (final r in resultados) {
        if (r is! Map) continue;

        final geo = r['geometry'];
        final local = geo is Map ? geo['location'] : null;

        if (local is! Map) continue;

        final lat = (local['lat'] as num?)?.toDouble();
        final lng = (local['lng'] as num?)?.toDouble();

        if (lat == null || lng == null) continue;

        lista.add(
          montarResultado(
            nome: (r['name'] ?? '').toString(),
            formatado: (r['formatted_address'] ?? '').toString(),
            lat: lat,
            lng: lng,
          ),
        );
      }

      return lista;
    } catch (e) {
      debugPrint('Hook: falha na Places legada: $e');

      return null;
    }
  }

  @visibleForTesting
  static ResultadoEndereco montarResultado({
    required String nome,
    required String formatado,
    required double lat,
    required double lng,
  }) {
    var f = formatado.trim();

    f = f.replaceAll(RegExp(r',\s*(Brasil|Brazil)\s*$'), '');
    f = f.replaceAll(RegExp(r',\s*\d{5}-?\d{3}'), '');

    final partes = f
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    var titulo = partes.isNotEmpty ? partes.first : nome;
    var bairro = '';
    var cidadeUf = partes.length > 1 ? partes.last : '';

    if (partes.length > 2) {
      final meio = partes[1];

      final m = RegExp(r'^(\d+[A-Za-z]?)\s*-\s*(.+)$').firstMatch(meio);

      if (m != null) {
        titulo = '$titulo, ${m.group(1)}';
        bairro = m.group(2)!.trim();
      } else {
        bairro = meio;
      }
    }

    final mTitulo = RegExp(r'^(.+?)\s*-\s*(.+)$').firstMatch(titulo);

    if (mTitulo != null && bairro.isEmpty) {
      titulo = mTitulo.group(1)!.trim();
      bairro = mTitulo.group(2)!.trim();
    }

    final primeiraPalavra =
        nome.isEmpty ? '' : nome.split(' ').first.toLowerCase();

    final ruaTemNome = primeiraPalavra.isNotEmpty &&
        titulo.toLowerCase().contains(primeiraPalavra);

    var rua = '';

    if (nome.isNotEmpty && !ruaTemNome) {
      rua = titulo;
      titulo = nome;
    }

    final subtitulo = [rua, bairro, cidadeUf]
        .where((e) => e.isNotEmpty)
        .join(', ');

    final cidade = cidadeUf.split(' - ').first.trim();

    final endereco = [
      rua.isEmpty ? titulo : '$titulo ($rua)',
      bairro,
      cidade,
    ].where((e) => e.isNotEmpty).join(', ');

    return ResultadoEndereco(
      titulo: titulo,
      subtitulo: subtitulo.isEmpty ? f : subtitulo,
      endereco: endereco.isEmpty ? f : endereco,
      lat: lat,
      lng: lng,
    );
  }
}
