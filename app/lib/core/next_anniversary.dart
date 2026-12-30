import 'package:flutter/material.dart';

/// 다음에 올 기념일(100일 단위·주년).
Map<String, dynamic>? nextAnniversary(DateTime? startDate) {
  if (startDate == null) return null;
  final today = DateUtils.dateOnly(DateTime.now());
  final start = DateUtils.dateOnly(startDate);
  final milestones = [50, 100, 200, 300, 365, 500, 700, 730, 1000, 1095, 1461];
  for (final days in milestones) {
    final date = start.add(Duration(days: days - 1));
    if (date.isAfter(today)) {
      return {
        'name': '$days일',
        'date': date,
        'daysLeft': date.difference(today).inDays,
      };
    }
  }
  int year = today.year - start.year;
  if (DateTime(today.year, start.month, start.day).isBefore(today)) year++;
  final nextAnniv = DateTime(start.year + year, start.month, start.day);
  return {
    'name': '$year주년',
    'date': nextAnniv,
    'daysLeft': nextAnniv.difference(today).inDays,
  };
}
