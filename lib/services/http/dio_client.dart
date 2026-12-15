import 'package:dio/dio.dart';

abstract class ApiClient {
  Future<Response> get(String path, {Map<String, dynamic>? params});
  Future<Response> post(String path, dynamic data);
}

class DioClient implements ApiClient {
  final Dio _dio = Dio(BaseOptions(
    baseUrl: 'https://api.example.com',
    connectTimeout: 5000,
    receiveTimeout: 3000,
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