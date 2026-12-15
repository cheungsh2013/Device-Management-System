class DataResult<T> {
  final T? data;
  final String? error;
  final bool isSuccess;

  const DataResult.success(T this.data)
      : error = null,
        isSuccess = true;

  const DataResult.error(String this.error)
      : data = null,
        isSuccess = false;

  R when<R>({
    required R Function(T data) success,
    required R Function(String message) failure,
  }) {
    if (isSuccess && data != null) {
      return success(data as T);
    } else {
      return failure(this.error ?? '未知錯誤');
    }
  }

  bool get isValid => isSuccess && data != null;
}

// 為Form配置服務添加的Result類
class Result<T> {
  final T? data;
  final String? error;
  final bool isSuccess;

  const Result.success(T this.data)
      : error = null,
        isSuccess = true;

  const Result.error(String this.error)
      : data = null,
        isSuccess = false;

  R when<R>({
    required R Function(T data) success,
    required R Function(String message) failure,
  }) {
    if (isSuccess && data != null) {
      return success(data as T);
    } else {
      return failure(this.error ?? '未知錯誤');
    }
  }

  bool get isValid => isSuccess && data != null;
} 