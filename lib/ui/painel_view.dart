import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/painel.dart';
import 'app_colors.dart';

/// Largura mínima de um bloco: abaixo disso os blocos empilham.
const double painelMinBlockWidth = 380;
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

/// Tela de um painel: cabeçalho, blocos lado a lado (empilhados em janela
/// estreita) e rolagem vertical.
class PainelView extends StatelessWidget {
  final Painel painel;
  final VoidCallback? onReload;

  /// Chamado ao clicar num item ou detalhe com link. O padrão abre o
  /// endereço no navegador.
  final void Function(Uri uri) onOpenLink;

  const PainelView({
    super.key,
    required this.painel,
    this.onReload,
    this.onOpenLink = _launchInBrowser,
  });

  void _open(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null) onOpenLink(uri);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - _pagePadding * 2;
        final fit = ((available + _gap) / (painelMinBlockWidth + _gap)).floor();
        final columns = math.max(1, math.min(fit, painel.blocks.length));

        // Todos os blocos numa linha só: cabeçalho fixo e cada bloco com a
        // própria rolagem. Empilhados (ou em várias linhas): uma rolagem só.
        if (columns > 1 && columns >= painel.blocks.length) {
          return Padding(
            padding: const EdgeInsets.all(_pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(painel: painel, onReload: onReload),
                const SizedBox(height: 20),
                Expanded(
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
                              onOpen: _open,
                              scrollKey: ValueKey('painel-block-scroll-$i'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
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
                          ? _BlockView(block: chunk[c], onOpen: _open)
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(painel: painel, onReload: onReload),
              const SizedBox(height: 20),
              KeyedSubtree(
                key: const ValueKey('painel-blocks'),
                child: Column(children: rows),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final Painel painel;
  final VoidCallback? onReload;

  const _Header({required this.painel, this.onReload});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            painel.title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (painel.subtitle != null) ...[
          const SizedBox(width: 12),
          Text(
            painel.subtitle!,
            style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
          ),
        ],
        const Spacer(),
        if (painel.source != null) _Periodicidade(source: painel.source!),
        if (onReload != null)
          IconButton(
            tooltip: 'Recarregar (F5)',
            onPressed: onReload,
            icon: const Icon(
              Icons.refresh,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

/// "a cada N min", com aviso quando o JSON pediu menos que o mínimo.
class _Periodicidade extends StatelessWidget {
  final PainelSource source;

  const _Periodicidade({required this.source});

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'a cada ${source.refreshMinutes} min',
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        if (source.ajustadoAoMinimo) ...[
          const SizedBox(width: 4),
          const Icon(
            Icons.warning_amber,
            size: 14,
            color: AppColors.warning,
          ),
        ],
      ],
    );
    if (!source.ajustadoAoMinimo) return content;
    return Tooltip(
      message:
          'O JSON pede ${source.requestedMinutes} min; '
          'o mínimo é ${PainelSource.minRefreshMinutes} min.',
      child: content,
    );
  }
}

class _BlockView extends StatelessWidget {
  final PainelBlock block;
  final void Function(String url) onOpen;

  /// Com chave, o título do bloco fica fixo e o conteúdo rola sozinho.
  final Key? scrollKey;

  const _BlockView({required this.block, required this.onOpen, this.scrollKey});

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
        _SectionView(section: section, onOpen: onOpen),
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
  final void Function(String url) onOpen;

  const _SectionView({required this.section, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final (color, fill) = _levelColors(section.level);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Row(
            children: [
              if (section.title != null)
                Flexible(
                  child: Text(
                    section.title!.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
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
                child: Text(
                  '${section.items.length}',
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ),
            ],
          ),
        ),
        for (final item in section.items) _ItemView(item: item, onOpen: onOpen),
      ],
    );
  }
}

/// Região clicável: cursor de clique e toque só quando há `url`.
class _Link extends StatelessWidget {
  final String? url;
  final void Function(String url) onOpen;
  final Widget child;

  const _Link({required this.url, required this.onOpen, required this.child});

  @override
  Widget build(BuildContext context) {
    final target = url;
    if (target == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(target),
        child: child,
      ),
    );
  }
}

class _ItemView extends StatelessWidget {
  final PainelItem item;
  final void Function(String url) onOpen;

  const _ItemView({required this.item, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final (color, fill) = _levelColors(item.level);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _Link(
        url: item.url,
        onOpen: onOpen,
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 3, color: color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 10, 14, 10),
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
                        if (item.note != null)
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
                                    onOpen: onOpen,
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
                                          decorationColor: AppColors.textMuted,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
