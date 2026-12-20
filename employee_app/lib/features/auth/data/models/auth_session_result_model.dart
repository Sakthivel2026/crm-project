import '../../domain/entities/auth_session_result.dart';
import 'auth_tokens_model.dart';
import 'auth_user_model.dart';

class AuthSessionResultModel {
  const AuthSessionResultModel({required this.user, required this.tokens});

  final AuthUserModel user;
  final AuthTokensModel tokens;

  factory AuthSessionResultModel.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'];
    final tokensJson = json['tokens'];

    if (userJson is! Map<String, dynamic> ||
        tokensJson is! Map<String, dynamic>) {
      throw const FormatException('Invalid auth session payload structure');
    }

    return AuthSessionResultModel(
      user: AuthUserModel.fromJson(userJson),
      tokens: AuthTokensModel.fromJson(tokensJson),
    );
  }

  Map<String, dynamic> toJson() {
    return {'user': user.toJson(), 'tokens': tokens.toJson()};
  }

  AuthSessionResult toEntity() {
    return AuthSessionResult(user: user.toEntity(), tokens: tokens.toEntity());
  }
}
