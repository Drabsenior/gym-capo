import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/api_exception.dart';

DioException _withResponse(int code, Object? body) {
  final request = RequestOptions(path: '/x');
  return DioException(
    requestOptions: request,
    response: Response(requestOptions: request, statusCode: code, data: body),
  );
}

void main() {
  test('422 keeps the first message for each field', () {
    final e = ApiException.fromDio(
      _withResponse(422, {
        'message': 'The email has already been taken.',
        'errors': {
          'email': ['The email has already been taken.'],
          'password': ['Too short.', 'Needs a number.'],
        },
      }),
    );

    expect(e.statusCode, 422);
    expect(e.fieldErrors, {
      'email': 'The email has already been taken.',
      'password': 'Too short.',
    });
  });

  test('no response means a network problem', () {
    final e = ApiException.fromDio(
      DioException.connectionTimeout(
        timeout: const Duration(seconds: 5),
        requestOptions: RequestOptions(path: '/x'),
      ),
    );

    expect(e.isNetwork, isTrue);
    expect(e.message, contains("Can't reach the server"));
  });

  test('429 explains the rate limit', () {
    final e = ApiException.fromDio(
      _withResponse(429, {'message': 'Too Many Attempts.'}),
    );
    expect(e.message, 'Too many attempts. Wait a minute and try again.');
  });

  test('the PIN lockout 429 keeps its field error', () {
    final e = ApiException.fromDio(
      _withResponse(429, {
        'message': 'Too many wrong PINs. Try again in 15 min.',
        'errors': {
          'pin': ['Too many wrong PINs. Try again in 15 min.'],
        },
      }),
    );
    expect(e.fieldErrors['pin'], 'Too many wrong PINs. Try again in 15 min.');
  });

  test('401 is flagged as unauthorized', () {
    expect(
      ApiException.fromDio(_withResponse(401, null)).isUnauthorized,
      isTrue,
    );
  });

  test('an error that names a reason keeps its own message', () {
    final busy = ApiException.fromDio(
      _withResponse(429, {
        'message': 'The AI is catching its breath.',
        'reason': 'busy',
      }),
    );
    expect(busy.message, 'The AI is catching its breath.');
    expect(busy.reason, 'busy');

    // Laravel's plain throttle message is replaced by a friendlier one.
    final throttled = ApiException.fromDio(
      _withResponse(429, {'message': 'Too Many Attempts.'}),
    );
    expect(
      throttled.message,
      'Too many attempts. Wait a minute and try again.',
    );
    expect(throttled.reason, isNull);
  });
}
