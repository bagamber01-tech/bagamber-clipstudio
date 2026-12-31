/// Typed action lifecycle state exposed by every state controller command.
sealed class ActionResult<T> {
  const ActionResult();

  bool get isLoading => this is ActionLoading<T>;
  bool get isError => this is ActionFailure<T>;
}

final class ActionIdle<T> extends ActionResult<T> {
  const ActionIdle();
}

final class ActionLoading<T> extends ActionResult<T> {
  const ActionLoading({this.message});
  final String? message;
}

final class ActionSuccess<T> extends ActionResult<T> {
  const ActionSuccess(this.data, {this.message});
  final T data;
  final String? message;
}

final class ActionFailure<T> extends ActionResult<T> {
  const ActionFailure(this.message, {this.code});
  final String message;
  final String? code;
}
