import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';

import '../services/code_highlighter.dart';
import '../services/presentation_loader.dart';
import 'app_colors.dart';

const _fontFamily = 'Consolas';
const _fontFallback = ['Menlo', 'SF Mono', 'Courier New', 'monospace'];
const _fontSize = 14.0;
const _lineHeight = 22.0;
const _gutterPadding = 16.0;


/// Exibe o arquivo inteiro com o intervalo da etapa destacado em verde,
/// rolando automaticamente até ele.
class CodeView extends StatefulWidget {
  final ResolvedStep step;

  const CodeView({super.key, required this.step});

  @override
  State<CodeView> createState() => _CodeViewState();
}

class _CodeViewState extends State<CodeView> {
  final _vertical = ScrollController();
  final _horizontal = ScrollController();

  static const _baseStyle = TextStyle(
    fontFamily: _fontFamily,
    fontFamilyFallback: _fontFallback,
    fontSize: _fontSize,
    height: 1.0,
    color: Color(0xffabb2bf),
  );

  // Tema sem o fundo do 'root', para não cobrir o destaque verde.
  static final _theme = Map.of(atomOneDarkTheme)..remove('root');

  String? _cachedPath;
  List<String>? _cachedSource;
  List<TextSpan> _spans = const [];
  double _contentWidth = 0;

  @override
  void didUpdateWidget(covariant CodeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step) _scheduleScroll(animate: true);
  }

  @override
  void initState() {
    super.initState();
    _scheduleScroll(animate: false);
  }

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _prepare() {
    final lines = widget.step.lines;
    if (lines == null) return;
    if (_cachedPath == widget.step.filePath && identical(_cachedSource, lines)) {
      return;
    }
    final expanded = [for (final l in lines) l.replaceAll('\t', '    ')];
    _spans = CodeHighlighter.instance.highlightLines(
      expanded,
      filePath: widget.step.filePath,
      baseStyle: _baseStyle,
      theme: _theme,
    );
    final longest = expanded.fold<int>(0, (m, l) => math.max(m, l.length));
    _contentWidth = longest * _charWidth + 48;
    _cachedPath = widget.step.filePath;
    _cachedSource = lines;
  }

  static final double _charWidth = () {
    final tp = TextPainter(
      text: const TextSpan(text: 'M', style: _baseStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }();

  void _scheduleScroll({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_vertical.hasClients) return;
      final pos = _vertical.position;
      final start = widget.step.startLine - 1;
      final count = widget.step.endLine - widget.step.startLine + 1;
      final rangeHeight = count * _lineHeight;
      // Centraliza o trecho; se não couber, alinha o início no topo com folga.
      final target = rangeHeight < pos.viewportDimension
          ? start * _lineHeight - (pos.viewportDimension - rangeHeight) / 2
          : start * _lineHeight - _lineHeight * 2;
      final clamped = target.clamp(0.0, pos.maxScrollExtent);
      if (animate) {
        _vertical.animateTo(clamped,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic);
      } else {
        _vertical.jumpTo(clamped);
      }
      if (_horizontal.hasClients) _horizontal.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.step.lines == null) {
      return const ColoredBox(
        color: AppColors.background,
        child: Center(
          child: Text('Arquivo indisponível',
              style: TextStyle(color: AppColors.textMuted)),
        ),
      );
    }
    _prepare();

    final lineCount = _spans.length;
    final digits = math.max(3, lineCount.toString().length);
    final gutterWidth = digits * _charWidth + _gutterPadding * 2;
    final start = widget.step.startLine;
    final end = widget.step.endLine;

    return ColoredBox(
      color: AppColors.background,
      child: LayoutBuilder(builder: (context, constraints) {
        final width =
            math.max(constraints.maxWidth, gutterWidth + _contentWidth);
        return Scrollbar(
          controller: _horizontal,
          notificationPredicate: (n) => n.depth == 0,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: Scrollbar(
                controller: _vertical,
                child: SelectionArea(
                  child: ListView.builder(
                    controller: _vertical,
                    itemExtent: _lineHeight,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    itemCount: lineCount,
                    itemBuilder: (context, i) {
                      final lineNo = i + 1;
                      final active = lineNo >= start && lineNo <= end;
                      return _CodeLine(
                        lineNo: lineNo,
                        span: _spans[i],
                        active: active,
                        gutterWidth: gutterWidth,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _CodeLine extends StatelessWidget {
  final int lineNo;
  final TextSpan span;
  final bool active;
  final double gutterWidth;

  const _CodeLine({
    required this.lineNo,
    required this.span,
    required this.active,
    required this.gutterWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: active ? AppColors.accentFill : null,
      child: Row(
        children: [
          Container(width: 3, color: active ? AppColors.accent : null),
          SizedBox(
            width: gutterWidth - 3,
            child: SelectionContainer.disabled(
              child: Padding(
                padding: const EdgeInsets.only(right: _gutterPadding),
                child: Text(
                  '$lineNo',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: _fontFamily,
                    fontFamilyFallback: _fontFallback,
                    fontSize: _fontSize,
                    color: active ? AppColors.accent : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Text.rich(
              span,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
            ),
          ),
        ],
      ),
    );
  }
}
