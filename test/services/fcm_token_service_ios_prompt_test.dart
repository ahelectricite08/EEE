import 'package:dvcr/services/fcm_token_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('popup iOS seulement si jamais demandé', () {
    expect(
      FcmTokenService.shouldPromptIos(AuthorizationStatus.notDetermined),
      isTrue,
    );
    expect(
      FcmTokenService.shouldPromptIos(AuthorizationStatus.denied),
      isFalse,
    );
    expect(
      FcmTokenService.shouldPromptIos(AuthorizationStatus.authorized),
      isFalse,
    );
    expect(
      FcmTokenService.shouldPromptIos(AuthorizationStatus.provisional),
      isFalse,
    );
  });
}
