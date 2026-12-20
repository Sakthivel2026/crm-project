import 'package:flutter/material.dart';

class FollowUpScheduleValidationResult {
  const FollowUpScheduleValidationResult._({
    required this.isValid,
    this.dateError,
    this.timeError,
    this.notesError,
    this.scheduledAtUtc,
    this.normalizedNotes,
  });

  const FollowUpScheduleValidationResult.invalid({
    String? dateError,
    String? timeError,
    String? notesError,
  }) : this._(
         isValid: false,
         dateError: dateError,
         timeError: timeError,
         notesError: notesError,
       );

  const FollowUpScheduleValidationResult.valid({
    required DateTime scheduledAtUtc,
    String? normalizedNotes,
  }) : this._(
         isValid: true,
         scheduledAtUtc: scheduledAtUtc,
         normalizedNotes: normalizedNotes,
       );

  final bool isValid;
  final String? dateError;
  final String? timeError;
  final String? notesError;
  final DateTime? scheduledAtUtc;
  final String? normalizedNotes;

  String? get firstError => dateError ?? timeError ?? notesError;
}

abstract final class FollowUpScheduleValidator {
  static const int maxNotesLength = 2000;

  static DateTime combineLocalDateAndTime(DateTime date, TimeOfDay time) {
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  static FollowUpScheduleValidationResult validate({
    required DateTime? date,
    required TimeOfDay? time,
    String? notes,
    DateTime? now,
  }) {
    final referenceLocal = (now ?? DateTime.now()).toLocal();
    final todayDateOnly = DateTime(
      referenceLocal.year,
      referenceLocal.month,
      referenceLocal.day,
    );

    String? dateError;
    String? timeError;
    String? notesError;

    if (date == null) {
      dateError = 'Please select a follow-up date.';
    } else {
      final selectedDateOnly = DateTime(date.year, date.month, date.day);
      if (selectedDateOnly.isBefore(todayDateOnly)) {
        dateError = 'Follow-up date cannot be in the past.';
      }
    }

    if (time == null) {
      timeError = 'Please select a follow-up time.';
    } else if (date != null && dateError == null) {
      final combinedLocal = combineLocalDateAndTime(date, time);
      if (!combinedLocal.isAfter(referenceLocal)) {
        timeError = 'Follow-up time must be in the future.';
      }
    }

    final trimmedNotes = notes?.trim();
    if (trimmedNotes != null && trimmedNotes.length > maxNotesLength) {
      notesError = 'Follow-up notes cannot exceed $maxNotesLength characters.';
    }

    if (dateError != null || timeError != null || notesError != null) {
      return FollowUpScheduleValidationResult.invalid(
        dateError: dateError,
        timeError: timeError,
        notesError: notesError,
      );
    }

    final combinedLocal = combineLocalDateAndTime(date!, time!);
    return FollowUpScheduleValidationResult.valid(
      scheduledAtUtc: combinedLocal.toUtc(),
      normalizedNotes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
    );
  }
}
