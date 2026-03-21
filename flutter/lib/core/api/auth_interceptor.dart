import 'package:dio/dio.dart';

class AuthInterceptor extends Interceptor {
  final String? Function() getToken;
  final void Function() onUnauthorized;

  AuthInterceptor({required this.getToken, required this.onUnauthorized});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = getToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      // Don't loop on the login endpoint itself
      if (!err.requestOptions.path.contains('/auth/login')) {
        onUnauthorized();
      }
    }
    handler.next(err);
  }
}
