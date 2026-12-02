import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class RotaOsrm {
  final List<LatLng> pontos;
  final int duracaoSegundos;

  const RotaOsrm(this.pontos, this.duracaoSegundos);
}

Future<RotaOsrm?> buscarRotaPorRuas(
  LatLng origem,
  LatLng destino, {
  Duration tempoLimite = const Duration(seconds: 10),
}) async {
  const hosts = [
    'https://router.project-osrm.org',
    'https://routing.openstreetmap.de/routed-car',
  ];

  for (final host in hosts) {
    final url = Uri.parse(
      '$host/route/v1/driving/'
      '${origem.longitude},${origem.latitude};'
      '${destino.longitude},${destino.latitude}'
      '?overview=full&geometries=polyline',
    );

    try {
      final resposta = await http.get(url).timeout(tempoLimite);

      if (resposta.statusCode != 200) {
        debugPrint('Hook: $host recusou a rota (${resposta.statusCode}).');

        continue;
      }

      final dados = json.decode(resposta.body) as Map<String, dynamic>;

      if (dados['code'] != 'Ok') {
        debugPrint('Hook: $host respondeu ${dados['code']}.');

        continue;
      }

      final rotas = dados['routes'];

      if (rotas is! List || rotas.isEmpty) continue;

      final pontos = decodePolyline(rotas[0]['geometry'] as String);

      if (pontos.length < 2) continue;

      final duracao = (rotas[0]['duration'] as num?)?.toInt() ?? 0;

      return RotaOsrm(pontos, duracao);
    } catch (e) {
      debugPrint('Hook: $host não respondeu ($e); tentando outro servidor.');
    }
  }

  return null;
}

List<LatLng> decodePolyline(String encoded) {
  final result = <LatLng>[];

  int index = 0, lat = 0, lng = 0;

  while (index < encoded.length) {
    int shift = 0, result0 = 0, b;

    do {
      b = encoded.codeUnitAt(index++) - 63;
      result0 |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);

    lat += (result0 & 1) != 0 ? ~(result0 >> 1) : (result0 >> 1);
    shift = 0;
    result0 = 0;

    do {
      b = encoded.codeUnitAt(index++) - 63;
      result0 |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);

    lng += (result0 & 1) != 0 ? ~(result0 >> 1) : (result0 >> 1);

    result.add(LatLng(lat / 1e5, lng / 1e5));
  }

  return result;
}
