import 'package:material_ui/material_ui.dart';

enum LetterType {
  story,
  visual,
  interactive;

  static LetterType fromString(String value) {
    switch (value) {
      case 'visual':
        return LetterType.visual;
      case 'interactive':
        return LetterType.interactive;
      case 'story':
      default:
        return LetterType.story;
    }
  }

  String toWireString() => name;
}

class Letter {
  const Letter({
    required this.id,
    required this.date,
    required this.displayDate,
    required this.genre,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.envelopeColorHex,
    required this.envelopeFlapColorHex,
    required this.stampColorHex,
    required this.stampIcon,
    required this.paperColorHex,
    required this.sizeKb,
    this.illustrationKey,
    this.imageUrl,
    this.caption,
    this.body = const [],
    this.htmlContent,
    this.ps,
    this.gameMode = 'inline',
    this.gameHeight = 320,
    this.gameOrientation = 'any',
    this.itemFile,
    this.contentUrl,
  });

  final String id;
  final String date;
  final String displayDate;
  final String genre;
  final LetterType type;
  final String title;
  final String subtitle;
  final String envelopeColorHex;
  final String envelopeFlapColorHex;
  final String stampColorHex;
  final String stampIcon;
  final String paperColorHex;
  final int sizeKb;
  final String? illustrationKey;
  final String? imageUrl;
  final String? caption;
  final List<String> body;
  final String? htmlContent;
  final String? ps;
  final String gameMode;
  final double gameHeight;
  final String gameOrientation;
  final String? itemFile;
  final String? contentUrl;

  bool get isFullscreenGame => gameMode == 'fullscreen';

  /// True when this catalog entry only holds summary metadata and its full
  /// payload (`body` / `htmlContent`) must be downloaded individually on demand.
  bool get needsDownload {
    final hasRemotePointer = (itemFile != null && itemFile!.isNotEmpty) ||
        (contentUrl != null && contentUrl!.isNotEmpty);
    if (!hasRemotePointer) return false;
    if (type == LetterType.interactive) {
      return htmlContent == null || htmlContent!.isEmpty;
    }
    return body.isEmpty &&
        (caption == null || caption!.isEmpty) &&
        (imageUrl == null || imageUrl!.isEmpty);
  }

  Color get envelopeColor => parseHexColor(envelopeColorHex, const Color(0xFFFFE3EC));
  Color get envelopeFlapColor => parseHexColor(envelopeFlapColorHex, const Color(0xFFFFC2D6));
  Color get stampColor => parseHexColor(stampColorHex, const Color(0xFFFF85A1));
  Color get paperColor => parseHexColor(paperColorHex, const Color(0xFFFFFDF7));

  factory Letter.fromJson(Map<String, dynamic> json) {
    final rawBody = json['body'];
    final bodyList = rawBody is List
        ? rawBody.map((e) => e.toString()).toList()
        : const <String>[];

    return Letter(
      id: (json['id'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      displayDate: (json['displayDate'] ?? json['date'] ?? '').toString(),
      genre: (json['genre'] ?? 'ほっこり').toString(),
      type: LetterType.fromString((json['type'] ?? 'story').toString()),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      envelopeColorHex: (json['envelopeColor'] ?? '#FFE3EC').toString(),
      envelopeFlapColorHex: (json['envelopeFlapColor'] ?? '#FFC2D6').toString(),
      stampColorHex: (json['stampColor'] ?? '#FF85A1').toString(),
      stampIcon: (json['stampIcon'] ?? '✉️').toString(),
      paperColorHex: (json['paperColor'] ?? '#FFFDF7').toString(),
      sizeKb: (json['sizeKb'] is num) ? (json['sizeKb'] as num).round() : 16,
      illustrationKey: json['illustrationKey']?.toString(),
      imageUrl: json['imageUrl']?.toString(),
      caption: json['caption']?.toString(),
      body: bodyList,
      htmlContent: json['htmlContent']?.toString(),
      ps: json['ps']?.toString(),
      gameMode: (json['gameMode'] ?? 'inline').toString(),
      gameHeight: (json['gameHeight'] is num)
          ? (json['gameHeight'] as num).toDouble().clamp(240.0, 560.0)
          : 320.0,
      gameOrientation: (json['gameOrientation'] ?? 'any').toString(),
      itemFile: json['itemFile']?.toString(),
      contentUrl: json['contentUrl']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date,
      'displayDate': displayDate,
      'genre': genre,
      'type': type.toWireString(),
      'title': title,
      'subtitle': subtitle,
      'envelopeColor': envelopeColorHex,
      'envelopeFlapColor': envelopeFlapColorHex,
      'stampColor': stampColorHex,
      'stampIcon': stampIcon,
      'paperColor': paperColorHex,
      'sizeKb': sizeKb,
      if (illustrationKey != null) 'illustrationKey': illustrationKey,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (caption != null) 'caption': caption,
      if (body.isNotEmpty) 'body': body,
      if (htmlContent != null) 'htmlContent': htmlContent,
      if (ps != null) 'ps': ps,
      if (gameMode != 'inline') 'gameMode': gameMode,
      if (gameHeight != 320.0) 'gameHeight': gameHeight,
      if (gameOrientation != 'any') 'gameOrientation': gameOrientation,
      if (itemFile != null && itemFile!.isNotEmpty) 'itemFile': itemFile,
      if (contentUrl != null && contentUrl!.isNotEmpty) 'contentUrl': contentUrl,
    };
  }

  static Color parseHexColor(String hex, Color fallback) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }
}

class LetterCatalog {
  const LetterCatalog({
    required this.schemaVersion,
    required this.updatedAt,
    required this.letters,
  });

  final int schemaVersion;
  final String updatedAt;
  final List<Letter> letters;

  factory LetterCatalog.fromJson(Map<String, dynamic> json) {
    final rawLetters = json['letters'];
    final items = rawLetters is List
        ? rawLetters
            .whereType<Map<String, dynamic>>()
            .map(Letter.fromJson)
            .toList()
        : const <Letter>[];
    return LetterCatalog(
      schemaVersion: (json['schemaVersion'] is num)
          ? (json['schemaVersion'] as num).toInt()
          : 1,
      updatedAt: (json['updatedAt'] ?? '').toString(),
      letters: items,
    );
  }
}
