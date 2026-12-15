import 'package:dio/dio.dart';

abstract class ApiClient {
  Future<Response> get(String path, {Map<String, dynamic>? params});
  Future<Response> post(String path, dynamic data);
}

class DioClient implements ApiClient {
  final Dio _dio = Dio(BaseOptions(
    baseUrl: 'https://api.example.com',
    connectTimeout: const Duration(milliseconds: 5000),
    receiveTimeout: const Duration(milliseconds: 3000),
  ));

  @override
  Future<Response> get(String path, {Map<String, dynamic>? params}) async {
    try {
      return await _dio.get(path, queryParameters: params);
    } on DioException catch (e) {
      throw NetworkException.fromDioError(e);
    }
  }

  @override
  Future<Response> post(String path, dynamic data) async {
    // Implementation needed
    throw UnimplementedError();
  }
} 
class NetworkException implements Exception {
  final String message;
  NetworkException(this.message);
  factory NetworkException.fromDioError(DioException e) =>
      NetworkException(e.message ?? '網絡錯誤');
  @override
  String toString() => message;
}
