import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/section.dart';
import '../widgets/ui.dart';

const _nomes = [
  'Gênesis', 'Êxodo', 'Levítico', 'Números', 'Deuteronômio', 'Josué', 'Juízes',
  'Rute', '1 Samuel', '2 Samuel', '1 Reis', '2 Reis', '1 Crônicas',
  '2 Crônicas', 'Esdras', 'Neemias', 'Ester', 'Jó', 'Salmos', 'Provérbios',
  'Eclesiastes', 'Cantares', 'Isaías', 'Jeremias', 'Lamentações', 'Ezequiel',
  'Daniel', 'Oseias', 'Joel', 'Amós', 'Obadias', 'Jonas', 'Miqueias', 'Naum',
  'Habacuque', 'Sofonias', 'Ageu', 'Zacarias', 'Malaquias', 'Mateus', 'Marcos',
  'Lucas', 'João', 'Atos', 'Romanos', '1 Coríntios', '2 Coríntios', 'Gálatas',
  'Efésios', 'Filipenses', 'Colossenses', '1 Tessalonicenses',
  '2 Tessalonicenses', '1 Timóteo', '2 Timóteo', 'Tito', 'Filemom', 'Hebreus',
  'Tiago', '1 Pedro', '2 Pedro', '1 João', '2 João', '3 João', 'Judas',
  'Apocalipse',
];

const _abrevs = [
  'Gn', 'Êx', 'Lv', 'Nm', 'Dt', 'Js', 'Jz', 'Rt', '1Sm', '2Sm', '1Rs', '2Rs',
  '1Cr', '2Cr', 'Ed', 'Ne', 'Et', 'Jó', 'Sl', 'Pv', 'Ec', 'Ct', 'Is', 'Jr',
  'Lm', 'Ez', 'Dn', 'Os', 'Jl', 'Am', 'Ob', 'Jn', 'Mq', 'Na', 'Hc', 'Sf',
  'Ag', 'Zc', 'Ml', 'Mt', 'Mc', 'Lc', 'Jo', 'At', 'Rm', '1Co', '2Co', 'Gl',
  'Ef', 'Fp', 'Cl', '1Ts', '2Ts', '1Tm', '2Tm', 'Tt', 'Fm', 'Hb', 'Tg',
  '1Pe', '2Pe', '1Jo', '2Jo', '3Jo', 'Jd', 'Ap',
];

/// Grupos tradicionais dos livros: (nome, primeiro índice, último índice).
const _grupos = [
  ('Pentateuco', 0, 4),
  ('Históricos', 5, 16),
  ('Poéticos', 17, 21),
  ('Profetas maiores', 22, 26),
  ('Profetas menores', 27, 38),
  ('Evangelhos', 39, 42),
  ('Histórico', 43, 43),
  ('Cartas de Paulo', 44, 56),
  ('Cartas gerais', 57, 64),
  ('Profecia', 65, 65),
];

String _grupoDe(int book) =>
    _grupos.firstWhere((g) => book >= g.$2 && book <= g.$3).$1;

const _acentos = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'ê': 'e',
  'è': 'e', 'í': 'i', 'î': 'i', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c',
};

/// Minúsculas e sem acentos, para buscar "joao" e achar "João".
String _norm(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(_acentos[ch] ?? ch);
  }
  return b.toString();
}

final _nomesN = [for (final n in _nomes) _norm(n).replaceAll(' ', '')];
// "Jo" sem acento é João; Jó só casa quando digitado com acento (ver _Ref).
final _abrevsN = [for (var i = 0; i < 66; i++) i == 17 ? 'jó' : _norm(_abrevs[i])];

/// Versões disponíveis no app (JSON em assets/, formato thiagobodruk/biblia).
enum BibleVersion {
  nvi('NVI', 'Nova Versão Internacional', 'assets/biblia_nvi.json'),
  ara('ARA', 'Almeida Revista e Atualizada', 'assets/biblia_ara.json'),
  kja('KJA', 'King James Atualizada', 'assets/biblia_kja.json'),
  arc('ARC', 'Almeida Revista e Corrigida', 'assets/biblia_arc.json');

  const BibleVersion(this.sigla, this.nome, this.asset);
  final String sigla;
  final String nome;
  final String asset;
}

