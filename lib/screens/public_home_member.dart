part of 'public_home.dart';

// ─────────────── Blocos de quem entrou (Início da área logada) ───────────────
//
// O Início de quem está logado é a própria página da igreja. Por cima dela
// entram agenda, avisos e aniversariantes (todos os membros) e as escalas do
// Louvor (só para quem tem o módulo liberado).

class _MemberData {
  _MemberData(this.events, this.avisos, this.aniv, this.escalas);
  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> avisos;
  final List<Map<String, dynamic>> aniv;
  final List<Map<String, dynamic>> escalas;
}

Future<T> _safe<T>(Future<T> f, T fallback) async {
  try {
    return await f;
  } catch (_) {
    return fallback;
  }
}

Future<_MemberData> _loadMember(AppUser u) async {
  final since =
      DateTime.now().subtract(const Duration(hours: 2)).toUtc().toIso8601String();
  final r = await Future.wait<List>([
    _safe<List>(
        _db
            .from('church_events')
            .select()
            .gte('starts_at', since)
            .order('starts_at')
            .limit(4),
        []),
    _safe<List>(
        _db
            .from('announcements')
            .select('title,body,tag,created_at')
            .order('created_at', ascending: false)
            .limit(3),
        []),
    _safe<List>(
        _db
            .from('profiles')
            .select('name,birthday,avatar_url')
            .not('birthday', 'is', null),
        []),
    u.can(Feature.louvor) ? _safe<List>(loadSchedules(), []) : Future.value([]),
  ]);
  final m = DateTime.now().month;
  final aniv = List<Map<String, dynamic>>.from(r[2])
      .where((p) => DateTime.parse(p['birthday'] as String).month == m)
      .toList()
    ..sort((a, b) => DateTime.parse(a['birthday'] as String)
        .day
        .compareTo(DateTime.parse(b['birthday'] as String).day));
  final limit = DateTime.now().subtract(const Duration(hours: 3));
  final esc = List<Map<String, dynamic>>.from(r[3])
      .where((s) => DateTime.parse(s['starts_at'] as String).toLocal().isAfter(limit))
      .take(3)
      .toList();
  return _MemberData(
    List<Map<String, dynamic>>.from(r[0]),
    List<Map<String, dynamic>>.from(r[1]),
    aniv,
    esc,
  );
}

/// Área do membro: desktop em colunas, celular empilhado.
class _MemberArea extends StatelessWidget {
  const _MemberArea({required this.user, this.onOpen, required this.desk});
  final AppUser user;
  final ValueChanged<Feature?>? onOpen;
  final bool desk;

  void _go(BuildContext c, Feature f, String title, Widget fallback) {
    if (onOpen != null && user.can(f)) {
      onOpen!(f);
    } else {
      _openSub(c, title, fallback);
    }
  }

  @override
  Widget build(BuildContext context) => _Async<_MemberData>(
        load: () => _loadMember(user),
        builder: (c, d) => desk ? _desk(c, d) : _mobile(c, d),
      );

