import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart' show kMiddleMouseButton;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:path/path.dart' as p;

import '../core/gh.dart';
import '../core/pasta_padrao.dart';
import '../models/painel.dart';
import '../services/presentation_loader.dart';
import 'app_colors.dart';
import 'code_view.dart';
import 'painel_view.dart';

class HomePage extends StatefulWidget {
  final List<String> initialPaths;

  /// Caminhos enviados por outras instâncias do Utas; cada um vira uma aba.
  final Stream<List<String>>? openRequests;

  /// Executor do GitHub CLI; os testes passam um falso.
  final GhRunner? gh;

  const HomePage({
    super.key,
    this.initialPaths = const [],
    this.openRequests,
    this.gh,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

/// Uma aba = um JSON de apresentação, com a própria etapa atual e erro.
class _PresentationTab {
  /// Caminho absoluto e normalizado do JSON.
  final String path;
  LoadedDocument? loaded;
  String? error;
  bool loading = false;
  int index = 0;

  /// Atualização automática dos painéis com fonte.
  Timer? refresh;

  /// Há uma carga em andamento: uma nova é ignorada.
  bool busy = false;

  _PresentationTab(this.path);

  String get label => switch (loaded) {
        LoadedPresentation(:final presentation) => presentation.title,
        LoadedPainel(:final painel) => painel.title,
        null => p.basename(path),
      };
}

class _HomePageState extends State<HomePage> {
  final List<_PresentationTab> _tabs = [];
  int _active = 0;

  StreamSubscription<List<String>>? _requests;

  _PresentationTab? get _tab => _tabs.isEmpty ? null : _tabs[_active];

  @override
  void initState() {
    super.initState();
    for (final path in widget.initialPaths) {
      _open(path);
    }
    if (_tabs.isNotEmpty) _active = 0;
    _requests = widget.openRequests?.listen((paths) {
      if (!mounted) return;
      for (final path in paths) {
        _open(path);
      }
    });
  }

  @override
  void dispose() {
    _requests?.cancel();
    for (final tab in _tabs) {
      tab.refresh?.cancel();
    }
    super.dispose();
  }

  /// Abre [path] em uma nova aba ou, se já estiver aberto, ativa e recarrega
  /// a aba existente.
  void _open(String path) {
    final abs = p.normalize(p.absolute(path));
    final existing = _tabs.indexWhere((t) => p.equals(t.path, abs));
    if (existing >= 0) {
      setState(() => _active = existing);
      _load(_tabs[existing], keepIndex: true);
      return;
    }
    final tab = _PresentationTab(abs);
    setState(() {
      _tabs.add(tab);
      _active = _tabs.length - 1;
    });
    _load(tab);
  }

  Future<void> _load(_PresentationTab tab, {bool keepIndex = false}) async {
    if (tab.busy) return;
    tab.busy = true;
    tab.refresh?.cancel();
    setState(() {
      tab.loading = true;
      tab.error = null;
    });
    try {
      final loaded = await DocumentLoader.load(tab.path, gh: widget.gh);
      if (!mounted || !_tabs.contains(tab)) return;
      setState(() {
        tab.loaded = loaded;
        tab.index = switch (loaded) {
          LoadedPresentation() when keepIndex =>
            tab.index.clamp(0, loaded.steps.length - 1),
          _ => 0,
        };
        tab.loading = false;
      });
    } catch (e) {
      if (!mounted || !_tabs.contains(tab)) return;
      final previous = tab.loaded;
      setState(() {
        tab.error = previous is LoadedPainel && previous.fetchedAt != null
            ? 'Não consegui atualizar: $e. '
                'Dados de ${_hhmm(previous.fetchedAt!)}.'
            : 'Erro ao abrir ${tab.path}\n\n$e';
        tab.loading = false;
      });
    } finally {
      tab.busy = false;
      if (mounted && _tabs.contains(tab)) _scheduleRefresh(tab);
    }
  }

  static String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  /// Recria o timer da aba, se o painel dela tem fonte.
  void _scheduleRefresh(_PresentationTab tab) {
    tab.refresh?.cancel();
    tab.refresh = null;
    final loaded = tab.loaded;
    final PainelSource? source = loaded is LoadedPainel ? loaded.source : null;
    if (source == null) return;
    tab.refresh = Timer(
      Duration(minutes: source.refreshMinutes),
      () => _load(tab, keepIndex: true),
    );
  }

  Future<void> _pickFiles() async {
    const group = XTypeGroup(label: 'JSON do Utas', extensions: ['json']);
    final files = await openFiles(
      acceptedTypeGroups: [group],
      initialDirectory: await garantirPastaPadrao(),
    );
    for (final file in files) {
      _open(file.path);
    }
  }

  void _reload() {
    final tab = _tab;
    if (tab != null) _load(tab, keepIndex: true);
  }

  void _closeTab(int i) {
    if (i < 0 || i >= _tabs.length) return;
    _tabs[i].refresh?.cancel();
    setState(() {
      _tabs.removeAt(i);
      if (i < _active || _active >= _tabs.length) _active--;
      if (_active < 0) _active = 0;
    });
  }

  void _cycleTab(int delta) {
    if (_tabs.length < 2) return;
    setState(() => _active = (_active + delta) % _tabs.length);
  }

  void _selectTab(int i) {
    if (i < _tabs.length && i != _active) setState(() => _active = i);
  }

  void _go(int delta) {
    final tab = _tab;
    final loaded = tab?.loaded;
    if (tab == null || loaded is! LoadedPresentation) return;
    final next = (tab.index + delta).clamp(0, loaded.steps.length - 1);
    if (next != tab.index) setState(() => tab.index = next);
  }

  void _goTo(int index) {
    final tab = _tab;
    final loaded = tab?.loaded;
    if (tab == null || loaded is! LoadedPresentation) return;
    setState(() => tab.index = index.clamp(0, loaded.steps.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.space): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.pageUp): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.home): () => _goTo(0),
        const SingleActivator(LogicalKeyboardKey.end): () => _goTo(1 << 30),
        const SingleActivator(LogicalKeyboardKey.f5): _reload,
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): _reload,
        const SingleActivator(LogicalKeyboardKey.keyR, meta: true): _reload,
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            _pickFiles,
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true):
            _pickFiles,
        const SingleActivator(LogicalKeyboardKey.keyW, control: true): () =>
            _closeTab(_active),
        const SingleActivator(LogicalKeyboardKey.keyW, meta: true): () =>
            _closeTab(_active),
        const SingleActivator(LogicalKeyboardKey.tab, control: true): () =>
            _cycleTab(1),
        const SingleActivator(LogicalKeyboardKey.tab,
            control: true, shift: true): () => _cycleTab(-1),
        const SingleActivator(LogicalKeyboardKey.pageDown, control: true):
            () => _cycleTab(1),
        const SingleActivator(LogicalKeyboardKey.pageUp, control: true): () =>
            _cycleTab(-1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(body: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        if (_tabs.isNotEmpty) ...[
          _TabStrip(
            tabs: _tabs,
            active: _active,
            onSelect: _selectTab,
            onClose: _closeTab,
            onOpen: _pickFiles,
          ),
          const _HDivider(),
        ],
        Expanded(child: _buildTabContent()),
      ],
    );
  }

