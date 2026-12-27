/// Formato do JSON de painel (`"kind": "painel"`): relatório genérico em
/// blocos, seções e itens.
///
/// Veja `schema/utas-painel.schema.json` para a especificação formal.
library;

import 'cards.dart';

enum PainelLevel {
  ok,
  warning,
  error,
  neutral;

  static PainelLevel parse(dynamic value, String where) {
    if (value is String) {
      for (final level in values) {
        if (level.name == value) return level;
      }
    }
    throw FormatException(
      '$where deve ser "ok", "warning", "error" ou "neutral".',
    );
  }
}

/// Como os blocos são dispostos na tela.
enum PainelLayout {
  /// Lado a lado; empilham em janela estreita.
  blocos,

  /// Cada bloco é uma coluna; em janela estreita, rola para o lado.
  kanban;

  static PainelLayout parse(dynamic value) {
    if (value == null) return blocos;
    for (final layout in values) {
      if (layout.name == value) return layout;
    }
    throw const FormatException('"layout" deve ser "blocos" ou "kanban".');
  }
}

String? _optString(Map<String, dynamic> json, String field, String where) {
  final value = json[field];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('$where.$field deve ser uma string.');
  }
  return value;
}

String _reqString(Map<String, dynamic> json, String field, String where) {
  final value = json[field];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$where.$field é obrigatório (string).');
  }
  return value;
}

Map<String, dynamic> _asObject(dynamic json, String where) {
  if (json is! Map<String, dynamic>) {
    throw FormatException('$where deve ser um objeto.');
  }
  return json;
}

/// Fonte que o app consulta sozinho, no lugar de blocos prontos.
sealed class PainelSource {
  static const typeGithubPrs = 'github-prs';
  static const typeGithubCards = 'github-cards';
  static const defaultRefreshMinutes = 15;
  static const minRefreshMinutes = 5;

  /// Intervalo pedido no JSON, se houver.
  final int? requestedMinutes;

  /// Intervalo em vigor: o pedido (mínimo de 5) ou 15 minutos.
  final int refreshMinutes;

  const PainelSource({this.requestedMinutes, required this.refreshMinutes});

  /// O JSON pediu menos que o mínimo e o app usou o mínimo.
  bool get ajustadoAoMinimo =>
      requestedMinutes != null && requestedMinutes! < minRefreshMinutes;

  factory PainelSource.fromJson(dynamic json) {
    final map = _asObject(json, 'source');
    final type = map['type'];
    if (type != typeGithubPrs && type != typeGithubCards) {
      throw FormatException('source.type desconhecido: $type');
    }
    final raw = map['refreshMinutes'];
    int? requested;
    if (raw != null) {
      if (raw is! int || raw < 1) {
        throw const FormatException(
          'source.refreshMinutes deve ser um inteiro maior ou igual a 1.',
        );
      }
      requested = raw;
    }
    final refresh = requested == null
        ? defaultRefreshMinutes
        : (requested < minRefreshMinutes ? minRefreshMinutes : requested);
    if (type == typeGithubPrs) {
      return GithubPrsSource(
        requestedMinutes: requested,
        refreshMinutes: refresh,
        owner: _optString(map, 'owner', 'source'),
      );
    }
    return GithubCardsSource._fromMap(map, requested, refresh);
  }
}

/// PRs abertas do usuário.
class GithubPrsSource extends PainelSource {
  /// Filtra as PRs por dono (organização ou usuário).
  final String? owner;

  const GithubPrsSource({
    super.requestedMinutes,
    required super.refreshMinutes,
    this.owner,
  });
}

/// Cards de um board do GitHub Projects e as regras que os conferem.
class GithubCardsSource extends PainelSource {
  /// Dono (organização ou usuário) do board e dos repositórios.
  final String owner;

  /// Número do board.
  final int board;

  /// Colunas acompanhadas.
  final List<String> watch;

  final Map<CardSituation, CardRule> rules;

  const GithubCardsSource({
    super.requestedMinutes,
    required super.refreshMinutes,
    required this.owner,
    required this.board,
    required this.watch,
    required this.rules,
  });

