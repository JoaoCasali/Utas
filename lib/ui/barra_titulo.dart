import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'app_colors.dart';

/// Barra do topo do conteúdo de uma aba, igual para todos os tipos: título,
/// detalhes, e o botão de recarregar na borda direita, com a linha embaixo.
class BarraTitulo extends StatelessWidget {
  final String title;

  /// O que vem depois do título; ocupa a sobra da largura.
  final Widget? details;

  /// Informação ao lado do botão de recarregar.
  final Widget? status;
  final String reloadTooltip;
  final VoidCallback? onReload;

  const BarraTitulo({
    super.key,
    required this.title,
    this.details,
    this.status,
    this.reloadTooltip = 'Recarregar (F5)',
    this.onReload,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  // Um título longo não empurra o resto para fora da barra.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 2,
                    ),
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
                  if (status != null) ...[
                    const SizedBox(width: 12),
                    status!,
                    const SizedBox(width: 4),
                  ],
                  if (onReload != null)
                    IconGhostButton(
                      tooltip: reloadTooltip,
                      icon: Icons.refresh,
                      onPressed: onReload!,
                    ),
                ],
              ),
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

/// Botão só de ícone, discreto: sem preenchimento nem borda, realça no hover.
class IconGhostButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const IconGhostButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      color: AppColors.textMuted,
      hoverColor: AppColors.surface,
      highlightColor: AppColors.border,
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }
}
