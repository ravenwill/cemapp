part of 'public_home.dart';

// ─────────────────────────── Home do site ───────────────────────────
//
// Uma estrutura só para desktop e celular (abaixo de 1024px as seções
// empilham). Estrutura de site de igreja: barra, hero decorado em largura
// total, faixa "Venha nos visitar"
// em tinta, próximos eventos, notícias, índice de páginas, sobre e rodapé.
// A areia fica no hero, o cacau só nos botões e o café quase preto nas faixas,
// para a página não virar um bloco marrom só.

const _kMaxW = 1200.0;

/// Abaixo disso as seções do site empilham (celular e tablet em pé).
bool _narrow(BuildContext c) => MediaQuery.sizeOf(c).width < 1024;

/// Centraliza o conteúdo em até [_kMaxW] com margem lateral mínima.
class _Contain extends StatelessWidget {
  const _Contain({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final side =
            math.max(c.maxWidth < 760 ? 20.0 : 40.0, (c.maxWidth - _kMaxW) / 2);
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: child,
        );
      });
}

/// Título de seção do site: condensado, grande, com link opcional à direita.
class _DeskHeading extends StatelessWidget {
  const _DeskHeading(this.title, {this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: _narrow(context) ? 18 : 28),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Text(title,
                style: siteFont(_narrow(context) ? 36 : 48, FontWeight.w700,
                    height: 1, spacing: -.3)),
          ),
          if (action != null && onAction != null)
            _ArrowLink(label: action!, onTap: onAction!),
        ]),
      );
}

class _ArrowLink extends StatefulWidget {
  const _ArrowLink({required this.label, required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;
  @override
  State<_ArrowLink> createState() => _ArrowLinkState();
}

class _ArrowLinkState extends State<_ArrowLink> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? AppColors.siteInk;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Semantics(
          button: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.label,
                  style: siteFont(21, FontWeight.w600, color: c, spacing: .3)
                      .copyWith(
                          decoration: _h ? TextDecoration.underline : null,
                          decorationColor: c)),
              AnimatedPadding(
                duration: const Duration(milliseconds: 180),
                curve: kEase,
                padding: EdgeInsets.only(left: _h ? 12 : 8),
                child: Icon(Icons.arrow_forward, size: 20, color: c),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DesktopHome extends StatelessWidget {
  const _DesktopHome({required this.session, this.onLogin, this.onOpen});
  final AppSession session;
  final VoidCallback? onLogin;
  final ValueChanged<Feature?>? onOpen;

  @override
  Widget build(BuildContext context) {
    final narrow = _narrow(context);
    final gap = SizedBox(height: narrow ? 56 : 96);
    final user = session.user;
    final Widget? header = narrow
        ? _MobileBar(session: session, onLogin: onLogin)
        : (onLogin == null ? null : _PublicWebBar(onLogin: onLogin));
    return ColoredBox(
      color: AppColors.siteCanvas,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Async<_HomeData>(
            load: _loadHome,
            builder: (c, d) {
              final about = d.settings['about_text'] ?? '';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SiteHero(
                    fullBleed: true,
                    maxContent: _kMaxW,
                    header: header,
                    tag: 'CEM PERUÍBE',
                    light: 'ENCONTRO',
                    bold: 'COM CRISTO',
                    body: _heroBody(d.settings),
                    primaryLabel: 'Ver eventos',
                    onPrimary: () =>
                        _openSub(c, 'Eventos', const _EventosList()),
                    secondaryLabel:
                        _isLive(d.live) ? 'Assistir ao vivo' : 'Como chegar',
                    onSecondary: () => _isLive(d.live)
                        ? _open(d.live!['youtube_url'] as String?)
                        : _openMaps(d.settings),
                    imageUrl: d.settings['hero_image_url'],
                  ),
                  if (_isLive(d.live))
                    _Contain(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: _LiveBanner(live: d.live!),
                      ),
                    ),
                  _VisitBand(settings: d.settings, live: d.live),
                  if (user != null) ...[
                    gap,
                    _Contain(
                        child: _MemberArea(
                            user: user, onOpen: onOpen, desk: !narrow)),
                  ],
                  if (d.news.isNotEmpty) ...[
                    gap,
                    _Contain(
                        child: narrow
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                    const _DeskHeading('Notícias'),
                                    _NewsCarousel(items: d.news),
                                  ])
                            : _DeskNews(items: d.news)),
                  ],
                  gap,
                  const _Contain(child: _ExploreIndex()),
                  if (d.campaign != null) ...[
                    gap,
                    _Contain(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _DeskHeading('Dia de Yakisoba'),
                            _YakisobaCard(
                                campaign: d.campaign!, session: session),
                          ]),
                    ),
                  ],
                  if (about.isNotEmpty) ...[
                    gap,
                    _Contain(child: _DeskAbout(text: about)),
                  ],
                  SizedBox(height: narrow ? 64 : 112),
                  _DeskFooter(settings: d.settings, onLogin: onLogin),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Barra do topo no celular, dentro do hero.
class _MobileBar extends StatelessWidget {
  const _MobileBar({required this.session, this.onLogin});
  final AppSession session;
  final VoidCallback? onLogin;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 20),
        child: Row(children: [
          const BrandMark(size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Text('CEM PERUÍBE',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: siteFont(22, FontWeight.w600, spacing: .4)),
          ),
          if (session.user != null)
            const HeaderActions()
          else
            const ThemeToggle(),
          if (onLogin != null) ...[
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 18)),
              onPressed: onLogin,
              child: Text('Entrar',
                  style: siteFont(19, FontWeight.w500,
                      color: AppColors.siteOnAccent)),
            ),
          ],
        ]),
      );
}

