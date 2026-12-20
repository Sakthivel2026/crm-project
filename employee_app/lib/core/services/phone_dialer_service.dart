import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

enum PhoneDialStatus {
  launched,
  missingNumber,
  invalidNumber,
  unavailable,
  failed,
}

class PhoneDialResult {
  const PhoneDialResult({
    required this.status,
    this.normalizedNumber,
    this.message,
  });

  final PhoneDialStatus status;
  final String? normalizedNumber;
  final String? message;

  bool get isSuccess => status == PhoneDialStatus.launched;
}

final phoneDialerServiceProvider = Provider<PhoneDialerService>((ref) {
  return const UrlLauncherPhoneDialerService();
});

abstract interface class PhoneDialerService {
  Future<PhoneDialResult> launchDialer(String? rawPhoneNumber);
}

class UrlLauncherPhoneDialerService implements PhoneDialerService {
  const UrlLauncherPhoneDialerService();

  static final RegExp _dialablePattern = RegExp(r'^\+?\d{6,20}$');

  static String? normalizeDialableNumber(String? rawPhoneNumber) {
    if (rawPhoneNumber == null) return null;
    final trimmed = rawPhoneNumber.trim();
    if (trimmed.isEmpty) return null;

    final stripped = trimmed.replaceAll(RegExp(r'[\s\-\.\(\)]'), '');
    if (!_dialablePattern.hasMatch(stripped)) {
      return null;
    }
    return stripped;
  }

  @override
  Future<PhoneDialResult> launchDialer(String? rawPhoneNumber) async {
    if (rawPhoneNumber == null || rawPhoneNumber.trim().isEmpty) {
      return const PhoneDialResult(
        status: PhoneDialStatus.missingNumber,
        message: 'No phone number is available for this lead.',
      );
    }

    final normalized = normalizeDialableNumber(rawPhoneNumber);
    if (normalized == null) {
      return const PhoneDialResult(
        status: PhoneDialStatus.invalidNumber,
        message: 'Lead phone number format is invalid for dialing.',
      );
    }

    final uri = Uri(scheme: 'tel', path: normalized);

    try {
      final canLaunch = await canLaunchUrl(uri);
      if (!canLaunch) {
        return const PhoneDialResult(
          status: PhoneDialStatus.unavailable,
          normalizedNumber: null,
          message: 'Phone dialer is not available on this device.',
        );
      }

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        return const PhoneDialResult(
          status: PhoneDialStatus.failed,
          message: 'Unable to open the phone dialer.',
        );
      }

      return PhoneDialResult(
        status: PhoneDialStatus.launched,
        normalizedNumber: normalized,
      );
    } on PlatformException {
      return const PhoneDialResult(
        status: PhoneDialStatus.failed,
        message: 'Unable to open the phone dialer.',
      );
    } catch (_) {
      return const PhoneDialResult(
        status: PhoneDialStatus.failed,
        message: 'Unable to open the phone dialer.',
      );
    }
  }
}
