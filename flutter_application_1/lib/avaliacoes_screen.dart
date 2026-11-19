import 'package:flutter/material.dart';

import 'api_service.dart';

const Color _azul = Color(0xFF1A7EF5);
const Color _azulClaro = Color(0xFFE8F2FE);
const Color _preto = Color(0xFF1A1A1A);
const Color _cinzaTexto = Color(0xFF8A8A8A);
const Color _estrela = Color(0xFFF5B301);

/// Nota geral recebida + avaliações que a própria pessoa deu.
/// Por privacidade, não mostra quem avaliou nem o que escreveram sobre ela.
class AvaliacoesScreen extends StatefulWidget {
  const AvaliacoesScreen({super.key});

  @override
  State<AvaliacoesScreen> createState() => _AvaliacoesScreenState();
}

class _AvaliacoesScreenState extends State<AvaliacoesScreen> {
  bool _carregando = true;
  String? _erro;
  double? _media;
  int _total = 0;
  List<Map<String, dynamic>> _dadas = [];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      final d = await ApiService.instance.listarAvaliacoes();
      final rec = d['recebidas'] as Map<String, dynamic>;

      if (!mounted) return;

      setState(() {
        _media = (rec['media'] as num?)?.toDouble();
        _total = (rec['total'] as num?)?.toInt() ?? 0;
        _dadas = (d['dadas'] as List).cast<Map<String, dynamic>>();
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _erro = 'Não foi possível carregar as avaliações.';
        _carregando = false;
      });
    }
  }

  String _data(dynamic v) {
    final d = DateTime.tryParse((v ?? '').toString());

    if (d == null) return '';

    String dois(int n) => n.toString().padLeft(2, '0');

    return '${dois(d.day)}/${dois(d.month)}/${d.year}';
  }

  Widget _estrelas(num nota, {double tamanho = 18}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= nota.round()
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
            size: tamanho,
            color: _estrela,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: _preto),
        title: const Text(
          'Avaliações',
          style: TextStyle(color: _preto, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: _carregando
            ? const Center(child: CircularProgressIndicator())
            : _erro != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_erro!,
                            style: const TextStyle(color: _cinzaTexto)),
                        TextButton(
                          onPressed: _carregar,
                          child: const Text('Tentar de novo'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _carregar,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        _buildNotaGeral(),
                        const SizedBox(height: 26),
                        const Text(
                          'Avaliações que você deu',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _preto,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (_dadas.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Você ainda não avaliou nenhum atendimento.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _cinzaTexto),
                            ),
                          )
                        else
                          for (final a in _dadas) _buildItem(a),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildNotaGeral() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _azulClaro,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Text(
            'Sua nota geral',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _azul,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _media == null ? '—' : _media!.toStringAsFixed(1),
            style: const TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.bold,
              color: _preto,
              letterSpacing: -1,
            ),
          ),
          if (_media != null) _estrelas(_media!, tamanho: 22),
          const SizedBox(height: 6),
          Text(
            _total == 0
                ? 'Você ainda não recebeu avaliações.'
                : _total == 1
                    ? 'Baseada em 1 avaliação recebida'
                    : 'Baseada em $_total avaliações recebidas',
            style: const TextStyle(fontSize: 12.5, color: _cinzaTexto),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(Map<String, dynamic> a) {
    final nota = (a['nota'] as num?)?.toInt() ?? 0;
    final comentario = (a['comentario'] ?? '').toString().trim();
    final nome = (a['avaliado_nome'] ?? '').toString().trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFEEEEEE)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (nome.isNotEmpty) ...[
            Text(
              'Para $nome',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _preto,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              _estrelas(nota),
              const Spacer(),
              Text(
                _data(a['created_at']),
                style: const TextStyle(fontSize: 12, color: _cinzaTexto),
              ),
            ],
          ),
          if (comentario.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comentario,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Color(0xFF4A4A4A),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
