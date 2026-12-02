import 'package:flutter/material.dart';

import 'ajuda_suporte_screen.dart';
import 'api_service.dart';
import 'avaliacoes_screen.dart';
import 'configuracoes_screen.dart';
import 'editar_perfil_screen.dart';
import 'main.dart' show LoginScreen;
import 'perfil_componentes.dart';

class PerfilSocorristaScreen extends StatefulWidget {
  final String nome;
  final String tipoAtuacao;

  const PerfilSocorristaScreen({
    super.key,
    required this.nome,
    required this.tipoAtuacao,
  });

  @override
  State<PerfilSocorristaScreen> createState() =>
      _PerfilSocorristaScreenState();
}

class _PerfilSocorristaScreenState extends State<PerfilSocorristaScreen> {
  void _sair() {
    ApiService.instance.logout();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _abrirEdicaoPerfil() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EditarPerfilScreen()),
    );

    if (mounted) setState(() {});
  }

  void _abrirAjuda() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AjudaSuporteScreen(motorista: true),
      ),
    );
  }

  void _abrirConfiguracoes() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ConfiguracoesScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = ApiService.instance;
    final nomeApi = api.nomeUsuario?.trim();
    final nome = (nomeApi == null || nomeApi.isEmpty) ? widget.nome : nomeApi;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        children: [
          PerfilCabecalho(
            nome: nome,
            fotoUrl: ApiService.instance.fotoUsuario,
            linhas: [
              widget.tipoAtuacao,
              api.emailUsuario ?? '',
              formatarTelefone(api.telefoneUsuario),
            ],
            onEditar: _abrirEdicaoPerfil,
          ),
          PerfilOpcao(
            icone: Icons.person_outline_rounded,
            titulo: 'Meus dados',
            onTap: _abrirEdicaoPerfil,
          ),
          PerfilOpcao(
            icone: Icons.star_outline_rounded,
            titulo: 'Avaliações',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AvaliacoesScreen()),
            ),
          ),
          PerfilOpcao(
            icone: Icons.help_outline_rounded,
            titulo: 'Ajuda e suporte',
            onTap: _abrirAjuda,
          ),
          PerfilOpcao(
            icone: Icons.settings_outlined,
            titulo: 'Configurações',
            onTap: _abrirConfiguracoes,
          ),
          PerfilOpcao(
            icone: Icons.logout_rounded,
            titulo: 'Sair',
            perigo: true,
            onTap: _sair,
          ),
        ],
      ),
    );
  }
}