  factory GithubCardsSource._fromMap(
    Map<String, dynamic> map,
    int? requested,
    int refresh,
  ) {
    final owner = _reqString(map, 'owner', 'source');
    if (owner == '@me') {
      throw const FormatException(
        'source.owner não aceita "@me": escreva o seu login do GitHub.',
      );
    }
    final board = map['board'];
    if (board is! int || board < 1) {
      throw const FormatException(
        'source.board é obrigatório (número do board, inteiro a partir de 1).',
      );
    }
    final watch = map['watch'];
    if (watch is! List ||
        watch.isEmpty ||
        watch.any((c) => c is! String || c.trim().isEmpty)) {
      throw const FormatException(
        'source.watch é obrigatório (lista não vazia de nomes de colunas).',
      );
    }
    final rules = _asObject(map['rules'], 'source.rules');
    return GithubCardsSource(
      requestedMinutes: requested,
      refreshMinutes: refresh,
      owner: owner,
      board: board,
      watch: watch.cast<String>(),
      rules: {
        for (final entry in rules.entries)
          _situation(entry.key): _rule(entry.value, 'source.rules.${entry.key}'),
      },
    );
  }

  static CardSituation _situation(String name) {
    for (final s in CardSituation.values) {
      if (s.name == name) return s;
    }
    throw FormatException(
      'source.rules.$name: situação desconhecida. Use '
      '${CardSituation.values.map((s) => s.name).join(', ')}.',
    );
  }

  static CardRule _rule(dynamic json, String where) {
    final map = _asObject(json, where);
    for (final field in map.keys) {
      if (field != 'column' && field != 'level') {
        throw FormatException(
          '$where.$field: campo desconhecido. Use "column" e/ou "level".',
        );
      }
    }
    final column = map['column'] == null
        ? null
        : _reqString(map, 'column', where);
    final level = switch (map['level']) {
      null || 'error' => CardResult.error,
      'warning' => CardResult.warning,
      _ => throw FormatException('$where.level deve ser "error" ou "warning".'),
    };
    if (column == null && map['level'] == null) {
      throw FormatException('$where está vazia: informe "column" e/ou "level".');
    }
    return CardRule(column: column, level: level);
  }
}

class Painel {
  final String title;
  final String? subtitle;
  final List<PainelBlock> blocks;
  final PainelLayout layout;

  /// Fonte de dados; quando presente, `blocks` vem da busca do app.
  final PainelSource? source;

  const Painel({
    required this.title,
    this.subtitle,
    required this.blocks,
    this.layout = PainelLayout.blocos,
    this.source,
  });

  factory Painel.fromJson(Map<String, dynamic> json) {
    final rawBlocks = json['blocks'];
    final rawSource = json['source'];
    if (rawSource != null && rawBlocks != null) {
      throw const FormatException(
        'painel com source e blocks: use um ou outro',
      );
    }
    final source = rawSource == null ? null : PainelSource.fromJson(rawSource);
    if (source == null && (rawBlocks is! List || rawBlocks.isEmpty)) {
      throw const FormatException('"blocks" deve ser uma lista não vazia.');
    }
    final title = json['title'];
    return Painel(
      title: title is String && title.trim().isNotEmpty ? title : 'Painel',
      subtitle: _optString(json, 'subtitle', 'raiz'),
      source: source,
      layout: PainelLayout.parse(json['layout']),
      blocks: [
        if (rawBlocks is List)
          for (var i = 0; i < rawBlocks.length; i++)
            PainelBlock.fromJson(rawBlocks[i], index: i),
      ],
    );
  }
}

class PainelBlock {
  final String? title;
  final String? subtitle;

  /// Cor do título da coluna no layout kanban.
  final PainelLevel level;

  /// Mensagem exibida no lugar das seções.
  final String? message;
  final List<PainelSection> sections;

  const PainelBlock({
    this.title,
    this.subtitle,
    this.level = PainelLevel.neutral,
    this.message,
    this.sections = const [],
  });

