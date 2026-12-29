import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/selecao_painel.dart';
import '../models/painel.dart';
import '../services/presentation_loader.dart' show formatarDataHora;
import 'app_colors.dart';
import 'barra_titulo.dart';

/// Largura mínima de um bloco: abaixo disso os blocos empilham.
const double painelMinBlockWidth = 380;

/// Largura mínima de uma coluna do kanban: abaixo disso ele rola para o lado.
const double kanbanMinColumnWidth = 300;
const double _kanbanGap = 12;
const double _gap = 24;
const double _pagePadding = 20;

Future<void> _launchInBrowser(Uri uri) async {
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

(Color, Color) _levelColors(PainelLevel level) => switch (level) {
  PainelLevel.error => (AppColors.error, AppColors.errorFill),
  PainelLevel.warning => (AppColors.warning, AppColors.warningFill),
  PainelLevel.ok => (AppColors.accent, AppColors.accentFill),
  PainelLevel.neutral => (AppColors.textSecondary, AppColors.neutralFill),
};

/// Tela de um painel: barra de título fixa, blocos lado a lado (empilhados em
/// janela estreita) e rolagem vertical.
class PainelView extends StatelessWidget {
  final Painel painel;

  /// Caminho do JSON, mostrado na barra de título.
  final String jsonPath;

  /// Hora dos dados, usada quando o subtítulo não começa com uma data.
  final DateTime? updatedAt;
  final VoidCallback? onReload;

  /// Aviso entre a barra de título e os blocos.
  final Widget? banner;

  /// Chamado pelo botão de abrir de um item e ao clicar num detalhe com
  /// link. O padrão abre o endereço no navegador.
  final void Function(Uri uri) onOpenLink;

  /// Links dos itens selecionados.
  final Set<String> selected;

  /// Chamado ao clicar num item com link.
  final void Function(String url)? onToggle;

  /// Botões do topo, que só aparecem com algo selecionado.
  final VoidCallback? onCopy;
  final VoidCallback? onClear;

  /// Acabou de copiar: mostra "Copiado" no lugar dos botões.
  final bool copied;

  const PainelView({
    super.key,
    required this.painel,
    required this.jsonPath,
    this.updatedAt,
    this.onReload,
    this.banner,
    this.onOpenLink = _launchInBrowser,
    this.selected = const {},
    this.onToggle,
    this.onCopy,
    this.onClear,
    this.copied = false,
  });

  void _open(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null) onOpenLink(uri);
  }

  void _toggle(String url) => onToggle?.call(url);

  @override
  Widget build(BuildContext context) {
    final actions = _ItemActions(
      selected: selected,
      onToggle: _toggle,
      onOpen: _open,
    );
    return Column(
      children: [
        _Header(
          painel: painel,
          jsonPath: jsonPath,
          updatedAt: updatedAt,
          onReload: onReload,
          selectedCount: selected.length,
          onCopy: onCopy,
          onClear: onClear,
          copied: copied,
        ),
        if (banner != null)
          Padding(padding: const EdgeInsets.all(12), child: banner),
        Expanded(child: _buildBlocks(actions)),
      ],
    );
  }

  Widget _buildBlocks(_ItemActions actions) {
    if (painel.layout == PainelLayout.kanban) {
      return Padding(
        padding: const EdgeInsets.all(_pagePadding),
        child: KeyedSubtree(
          key: const ValueKey('painel-blocks'),
          child: _Kanban(blocks: painel.blocks, actions: actions),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - _pagePadding * 2;
        final fit = ((available + _gap) / (painelMinBlockWidth + _gap)).floor();
        final columns = math.max(1, math.min(fit, painel.blocks.length));

        // Todos os blocos numa linha só: cada bloco com a própria
        // rolagem. Empilhados (ou em várias linhas): uma rolagem só.
        if (columns > 1 && columns >= painel.blocks.length) {
          return Padding(
            padding: const EdgeInsets.all(_pagePadding),
            child: KeyedSubtree(
              key: const ValueKey('painel-blocks'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < painel.blocks.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: _BlockView(
                        block: painel.blocks[i],
                        actions: actions,
                        scrollKey: ValueKey('painel-block-scroll-$i'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        final rows = <Widget>[];
        for (var i = 0; i < painel.blocks.length; i += columns) {
          final chunk = painel.blocks.skip(i).take(columns).toList();
          rows.add(
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : _gap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: c < chunk.length
                          ? _BlockView(block: chunk[c], actions: actions)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return SingleChildScrollView(
          key: const ValueKey('painel-scroll'),
          padding: const EdgeInsets.all(_pagePadding),
          child: KeyedSubtree(
            key: const ValueKey('painel-blocks'),
            child: Column(children: rows),
          ),
        );
      },
    );
  }
}

/// O que um item precisa para ser selecionado e aberto.
class _ItemActions {
  final Set<String> selected;
  final void Function(String url) onToggle;
  final void Function(String url) onOpen;

  const _ItemActions({
    required this.selected,
    required this.onToggle,
    required this.onOpen,
  });
}

/// Barra de título do painel. Com fonte, mostra "a cada N min" ao lado do
/// botão de recarregar e avisa quando o JSON pediu menos que o mínimo.
class _Header extends StatelessWidget {
  final Painel painel;
  final String jsonPath;
  final DateTime? updatedAt;
  final VoidCallback? onReload;
  final int selectedCount;
  final VoidCallback? onCopy;
  final VoidCallback? onClear;
  final bool copied;

  const _Header({
    required this.painel,
    required this.jsonPath,
    this.updatedAt,
    this.onReload,
    required this.selectedCount,
    this.onCopy,
    this.onClear,
    required this.copied,
  });

  static final _comecaComData = RegExp(r'^\d{2}/\d{2}/\d{4}');

  /// "atualizado em ...". A data do subtítulo, posta por quem gerou o painel,
  /// vale mais que a do arquivo, que muda ao copiar ou baixar.
  String? get _info {
    final subtitle = painel.subtitle?.trim() ?? '';
    if (_comecaComData.hasMatch(subtitle)) return 'atualizado em $subtitle';
    final parts = [
      if (updatedAt != null) 'atualizado em ${formatarDataHora(updatedAt!)}',
      if (subtitle.isNotEmpty) subtitle,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// "Copiar (N)" e limpar com seleção; "Copiado" logo depois de copiar.
  Widget? get _actions {
    if (selectedCount > 0) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 8),
          Tooltip(
            message: 'Copiar selecionados (Ctrl+C)',
            child: TextButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 16),
              label: Text('Copiar ($selectedCount)'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                textStyle: const TextStyle(fontSize: 13),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          IconGhostButton(
            tooltip: 'Limpar seleção (Esc)',
            icon: Icons.close,
            onPressed: () => onClear?.call(),
          ),
        ],
      );
    }
    if (!copied) return null;
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check, size: 16, color: AppColors.accent),
          SizedBox(width: 6),
          Text(
            'Copiado',
            style: TextStyle(fontSize: 13, color: AppColors.accent),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = painel.source;
    final ajustado = source != null && source.ajustadoAoMinimo;
    const muted = TextStyle(fontSize: 13, color: AppColors.textMuted);
    return BarraTitulo(
      title: painel.title,
      details: DetalhesArquivo(filePath: jsonPath, info: _info),
      status: source == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ajustado) ...[
                  const Icon(
                    Icons.warning_amber,
                    size: 14,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 6),
                ],
                Text('a cada ${source.refreshMinutes} min', style: muted),
              ],
            ),
      reloadTooltip: ajustado
          ? 'Recarregar (F5)\n'
                'O JSON pede ${source.requestedMinutes} min; '
                'o mínimo é ${PainelSource.minRefreshMinutes} min.'
          : 'Recarregar (F5)',
      actions: _actions,
      onReload: onReload,
    );
  }
}

/// Blocos como colunas da altura da tela, cada uma com a própria rolagem.
class _Kanban extends StatefulWidget {
  final List<PainelBlock> blocks;
  final _ItemActions actions;

  const _Kanban({required this.blocks, required this.actions});

  @override
  State<_Kanban> createState() => _KanbanState();
}

class _KanbanState extends State<_Kanban> {
  final _horizontal = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.blocks.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final minimum = n * kanbanMinColumnWidth + (n - 1) * _kanbanGap;
        final overflows = minimum > constraints.maxWidth;
        return Scrollbar(
          controller: _horizontal,
          thumbVisibility: overflows,
          child: SingleChildScrollView(
            key: const ValueKey('kanban-scroll'),
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            // Espaço para a barra não cobrir o fim das colunas.
            padding: EdgeInsets.only(bottom: overflows ? 14 : 0),
            child: SizedBox(
              width: math.max(minimum, constraints.maxWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < n; i++) ...[
                    if (i > 0) const SizedBox(width: _kanbanGap),
                    Expanded(
                      child: _KanbanColumn(
                        block: widget.blocks[i],
                        actions: widget.actions,
                        scrollKey: ValueKey('painel-block-scroll-$i'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  final PainelBlock block;
  final _ItemActions actions;
  final Key scrollKey;

  const _KanbanColumn({
    required this.block,
    required this.actions,
    required this.scrollKey,
  });

  @override
  Widget build(BuildContext context) {
    final count = block.sections.fold(0, (n, s) => n + s.items.length);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: _CountTitle(
              title: block.title,
              count: count,
              level: block.level,
              fontSize: 14,
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: SingleChildScrollView(
              key: scrollKey,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (block.message != null && block.sections.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(2),
                      child: Text(
                        block.message!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  for (final (i, section) in block.sections.indexed) ...[
                    if (section.title != null)
                      Padding(
                        padding: EdgeInsets.only(
                          top: i == 0 ? 2 : 12,
                          bottom: 8,
                          left: 2,
                        ),
                        child: _CountTitle(
                          title: section.title!.toUpperCase(),
                          count: section.items.length,
                          level: section.level,
                        ),
                      ),
                    for (final item in section.items)
                      _ItemView(item: item, actions: actions),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Título na cor do nível, com a contagem ao lado.
class _CountTitle extends StatelessWidget {
  final String? title;
  final int count;
  final PainelLevel level;
  final double fontSize;

  const _CountTitle({
    required this.title,
    required this.count,
    required this.level,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    final (color, fill) = _levelColors(level);
    return Row(
      children: [
        if (title != null)
          Flexible(
            child: Text(
              title!,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: color,
              ),
            ),
          ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text('$count', style: TextStyle(fontSize: 12, color: color)),
        ),
      ],
    );
  }
}

class _BlockView extends StatelessWidget {
  final PainelBlock block;
  final _ItemActions actions;

  /// Com chave, o título do bloco fica fixo e o conteúdo rola sozinho.
  final Key? scrollKey;

  const _BlockView({
    required this.block,
    required this.actions,
    this.scrollKey,
  });

  @override
  Widget build(BuildContext context) {
    final header = (block.title != null || block.subtitle != null)
        ? Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                if (block.title != null)
                  Text(
                    block.title!,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                if (block.subtitle != null)
                  Text(
                    block.subtitle!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          )
        : null;
    final body = <Widget>[
      if (block.message != null && block.sections.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SelectableText(
            block.message!,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      for (final section in block.sections)
        _SectionView(section: section, actions: actions),
    ];

    if (scrollKey == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [?header, ...body],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?header,
        Expanded(
          child: SingleChildScrollView(
            key: scrollKey,
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: body,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionView extends StatelessWidget {
  final PainelSection section;
  final _ItemActions actions;

  const _SectionView({required this.section, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: _CountTitle(
            title: section.title?.toUpperCase(),
            count: section.items.length,
            level: section.level,
          ),
        ),
        for (final item in section.items)
          _ItemView(item: item, actions: actions),
      ],
    );
  }
}

/// Região clicável: cursor de clique e toque só quando há `url`.
class _Link extends StatelessWidget {
  final String? url;
  final void Function(String url) onTap;
  final Widget child;

  const _Link({required this.url, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    final target = url;
    if (target == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(target),
        child: child,
      ),
    );
  }
}

class _ItemView extends StatelessWidget {
  final PainelItem item;
  final _ItemActions actions;

  const _ItemView({required this.item, required this.actions});

  @override
  Widget build(BuildContext context) {
    final (color, fill) = _levelColors(item.level);
    final url = linkDoItem(item);
    final selected = url != null && actions.selected.contains(url);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        selected: url == null ? null : selected,
        child: _Link(
          url: url,
          onTap: actions.onToggle,
          child: Container(
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            // A borda mantém a espessura, para nada se mover ao selecionar.
            decoration: BoxDecoration(
              color: selected
                  ? Color.alphaBlend(AppColors.accentFill, AppColors.surface)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.border,
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 3, color: color),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        11,
                        10,
                        url == null ? 14 : 8,
                        10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.overline != null)
                            Text(
                              item.overline!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (item.subtitle != null)
                            Text(
                              item.subtitle!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'Consolas',
                                color: AppColors.textMuted,
                              ),
                            ),
                          if (item.tags.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final tag in item.tags)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: fill,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        tag,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: color,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          if (item.note?.isNotEmpty ?? false)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                item.note!,
                                style: TextStyle(fontSize: 13, color: color),
                              ),
                            ),
                          if (item.details.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final detail in item.details)
                                    _Link(
                                      url: detail.url,
                                      onTap: actions.onOpen,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 1,
                                        ),
                                        child: Text(
                                          '• ${detail.text}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: detail.url != null
                                                ? AppColors.textPrimary
                                                : AppColors.textSecondary,
                                            decoration: detail.url != null
                                                ? TextDecoration.underline
                                                : null,
                                            decorationColor:
                                                AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (url != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 6),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: IconGhostButton(
                          tooltip: 'Abrir no navegador',
                          icon: Icons.open_in_new,
                          compact: true,
                          onPressed: () => actions.onOpen(url),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