class _Bible {
  _Bible(this.books);
  final List<List<List<String>>> books; // livro -> capítulo -> versículos
  static final _cache = <BibleVersion, Future<_Bible>>{};
  static Future<_Bible> load(BibleVersion v) =>
      _cache[v] ??= _parse(v).catchError((Object e) {
        _cache.remove(v);
        throw e;
      });
  static Future<_Bible> _parse(BibleVersion v) async {
    var txt = await rootBundle.loadString(v.asset);
    if (txt.startsWith('﻿')) txt = txt.substring(1); // BOM
    final raw = jsonDecode(txt) as List;
    return _Bible([
      for (final b in raw)
        [
          for (final c in (b['chapters'] as List))
            [for (final v in (c as List)) v as String]
        ]
    ]);
  }
}

/// Referência digitada na busca, como "Jo 3:16", "1 co 13" ou "salmos 23".
class _Ref {
  const _Ref(this.book, this.chap, this.verse);
  final int book;
  final int? chap; // 0-based
  final int? verse; // 0-based

  static final _re = RegExp(r'^([1-3]?)\s*([a-z]+)\s*(?:(\d+)(?:\s*[:.,]\s*(\d+))?)?$');

  static _Ref? parse(String raw, _Bible b) {
    final q = _norm(raw.trim());
    final m = _re.firstMatch(q);
    if (m == null) return null;
    final key = '${m[1]}${m[2]}';
    int? book;
    // "jó" com acento é Jó; "jo" sem acento é João (abreviação mais comum).
    if (raw.trim().toLowerCase().startsWith('jó')) book = 17;
    if (book == null) {
      final i = _abrevsN.indexOf(key);
      if (i != -1) book = i;
    }
    if (book == null && key.length >= 2) {
      final i = _nomesN.indexWhere((n) => n.startsWith(key));
      if (i >= 0) book = i;
    }
    if (book == null) return null;
    int? chap = m[3] == null ? null : int.parse(m[3]!) - 1;
    int? verse = m[4] == null ? null : int.parse(m[4]!) - 1;
    if (chap != null && (chap < 0 || chap >= b.books[book].length)) return null;
    if (verse != null &&
        (verse < 0 || verse >= b.books[book][chap!].length)) {
      verse = null;
    }
    return _Ref(book, chap, verse);
  }

  String get label => [
        _nomes[book],
        if (chap != null) ' ${chap! + 1}',
        if (verse != null) ':${verse! + 1}',
      ].join();
}

/// Bíblia dentro do app, com troca de versão (NVI / ARA / KJA / ARC).
class BibliaScreen extends StatefulWidget {
  const BibliaScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<BibliaScreen> createState() => _BibliaScreenState();
}

