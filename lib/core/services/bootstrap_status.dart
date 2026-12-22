import 'package:flutter/foundation.dart';

enum AppBootstrapStage {
  starting,
  localStorage,
  cloudConnection,
  syncingData,
  ready,
}

@immutable
class AppBootstrapState {
  const AppBootstrapState({
    required this.stage,
    required this.progress,
    required this.message,
    this.localReady = false,
    this.isReady = false,
    this.offlineMode = false,
  });

  const AppBootstrapState.initial()
    : stage = AppBootstrapStage.starting,
      progress = 0.08,
      message = 'Preparando tu espacio...',
      localReady = false,
      isReady = false,
      offlineMode = false;

  final AppBootstrapStage stage;
  final double progress;
  final String message;
  final bool localReady;
  final bool isReady;
  final bool offlineMode;

  AppBootstrapState copyWith({
    AppBootstrapStage? stage,
    double? progress,
    String? message,
    bool? localReady,
    bool? isReady,
    bool? offlineMode,
  }) {
    return AppBootstrapState(
      stage: stage ?? this.stage,
      progress: progress ?? this.progress,
      message: message ?? this.message,
      localReady: localReady ?? this.localReady,
      isReady: isReady ?? this.isReady,
      offlineMode: offlineMode ?? this.offlineMode,
    );
  }
}

final ValueNotifier<String?> firebaseBootstrapError = ValueNotifier<String?>(
  null,
);

final ValueNotifier<int> trainingSyncRevision = ValueNotifier<int>(0);

final ValueNotifier<AppBootstrapState> appBootstrapState =
    ValueNotifier<AppBootstrapState>(const AppBootstrapState.initial());