  // ── desktop ──
  Widget _desk(BuildContext c, _MemberData d) {
    final louvor = user.can(Feature.louvor);
    final first = user.name.split(' ').first;
    final cols = <Widget>[
      if (louvor)
        _MemberCol(
          title: 'Suas escalas',
          action: 'Louvor',
          onAction: onOpen == null ? null : () => onOpen!(Feature.louvor),
          children: d.escalas.isEmpty
              ? [const _MemberEmpty('Nenhuma escala marcada.')]
              : [for (final s in d.escalas) _EscalaLine(s: s, onTap: () => onOpen?.call(Feature.louvor))],
        ),
      _MemberCol(
        title: 'Avisos',
        action: user.can(Feature.avisos) ? 'Ver todos' : null,
        onAction: () => onOpen?.call(Feature.avisos),
        children: d.avisos.isEmpty
            ? [const _MemberEmpty('Nenhum aviso por enquanto.')]
            : [for (final a in d.avisos) _AvisoLine(a: a)],
      ),
      _MemberCol(
        title: 'Aniversariantes de ${mesesLongo[DateTime.now().month - 1].toLowerCase()}',
        children: d.aniv.isEmpty
            ? [const _MemberEmpty('Ninguém faz aniversário este mês.')]
            : [
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final p in d.aniv) _BdayChip(p: p),
                  ]),
                ),
              ],
      ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _DeskHeading('Paz do Senhor, $first'),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < cols.length; i++) ...[
          if (i > 0) const SizedBox(width: 40),
          Expanded(child: cols[i]),
        ],
      ]),
      const SizedBox(height: 96),
      _DeskEventsView(
        list: d.events,
        onAction: () => _go(c, Feature.agenda, 'Eventos', const _EventosList()),
        action: user.can(Feature.agenda) ? 'Ver agenda' : 'Agenda completa',
      ),
    ]);
  }

  // ── celular / tablet ──
  Widget _mobile(BuildContext c, _MemberData d) {
    final t = Theme.of(c).textTheme;
    Widget more(String label, VoidCallback onTap) => TextButton(
        style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: AppColors.primary),
        onPressed: onTap,
        child: Text(label));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d.events.isNotEmpty) ...[
        SectionTitle('Próximos encontros',
            trailing: more('Ver agenda',
                () => _go(c, Feature.agenda, 'Eventos', const _EventosList()))),
        for (final e in d.events) _EventTile(e: e),
      ],
      if (user.can(Feature.louvor)) ...[
        SectionTitle('Suas escalas',
            trailing: onOpen == null
                ? null
                : more('Louvor', () => onOpen!(Feature.louvor))),
        if (d.escalas.isEmpty)
          Text('Nenhuma escala marcada.',
              style: t.bodyMedium?.copyWith(color: AppColors.mutedForeground))
        else
          GlassCard(
            child: Column(children: [
              for (var i = 0; i < d.escalas.length; i++) ...[
                if (i > 0) Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _EscalaLine(
                      s: d.escalas[i],
                      dense: true,
                      onTap: () => onOpen?.call(Feature.louvor)),
                ),
              ],
            ]),
          ),
      ],
      SectionTitle('Avisos',
          trailing: user.can(Feature.avisos) && onOpen != null
              ? more('Ver todos', () => onOpen!(Feature.avisos))
              : null),
      if (d.avisos.isEmpty)
        Text('Nenhum aviso por enquanto.',
            style: t.bodyMedium?.copyWith(color: AppColors.mutedForeground))
      else
        for (final a in d.avisos)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _AvisoLine(a: a, dense: true),
              ),
            ),
          ),
      SectionTitle(
          'Aniversariantes de ${mesesLongo[DateTime.now().month - 1].toLowerCase()}'),
      if (d.aniv.isEmpty)
        Text('Ninguém faz aniversário este mês.',
            style: t.bodyMedium?.copyWith(color: AppColors.mutedForeground))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in d.aniv) _BdayChip(p: p),
        ]),
    ]);
  }
}

class _MemberCol extends StatelessWidget {
  const _MemberCol(
      {required this.title, required this.children, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
                border: Border(
                    bottom: BorderSide(color: AppColors.siteInk, width: 2))),
            child: Row(children: [
              Expanded(
                child: Text(title,
                    style: siteFont(28, FontWeight.w700, height: 1.05)),
              ),
              if (action != null && onAction != null)
                _ArrowLink(label: action!, onTap: onAction!),
            ]),
          ),
          ...children,
        ],
      );
}

class _MemberEmpty extends StatelessWidget {
  const _MemberEmpty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(text,
            style: TextStyle(fontSize: 15, color: AppColors.mutedForeground)),
      );
}

class _EscalaLine extends StatelessWidget {
  const _EscalaLine({required this.s, this.onTap, this.dense = false});
  final Map<String, dynamic> s;
  final VoidCallback? onTap;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    final d = DateTime.parse(s['starts_at'] as String).toLocal();
    final me = myMembership(s);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: dense ? 12 : 16),
        decoration: dense
            ? null
            : BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(children: [
          DateBlock(d, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s['title']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${relDay(d)} · ${two(d.hour)}h${two(d.minute)}',
                  style: TextStyle(fontSize: 14, color: AppColors.mutedForeground)),
            ]),
          ),
          if (me != null) statusPill('${me['status'] ?? 'pendente'}'),
        ]),
      ),
    );
  }
}

class _AvisoLine extends StatelessWidget {
  const _AvisoLine({required this.a, this.dense = false});
  final Map<String, dynamic> a;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    final d = DateTime.parse(a['created_at'] as String).toLocal();
    final body = (a['body'] as String?) ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: dense
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Pill('${a['tag'] ?? 'Geral'}',
              fg: AppColors.primary, bg: AppColors.primarySoft, dense: true),
          const Spacer(),
          Text(ago(d),
              style: TextStyle(fontSize: 13, color: AppColors.mutedForeground)),
        ]),
        const SizedBox(height: 8),
        Text('${a['title'] ?? ''}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14, height: 1.45, color: AppColors.secondary)),
        ],
      ]),
    );
  }
}

class _BdayChip extends StatelessWidget {
  const _BdayChip({required this.p});
  final Map<String, dynamic> p;
  @override
  Widget build(BuildContext context) {
    final name = '${p['name'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Avatar(name: name, url: p['avatar_url'] as String?, size: 30),
        const SizedBox(width: 8),
        Text(name.split(' ').first, style: const TextStyle(fontSize: 15)),
        const SizedBox(width: 8),
        Text('${DateTime.parse(p['birthday'] as String).day}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
