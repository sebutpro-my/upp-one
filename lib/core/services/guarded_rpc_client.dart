// UPP ONE. Session-bound RPC transport shared by operational modules.
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_access_profile_service.dart';
import 'supabase_service.dart';

typedef RpcRunner = Future<Object?> Function(
    String name, Map<String, Object?> params);

enum RpcFailure {
  serviceUnavailable('Perkhidmatan belum tersedia. Sila cuba semula.'),
  sessionChanged('Sesi anda telah berubah. Sila log masuk semula.'),
  accessDenied('Tindakan ini tidak dibenarkan untuk akaun anda.'),
  invalidInput('Maklumat tidak diterima. Sila semak semula borang.'),
  duplicate('Nombor atau rekod ini telah digunakan. Semak rekod sedia ada.'),
  limitReached('Had bilangan gambar bagi lawatan ini telah dicapai.'),
  notFound('Rekod tidak dijumpai atau tidak lagi boleh diakses.'),
  requestFailed('Maklumat gagal dimuatkan. Sila cuba semula.'),
  outcomeUnknown('Keputusan simpanan tidak dapat dipastikan. '
      'Muat semula dan semak rekod sebelum mencuba lagi.');

  final String message;
  const RpcFailure(this.message);
}

class RpcException implements Exception {
  final RpcFailure failure;
  const RpcException(this.failure);

  @override
  String toString() => 'RpcException(${failure.name})';
}

class GuardedRpcClient {
  final AccessSessionIdentity identity;
  final AccessSessionIdentity? Function() _currentIdentity;
  final bool Function() _isAvailable;
  final RpcRunner _run;
  final Duration _timeout;

  GuardedRpcClient._(this.identity, this._currentIdentity, this._isAvailable,
      this._run, this._timeout);

  GuardedRpcClient(AccessSessionIdentity identity)
      : this._(
          identity,
          SupabaseAccessProfileService.currentIdentity,
          () => SupabaseService.isInitialized &&
              !SupabaseService.recoverySession.blocksNormalAccess,
          (name, params) async =>
              await SupabaseService.client.rpc(name, params: params),
          const Duration(seconds: 15),
        );

  GuardedRpcClient.withDependencies({
    required AccessSessionIdentity identity,
    required AccessSessionIdentity? Function() currentIdentity,
    required bool Function() isAvailable,
    required RpcRunner run,
    Duration timeout = const Duration(seconds: 15),
  }) : this._(identity, currentIdentity, isAvailable, run, timeout);

  // Checked before sending and again before any response is exposed.
  void _checkSession() {
    if (!_isAvailable()) {
      throw const RpcException(RpcFailure.serviceUnavailable);
    }
    if (!identity.isValid || !identity.matches(_currentIdentity())) {
      throw const RpcException(RpcFailure.sessionChanged);
    }
  }

  Future<T> call<T>(String name, Map<String, Object?> params,
      T Function(Object?) parse, {bool mutation = false}) async {
    final fallback =
        mutation ? RpcFailure.outcomeUnknown : RpcFailure.requestFailed;
    _checkSession();
    Object? data;
    RpcFailure? failure;
    try {
      data = await _run(name, params).timeout(_timeout);
    } on PostgrestException catch (error) {
      failure = switch (error.code) {
        '42501' => RpcFailure.accessDenied,
        '22023' => RpcFailure.invalidInput,
        'P0002' => RpcFailure.notFound,
        '23505' => RpcFailure.duplicate,
        '54000' => RpcFailure.limitReached,
        _ => fallback,
      };
    } catch (_) {
      failure = fallback;
    }
    _checkSession();
    if (failure != null) throw RpcException(failure);
    try {
      return parse(data);
    } on FormatException {
      throw RpcException(fallback);
    }
  }
}