  Widget _buildTabContent() {
    final tab = _tab;
    if (tab == null) return _EmptyState(error: null, onOpen: _pickFiles);
    final loaded = tab.loaded;
    if (loaded == null) {
      if (tab.loading) {
        return const Center(
            child: CircularProgressIndicator(color: AppColors.accent));
      }
      return _EmptyState(error: tab.error, onOpen: _pickFiles);
    }

    return switch (loaded) {
      LoadedPainel() => _buildPainel(tab, loaded),
      LoadedPresentation() => _buildPresentation(tab, loaded),
    };
  }

  Widget _buildPainel(_PresentationTab tab, LoadedPainel loaded) {
    return Column(
      children: [
        if (tab.error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: _Banner(text: tab.error!, kind: _BannerKind.error),
          ),
        Expanded(
          child: PainelView(painel: loaded.painel, onReload: _reload),
        ),
      ],
    );
  }

  Widget _buildPresentation(_PresentationTab tab, LoadedPresentation loaded) {
    final step = loaded.steps[tab.index];
    return Column(
      children: [
        _TopBar(
          title: loaded.presentation.title,
          filePath: step.filePath,
          root: loaded.root,
          range: '${step.startLine}–${step.endLine}',
          onReload: _reload,
        ),
        const _HDivider(),
        if (tab.error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: _Banner(text: tab.error!, kind: _BannerKind.error),
          ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 420,
                child: _ExplanationPanel(
                  step: step,
                  index: tab.index,
                  total: loaded.steps.length,
                ),
              ),
              const VerticalDivider(width: 1, color: AppColors.border),
              Expanded(child: CodeView(step: step)),
            ],
          ),
        ),
        const _HDivider(),
        _BottomBar(
          index: tab.index,
          total: loaded.steps.length,
          onPrev: () => _go(-1),
          onNext: () => _go(1),
          onSelect: _goTo,
        ),
      ],
    );
  }
}

