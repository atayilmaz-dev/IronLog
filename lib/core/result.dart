/// Typed failures that repositories return instead of throwing.
sealed class Failure {
  const Failure(this.message);

  /// User-facing message, safe to show in the UI.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// No connection, DNS failure or timeout.
final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'No internet connection. Check your network and retry.',
  ]);
}

/// The server answered with an error status (e.g. 500).
final class ServerFailure extends Failure {
  const ServerFailure([
    super.message = 'The exercise server is having problems. Try again later.',
  ]);
}

/// The server answered, but the body could not be understood.
final class ParseFailure extends Failure {
  const ParseFailure([
    super.message = 'Received unexpected data from the exercise server.',
  ]);
}

/// A local database read or write failed.
final class DatabaseFailure extends Failure {
  const DatabaseFailure([super.message = 'Could not save data on this device.']);
}

/// User input was rejected.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// Either a success value or a typed [Failure]. No raw exceptions reach the UI.
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;

  /// Returns the value on success, or null on failure.
  T? get valueOrNull => switch (this) {
        Success<T>(:final value) => value,
        Err<T>() => null,
      };

  /// Returns the failure, or null on success.
  Failure? get failureOrNull => switch (this) {
        Success<T>() => null,
        Err<T>(:final failure) => failure,
      };
}

final class Success<T> extends Result<T> {
  const Success(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;
}
