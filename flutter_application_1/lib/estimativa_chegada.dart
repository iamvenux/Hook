const double velocidadeEstimadaKmH = 40;

int minutosParaChegar(double km) {
  if (!km.isFinite || km <= 0) return 1;

  final m = (km / velocidadeEstimadaKmH * 60).ceil();

  return m < 1 ? 1 : m;
}

String tempoChegadaTexto(double km) => '${minutosParaChegar(km)} min';

String distanciaChegadaTexto(double km) {
  final v = (km.isFinite && km > 0) ? km : 0.0;

  return '${v.toStringAsFixed(1).replaceAll('.', ',')} km';
}
