/// Estimativa de chegada usada pelas DUAS telas (cliente e motorista),
/// para elas sempre mostrarem o mesmo tempo e a mesma distância.
///
/// Regra de três em cima do trajeto que falta: tempo = km ÷ velocidade.
/// Sempre em minutos, nunca em segundos, mesmo que o carro se mova a
/// cada segundo.
const double velocidadeEstimadaKmH = 40;

/// Minutos (inteiros, no mínimo 1) para percorrer [km].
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
