import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'app_colors.dart';

/// Barra do topo do conteúdo de uma aba, igual para todos os tipos: título,
/// detalhes, e o botão de recarregar na borda direita, com a linha embaixo.
class BarraTitulo extends StatelessWidget {
  final String title;

  /// O que vem depois do título; ocupa a sobra da largura.
  final Widget? details;

  /// Botões antes do recarregar. Com eles, o título fica limitado à
  /// metade do que sobra, para todos caberem em janela estreita.
  final Widget? actions;
  final String reloadTooltip;

  /// Texto do botão de recarregar; sem ele, o botão é só o ícone.
  final String? reloadLabel;

  /// Mostra um ícone de aviso junto do [reloadLabel].
  final bool reloadWarning;
  final VoidCallback? onReload;

  const BarraTitulo({
    super.key,
    required this.title,
    this.details,
    this.actions,
    this.reloadTooltip = 'Recarregar (F5)',
    this.reloadLabel,
    this.reloadWarning = false,
    this.onReload,
  });

  /// Título, que não empurra o resto para fora da barra, e detalhes.
  List<Widget> _titulo(double width) => [
    ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width / 2),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    ),
    const SizedBox(width: 20),
    Expanded(child: details ?? const SizedBox.shrink()),
  ];

  Widget? _recarregar() {
    if (reloadLabel != null) {
      return BotaoBarra(
        tooltip: reloadTooltip,
        icon: Icons.refresh,
        label: reloadLabel!,
        warning: reloadWarning,
        onPressed: onReload,
      );
    }
    if (onReload == null) return null;
    return IconGhostButton(
      tooltip: reloadTooltip,
      icon: Icons.refresh,
      onPressed: onReload!,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: actions == null
                ? LayoutBuilder(
                    builder: (context, constraints) => Row(
                      children: [
                        ..._titulo(constraints.maxWidth),
                        ?_recarregar(),
                      ],
                    ),
                  )
                // Os botões são medidos antes; o título divide o resto.
                : Row(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) =>
                              Row(children: _titulo(constraints.maxWidth)),
                        ),
                      ),
                      actions!,
                      ?_recarregar(),
                    ],
                  ),
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
      ],
    );
  }
}

/// Detalhes da [BarraTitulo]: ícone, nome do arquivo e [info]. O caminho
/// completo aparece ao passar o mouse.
/// É um texto só, para cortar no fim em janela estreita, sem overflow.
class DetalhesArquivo extends StatelessWidget {
  final String filePath;
  final String? info;

  const DetalhesArquivo({super.key, required this.filePath, this.info});

  static WidgetSpan _gap(double width) =>
      WidgetSpan(child: SizedBox(width: width));

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: filePath,
      child: Text.rich(
        TextSpan(
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          children: [
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(
                Icons.description_outlined,
                size: 15,
                color: AppColors.textMuted,
              ),
            ),
            _gap(6),
            TextSpan(
              text: p.basename(filePath),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (info != null) ...[_gap(8), TextSpan(text: info)],
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Botão da [BarraTitulo] com ícone e texto.
class BotaoBarra extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final String label;
  final Color color;

  /// Mostra um ícone de aviso antes do texto.
  final bool warning;
  final VoidCallback? onPressed;

  const BotaoBarra({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.label,
    this.color = AppColors.textMuted,
    this.warning = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (warning) ...[
              const Icon(
                Icons.warning_amber,
                size: 14,
                color: AppColors.warning,
              ),
              const SizedBox(width: 6),
            ],
            Text(label),
          ],
        ),
        style: TextButton.styleFrom(
          foregroundColor: color,
          disabledForegroundColor: color,
          textStyle: const TextStyle(fontSize: 13),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
    );
  }
}

/// Botão só de ícone, discreto: sem preenchimento nem borda, realça no hover.
class IconGhostButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  /// 28 px, sem área de toque extra: para caber num item sem aumentá-lo.
  final bool compact;

  const IconGhostButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: compact ? 16 : 18),
      padding: compact ? EdgeInsets.zero : null,
      constraints: compact
          ? const BoxConstraints.tightFor(width: 28, height: 28)
          : null,
      visualDensity: compact ? VisualDensity.standard : null,
      color: AppColors.textMuted,
      hoverColor: AppColors.surface,
      highlightColor: AppColors.border,
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
      ),
    );
  }
}