  factory PainelBlock.fromJson(dynamic json, {required int index}) {
    final where = 'blocks[$index]';
    final map = _asObject(json, where);
    final message = _optString(map, 'message', where);
    final rawSections = map['sections'];
    if (rawSections != null && rawSections is! List) {
      throw FormatException('$where.sections deve ser uma lista.');
    }
    final hasSections = rawSections is List && rawSections.isNotEmpty;
    final hasMessage = message != null && message.trim().isNotEmpty;
    if (!hasSections && !hasMessage) {
      throw FormatException(
        '$where precisa de "sections" (não vazia) ou "message".',
      );
    }
    return PainelBlock(
      title: _optString(map, 'title', where),
      subtitle: _optString(map, 'subtitle', where),
      level: map['level'] == null
          ? PainelLevel.neutral
          : PainelLevel.parse(map['level'], '$where.level'),
      message: message,
      sections: [
        if (rawSections is List)
          for (var i = 0; i < rawSections.length; i++)
            PainelSection.fromJson(
              rawSections[i],
              where: '$where.sections[$i]',
            ),
      ],
    );
  }
}

class PainelSection {
  final String? title;
  final PainelLevel level;
  final List<PainelItem> items;

  const PainelSection({this.title, required this.level, required this.items});

  factory PainelSection.fromJson(dynamic json, {required String where}) {
    final map = _asObject(json, where);
    final level = map['level'] == null
        ? PainelLevel.neutral
        : PainelLevel.parse(map['level'], '$where.level');
    final rawItems = map['items'];
    if (rawItems is! List) {
      throw FormatException('$where.items é obrigatório (lista).');
    }
    return PainelSection(
      title: _optString(map, 'title', where),
      level: level,
      items: [
        for (var i = 0; i < rawItems.length; i++)
          PainelItem.fromJson(
            rawItems[i],
            where: '$where.items[$i]',
            sectionLevel: level,
          ),
      ],
    );
  }
}

class PainelItem {
  /// Linha de identificação acima do título.
  final String? overline;
  final String title;
  final String? subtitle;
  final String? url;
  final PainelLevel level;
  final List<String> tags;
  final String? note;
  final List<PainelDetail> details;

  const PainelItem({
    this.overline,
    required this.title,
    this.subtitle,
    this.url,
    required this.level,
    this.tags = const [],
    this.note,
    this.details = const [],
  });

  factory PainelItem.fromJson(
    dynamic json, {
    required String where,
    required PainelLevel sectionLevel,
  }) {
    final map = _asObject(json, where);
    final rawTags = map['tags'];
    if (rawTags != null && rawTags is! List) {
      throw FormatException('$where.tags deve ser uma lista de strings.');
    }
    final rawDetails = map['details'];
    if (rawDetails != null && rawDetails is! List) {
      throw FormatException('$where.details deve ser uma lista.');
    }
    return PainelItem(
      overline: _optString(map, 'overline', where),
      title: _reqString(map, 'title', where),
      subtitle: _optString(map, 'subtitle', where),
      url: _optString(map, 'url', where),
      level: map['level'] == null
          ? sectionLevel
          : PainelLevel.parse(map['level'], '$where.level'),
      tags: [
        if (rawTags is List)
          for (var i = 0; i < rawTags.length; i++)
            if (rawTags[i] is String)
              rawTags[i] as String
            else
              throw FormatException('$where.tags[$i] deve ser uma string.'),
      ],
      note: _optString(map, 'note', where),
      details: [
        if (rawDetails is List)
          for (var i = 0; i < rawDetails.length; i++)
            PainelDetail.fromJson(rawDetails[i], where: '$where.details[$i]'),
      ],
    );
  }
}

class PainelDetail {
  final String text;
  final String? url;

  const PainelDetail({required this.text, this.url});

  factory PainelDetail.fromJson(dynamic json, {required String where}) {
    final map = _asObject(json, where);
    return PainelDetail(
      text: _reqString(map, 'text', where),
      url: _optString(map, 'url', where),
    );
  }
}
