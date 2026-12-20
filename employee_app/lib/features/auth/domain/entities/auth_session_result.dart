import 'auth_tokens.dart';
import 'auth_user.dart';

class AuthSessionResult {
  const AuthSessionResult({required this.user, required this.tokens});

  final AuthUser user;
  final AuthTokens tokens;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthSessionResult &&
        other.user == user &&
        other.tokens == tokens;
  }

  @override
  int get hashCode => Object.hash(user, tokens);
}
