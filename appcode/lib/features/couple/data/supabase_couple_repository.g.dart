// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'supabase_couple_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(coupleRepository)
final coupleRepositoryProvider = CoupleRepositoryProvider._();

final class CoupleRepositoryProvider
    extends
        $FunctionalProvider<
          CoupleRepository,
          CoupleRepository,
          CoupleRepository
        >
    with $Provider<CoupleRepository> {
  CoupleRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'coupleRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$coupleRepositoryHash();

  @$internal
  @override
  $ProviderElement<CoupleRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CoupleRepository create(Ref ref) {
    return coupleRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CoupleRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CoupleRepository>(value),
    );
  }
}

String _$coupleRepositoryHash() => r'91e98cb4a75e979e894baa1d2b106a022b090d11';

@ProviderFor(activeCoupleId)
final activeCoupleIdProvider = ActiveCoupleIdProvider._();

final class ActiveCoupleIdProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, Stream<String?>>
    with $FutureModifier<String?>, $StreamProvider<String?> {
  ActiveCoupleIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'activeCoupleIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$activeCoupleIdHash();

  @$internal
  @override
  $StreamProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String?> create(Ref ref) {
    return activeCoupleId(ref);
  }
}

String _$activeCoupleIdHash() => r'd413cf74a83951ae86de12a61f1b237d1cbfd611';

@ProviderFor(partnerName)
final partnerNameProvider = PartnerNameProvider._();

final class PartnerNameProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  PartnerNameProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'partnerNameProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$partnerNameHash();

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    return partnerName(ref);
  }
}

String _$partnerNameHash() => r'270fdb0848222286403b4f9228c5b3bf00ba91cf';

@ProviderFor(partnerRole)
final partnerRoleProvider = PartnerRoleProvider._();

final class PartnerRoleProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  PartnerRoleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'partnerRoleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$partnerRoleHash();

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    return partnerRole(ref);
  }
}

String _$partnerRoleHash() => r'a9680868798d790fddf7699729f90069af7e88de';

@ProviderFor(myRole)
final myRoleProvider = MyRoleProvider._();

final class MyRoleProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  MyRoleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myRoleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myRoleHash();

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    return myRole(ref);
  }
}

String _$myRoleHash() => r'a2aaea603b915c804b9fd7071fff06cce12f7a34';
