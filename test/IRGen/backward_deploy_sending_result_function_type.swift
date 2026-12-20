// RUN: %target-swift-frontend -module-name sending_result_metadata_backdeploy -target %target-cpu-apple-macosx14 -emit-ir -o - -primary-file %s | %FileCheck --check-prefix=BACKDEPLOY %s

// REQUIRES: concurrency
// REQUIRES: OS=macosx

func useMetatype(_ type: Any.Type) {}

func testSendingResultFunctionType() {
  typealias Fn = () -> sending Int

  useMetatype(Fn.self)
}

// A sending-result-only function type may use the ordinary function metadata
// accessor on runtimes predating the extended metadata entry point. The
// back-deploy helper must guard the weak extended symbol before calling it.
// BACKDEPLOY-LABEL: define linkonce_odr hidden ptr @__swift_getExtendedFunctionTypeMetadata_backDeploy(
// BACKDEPLOY: [[HAVE_EXTENDED:%.*]] = icmp ne ptr @swift_getExtendedFunctionTypeMetadata, null
// BACKDEPLOY: br i1 [[HAVE_EXTENDED]], label %[[HAVE_BB:.*]], label %[[MISSING_BB:.*]]
// BACKDEPLOY: [[HAVE_BB]]:
// BACKDEPLOY: call ptr @swift_getExtendedFunctionTypeMetadata(
// BACKDEPLOY: [[MISSING_BB]]:
// BACKDEPLOY: call ptr @swift_getFunctionTypeMetadata(