// ─────────────────────────── Venha nos visitar ───────────────────────────

class _VisitBand extends StatelessWidget {
  const _VisitBand({required this.settings, this.live});
  final Map<String, String> settings;
  final Map<String, dynamic>? live;

  @override
  Widget build(BuildContext context) {
    const on = AppColors.siteOnBand;
    const soft = AppColors.siteOnBandMuted;
    final times = _serviceTimes(settings);
    final next = _nextService(times, DateTime.now());
    final address = settings['address'] ?? '';
    final liveNow = _isLive(live);
    final ig = settings['instagram_url'] ?? '';
    final narrow = _narrow(context);
    final hs = narrow ? 48.0 : 64.0;
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('VENHA NOS',
          style: siteFont(hs, FontWeight.w300, color: on, spacing: 2, height: 1)),
      Text('VISITAR', style: siteFont(hs, FontWeight.w800, color: on, height: 1)),
    ]);
    final services = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < times.length; i++)
        _ServiceRow(
          text: times[i],
          tag: next?.$1 == i ? next!.$2 : null,
          first: i == 0,
          narrow: narrow,
        ),
    ]);
    final where = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Onde estamos',
          style: siteFont(22, FontWeight.w600, color: soft, spacing: .3)),
      const SizedBox(height: 10),
      Text(address, style: const TextStyle(fontSize: 18, height: 1.5, color: on)),
      const SizedBox(height: 28),
      Wrap(spacing: 12, runSpacing: 12, children: [
        _BandButton(
          label: liveNow ? 'Assistir ao vivo' : 'Como chegar',
          filled: true,
          onTap: liveNow
              ? () => _open(live!['youtube_url'] as String?)
              : () => _openMaps(settings),
        ),
        if (liveNow)
          _BandButton(label: 'Como chegar', onTap: () => _openMaps(settings))
        else if (ig.isNotEmpty)
          _BandButton(label: 'Instagram', onTap: () => _open(ig)),
      ]),
    ]);
    return ColoredBox(
      color: AppColors.siteBand,
      child: Stack(children: [
        Positioned.fill(
            child: CustomPaint(painter: _BandDeco(AppColors.siteBandAccent))),
        _Contain(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: narrow ? 56 : 80),
            child: narrow
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, const SizedBox(height: 28), services,
                      const SizedBox(height: 36), where])
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 4, child: title),
                    const SizedBox(width: 48),
                    Expanded(flex: 5, child: services),
                    const SizedBox(width: 56),
                    Expanded(flex: 4, child: where),
                  ]),
          ),
        ),
      ]),
    );
  }
}

