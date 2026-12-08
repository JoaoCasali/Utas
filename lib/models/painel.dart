/// Formato do JSON de painel (`"kind": "painel"`): relatório genérico em
/// blocos, seções e itens.
///
/// Veja `schema/utas-painel.schema.json` para a especificação formal.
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

class Painel {
  final String title;
  final String? subtitle;
  final List<PainelBlock> blocks;

  const Painel({required this.title, this.subtitle, required this.blocks});

  factory Painel.fromJson(Map<String, dynamic> json) {
    final rawBlocks = json['blocks'];
    if (rawBlocks is! List || rawBlocks.isEmpty) {
      throw const FormatException('"blocks" deve ser uma lista não vazia.');
    }
    final title = json['title'];
    return Painel(
      title: title is String && title.trim().isNotEmpty ? title : 'Painel',
      subtitle: _optString(json, 'subtitle', 'raiz'),
      blocks: [
        for (var i = 0; i < rawBlocks.length; i++)
          PainelBlock.fromJson(rawBlocks[i], index: i),
      ],
    );
  }
}

class PainelBlock {
  final String? title;
  final String? subtitle;

  /// Mensagem exibida no lugar das seções.
  final String? message;
  final List<PainelSection> sections;

  const PainelBlock({
    this.title,
    this.subtitle,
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
