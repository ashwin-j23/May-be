import '../../shared/models/token_set.dart' as models;

class AuthResult {
  final models.TokenSet? tokens;
  final String? error;

  const AuthResult._({this.tokens, this.error});

  const AuthResult.success(models.TokenSet tokens) : this._(tokens: tokens);
  const AuthResult.failure(String error) : this._(error: error);

  bool get isSuccess => tokens != null;
  bool get isFailure => error != null;
}
