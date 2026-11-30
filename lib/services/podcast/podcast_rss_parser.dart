import 'dart:io';

import 'package:html/parser.dart' as html_parser;
import 'package:spotube/models/podcast/podcast.dart';
import 'package:xml/xml.dart';

class PodcastRssParser {
  const PodcastRssParser();

  PodcastFeed parse(String source, PodcastShow fallbackShow) {
    late final XmlDocument document;
    try {
      document = XmlDocument.parse(source);
    } on XmlException catch (error) {
      throw PodcastFeedFormatException('Malformed podcast RSS XML: $error');
    }

    final root = document.rootElement;
    if (root.name.local != 'rss') {
      throw const PodcastFeedFormatException(
        'Unsupported podcast feed format. Expected an RSS 2.x document.',
      );
    }

    XmlElement? channel;
    for (final child in root.childElements) {
      if (child.name.local == 'channel') {
        channel = child;
        break;
      }
    }
    if (channel == null) {
      throw const PodcastFeedFormatException(
        'RSS feed does not contain a channel element.',
      );
    }

    final showTitle = _childText(channel, 'title') ?? fallbackShow.title;
    final showDescription = _cleanDescription(
      _childText(channel, 'description') ??
          _childText(channel, 'summary') ??
          _childText(channel, 'encoded'),
    );
    final showArtwork = _channelArtwork(channel) ?? fallbackShow.artworkUrl;
    final itemElements =
        channel.childElements.where((element) => element.name.local == 'item');
    final episodes = <PodcastEpisode>[];
    final issues = <PodcastFeedIssue>[];

    for (final item in itemElements) {
      final title = _childText(item, 'title')?.trim();
      final displayTitle =
          title == null || title.isEmpty ? 'Untitled episode' : title;
      final enclosure = _enclosureUrl(item);
      if (enclosure == null) {
        issues.add(PodcastFeedIssue(
          episodeTitle: displayTitle,
          reason: 'Missing or invalid HTTP(S) audio enclosure URL.',
        ));
        continue;
      }

      final guid = _childText(item, 'guid');
      episodes.add(
        PodcastEpisode(
          id: (guid == null || guid.trim().isEmpty)
              ? enclosure.toString()
              : guid.trim(),
          title: displayTitle,
          description: _cleanDescription(
                _childText(item, 'encoded') ??
                    _childText(item, 'content') ??
                    _childText(item, 'description') ??
                    _childText(item, 'summary'),
              ) ??
              '',
          publishedAt: _publicationDate(_childText(item, 'pubDate')),
          duration: _duration(_childText(item, 'duration')),
          artworkUrl: _episodeArtwork(item) ?? showArtwork,
          enclosureUrl: enclosure,
        ),
      );
    }

    return PodcastFeed(
      show: fallbackShow.copyWithFeedMetadata(
        title: showTitle,
        author: _childText(channel, 'author') ??
            _childText(channel, 'creator') ??
            fallbackShow.author,
        artworkUrl: showArtwork,
        description: showDescription,
        episodeCount: episodes.length,
      ),
      episodes: List.unmodifiable(episodes),
      issues: List.unmodifiable(issues),
    );
  }

  String? _childText(XmlElement parent, String localName) {
    for (final child in parent.childElements) {
      if (child.name.local == localName) {
        final value = child.innerText.trim();
        if (value.isNotEmpty) return value;
      }
    }
    return null;
  }

  Uri? _channelArtwork(XmlElement channel) {
    for (final child in channel.childElements) {
      if (child.name.local == 'image') {
        final url = _childText(child, 'url');
        final uri = _validHttpUri(url);
        if (uri != null) return uri;
      }
      if (child.name.local == 'image') {
        final uri = _validHttpUri(child.getAttribute('href'));
        if (uri != null) return uri;
      }
    }
    return null;
  }

  Uri? _episodeArtwork(XmlElement item) {
    for (final child in item.childElements) {
      if (child.name.local == 'image') {
        final uri = _validHttpUri(child.getAttribute('href')) ??
            _validHttpUri(child.innerText.trim());
        if (uri != null) return uri;
      }
    }
    return null;
  }

  Uri? _enclosureUrl(XmlElement item) {
    for (final child in item.childElements) {
      if (child.name.local != 'enclosure') continue;
      final type = child.getAttribute('type')?.toLowerCase();
      if (type != null &&
          !type.startsWith('audio/') &&
          type != 'application/octet-stream') {
        continue;
      }
      final uri = _validHttpUri(child.getAttribute('url'));
      if (uri != null) return uri;
    }
    return null;
  }

  DateTime? _publicationDate(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    final isoDate = DateTime.tryParse(trimmed);
    if (isoDate != null) return isoDate.toUtc();

    final rfc822 = RegExp(
      r'^(?:[A-Za-z]{3},?\s+)?(\d{1,2})\s+([A-Za-z]{3})\s+'
      r'(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s+'
      r'([A-Za-z]+|[+-]\d{4})$',
    ).firstMatch(trimmed);
    if (rfc822 != null) {
      final month = _monthNumbers[rfc822.group(2)!.toLowerCase()];
      if (month != null) {
        var year = int.parse(rfc822.group(3)!);
        if (year < 100) year += year < 50 ? 2000 : 1900;
        final localTime = DateTime.utc(
          year,
          month,
          int.parse(rfc822.group(1)!),
          int.parse(rfc822.group(4)!),
          int.parse(rfc822.group(5)!),
          int.parse(rfc822.group(6) ?? '0'),
        );
        final zone = rfc822.group(7)!.toUpperCase();
        final offset = _timezoneOffsets[zone] ?? _numericTimezoneOffset(zone);
        if (offset != null) {
          return localTime.subtract(Duration(minutes: offset));
        }
      }
    }

    final normalized = trimmed.replaceFirst(
      RegExp(r'\s+(UT|UTC|GMT)$', caseSensitive: false),
      ' GMT',
    );
    try {
      return HttpDate.parse(normalized).toUtc();
    } on FormatException {
      return null;
    }
  }

  static const _monthNumbers = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  static const _timezoneOffsets = {
    'UT': 0,
    'UTC': 0,
    'GMT': 0,
    'Z': 0,
    'EST': -300,
    'EDT': -240,
    'CST': -360,
    'CDT': -300,
    'MST': -420,
    'MDT': -360,
    'PST': -480,
    'PDT': -420,
  };

  int? _numericTimezoneOffset(String zone) {
    if (!RegExp(r'^[+-]\d{4}$').hasMatch(zone)) return null;
    final hours = int.parse(zone.substring(1, 3));
    final minutes = int.parse(zone.substring(3, 5));
    if (hours > 23 || minutes > 59) return null;
    final sign = zone.startsWith('-') ? -1 : 1;
    return sign * (hours * 60 + minutes);
  }

  Duration? _duration(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parts = value.trim().split(':');
    if (parts.length > 3 || parts.any((part) => int.tryParse(part) == null)) {
      return null;
    }
    final values = parts.map(int.parse).toList();
    if (values.any((part) => part < 0)) return null;
    final seconds = switch (values.length) {
      1 => values[0],
      2 => values[0] * 60 + values[1],
      3 => values[0] * 3600 + values[1] * 60 + values[2],
      _ => 0,
    };
    return Duration(seconds: seconds);
  }

  String? _cleanDescription(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = html_parser.parse(value).body?.text ?? value;
    final normalized = parsed.replaceAll(RegExp(r'\s+'), ' ').trim();
    return normalized.isEmpty ? null : normalized;
  }

  Uri? _validHttpUri(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return null;
    }
    return uri;
  }
}
