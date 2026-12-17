/// Tipe kesalahan terstruktur untuk lapisan service, repository, dan viewmodel.
sealed class AppFailure {
  const AppFailure(this.message, [this.code]);

  final String message;
  final String? code;
}

final class AuthFailure extends AppFailure {
  const AuthFailure(super.message, [super.code]);
}

final class StorageFailure extends AppFailure {
  const StorageFailure(super.message, [super.code]);
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure(super.message, [super.code]);
}

final class LocationFailure extends AppFailure {
  const LocationFailure(super.message, [super.code]);
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, [super.code]);
}

/// Hasil operasi yang eksplisit antara sukses atau gagal.
sealed class Result<T> {
  const Result();
}

final class Success<T> extends Result<T> {
  const Success(this.data);

  final T data;
}

final class Failure<T> extends Result<T> {
  const Failure(this.error);

  final AppFailure error;
}