class _HDivider extends StatelessWidget {
  const _HDivider();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: AppColors.border);
}

class _EmptyState extends StatelessWidget {
  final String? error;
  final VoidCallback onOpen;

  const _EmptyState({required this.error, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.slideshow_outlined,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 16),
            const Text('Utas',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            const Text(
              'Abra um JSON de apresentação ou de painel gerado pela IA.\n'
              'Pelo terminal: utas caminho/para/arquivo.json',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 24),
            _GhostButton(
              icon: Icons.folder_open_outlined,
              label: 'Abrir JSON',
              shortcut: 'Ctrl+O',
              accent: true,
              onPressed: onOpen,
            ),
            if (error != null) ...[
              const SizedBox(height: 24),
              _Banner(text: error!, kind: _BannerKind.error),
            ],
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final String filePath;
  final String root;
  final String range;
  final VoidCallback onReload;

  const _TopBar({
    required this.title,
    required this.filePath,
    required this.root,
    required this.range,
    required this.onReload,
  });

  /// Caminho relativo à raiz da apresentação, quando o arquivo está dentro
  /// dela; caso contrário, o caminho absoluto.
  String get _displayPath => p.isWithin(root, filePath)
      ? p.relative(filePath, from: root)
      : filePath;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            const SizedBox(width: 20),
            const Icon(Icons.description_outlined,
                size: 15, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Text(p.basename(filePath),
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(width: 8),
            Text('linhas $range',
                style:
                    const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            const SizedBox(width: 20),
            Expanded(
              child: Tooltip(
                message: filePath,
                child: Text(
                  _displayPath,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textMuted),
                ),
              ),
            ),
            _IconGhostButton(
              tooltip: 'Recarregar (F5)',
              icon: Icons.refresh,
              onPressed: onReload,
            ),
          ],
        ),
      ),
    );
  }
}

/// Faixa de abas: uma por JSON aberto, mais o botão "+" para abrir outro.
class _TabStrip extends StatelessWidget {
  final List<_PresentationTab> tabs;
  final int active;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final VoidCallback onOpen;

