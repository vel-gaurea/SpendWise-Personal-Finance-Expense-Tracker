/// Base exception for domain validation and business-rule failures.
class DomainException implements Exception {
  const DomainException(this.message);

  final String message;

  @override
  String toString() => 'DomainException: $message';
}

/// Thrown when input validation fails before persistence.
class ValidationException extends DomainException {
  const ValidationException(super.message);
}

/// Thrown when a requested entity cannot be found.
class NotFoundException extends DomainException {
  const NotFoundException(super.message);
}