/// "Quinta, 20h às 21h30" vira dia grande + horário.
class _ServiceRow extends StatelessWidget {
  const _ServiceRow(
      {required this.text, this.tag, this.first = false, this.narrow = false});
  final String text;
  final String? tag;
  final bool first;
  final bool narrow;
  @override
  Widget build(BuildContext context) {
    const on = AppColors.siteOnBand;
    final i = text.indexOf(',');
    final day = i > 0 ? text.substring(0, i).trim() : text;
    final hours = i > 0 ? text.substring(i + 1).trim() : '';
    final plural = day.endsWith('s') ? day : '${day}s';
    return Container(
      padding: EdgeInsets.fromLTRB(0, first ? 0 : (narrow ? 16 : 22), 0, narrow ? 16 : 22),
      decoration: BoxDecoration(
        border: Border(
            bottom: BorderSide(color: on.withValues(alpha: .18))),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(
          width: narrow ? 136 : 160,
          child: Text(plural,
              style: siteFont(narrow ? 30 : 40, FontWeight.w700, color: on, height: 1)),
        ),
        Expanded(
          child: Text(hours,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: siteFont(narrow ? 21 : 26, FontWeight.w400, color: on, height: 1.1)),
        ),
        if (tag != null) ...[
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.siteBandAccent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(tag!,
                style: siteFont(17, FontWeight.w600,
                    color: const Color(0xFF2A2927), spacing: .4)),
          ),
        ],
      ]),
    );
  }
}

class _BandButton extends StatelessWidget {
  const _BandButton({required this.label, required this.onTap, this.filled = false});
  final String label;
  final VoidCallback onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    const on = AppColors.siteOnBand;
    return Material(
      color: filled ? AppColors.siteBandAccent : Colors.transparent,
      shape: StadiumBorder(
          side: filled
              ? BorderSide.none
              : BorderSide(color: on.withValues(alpha: .7), width: 1.5)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        hoverColor: (filled ? const Color(0xFF2A2927) : on).withValues(alpha: .08),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Center(
            widthFactor: 1,
            child: Text(label,
              style: siteFont(20, FontWeight.w600,
                  color: filled ? const Color(0xFF2A2927) : on, spacing: .4)),
          ),
        ),
      ),
    );
  }
}

/// Faísca e raios da marca, discretos, nos cantos da faixa.
class _BandDeco extends CustomPainter {
  _BandDeco(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final fill = Paint()..color = c;
    void spark(Offset o, double r) {
      canvas.drawPath(
          Path()
            ..moveTo(o.dx, o.dy - r)
            ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
            ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
            ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
            ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
            ..close(),
          fill);
    }

    final line = Paint()
      ..color = c.withValues(alpha: .35)
      ..strokeWidth = 1;
    final o = Offset(s.width - 90, s.height - 80);
    for (var i = 0; i < 16; i++) {
      final a = i * 2 * math.pi / 16;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(o + d * 8, o + d * 54, line);
    }
    spark(Offset(s.width * .06, 46), 14);
    spark(Offset(s.width * .06 + 26, 70), 6);
    canvas.drawRect(Rect.fromLTWH(0, 0, s.width * .22, 8), fill);
  }

  @override
  bool shouldRepaint(covariant _BandDeco old) => old.c != c;
}

// ─────────────────────────── Próximos eventos ───────────────────────────

class _DeskEventsView extends StatelessWidget {
  const _DeskEventsView(
      {required this.list, required this.action, required this.onAction});
  final List<Map<String, dynamic>> list;
  final String action;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DeskHeading('Próximos encontros', action: action, onAction: onAction),
          if (list.isEmpty)
            Text('A agenda dos próximos dias aparece aqui.',
                style: TextStyle(fontSize: 17, color: AppColors.mutedForeground))
          else
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 28),
                  Expanded(
                    child: i < list.length
                        ? _EventCol(e: list[i], onTap: onAction)
                        : const SizedBox(),
                  ),
                ],
              ]),
            ),
        ],
      );
}

class _EventCol extends StatefulWidget {
  const _EventCol({required this.e, required this.onTap});
  final Map<String, dynamic> e;
  final VoidCallback onTap;
  @override
  State<_EventCol> createState() => _EventColState();
}

