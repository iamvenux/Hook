import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'api_service.dart';
import 'rota_socorrista_screen.dart';
import 'perfil_componentes.dart';
import 'perfil_socorrista_screen.dart';

// ============================================================
// MODELO DO CHAMADO
// ============================================================

class ChamadoDisponivel {
  final int id;

  final String nomeUsuario;
  final String? telefoneUsuario;
  final String? fotoUsuario;

  final String servico;

  final double distanciaKm;

  final String endereco;

  final double latitude;
  final double longitude;

  final double valorEstimado;

  final String formaPagamento;

  final String veiculo;
  final String? placaVeiculo;

  final DateTime criadoEm;

  const ChamadoDisponivel({
    required this.id,
    required this.nomeUsuario,
    this.telefoneUsuario,
    this.fotoUsuario,
    required this.servico,
    required this.distanciaKm,
    required this.endereco,
    required this.latitude,
    required this.longitude,
    required this.valorEstimado,
    required this.formaPagamento,
    required this.veiculo,
    this.placaVeiculo,
    required this.criadoEm,
  });
}

// ============================================================
// HOME SOCORRISTA
// ============================================================

class HomeSocorristaScreen extends StatefulWidget {
  const HomeSocorristaScreen({
    super.key,
  });

  @override
  State<HomeSocorristaScreen> createState() =>
      _HomeSocorristaScreenState();
}

