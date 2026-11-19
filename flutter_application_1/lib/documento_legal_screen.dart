import 'package:flutter/material.dart';

const Color _azul = Color(0xFF1A7EF5);
const Color _azulClaro = Color(0xFFE8F2FE);
const Color _preto = Color(0xFF1A1A1A);
const Color _cinzaTexto = Color(0xFF8A8A8A);
const Color _corpo = Color(0xFF4A4A4A);

/// Contato de exemplo (trocar pelos reais se o app for publicado).
const String _emailContato = 'suporte@hook.app.br';

const String _atualizadoEm = 'novembro de 2026';

class _Secao {
  final String titulo;
  final List<String> paragrafos;

  const _Secao(this.titulo, this.paragrafos);
}

/// Termos de uso e Política de privacidade.
/// A mesma tela serve para o cliente e para o motorista.
class DocumentoLegalScreen extends StatelessWidget {
  /// false = Termos de uso | true = Política de privacidade
  final bool privacidade;

  const DocumentoLegalScreen({super.key, this.privacidade = false});

  @override
  Widget build(BuildContext context) {
    final secoes = privacidade ? _privacidade : _termos;

    final titulo =
        privacidade ? 'Política de privacidade' : 'Termos de uso';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: _preto),
        title: Text(
          titulo,
          style: const TextStyle(
            color: _preto,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: _preto,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Hook · Atualizado em $_atualizadoEm',
              style: TextStyle(fontSize: 13, color: _cinzaTexto),
            ),
            const SizedBox(height: 16),

            // Deixa claro que é material de demonstração, não um
            // documento jurídico válido.
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _azulClaro,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: _azul, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Texto de exemplo, escrito para a demonstração do '
                      'Hook, um protótipo acadêmico. Não tem valor '
                      'jurídico e deve ser revisto por um advogado antes '
                      'de qualquer uso real.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: Color(0xFF1A4F8A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            for (var i = 0; i < secoes.length; i++) ...[
              Text(
                '${i + 1}. ${secoes[i].titulo}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _preto,
                ),
              ),
              const SizedBox(height: 6),
              for (final p in secoes[i].paragrafos) ...[
                Text(
                  p,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: _corpo,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 14),
            ],