class _EventColState extends State<_EventCol> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final e = widget.e;
    final d = DateTime.parse(e['starts_at'] as String).toLocal();
    final ink = AppColors.siteInk;
    final muted = AppColors.mutedForeground;
    final loc = (e['location'] as String?)?.trim() ?? '';
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Semantics(
          button: true,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: kEase,
            padding: const EdgeInsets.only(top: 18),
            decoration: BoxDecoration(
              border: Border(
                  top: BorderSide(
                      color: _h ? AppColors.siteAccent : ink, width: _h ? 4 : 2)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(two(d.day),
                    style: siteFont(72, FontWeight.w300, height: .9, spacing: -1)),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(mesesLongo[d.month - 1].toUpperCase(),
                            style: siteFont(18, FontWeight.w700, spacing: .8)),
                        Text(diasSemana[d.weekday - 1],
                            style: siteFont(18, FontWeight.w400,
                                color: muted, spacing: .3)),
                      ]),
                ),
              ]),
              const SizedBox(height: 16),
              Text(e['title'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: siteFont(26, FontWeight.w600, height: 1.1)),
              const SizedBox(height: 6),
              Text(
                  '${two(d.hour)}h${d.minute == 0 ? '' : two(d.minute)}${loc.isEmpty ? '' : ' · $loc'}',
                  style: TextStyle(fontSize: 15, color: muted, height: 1.4)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────── Notícias ───────────────────────────────

class _DeskNews extends StatelessWidget {
  const _DeskNews({required this.items});
  final List<Map<String, dynamic>> items;
  @override
  Widget build(BuildContext context) {
    final side = items.skip(1).take(2).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _DeskHeading('Notícias'),
      SizedBox(
        height: 420,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 3, child: _NewsSlide(item: items.first)),
          if (side.isNotEmpty) ...[
            const SizedBox(width: 20),
            Expanded(
              flex: 2,
              child: Column(children: [
                for (var i = 0; i < side.length; i++) ...[
                  if (i > 0) const SizedBox(height: 20),
                  Expanded(child: _NewsSlide(item: side[i])),
                ],
              ]),
            ),
          ],
        ]),
      ),
    ]);
  }
}

// ──────────────────────────── Índice do site ────────────────────────────

class _ExploreIndex extends StatelessWidget {
  const _ExploreIndex();
  @override
  Widget build(BuildContext context) {
    void sub(String t, Widget w) => _openSub(context, t, w);
    final items = <(String, String, VoidCallback)>[
      ('Eventos', 'Agenda de cultos e encontros da igreja.',
          () => sub('Eventos', const _EventosList())),
      ('Mensagens', 'Resumos e vídeos das pregações.',
          () => sub('Mensagens', const _MensagensList())),
      ('Devocional', 'Uma leitura para acompanhar o seu dia.',
          () => sub('Devocional', const _DevocionalList())),
      ('Ao vivo', 'Cultos de quinta e domingo no YouTube.',
          () => sub('Ao vivo', const _AoVivo())),
      ('Bíblia', 'NVI, ARA, ARC e KJA, com busca.',
          () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const BibliaScreen()))),
    ];
    if (_narrow(context)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _DeskHeading('Explore'),
        Divider(height: 1, color: AppColors.border),
        for (final x in items) ...[
          _ExploreItem(title: x.$1, text: x.$2, onTap: x.$3, compact: true),
          Divider(height: 1, color: AppColors.border),
        ],
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _DeskHeading('Explore'),
      Container(
        decoration: BoxDecoration(
          border: Border(
              top: BorderSide(color: AppColors.border),
              bottom: BorderSide(color: AppColors.border)),
        ),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, color: AppColors.border),
              Expanded(
                  child: _ExploreItem(
                      title: items[i].$1, text: items[i].$2, onTap: items[i].$3)),
            ],
          ]),
        ),
      ),
    ]);
  }
}

class _ExploreItem extends StatefulWidget {
  const _ExploreItem(
      {required this.title,
      required this.text,
      required this.onTap,
      this.compact = false});
  final String title;
  final String text;
  final VoidCallback onTap;
  final bool compact;
  @override
  State<_ExploreItem> createState() => _ExploreItemState();
}