class _HomeSocorristaScreenState
    extends State<HomeSocorristaScreen> {
  static const Color azulPrincipal =
      Color(0xFF1A7EF5);

  static const Color cinzaTexto =
      Color(0xFF8A8A8A);

  static const Color pretoPrincipal =
      Color(0xFF1A1A1A);

  static const Color cinzaFundo =
      Color(0xFFF5F5F5);

  static const Color verdeOnline =
      Color(0xFF22C55E);

  static const Color cinzaOffline =
      Color(0xFFB0B0B0);

  // ============================================================
  // ESTADOS
  // ============================================================

  bool _online = false;

  bool _carregando = false;

  bool _buscandoChamados = false;

  bool _aceitandoChamado = false;

  bool _erroBusca = false;

  int _tabIndex = 0;

  // Histórico de atendimentos (aba do meio)
  List<Map<String, dynamic>> _historico = [];
  Map<String, dynamic> _resumoHistorico = {};
  bool _carregandoHistorico = false;
  bool _erroHistorico = false;

  final List<ChamadoDisponivel> _chamados = [];

  Timer? _pollingTimer;

  // Chamados já aceitos nesta sessão: não voltam à lista nem se forem
  // cancelados depois (protótipo, sem outros motoristas).
  static final Set<int> _ocultos = <int>{};

  Position? _posicaoAtual;

  // ============================================================
  // DADOS DO MOTORISTA LOGADO
  // ============================================================

  String get _nomeSocorrista {
    return ApiService.instance.nomeUsuario ??
        'Motorista';
  }

  String get _tipoAtuacao {
    return 'Motorista';
  }

  // ============================================================
  // INIT / DISPOSE
  // ============================================================

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();

    super.dispose();
  }

  // ============================================================
  // PERMISSÃO DE LOCALIZAÇÃO
  // ============================================================

  Future<bool> _verificarPermissaoLocalizacao() async {
    final servicoAtivo =
        await Geolocator.isLocationServiceEnabled();

    if (!servicoAtivo) {
      if (!mounted) return false;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ative a localização do dispositivo.',
          ),
        ),
      );

      return false;
    }

    LocationPermission permissao =
        await Geolocator.checkPermission();

    if (permissao ==
        LocationPermission.denied) {
      permissao =
          await Geolocator.requestPermission();
    }

    if (permissao ==
            LocationPermission.denied ||
        permissao ==
            LocationPermission.deniedForever) {
      if (!mounted) return false;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Permissão de localização necessária.',
          ),
        ),
      );

      return false;
    }

    return true;
  }

  // ============================================================
  // PEGAR LOCALIZAÇÃO
  // ============================================================

  Future<Position?> _obterLocalizacao() async {
    final permitido =
        await _verificarPermissaoLocalizacao();

    if (!permitido) {
      return null;
    }

    try {
      final position =
          await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(
          accuracy:
              LocationAccuracy.high,
        ),
      );

      _posicaoAtual = position;

      return position;
    } catch (_) {
      return null;
    }
  }

  // ============================================================
  // ONLINE / OFFLINE
  // ============================================================

  Future<void> _toggleOnline(
    bool valor,
  ) async {
    if (_carregando) return;

    setState(() {
      _carregando = true;
    });

    try {
      if (valor) {
        final position =
            await _obterLocalizacao();

        if (position == null) {
          if (!mounted) return;

          setState(() {
            _carregando = false;
            _online = false;
          });

          return;
        }

        // Salva a posição inicial no banco.
        await ApiService.instance
            .atualizarLocalizacao(
          latitude:
              position.latitude,
          longitude:
              position.longitude,
        );

        // Motorista fica disponível.
        await ApiService.instance
            .atualizarDisponibilidade(
          disponivel: true,
        );

        if (!mounted) return;

        setState(() {
          _online = true;
          _carregando = false;
        });

        await _buscarChamados();

        _iniciarPolling();
      } else {
        _pollingTimer?.cancel();

        await ApiService.instance
            .atualizarDisponibilidade(
          disponivel: false,
        );

        if (!mounted) return;

        setState(() {
          _online = false;
          _carregando = false;
          _chamados.clear();
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _carregando = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.mensagem,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _carregando = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível atualizar sua disponibilidade.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // POLLING DE CHAMADOS
  // ============================================================

  void _iniciarPolling() {
    _pollingTimer?.cancel();

    _pollingTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (_online) {
          _buscarChamados(
            mostrarCarregamento: false,
          );
        }
      },
    );
  }

  // ============================================================
  // BUSCAR CHAMADOS REAIS
  // ============================================================

  Future<void> _buscarChamados({
    bool mostrarCarregamento = true,
  }) async {
    if (!_online) return;

    if (_buscandoChamados) return;

    _buscandoChamados = true;

    if (mostrarCarregamento &&
        mounted) {
      setState(() {
        _erroBusca = false;
      });
    }

    try {
      final resultado =
          await ApiService.instance
              .buscarSolicitacoes();

      if (!mounted) return;

      // Atualiza posição do motorista
      // de tempos em tempos.
      final position =
          await _obterLocalizacao();

      if (position != null) {
        try {
          await ApiService.instance
              .atualizarLocalizacao(
            latitude:
                position.latitude,
            longitude:
                position.longitude,
          );
        } catch (_) {
          // Não bloqueia a lista por erro
          // de atualização da localização.
        }
      }

      final lista =
          <ChamadoDisponivel>[];

      for (final item in resultado) {
        if (_ocultos.contains(_paraInt(item['id']))) continue;

        final clienteRaw =
            item['cliente'];

        final veiculoRaw =
            item['veiculo'];

        final cliente =
            clienteRaw is Map
                ? Map<String, dynamic>.from(
                    clienteRaw,
                  )
                : <String, dynamic>{};

        final veiculo =
            veiculoRaw is Map
                ? Map<String, dynamic>.from(
                    veiculoRaw,
                  )
                : <String, dynamic>{};

        final latitude =
            _paraDouble(
          item['latitude'],
        );

        final longitude =
            _paraDouble(
          item['longitude'],
        );

        double distanciaKm = 0;

        if (_posicaoAtual != null) {
          final distanciaMetros =
              Geolocator.distanceBetween(
            _posicaoAtual!.latitude,
            _posicaoAtual!.longitude,
            latitude,
            longitude,
          );

          distanciaKm =
              distanciaMetros / 1000;
        }

        // Protótipo: o GPS do emulador fica nos EUA, o que mostrava
        // "9.600 km" no chamado. Sem posição confiável, usamos a mesma
        // distância do trajeto simulado (3 km).
        if (!distanciaKm.isFinite ||
            distanciaKm <= 0 ||
            distanciaKm > 50) {
          distanciaKm = 3;
        }

        final marca =
            veiculo['marca']
                    ?.toString() ??
                '';

        final modelo =
            veiculo['modelo']
                    ?.toString() ??
                '';

        final veiculoTexto = [
          marca,
          modelo,
        ]
            .where(
              (valor) =>
                  valor
                      .trim()
                      .isNotEmpty,
            )
            .join(' ');

        DateTime criadoEm =
            DateTime.now();

        final dataRaw =
            item['created_at']
                ?.toString();

        if (dataRaw != null) {
          try {
            criadoEm =
                DateTime.parse(
              dataRaw.replaceFirst(
                ' ',
                'T',
              ),
            );
          } catch (_) {}
        }

        lista.add(
          ChamadoDisponivel(
            id: _paraInt(
              item['id'],
            ),
            nomeUsuario:
                cliente['nome']
                        ?.toString() ??
                    'Cliente',
            telefoneUsuario:
                cliente['telefone']
                    ?.toString(),
            fotoUsuario:
                cliente['foto_url']
                    ?.toString(),
            servico:
                item['tipo_reboque']
                        ?.toString() ??
                    'Guincho',
            distanciaKm:
                distanciaKm,
            endereco:
                item['endereco']
                        ?.toString() ??
                    '',
            latitude:
                latitude,
            longitude:
                longitude,
            valorEstimado:
                _paraDouble(
              item['valor_estimado'],
            ),
            formaPagamento:
                item['forma_pagamento']
                        ?.toString() ??
                    '',
            veiculo:
                veiculoTexto.isEmpty
                    ? 'Veículo'
                    : veiculoTexto,
            placaVeiculo:
                veiculo['placa']
                    ?.toString(),
            criadoEm:
                criadoEm,
          ),
        );
      }

      // Mais próximos primeiro.
      lista.sort(
        (a, b) =>
            a.distanciaKm.compareTo(
          b.distanciaKm,
        ),
      );

      setState(() {
        _chamados
          ..clear()
          ..addAll(lista);

        _erroBusca = false;
      });
    } on ApiException {
      if (!mounted) return;

      setState(() {
        _erroBusca = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _erroBusca = true;
      });
    } finally {
      _buscandoChamados = false;
    }
  }

  // ============================================================
  // ACEITAR CHAMADO
  // ============================================================

  Future<void> _aceitarChamado(
    ChamadoDisponivel chamado,
  ) async {
    if (_aceitandoChamado) return;

    final confirmar =
        await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape:
          const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (_) =>
          _ModalConfirmarAceite(
        chamado: chamado,
      ),
    );

    if (confirmar != true ||
        !mounted) {
      return;
    }

    setState(() {
      _aceitandoChamado = true;

      // Some da lista na hora e não volta mais.
      _ocultos.add(chamado.id);
      _chamados.removeWhere((c) => c.id == chamado.id);
    });

    try {
      // Aceita no banco.
      await ApiService.instance
          .aceitarSolicitacao(
        solicitacaoId:
            chamado.id,
      );

      // Assim que aceitar,
      // passa para a caminho.
      await ApiService.instance
          .atualizarStatus(
        solicitacaoId:
            chamado.id,
        status:
            'a_caminho',
      );

      final position =
          await _obterLocalizacao();

      // Só manda a posição real se ela fizer sentido para este chamado.
      // No emulador o GPS fica nos EUA, e isso jogava o guincho a
      // milhares de quilômetros na tela do cliente. Quando não serve,
      // quem manda a posição é a simulação da tela de rota.
      if (position != null) {
        final metros = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          chamado.latitude,
          chamado.longitude,
        );

        if (metros <= 3000) {
          await ApiService.instance
              .atualizarLocalizacao(
            latitude:
                position.latitude,
            longitude:
                position.longitude,
          );
        }
      }

      if (!mounted) return;

      _pollingTimer?.cancel();

      setState(() {
        _aceitandoChamado = false;
      });

      final coordenadaMotorista =
          position != null
              ? LatLng(
                  position.latitude,
                  position.longitude,
                )
              : LatLng(
                  chamado.latitude +
                      0.005,
                  chamado.longitude +
                      0.005,
                );

      // Usamos push (não pushReplacement) para manter esta tela
      // (HomeSocorristaScreen) na pilha de navegação. Assim, quando
      // o motorista terminar ou cancelar o atendimento em
      // RotaSocorristaScreen, o Navigator.pop(context) de lá volta
      // pra cá normalmente, em vez de não ter nada pra voltar.
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              RotaSocorristaScreen(
            chamado:
                ChamadoAceito(
              id:
                  chamado.id,
              nomeUsuario:
                  chamado.nomeUsuario,
              fotoUsuario:
                  chamado.fotoUsuario,
              servico:
                  chamado.servico,
              coordenadaUsuario:
                  LatLng(
                chamado.latitude,
                chamado.longitude,
              ),
              enderecoUsuario:
                  chamado.endereco,
              distanciaKm:
                  chamado.distanciaKm,
            ),
            coordenadaSocorrista:
                coordenadaMotorista,
          ),
        ),
      );

      // Voltamos da tela de rota (atendimento concluído ou
      // cancelado). Se o motorista ainda estiver online, retoma
      // a busca por novos chamados — sem isso ele ficava "online"
      // na tela mas nunca mais recebia chamados novos, porque o
      // timer de polling tinha sido cancelado acima e nada o
      // reiniciava.
      if (!mounted) return;

      if (_online) {
        await _buscarChamados(
          mostrarCarregamento: false,
        );

        _iniciarPolling();
      }
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _aceitandoChamado = false;
      });

      // Pode ter sido aceita por
      // outro motorista.
      await _buscarChamados(
        mostrarCarregamento: false,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            e.mensagem,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      // Falha de rede: o chamado pode voltar à lista.
      _ocultos.remove(chamado.id);

      setState(() {
        _aceitandoChamado = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível aceitar o chamado.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          cinzaFundo,
      body: SafeArea(
        child: Column(
          children: [
            // Na aba Perfil não mostramos este cabeçalho: a tela de
            // perfil já tem o seu próprio, igual ao do cliente.
            if (_tabIndex != 2) _buildHeader(),

            if (_tabIndex != 2)
              _buildToggleOnline(),

            Expanded(
              child: _tabIndex == 0
                  ? _buildListaChamados()
                  : _tabIndex == 1
                      ? _buildHistorico()
                      : PerfilSocorristaScreen(
                          nome:
                              _nomeSocorrista,
                          tipoAtuacao:
                              _tipoAtuacao,
                        ),
            ),
          ],
        ),
      ),
      bottomNavigationBar:
          _buildBottomNav(),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding:
          const EdgeInsets.fromLTRB(
        24,
        16,
        24,
        12,
      ),
      child: Row(
        children: [
          AvatarUsuario(
            nome: _nomeSocorrista,
            fotoUrl: ApiService.instance.fotoUsuario,
            tamanho: 44,
            raio: 12,
            fundo: const Color(0xFF1A7EF5),
            corTexto: Colors.white,
          ),

          const SizedBox(
            width: 12,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Olá, ${_nomeSocorrista.split(' ').first}',
                  style:
                      const TextStyle(
                    fontSize: 16,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        pretoPrincipal,
                  ),
                ),
                Text(
                  _tipoAtuacao,
                  style:
                      const TextStyle(
                    fontSize: 13,
                    color: cinzaTexto,
                  ),
                ),
              ],
            ),
          ),

        ],
      ),
    );
  }

  // ============================================================
  // TOGGLE ONLINE
  // ============================================================

  Widget _buildToggleOnline() {
    return Container(
      margin:
          const EdgeInsets.fromLTRB(
        20,
        16,
        20,
        8,
      ),
      padding:
          const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(
          16,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withValues(
              alpha: 0.05,
            ),
            blurRadius: 10,
            offset:
                const Offset(
              0,
              2,
            ),
          ),
        ],
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration:
                const Duration(
              milliseconds: 300,
            ),
            width: 10,
            height: 10,
            decoration:
                BoxDecoration(
              shape:
                  BoxShape.circle,
              color: _carregando
                  ? cinzaTexto
                  : (_online
                      ? verdeOnline
                      : cinzaOffline),
            ),
          ),

          const SizedBox(
            width: 12,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  _carregando
                      ? 'Atualizando...'
                      : (_online
                          ? 'Você está online'
                          : 'Você está offline'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight:
                        FontWeight.w700,
                    color: _online
                        ? pretoPrincipal
                        : cinzaTexto,
                  ),
                ),
                Text(
                  _online
                      ? 'Recebendo solicitações de guincho'
                      : 'Ative para receber chamados',
                  style:
                      const TextStyle(
                    fontSize: 12,
                    color:
                        cinzaTexto,
                  ),
                ),
              ],
            ),
          ),

          _carregando
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2,
                    color:
                        azulPrincipal,
                  ),
                )
              : Switch(
                  value:
                      _online,
                  onChanged:
                      _toggleOnline,
                  activeThumbColor:
                      verdeOnline,
                ),
        ],
      ),
    );
  }

  // ============================================================
  // LISTA
  // ============================================================

  Widget _buildListaChamados() {
    if (!_online) {
      return _buildEstadoVazio(
        icon:
            Icons.wifi_off_rounded,
        titulo:
            'Você está offline',
        subtitulo:
            'Ative o botão acima para\ncomeçar a receber chamados.',
      );
    }

    if (_erroBusca &&
        _chamados.isEmpty) {
      return _buildEstadoVazio(
        icon:
            Icons.cloud_off_rounded,
        titulo:
            'Erro ao buscar chamados',
        subtitulo:
            'Não foi possível consultar o servidor.\nTentaremos novamente automaticamente.',
      );
    }

    if (_chamados.isEmpty) {
      return _buildEstadoVazio(
        icon:
            Icons.search_off_rounded,
        titulo:
            'Nenhum chamado por perto',
        subtitulo:
            'Aguarde. Novas solicitações\naparecerão automaticamente.',
      );
    }

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Padding(
          padding:
              const EdgeInsets.fromLTRB(
            24,
            12,
            24,
            8,
          ),
          child: Row(
            children: [
              Text(
                '${_chamados.length} chamado${_chamados.length > 1 ? 's' : ''} disponível${_chamados.length > 1 ? 'is' : ''}',
                style:
                    const TextStyle(
                  fontSize: 14,
                  fontWeight:
                      FontWeight.w700,
                  color:
                      pretoPrincipal,
                ),
              ),

              const Spacer(),

              const Text(
                'Mais próximos primeiro',
                style:
                    TextStyle(
                  fontSize: 12,
                  color:
                      cinzaTexto,
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child:
              ListView.separated(
            padding:
                const EdgeInsets
                    .fromLTRB(
              20,
              0,
              20,
              24,
            ),
            itemCount:
                _chamados.length,
            separatorBuilder:
                (_, _) =>
                    const SizedBox(
              height: 12,
            ),
            itemBuilder:
                (_, index) {
              final chamado =
                  _chamados[index];

              return _CardChamado(
                chamado:
                    chamado,
                aceitando:
                    _aceitandoChamado,
                onAceitar: () {
                  _aceitarChamado(
                    chamado,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================
  // HISTÓRICO
  // ============================================================

  Future<void> _carregarHistorico() async {
    if (_carregandoHistorico) return;

    setState(() {
      _carregandoHistorico = true;
      _erroHistorico = false;
    });

    try {
      final dados =
          await ApiService.instance.listarHistoricoMotorista();

      if (!mounted) return;

      setState(() {
        _historico = (dados['historico'] as List)
            .cast<Map<String, dynamic>>();
        _resumoHistorico = dados['resumo'] as Map<String, dynamic>;
        _carregandoHistorico = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _carregandoHistorico = false;
        _erroHistorico = true;
      });
    }
  }

  Widget _buildHistorico() {
    if (_carregandoHistorico && _historico.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: azulPrincipal),
      );
    }

    if (_erroHistorico && _historico.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 48,
              color: cinzaTexto,
            ),
            const SizedBox(height: 12),
            const Text(
              'Não foi possível carregar',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: pretoPrincipal,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Confira sua conexão e tente de novo.',
              style: TextStyle(fontSize: 13, color: cinzaTexto),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: _carregarHistorico,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    if (_historico.isEmpty) {
      return _buildEstadoVazio(
        icon: Icons.history_rounded,
        titulo: 'Histórico de atendimentos',
        subtitulo: 'Seus chamados concluídos\naparecerão aqui.',
      );
    }

    final concluidos = _paraInt(_resumoHistorico['concluidos']);
    final total = _paraDouble(_resumoHistorico['total_recebido']);

    return RefreshIndicator(
      color: azulPrincipal,
      onRefresh: _carregarHistorico,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        itemCount: _historico.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return _resumoCard(concluidos, total);
          }

          return _cardHistorico(_historico[i - 1]);
        },
      ),
    );
  }

  Widget _resumoCard(int concluidos, double total) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [azulPrincipal, Color(0xFF1565D8)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL RECEBIDO',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD6E8FD),
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _moeda(total),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  concluidos == 1
                      ? '1 atendimento concluído'
                      : '$concluidos atendimentos concluídos',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFFD6E8FD),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.payments_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardHistorico(Map<String, dynamic> item) {
    final status = (item['status'] ?? '').toString();
    final cliente = item['cliente'] is Map
        ? Map<String, dynamic>.from(item['cliente'] as Map)
        : const <String, dynamic>{};
    final veiculo = item['veiculo'] is Map
        ? Map<String, dynamic>.from(item['veiculo'] as Map)
        : const <String, dynamic>{};

    final nomeCliente =
        (cliente['nome'] ?? 'Cliente').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarUsuario(
                nome: nomeCliente,
                fotoUrl: cliente['foto_url']?.toString(),
                tamanho: 42,
                raio: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nomeCliente,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: pretoPrincipal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _dataHora(item['created_at']?.toString()),
                      style: const TextStyle(
                        fontSize: 12,
                        color: cinzaTexto,
                      ),
                    ),
                  ],
                ),
              ),
              _chipStatus(status),
            ],
          ),
          const SizedBox(height: 12),
          _linhaInfo(
            Icons.local_shipping_outlined,
            (item['tipo_reboque'] ?? '-').toString(),
          ),
          if (veiculo.isNotEmpty)
            _linhaInfo(
              Icons.directions_car_outlined,
              '${veiculo['marca']} ${veiculo['modelo']}'
              '${veiculo['placa'] != null ? ' · ${veiculo['placa']}' : ''}',
            ),
          _linhaInfo(
            Icons.location_on_outlined,
            (item['endereco'] ?? '-').toString(),
          ),
          _linhaInfo(
            Icons.payments_outlined,
            '${item['forma_pagamento'] ?? '-'}'
            '${item['precisa_troco'] == true && item['troco_para'] != null ? ' · troco para ${_moeda(_paraDouble(item['troco_para']))}' : ''}',
          ),
          const Divider(height: 20, color: Color(0xFFEEEEEE)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Atendimento #${item['id']}',
                style: const TextStyle(
                  fontSize: 12,
                  color: cinzaTexto,
                ),
              ),
              Text(
                _moeda(_paraDouble(item['valor_estimado'])),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: pretoPrincipal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _linhaInfo(IconData icone, String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 8),
            child: Icon(icone, size: 15, color: cinzaTexto),
          ),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                fontSize: 13,
                height: 1.3,
                color: Color(0xFF4A4A4A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipStatus(String status) {
    late Color cor;
    late String rotulo;

    switch (status) {
      case 'concluido':
        cor = const Color(0xFF16A34A);
        rotulo = 'Concluído';
        break;
      case 'cancelado':
        cor = const Color(0xFFEF4444);
        rotulo = 'Cancelado';
        break;
      case 'no_local':
        cor = azulPrincipal;
        rotulo = 'No local';
        break;
      case 'em_atendimento':
        cor = azulPrincipal;
        rotulo = 'Em atendimento';
        break;
      default:
        cor = const Color(0xFFF59E0B);
        rotulo = 'A caminho';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        rotulo,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: cor,
        ),
      ),
    );
  }

  String _moeda(double valor) {
    final partes = valor.toStringAsFixed(2).split('.');
    final inteiro = partes[0];

    final buffer = StringBuffer();

    for (var i = 0; i < inteiro.length; i++) {
      if (i > 0 && (inteiro.length - i) % 3 == 0) buffer.write('.');

      buffer.write(inteiro[i]);
    }

    return 'R\$ $buffer,${partes[1]}';
  }

  /// "2026-11-16 17:18:14" -> "16/11/2026 às 17:18"
  String _dataHora(String? bruto) {
    if (bruto == null || bruto.isEmpty) return '-';

    final data = DateTime.tryParse(bruto);

    if (data == null) return bruto;

    String dois(int v) => v.toString().padLeft(2, '0');

    return '${dois(data.day)}/${dois(data.month)}/${data.year} '
        'às ${dois(data.hour)}:${dois(data.minute)}';
  }

  // ============================================================
  // ESTADO VAZIO
  // ============================================================

  Widget _buildEstadoVazio({
    required IconData icon,
    required String titulo,
    required String subtitulo,
  }) {
    return Center(
      child: Column(
        mainAxisSize:
            MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration:
                BoxDecoration(
              color: Colors.white,
              shape:
                  BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(
                    alpha: 0.06,
                  ),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 32,
              color: cinzaTexto,
            ),
          ),

          const SizedBox(
            height: 16,
          ),

          Text(
            titulo,
            style:
                const TextStyle(
              fontSize: 16,
              fontWeight:
                  FontWeight.w700,
              color:
                  pretoPrincipal,
            ),
          ),

          const SizedBox(
            height: 6,
          ),

          Text(
            subtitulo,
            textAlign:
                TextAlign.center,
            style:
                const TextStyle(
              fontSize: 14,
              color:
                  cinzaTexto,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOTTOM NAV
  // ============================================================

  Widget _buildBottomNav() {
    return Container(
      decoration:
          const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color:
                Color(
              0xFFEEEEEE,
            ),
            width: 1,
          ),
        ),
      ),
      child:
          BottomNavigationBar(
        currentIndex:
            _tabIndex,
        onTap: (i) {
          setState(() {
            _tabIndex = i;
          });

          if (i == 1) _carregarHistorico();
        },
        backgroundColor:
            Colors.white,
        selectedItemColor:
            azulPrincipal,
        unselectedItemColor:
            cinzaTexto,
        elevation: 0,
        selectedLabelStyle:
            const TextStyle(
          fontSize: 12,
          fontWeight:
              FontWeight.w600,
        ),
        unselectedLabelStyle:
            const TextStyle(
          fontSize: 12,
        ),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(
              Icons.home_outlined,
            ),
            activeIcon: Icon(
              Icons.home_rounded,
            ),
            label:
                'Chamados',
          ),
          BottomNavigationBarItem(
            icon: Icon(
              Icons.history_outlined,
            ),
            activeIcon: Icon(
              Icons.history_rounded,
            ),
            label:
                'Histórico',
          ),
          BottomNavigationBarItem(
            icon: Icon(
              Icons
                  .person_outline_rounded,
            ),
            activeIcon: Icon(
              Icons.person_rounded,
            ),
            label:
                'Perfil',
          ),
        ],
      ),
    );
  }

  // ============================================================
  // AUXILIARES
  // ============================================================

  int _paraInt(
    dynamic valor,
  ) {
    if (valor is int) {
      return valor;
    }

    return int.tryParse(
          valor?.toString() ?? '',
        ) ??
        0;
  }

  double _paraDouble(
    dynamic valor,
  ) {
    if (valor is double) {
      return valor;
    }

    if (valor is int) {
      return valor.toDouble();
    }

    return double.tryParse(
          valor?.toString() ?? '',
        ) ??
        0;
  }
}