  const _TabStrip({
    required this.tabs,
    required this.active,
    required this.onSelect,
    required this.onClose,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    _TabChip(
                      tab: tabs[i],
                      active: i == active,
                      onSelect: () => onSelect(i),
                      onClose: () => onClose(i),
                    ),
                ],
              ),
            ),
          ),
          _IconGhostButton(
            tooltip: 'Abrir JSON em nova aba (Ctrl+O)',
            icon: Icons.add,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final _PresentationTab tab;
  final bool active;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  const _TabChip({
    required this.tab,
    required this.active,
    required this.onSelect,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final failed = tab.loaded == null && tab.error != null;
    final Widget leading = tab.loading
        ? const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
                strokeWidth: 1.5, color: AppColors.textMuted))
        : Icon(
            failed
                ? Icons.error_outline
                : tab.loaded is LoadedPainel
                    ? Icons.dashboard_outlined
                    : Icons.slideshow_outlined,
            size: 14,
            color: failed
                ? AppColors.error
                : active
                    ? AppColors.accent
                    : AppColors.textMuted,
          );

    // Clique do meio fecha a aba, como em navegadores e editores.
    return Listener(
      onPointerDown: (e) {
        if (e.buttons == kMiddleMouseButton) onClose();
      },
      child: Tooltip(
        message: tab.path,
        waitDuration: const Duration(milliseconds: 600),
        child: InkWell(
          onTap: onSelect,
          hoverColor: AppColors.surface,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.only(left: 12, right: 4),
            decoration: BoxDecoration(
              color: active ? AppColors.surface : null,
              border: Border(
                bottom: BorderSide(
                  color: active ? AppColors.accent : Colors.transparent,
                  width: 2,
                ),
                right: const BorderSide(color: AppColors.border),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                leading,
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tab.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: active
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Fechar (Ctrl+W)',
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 14),
                  color: AppColors.textMuted,
                  hoverColor: AppColors.border,
                  constraints:
                      const BoxConstraints.tightFor(width: 24, height: 24),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4)),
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

class _ExplanationPanel extends StatelessWidget {
  final ResolvedStep step;
  final int index;
  final int total;

  const _ExplanationPanel({
    required this.step,
    required this.index,
    required this.total,
  });

  static final _markdownConfig = MarkdownConfig.darkConfig.copy(configs: [
    // Sem `color` aqui: o markdown_widget dá prioridade ao estilo do pai, o
    // que apagaria o verde do código inline. A cor vem do tema.
    const PConfig(textStyle: TextStyle(fontSize: 15, height: 1.6)),
    const CodeConfig(
      style: TextStyle(
        fontFamily: 'Consolas',
        fontFamilyFallback: ['Menlo', 'SF Mono', 'monospace'],
        fontSize: 13.5,
        color: AppColors.accent,
        backgroundColor: AppColors.surface,
      ),
    ),
    const LinkConfig(
      style: TextStyle(
          color: AppColors.accent, decoration: TextDecoration.underline),
    ),
    TableConfig(
      border: TableBorder.all(color: AppColors.border),
      headerRowDecoration: const BoxDecoration(color: AppColors.surface),
      headerStyle: const TextStyle(fontWeight: FontWeight.w600),
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        Text('ETAPA ${index + 1} DE $total',
            style: const TextStyle(
                fontSize: 12,
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.0)),
        if (step.step.title != null) ...[
          const SizedBox(height: 8),
          Text(step.step.title!,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
        ],
        const SizedBox(height: 16),
        for (final w in step.warnings)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Banner(text: w, kind: _BannerKind.warning),
          ),
        MarkdownBlock(
          data: step.step.text,
          selectable: true,
          config: _markdownConfig,
        ),
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final int total;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<int> onSelect;

  const _BottomBar({
    required this.index,
    required this.total,
    required this.onPrev,
    required this.onNext,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            _GhostButton(
              icon: Icons.chevron_left,
              label: 'Anterior',
              shortcut: '←',
              onPressed: index > 0 ? onPrev : null,
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < total; i++)
                        Tooltip(
                          message: 'Etapa ${i + 1}',
                          child: InkWell(
                            onTap: () => onSelect(i),
                            borderRadius: BorderRadius.circular(6),
                            hoverColor: AppColors.surface,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 8),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: i == index ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == index
                                      ? AppColors.accent
                                      : AppColors.border,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            _GhostButton(
              icon: Icons.chevron_right,
              label: 'Próxima',
              shortcut: '→',
              iconAfter: true,
              accent: true,
              onPressed: index < total - 1 ? onNext : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Botão discreto: sem preenchimento nem borda, só realça no hover.
class _GhostButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? shortcut;
  final bool iconAfter;
  final bool accent;
  final VoidCallback? onPressed;

  const _GhostButton({
    required this.icon,
    required this.label,
    this.shortcut,
    this.iconAfter = false,
    this.accent = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = !enabled
        ? AppColors.textMuted.withValues(alpha: 0.5)
        : accent
            ? AppColors.accent
            : AppColors.textSecondary;

    final iconWidget = Icon(icon, size: 18, color: color);
    final children = <Widget>[
      if (!iconAfter) iconWidget,
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 13, color: color)),
      if (shortcut != null) ...[
        const SizedBox(width: 8),
        Text(shortcut!,
            style: TextStyle(
                fontSize: 12,
                color: enabled
                    ? AppColors.textMuted
                    : AppColors.textMuted.withValues(alpha: 0.5))),
      ],
      const SizedBox(width: 4),
      if (iconAfter) iconWidget,
    ];

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        overlayColor: AppColors.textPrimary,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _IconGhostButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _IconGhostButton({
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

enum _BannerKind { warning, error }

class _Banner extends StatelessWidget {
  final String text;
  final _BannerKind kind;

  const _Banner({required this.text, required this.kind});

  @override
  Widget build(BuildContext context) {
    final (color, fill) = switch (kind) {
      _BannerKind.warning => (AppColors.warning, AppColors.warningFill),
      _BannerKind.error => (AppColors.error, AppColors.errorFill),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(6),
        border: Border(left: BorderSide(color: color, width: 2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(text,
                style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}
