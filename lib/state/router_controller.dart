import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shared navigation & cross-screen handoff state (e.g. Download/Library -> AI Clip).
class RouterState {
  const RouterState({
    this.tabIndex = 0,
    this.pendingClipUrl,
    this.pendingClipLocalPath,
    this.handoffNonce = 0,
  });

  final int tabIndex;
  final String? pendingClipUrl;
  final String? pendingClipLocalPath;
  final int handoffNonce;
}

class RouterController extends Notifier<RouterState> {
  @override
  RouterState build() => const RouterState();

  void selectTab(int index) {
    state = RouterState(tabIndex: index.clamp(0, 3), handoffNonce: state.handoffNonce);
  }

  void openAiClipWithUrl(String url) {
    state = RouterState(
      tabIndex: 1,
      pendingClipUrl: url,
      handoffNonce: state.handoffNonce + 1,
    );
  }

  void openAiClipWithLocalFile(String path) {
    state = RouterState(
      tabIndex: 1,
      pendingClipLocalPath: path,
      handoffNonce: state.handoffNonce + 1,
    );
  }

  void consumeHandoff() {
    state = RouterState(tabIndex: state.tabIndex, handoffNonce: state.handoffNonce);
  }
}

final routerControllerProvider =
    NotifierProvider<RouterController, RouterState>(RouterController.new);
