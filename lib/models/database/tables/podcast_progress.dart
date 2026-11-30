part of '../database.dart';

class PodcastProgressTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get episodeKey => text().unique()();
  IntColumn get positionMs => integer()();
  IntColumn get durationMs => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
}