class _BibliaScreenState extends State<BibliaScreen> {
  BibleVersion _ver = BibleVersion.nvi;
  late Future<_Bible> _f = _Bible.load(_ver);
  int? _book;
  int? _chap;
  int? _verse; // versículo em destaque (vindo da busca)
  int _testament = 0; // 0 = Antigo, 1 = Novo
  (int, int)? _last; // último capítulo lido
  double _size = 17;
  final _q = TextEditingController();
  final _scroll = ScrollController();
  final _verseKey = GlobalKey();
  String _query = '';
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      _prefs = p;
      if (!mounted) return;
      final s = p.getDouble('bible_size');
      final lb = p.getInt('bible_last_book');
      final lc = p.getInt('bible_last_chap');
      setState(() {
        if (s != null) _size = s;
        if (lb != null && lc != null) {
          _last = (lb, lc);
          _testament = lb >= 39 ? 1 : 0;
        }
      });
      final v = BibleVersion.values
          .where((e) => e.name == p.getString('bible_version'))
          .firstOrNull;
      if (v != null && v != _ver) _setVersion(v, save: false);
    });
  }

  @override
  void dispose() {
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _setSize(double v) {
    setState(() => _size = v.clamp(14, 28));
    _prefs?.setDouble('bible_size', _size);
  }

  void _setVersion(BibleVersion v, {bool save = true}) {
    setState(() {
      _ver = v;
      _f = _Bible.load(v);
    });
    if (save) _prefs?.setString('bible_version', v.name);
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Abre um livro, um capítulo ou um versículo.
  void _open(int book, [int? chap, int? verse]) {
    setState(() {
      _book = book;
      _chap = chap;
      _verse = verse;
      _testament = book >= 39 ? 1 : 0;
      if (chap != null) {
        _last = (book, chap);
        _prefs?.setInt('bible_last_book', book);
        _prefs?.setInt('bible_last_chap', chap);
      }
    });
    _q.clear();
    _query = '';
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _verseKey.currentContext;
      if (verse != null && ctx != null) {
        Scrollable.ensureVisible(ctx,
            alignment: .25, duration: const Duration(milliseconds: 300));
      } else {
        _toTop();
      }
    });
  }

  Widget _versionPicker() => PopupMenuButton<BibleVersion>(
        tooltip: 'Trocar versão',
        initialValue: _ver,
        onSelected: _setVersion,
        itemBuilder: (_) => [
          for (final v in BibleVersion.values)
            PopupMenuItem(
                value: v,
                child: Text('${v.sigla} · ${v.nome}',
                    style: TextStyle(
                        fontWeight:
                            v == _ver ? FontWeight.w800 : FontWeight.w400))),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_ver.sigla,
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: AppColors.primary)),
            Icon(Icons.arrow_drop_down, color: AppColors.primary),
          ]),
        ),
      );

  void _back() {
    if (_chap != null) {
      setState(() {
        _chap = null;
        _verse = null;
      });
    } else if (_book != null) {
      setState(() => _book = null);
    } else {
      Navigator.of(context).pop();
    }
    _toTop();
  }

  @override
  Widget build(BuildContext context) {
    final pad = hPad(context);
    return PopScope(
      canPop: _book == null && _query.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_query.isNotEmpty) {
            _q.clear();
            setState(() => _query = '');
          } else {
            _back();
          }
        }
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: FutureBuilder<_Bible>(
            future: _f,
            builder: (c, s) {
              if (s.hasError) {
                return const ErrorState(message: 'Não foi possível abrir a Bíblia.');
              }
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final b = s.data!;
              return ListView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(pad, 0, pad, 40),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      if (!(widget.embedded && _book == null))
                        TextButton.icon(
                            onPressed: _back,
                            icon: const Icon(Icons.arrow_back, size: 18),
                            label: Text(_book == null
                                ? 'Voltar'
                                : _chap == null
                                    ? 'Livros'
                                    : _nomes[_book!])),
                      const Spacer(),
                      _versionPicker(),
                      if (_chap != null) ...[
                        IconButton(
                            tooltip: 'Diminuir letra',
                            onPressed: () => _setSize(_size - 1),
                            icon: const Icon(Icons.text_decrease)),
                        IconButton(
                            tooltip: 'Aumentar letra',
                            onPressed: () => _setSize(_size + 1),
                            icon: const Icon(Icons.text_increase)),
                      ],
                    ]),
                  ),
                  if (_chap != null)
                    _reader(b)
                  else if (_book != null)
                    _chapters(b)
                  else
                    _books(b),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Livros

  int _cols(double w) => w >= 900 ? 4 : (w >= 560 ? 3 : 2);

  Widget _bookGrid(_Bible b, List<int> ids) => LayoutBuilder(builder: (c, k) {
        final n = _cols(k.maxWidth);
        const gap = 8.0;
        final w = (k.maxWidth - gap * (n - 1)) / n;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final i in ids)
            SizedBox(width: w, child: _BookTile(index: i, chapters: b.books[i].length,
                current: _last?.$1 == i, onTap: () => _open(i))),
        ]);
      });

  Widget _books(_Bible b) {
    final t = Theme.of(context).textTheme;
    final q = _query.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeader(title: 'Bíblia', subtitle: '${_ver.nome} (${_ver.sigla})'),
      TextField(
        controller: _q,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Livro, referência (Jo 3:16) ou palavra',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpar busca',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _q.clear();
                    setState(() => _query = '');
                  }),
        ),
        onChanged: (v) => setState(() => _query = v),
        onSubmitted: (v) {
          final r = _Ref.parse(v, b);
          if (r != null) _open(r.book, r.chap, r.verse);
        },
      ),
      if (q.isNotEmpty)
        ..._search(b, q, t)
      else ...[
        if (_last != null) ...[
          const SizedBox(height: 16),
          _continueCard(t),
        ],
        const SizedBox(height: 20),
        SegTabs(
          labels: const ['Antigo Testamento', 'Novo Testamento'],
          index: _testament,
          onChanged: (i) => setState(() => _testament = i),
        ),
        for (final g in _grupos)
          if ((g.$2 >= 39) == (_testament == 1)) ...[
            _GroupLabel(g.$1, g.$3 - g.$2 + 1),
            _bookGrid(b, [for (var i = g.$2; i <= g.$3; i++) i]),
          ],
      ],
    ]);
  }

  Widget _continueCard(TextTheme t) {
    final (bk, ch) = _last!;
    return GlassCard(
      onTap: () => _open(bk, ch),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.bookmark_outline, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Continuar lendo',
                  style: t.labelMedium
                      ?.copyWith(color: AppColors.mutedForeground)),
              const SizedBox(height: 2),
              Text('${_nomes[bk]} ${ch + 1}',
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ),
          Icon(Icons.chevron_right, color: AppColors.primary),
        ]),
      ),
    );
  }

  List<Widget> _search(_Bible b, String q, TextTheme t) {
    final out = <Widget>[];
    final ref = _Ref.parse(q, b);
    final nq = _norm(q).replaceAll(' ', '');

    // 1) Referência direta: "Jo 3:16", "Sl 23", "1 co 13".
    if (ref != null && ref.chap != null) {
      out.add(const SizedBox(height: 12));
      out.add(_ResultTile(
        icon: Icons.arrow_forward,
        title: 'Ir para ${ref.label}',
        subtitle: ref.verse != null
            ? b.books[ref.book][ref.chap!][ref.verse!]
            : '${b.books[ref.book][ref.chap!].length} versículos',
        onTap: () => _open(ref.book, ref.chap, ref.verse),
      ));
    }

    // 2) Livros cujo nome ou abreviação combinam.
    final books = [
      for (var i = 0; i < 66; i++)
        if (_nomesN[i].contains(nq) || _abrevsN[i] == nq ||
            (ref != null && ref.book == i))
          i
    ];
    if (books.isNotEmpty && nq.isNotEmpty) {
      out.add(_GroupLabel('Livros', books.length));
      out.add(_bookGrid(b, books));
    }

    // 3) Versículos que contêm a palavra (a partir de 3 letras).
    if (_norm(q).length >= 3 && ref?.chap == null) {
      final nw = _norm(q);
      final hits = <Widget>[];
      for (var bi = 0; bi < b.books.length && hits.length < 40; bi++) {
        for (var ci = 0; ci < b.books[bi].length && hits.length < 40; ci++) {
          final vs = b.books[bi][ci];
          for (var vi = 0; vi < vs.length && hits.length < 40; vi++) {
            if (_norm(vs[vi]).contains(nw)) {
              hits.add(_ResultTile(
                title: '${_nomes[bi]} ${ci + 1}:${vi + 1}',
                subtitle: vs[vi],
                onTap: () => _open(bi, ci, vi),
              ));
            }
          }
        }
      }
      if (hits.isNotEmpty) {
        out.add(_GroupLabel(
            hits.length >= 40 ? 'Versículos (primeiros 40)' : 'Versículos',
            hits.length));
        for (final h in hits) {
          out.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: h));
        }
      }
    }

    if (out.isEmpty) {
      return [
        const SizedBox(height: 16),
        const EmptyState(
          icon: Icons.search_off,
          title: 'Nada encontrado',
          message: 'Tente o nome do livro (ex.: Salmos), uma referência '
              '(ex.: Jo 3:16) ou outra palavra.',
        ),
      ];
    }
    return out;
  }

  // ------------------------------------------------------------- Capítulos

  Widget _chapterGrid(_Bible b, int book, {required VoidCallback? Function(int) onTap}) {
    final n = b.books[book].length;
    return LayoutBuilder(builder: (c, k) {
      final cols = (k.maxWidth / 64).floor().clamp(5, 12);
      const gap = 8.0;
      final w = (k.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (var i = 0; i < n; i++)
          SizedBox(
            width: w,
            height: 48,
            child: _last == (book, i) || _chap == i && _book == book
                ? FilledButton(
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: onTap(i),
                    child: Text('${i + 1}'))
                : OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: onTap(i),
                    child: Text('${i + 1}'),
                  ),
          ),
      ]);
    });
  }

  Widget _chapters(_Bible b) {
    final n = b.books[_book!].length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeader(
          title: _nomes[_book!],
          subtitle: '${_grupoDe(_book!)} · $n ${n == 1 ? 'capítulo' : 'capítulos'}'),
      if (n == 1)
        FilledButton.icon(
            onPressed: () => _open(_book!, 0),
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('Ler'))
      else
        _chapterGrid(b, _book!, onTap: (i) => () => _open(_book!, i)),
    ]);
  }

  void _pickChapter(_Bible b) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_nomes[_book!],
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              TextButton.icon(
                style: TextButton.styleFrom(
                    alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _book = null;
                    _chap = null;
                    _verse = null;
                  });
                  _toTop();
                },
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('Trocar de livro'),
              ),
              const SizedBox(height: 8),
              _chapterGrid(b, _book!, onTap: (i) => () {
                    Navigator.pop(ctx);
                    _open(_book!, i);
                  }),
            ]),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Leitura

  Widget _reader(_Bible b) {
    final t = Theme.of(context).textTheme;
    final vs = b.books[_book!][_chap!];
    final hasPrev = _chap! > 0 || _book! > 0;
    final hasNext = _chap! < b.books[_book!].length - 1 || _book! < 65;
    void step(int d) {
      var bk = _book!, ch = _chap! + d;
      if (ch < 0) {
        bk--;
        ch = b.books[bk].length - 1;
      } else if (ch >= b.books[bk].length) {
        bk++;
        ch = 0;
      }
      _open(bk, ch);
    }

    String label(int bk, int ch) => '${_abrevs[bk]} ${ch + 1}';
    final prev = !hasPrev
        ? ''
        : _chap! > 0
            ? label(_book!, _chap! - 1)
            : label(_book! - 1, b.books[_book! - 1].length - 1);
    final next = !hasNext
        ? ''
        : _chap! < b.books[_book!].length - 1
            ? label(_book!, _chap! + 1)
            : label(_book! + 1, 0);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            label: 'Escolher capítulo',
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _pickChapter(b),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text('${_nomes[_book!]} ${_chap! + 1}',
                        style: t.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800, letterSpacing: -.4)),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more, color: AppColors.primary),
                ]),
              ),
            ),
          ),
        ),
      ),
      for (var i = 0; i < vs.length; i++)
        Container(
          key: i == _verse ? _verseKey : null,
          margin: const EdgeInsets.only(bottom: 10),
          padding: i == _verse
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
              : EdgeInsets.zero,
          decoration: i == _verse
              ? BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10))
              : null,
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: '${i + 1}  ',
                style: TextStyle(
                    fontSize: _size * .7,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary)),
            TextSpan(text: vs[i]),
          ]), style: t.bodyLarge?.copyWith(fontSize: _size, height: 1.55)),
        ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            child: OutlinedButton.icon(
                onPressed: hasPrev ? () => step(-1) : null,
                icon: const Icon(Icons.chevron_left),
                label: Text(hasPrev ? prev : 'Anterior'))),
        const SizedBox(width: 10),
        Expanded(
            child: FilledButton.icon(
                onPressed: hasNext ? () => step(1) : null,
                icon: const Icon(Icons.chevron_right),
                label: Text(hasNext ? next : 'Próximo'))),
      ]),
    ]);
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text, this.count);
  final String text;
  final int count;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
      child: Row(children: [
        Text(text,
            style: t.titleSmall?.copyWith(
                fontWeight: FontWeight.w800, color: AppColors.secondary)),
        const SizedBox(width: 8),
        Text('$count',
            style: t.labelMedium?.copyWith(color: AppColors.mutedForeground)),
      ]),
    );
  }
}

class _BookTile extends StatelessWidget {
  const _BookTile(
      {required this.index,
      required this.chapters,
      required this.onTap,
      this.current = false});
  final int index;
  final int chapters;
  final VoidCallback onTap;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
            color: current ? AppColors.primary : AppColors.border,
            width: current ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10)),
              child: Text(_abrevs[index],
                  style: t.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800, color: AppColors.primary)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_nomes[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text('$chapters cap.',
                    style: t.labelSmall
                        ?.copyWith(color: AppColors.mutedForeground)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile(
      {required this.title, required this.subtitle, required this.onTap, this.icon});
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return GlassCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: t.labelLarge?.copyWith(
                      color: AppColors.primary, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium),
            ]),
          ),
          if (icon != null) ...[
            const SizedBox(width: 8),
            Icon(icon, color: AppColors.primary),
          ],
        ]),
      ),
    );
  }
}
