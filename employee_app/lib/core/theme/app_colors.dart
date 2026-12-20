import 'package:flutter/material.dart';

abstract final class AppColors {
  // Neutrals
  static const Color white = Color(0xFFFFFFFF);
  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate600 = Color(0xFF475569);
  static const Color slate900 = Color(0xFF0F172A);
  static const Color shadowColor = Color(0x0F0F172A);

  // Semantic
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF0284C7);

  // CRM Lead / Call / Follow-up Status Colors
  static const Color statusPending = Color(0xFFEA580C);
  static const Color statusPendingBg = Color(0xFFFFF7ED);

  static const Color statusCalled = Color(0xFF2563EB);
  static const Color statusCalledBg = Color(0xFFEFF6FF);

  static const Color statusFollowUp = Color(0xFF7C3AED);
  static const Color statusFollowUpBg = Color(0xFFF5F3FF);

  static const Color statusCompleted = Color(0xFF16A34A);
  static const Color statusCompletedBg = Color(0xFFF0FDF4);

  static const Color statusOverdue = Color(0xFFDC2626);
  static const Color statusOverdueBg = Color(0xFFFEF2F2);

  static const Color statusNotInterested = slate600;
  static const Color statusNotInterestedBg = slate100;

  // Soft Quick-Action Accents
  static const Color actionGreenBg = Color(0xFFDCFCE7);
  static const Color actionGreenFg = Color(0xFF15803D);

  static const Color actionPurpleBg = Color(0xFFF3E8FF);
  static const Color actionPurpleFg = Color(0xFF7E22CE);

  static const Color actionOrangeBg = Color(0xFFFFEDD5);
  static const Color actionOrangeFg = Color(0xFFC2410C);

  static const Color actionBlueBg = Color(0xFFDBEAFE);
  static const Color actionBlueFg = Color(0xFF1D4ED8);

  // Employee Role Palette (Modern Business Blue & White)
  static const Color employeePrimary = Color(0xFF1D4ED8);
  static const Color employeePrimaryDark = Color(0xFF1E40AF);
  static const Color employeeHeaderSurface = Color(0xFF2563EB);
  static const Color employeePrimaryContainer = Color(0xFFDBEAFE);
  static const Color softBlueSurface = Color(0xFFEFF6FF);
  static const Color employeeSecondary = Color(0xFF0D9488);
  static const Color employeeSecondaryContainer = Color(0xFFCCFBF1);
  static const Color employeeBackground = Color(0xFFF8FAFC);

  // Admin Role Palette (Executive Indigo & Purple)
  static const Color adminPrimary = Color(0xFF4F46E5);
  static const Color adminPrimaryDark = Color(0xFF3730A3);
  static const Color adminPrimaryContainer = Color(0xFFE0E7FF);
  static const Color adminSecondary = Color(0xFF6366F1);
  static const Color adminSecondaryContainer = Color(0xFFEEF2FF);
  static const Color adminBackground = Color(0xFFF5F6FA);
}