class _ExploreItemState extends State<_ExploreItem> {
  bool _h = false;
  @override
  Widget build(BuildContext context) {
    final ink = AppColors.siteInk;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Semantics(
          button: true,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: kEase,
            color: _h ? AppColors.siteBg.withValues(alpha: .55) : Colors.transparent,
            padding: widget.compact
                ? const EdgeInsets.fromLTRB(4, 18, 4, 18)
                : const EdgeInsets.fromLTRB(22, 26, 22, 28),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(widget.title,
                      style: siteFont(widget.compact ? 28 : 32, FontWeight.w700,
                          height: 1)),
                ),
                AnimatedSlide(
                  duration: const Duration(milliseconds: 220),
                  curve: kEase,
                  offset: Offset(_h ? .25 : 0, 0),
                  child: Icon(Icons.arrow_forward, size: 22, color: ink),
                ),
              ]),
              SizedBox(height: widget.compact ? 6 : 12),
              Text(widget.text,
                  style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: AppColors.mutedForeground)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────── Sobre ─────────────────────────────────

class _DeskAbout extends StatelessWidget {
  const _DeskAbout({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => _narrow(context)
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _DeskHeading('Sobre a CEM'),
          Text(text,
              style: TextStyle(
                  fontSize: 17, height: 1.6, color: AppColors.siteInk)),
        ])
      : Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text('Sobre a CEM',
                style: siteFont(48, FontWeight.w700, height: 1, spacing: -.3)),
          ),
          const SizedBox(width: 48),
          Expanded(
            flex: 8,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Text(text,
                  style: TextStyle(
                      fontSize: 19, height: 1.65, color: AppColors.siteInk)),
            ),
          ),
        ],
      );
}

// ──────────────────────────────── Rodapé ────────────────────────────────

class _DeskFooter extends StatelessWidget {
  const _DeskFooter({required this.settings, this.onLogin});
  final Map<String, String> settings;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    const on = AppColors.siteOnBand;
    const soft = AppColors.siteOnBandMuted;
    final times = _serviceTimes(settings);
    final address = settings['address'] ?? '';
    final ig = settings['instagram_url'] ?? '';
    final wa = settings['whatsapp_url'] ?? '';
    final name = (settings['church_name'] ?? '').isEmpty
        ? 'CEM Church Peruíbe'
        : settings['church_name']!;
    Widget head(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(t, style: siteFont(20, FontWeight.w600, color: soft, spacing: .4)),
        );
    const body = TextStyle(fontSize: 16, height: 1.6, color: on);
    final narrow = _narrow(context);
    final brand = Row(children: [
      const BrandMark(
          size: 52, background: AppColors.siteOnBand, stroke: Color(0xFF2A2927)),
      const SizedBox(width: 14),
      Text('CEM PERUÍBE',
          style: siteFont(30, FontWeight.w700, color: on, spacing: .5)),
    ]);
    final cultos = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      head('Cultos'),
      for (final t in times) Text(t, style: body),
    ]);
    final endereco = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      head('Endereço'),
      Text(address, style: body),
      const SizedBox(height: 8),
      _ArrowLink(label: 'Como chegar', color: on, onTap: () => _openMaps(settings)),
    ]);
    final redes = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      head('Redes'),
      if (ig.isNotEmpty)
        _ArrowLink(label: 'Instagram', color: on, onTap: () => _open(ig)),
      if (wa.isNotEmpty)
        _ArrowLink(label: 'WhatsApp', color: on, onTap: () => _open(wa)),
    ]);
    return ColoredBox(
      color: AppColors.siteBand,
      child: _Contain(
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, narrow ? 48 : 64, 0, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (narrow)
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                brand,
                const SizedBox(height: 32),
                cultos,
                const SizedBox(height: 24),
                endereco,
                const SizedBox(height: 24),
                redes,
              ])
            else
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 4, child: brand),
                Expanded(flex: 3, child: cultos),
                Expanded(flex: 3, child: endereco),
                Expanded(flex: 2, child: redes),
              ]),
            const SizedBox(height: 48),
            Divider(height: 1, color: on.withValues(alpha: .16)),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(
                child: Text(name,
                    style: TextStyle(fontSize: 14, color: soft.withValues(alpha: .9))),
              ),
              if (onLogin != null)
                TextButton(
                  onPressed: onLogin,
                  style: TextButton.styleFrom(foregroundColor: soft),
                  child: const Text('Área de membros'),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}