            const Divider(color: Color(0xFFEEEEEE)),
            const SizedBox(height: 12),
            const Text(
              'Dúvidas sobre este documento? Fale com a gente em '
              '$_emailContato.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: _cinzaTexto,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==============================================================
// TERMOS DE USO
// ==============================================================

const List<_Secao> _termos = [
  _Secao('Sobre o Hook', [
    'O Hook é um aplicativo que conecta pessoas que precisam de '
        'reboque a motoristas de guincho que atendem na região. O Hook '
        'organiza esse encontro: quem executa o serviço é o motorista '
        'parceiro.',
    'Ao criar uma conta e usar o aplicativo, você concorda com estes '
        'termos. Se não concordar, não use o serviço.',
  ]),
  _Secao('Quem pode usar', [
    'É preciso ter 18 anos ou mais e informar dados verdadeiros no '
        'cadastro. Para pedir um reboque, você deve ser o responsável '
        'pelo veículo ou ter autorização de quem é.',
  ]),
  _Secao('Sua conta', [
    'A conta é pessoal. Você é responsável pelo que acontece nela e '
        'por manter a senha em sigilo. Avise a gente se achar que '
        'alguém está usando a sua conta.',
    'Você pode corrigir seus dados em Perfil e excluir a conta em '
        'Configurações, quando quiser.',
  ]),
  _Secao('Como funciona o atendimento', [
    'Você informa o ponto de encontro, o veículo e o tipo de reboque. '
        'O pedido é enviado aos motoristas disponíveis mais próximos, e '
        'o primeiro que aceitar realiza o atendimento.',
    'O aplicativo mostra o nome, a foto e a placa do motorista, além '
        'da posição dele no mapa. Confira esses dados antes de entregar '
        'o veículo.',
    'O tempo de chegada mostrado é uma estimativa e pode mudar por '
        'trânsito, clima ou condições da via.',
  ]),
  _Secao('Valores e pagamento', [
    'O valor é calculado pelo tipo de reboque e pela distância do '
        'trajeto, e aparece antes de você confirmar o pedido.',
    'O pagamento é feito direto ao motorista, em Pix ou dinheiro, '
        'conforme você escolher no pedido. Se precisar de troco, '
        'informe o valor na hora de pedir.',
  ]),
  _Secao('Cancelamento', [
    'Você pode cancelar o pedido pelo aplicativo enquanto o '
        'atendimento não tiver começado. O motorista também pode '
        'cancelar se não conseguir atender, e nesse caso você pode '
        'pedir novamente.',
  ]),
  _Secao('O que esperamos de você', [
    'Use o aplicativo de boa-fé: não faça pedidos falsos, não informe '
        'endereços inexistentes e trate os motoristas com respeito.',
    'Não use o Hook para transportar carga irregular, veículo furtado '
        'ou qualquer coisa proibida por lei.',
  ]),
  _Secao('O que esperamos do motorista parceiro', [
    'O motorista deve manter em dia a habilitação, os documentos do '
        'guincho e as condições de segurança do veículo, além de '
        'cumprir o atendimento que aceitou.',
    'O motorista é responsável pelo serviço que presta, incluindo o '
        'cuidado com o veículo rebocado.',
  ]),
  _Secao('Limites da nossa responsabilidade', [
    'O Hook não executa o reboque e não responde por danos causados '
        'durante o serviço, que são de responsabilidade de quem o '
        'realizou.',
    'Também não garantimos que haverá motorista disponível a qualquer '
        'hora ou lugar, nem que o aplicativo funcione sem interrupções, '
        'já que ele depende de internet, GPS e serviços de mapas.',
  ]),
  _Secao('Avaliações e conteúdo', [
    'Depois do atendimento, cliente e motorista podem se avaliar. '
        'Escreva com honestidade e sem ofensas: podemos remover '
        'avaliações abusivas.',
    'A marca, o nome e o layout do Hook são nossos. O conteúdo que '
        'você envia continua seu, e você nos autoriza a usá-lo apenas '
        'para operar o serviço.',
  ]),
  _Secao('Suspensão da conta', [
    'Podemos suspender ou encerrar uma conta que descumpra estes '
        'termos, use dados falsos ou coloque alguém em risco.',
  ]),
  _Secao('Mudanças nestes termos', [
    'Podemos atualizar este texto para acompanhar mudanças no '
        'serviço. Quando isso acontecer, avisaremos no aplicativo. '
        'Continuar usando o Hook significa aceitar a versão nova.',
  ]),
  _Secao('Lei aplicável', [
    'Estes termos seguem as leis brasileiras, incluindo o Código de '
        'Defesa do Consumidor.',
  ]),
];

// ==============================================================
// POLÍTICA DE PRIVACIDADE
// ==============================================================

const List<_Secao> _privacidade = [
  _Secao('Resumo', [
    'Coletamos o mínimo necessário para o reboque chegar até você: '
        'quem você é, como falar com você, onde você está e os dados do '
        'atendimento. Não vendemos seus dados.',
  ]),
  _Secao('Dados que coletamos', [
    'No cadastro: nome, e-mail, telefone, senha (guardada de forma '
        'criptografada) e, no caso do motorista, a placa e o tipo do '
        'guincho.',
    'No uso do aplicativo: localização, endereço do ponto de '
        'encontro, dados do seu veículo, forma de pagamento escolhida, '
        'mensagens do chat do atendimento, avaliações e a foto de '
        'perfil, se você enviar uma.',
  ]),
  _Secao('Para que usamos', [
    'Para encontrar o motorista mais próximo, calcular o valor e a '
        'rota, permitir o acompanhamento em tempo real, manter seu '
        'histórico de atendimentos e dar suporte quando você precisar.',
  ]),
  _Secao('Localização', [
    'A localização é usada enquanto você pede ou realiza um '
        'atendimento, para mostrar o ponto de encontro e acompanhar o '
        'guincho no mapa.',
    'Você pode negar ou revogar a permissão de localização nas '
        'configurações do seu aparelho. Sem ela, é preciso informar o '
        'endereço na mão e algumas partes do app deixam de funcionar.',
  ]),
  _Secao('Com quem compartilhamos', [
    'Com a outra parte do atendimento: o cliente vê o nome, a foto e '
        'a placa do motorista; o motorista vê o nome, a foto, o '
        'endereço e o veículo do cliente. É o mínimo para o serviço '
        'acontecer com segurança.',
    'Com serviços que fazem o app funcionar, como o Google Maps e o '
        'Google Places, usados para mostrar o mapa e buscar endereços.',
    'Com autoridades, quando a lei exigir.',
    'Não vendemos nem alugamos seus dados para publicidade.',
  ]),
  _Secao('Segurança', [
    'A senha é guardada com criptografia e nunca aparece em tela ou '
        'em e-mail. A troca de e-mail exige um código enviado ao novo '
        'endereço. Mesmo assim, nenhum sistema é totalmente imune, e '
        'por isso recomendamos uma senha que você não use em outros '
        'serviços.',
  ]),
  _Secao('Por quanto tempo guardamos', [
    'Os dados da conta ficam guardados enquanto ela existir. O '
        'histórico de atendimentos é mantido para consulta das duas '
        'partes e para obrigações legais e fiscais, mesmo depois da '
        'exclusão da conta, mas sem os seus dados pessoais.',
  ]),
  _Secao('Seus direitos', [
    'Pela Lei Geral de Proteção de Dados (LGPD), você pode saber '
        'quais dados temos sobre você, corrigi-los, pedir uma cópia e '
        'pedir a exclusão.',
    'No próprio app: em Perfil você corrige seus dados e a foto; em '
        'Configurações você exclui a conta. Ao excluir, seus dados '
        'pessoais são apagados, o acesso é encerrado e o histórico '
        'segue apenas de forma anônima, para a outra parte do '
        'atendimento.',
  ]),
  _Secao('Menores de idade', [
    'O Hook é para maiores de 18 anos. Não coletamos dados de '
        'crianças e adolescentes de propósito. Se isso acontecer, '
        'apagaremos assim que soubermos.',
  ]),
  _Secao('Mudanças nesta política', [
    'Se mudarmos a forma de tratar os dados, atualizaremos este texto '
        'e avisaremos no aplicativo.',
  ]),
  _Secao('Como falar com a gente', [
    'Para exercer seus direitos ou tirar dúvidas sobre privacidade, '
        'escreva para $_emailContato. Respondemos em até 15 dias.',
  ]),
];