// ============================================================
// CARD DO CHAMADO
// ============================================================

class _CardChamado
    extends StatelessWidget {
  final ChamadoDisponivel chamado;

  final VoidCallback onAceitar;

  final bool aceitando;

  static const Color azulPrincipal =
      Color(0xFF1A7EF5);

  static const Color cinzaTexto =
      Color(0xFF8A8A8A);

  static const Color pretoPrincipal =
      Color(0xFF1A1A1A);

  const _CardChamado({
    required this.chamado,
    required this.onAceitar,
    required this.aceitando,
  });

  String get _tempoAtras {
    final diff =
        DateTime.now()
            .difference(
              chamado.criadoEm,
            )
            .inMinutes;

    if (diff < 1) {
      return 'agora';
    }

    if (diff == 1) {
      return 'há 1 min';
    }

    return 'há $diff min';
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(
          16,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withValues(
              alpha: 0.05,
            ),
            blurRadius: 10,
            offset:
                const Offset(
              0,
              2,
            ),
          ),
        ],
      ),
      child: Padding(
        padding:
            const EdgeInsets.all(
          16,
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarUsuario(
                  nome: chamado.nomeUsuario,
                  fotoUrl: chamado.fotoUsuario,
                  tamanho: 42,
                  raio: 11,
                ),

                const SizedBox(
                  width: 12,
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                    children: [
                      Text(
                        chamado
                            .nomeUsuario,
                        style:
                            const TextStyle(
                          fontSize: 15,
                          fontWeight:
                              FontWeight
                                  .w700,
                          color:
                              pretoPrincipal,
                        ),
                      ),
                      Text(
                        chamado.servico,
                        style:
                            const TextStyle(
                          fontSize: 13,
                          color:
                              cinzaTexto,
                        ),
                      ),
                    ],
                  ),
                ),

                Text(
                  _tempoAtras,
                  style:
                      const TextStyle(
                    fontSize: 12,
                    color:
                        cinzaTexto,
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 12,
            ),

            const Divider(
              height: 1,
              color:
                  Color(
                0xFFF0F0F0,
              ),
            ),

            const SizedBox(
              height: 12,
            ),

            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons
                      .location_on_outlined,
                  size: 16,
                  color:
                      cinzaTexto,
                ),

                const SizedBox(
                  width: 6,
                ),

                Expanded(
                  child: Text(
                    chamado.endereco,
                    style:
                        const TextStyle(
                      fontSize: 13,
                      color:
                          cinzaTexto,
                    ),
                  ),
                ),

                const SizedBox(
                  width: 8,
                ),

                Container(
                  padding:
                      const EdgeInsets
                          .symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration:
                      BoxDecoration(
                    color:
                        const Color(
                      0xFFF0F7FF,
                    ),
                    borderRadius:
                        BorderRadius
                            .circular(
                      20,
                    ),
                  ),
                  child: Text(
                    '${chamado.distanciaKm.toStringAsFixed(1)} km',
                    style:
                        const TextStyle(
                      fontSize: 12,
                      fontWeight:
                          FontWeight
                              .w700,
                      color:
                          azulPrincipal,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 10,
            ),

            Row(
              children: [
                const Icon(
                  Icons
                      .directions_car_outlined,
                  size: 16,
                  color:
                      cinzaTexto,
                ),

                const SizedBox(
                  width: 6,
                ),

                Expanded(
                  child: Text(
                    chamado
                            .placaVeiculo !=
                        null
                        ? '${chamado.veiculo} • ${chamado.placaVeiculo}'
                        : chamado
                            .veiculo,
                    style:
                        const TextStyle(
                      fontSize: 13,
                      color:
                          cinzaTexto,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 10,
            ),

            Row(
              children: [
                Text(
                  chamado
                      .formaPagamento,
                  style:
                      const TextStyle(
                    fontSize: 12,
                    color:
                        cinzaTexto,
                  ),
                ),

                const Spacer(),

                Text(
                  'R\$ ${chamado.valorEstimado.toStringAsFixed(2).replaceAll('.', ',')}',
                  style:
                      const TextStyle(
                    fontSize: 15,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        pretoPrincipal,
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 14,
            ),

            SizedBox(
              width: double.infinity,
              height: 44,
              child:
                  ElevatedButton(
                onPressed:
                    aceitando
                        ? null
                        : onAceitar,
                style:
                    ElevatedButton
                        .styleFrom(
                  backgroundColor:
                      azulPrincipal,
                  foregroundColor:
                      Colors.white,
                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius
                            .circular(
                      10,
                    ),
                  ),
                  elevation: 0,
                ),
                child: aceitando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child:
                            CircularProgressIndicator(
                          color:
                              Colors.white,
                          strokeWidth:
                              2,
                        ),
                      )
                    : const Text(
                        'Aceitar chamado',
                        style:
                            TextStyle(
                          fontSize: 14,
                          fontWeight:
                              FontWeight
                                  .w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// MODAL DE CONFIRMAÇÃO
// ============================================================

class _ModalConfirmarAceite
    extends StatelessWidget {
  final ChamadoDisponivel chamado;

  static const Color azulPrincipal =
      Color(0xFF1A7EF5);

  static const Color cinzaTexto =
      Color(0xFF8A8A8A);

  static const Color pretoPrincipal =
      Color(0xFF1A1A1A);

  const _ModalConfirmarAceite({
    required this.chamado,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(
        24,
        20,
        24,
        36,
      ),
      child: Column(
        mainAxisSize:
            MainAxisSize.min,
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xFFE0E0E0,
                ),
                borderRadius:
                    BorderRadius
                        .circular(
                  2,
                ),
              ),
            ),
          ),

          const SizedBox(
            height: 20,
          ),

          const Text(
            'Confirmar aceite',
            style:
                TextStyle(
              fontSize: 20,
              fontWeight:
                  FontWeight.bold,
              color:
                  pretoPrincipal,
            ),
          ),

          const SizedBox(
            height: 4,
          ),

          const Text(
            'Ao aceitar, você se compromete a atender este chamado.',
            style:
                TextStyle(
              fontSize: 14,
              color:
                  cinzaTexto,
            ),
          ),

          const SizedBox(
            height: 20,
          ),

          Container(
            padding:
                const EdgeInsets.all(
              16,
            ),
            decoration:
                BoxDecoration(
              color:
                  const Color(
                0xFFF5F5F5,
              ),
              borderRadius:
                  BorderRadius.circular(
                12,
              ),
            ),
            child: Column(
              children: [
                _buildLinha(
                  Icons
                      .person_outline_rounded,
                  'Usuário',
                  chamado
                      .nomeUsuario,
                ),

                const SizedBox(
                  height: 10,
                ),

                _buildLinha(
                  Icons
                      .local_shipping_outlined,
                  'Serviço',
                  chamado.servico,
                ),

                const SizedBox(
                  height: 10,
                ),

                _buildLinha(
                  Icons
                      .location_on_outlined,
                  'Local',
                  chamado.endereco,
                ),

                const SizedBox(
                  height: 10,
                ),

                _buildLinha(
                  Icons
                      .directions_car_outlined,
                  'Distância',
                  '${chamado.distanciaKm.toStringAsFixed(1)} km de você',
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 24,
          ),

          Row(
            children: [
              Expanded(
                child:
                    OutlinedButton(
                  onPressed: () {
                    Navigator.pop(
                      context,
                      false,
                    );
                  },
                  style:
                      OutlinedButton
                          .styleFrom(
                    foregroundColor:
                        cinzaTexto,
                    side:
                        const BorderSide(
                      color:
                          Color(
                        0xFFDDDDDD,
                      ),
                    ),
                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius
                              .circular(
                        10,
                      ),
                    ),
                    padding:
                        const EdgeInsets
                            .symmetric(
                      vertical: 14,
                    ),
                  ),
                  child:
                      const Text(
                    'Cancelar',
                    style:
                        TextStyle(
                      fontWeight:
                          FontWeight
                              .w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(
                width: 12,
              ),

              Expanded(
                flex: 2,
                child:
                    ElevatedButton(
                  onPressed: () {
                    Navigator.pop(
                      context,
                      true,
                    );
                  },
                  style:
                      ElevatedButton
                          .styleFrom(
                    backgroundColor:
                        azulPrincipal,
                    foregroundColor:
                        Colors.white,
                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius
                              .circular(
                        10,
                      ),
                    ),
                    elevation: 0,
                    padding:
                        const EdgeInsets
                            .symmetric(
                      vertical: 14,
                    ),
                  ),
                  child:
                      const Text(
                    'Confirmar aceite',
                    style:
                        TextStyle(
                      fontWeight:
                          FontWeight
                              .w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLinha(
    IconData icon,
    String label,
    String valor,
  ) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: cinzaTexto,
        ),

        const SizedBox(
          width: 8,
        ),

        Text(
          '$label: ',
          style:
              const TextStyle(
            fontSize: 13,
            color:
                cinzaTexto,
            fontWeight:
                FontWeight.w500,
          ),
        ),

        Expanded(
          child: Text(
            valor,
            style:
                const TextStyle(
              fontSize: 13,
              color:
                  pretoPrincipal,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}