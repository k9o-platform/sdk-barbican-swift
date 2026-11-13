Pod::Spec.new do |s|
  s.name             = 'K9OBarbican'
  s.version          = '0.1.0'
  s.summary          = 'Kilimanjaro Barbican: the free, embeddable L2 guardrail for iOS and macOS.'
  s.description      = <<-DESC
    K9OBarbican is the Swift wrapper over the Barbican guardrail engine
    (k9o-keep-core, compiled to a native library and bound via uniffi).
    Input normalisation, signed-ruleset verification, deny-list matching and
    output redaction all run in the engine; the wrapper does no cryptography
    and holds no key. Advisory defence-in-depth, not a sandbox boundary.
  DESC
  s.homepage         = 'https://kilimanjaro.dev'
  s.license          = { :type => 'Apache-2.0', :file => 'LICENSE' }
  s.author           = { 'Kilimanjaro' => 'engineering@kilimanjaro.dev' }
  s.source           = { :git => 'https://github.com/k9o-platform/sdk-barbican-swift.git', :tag => s.version.to_s }
  s.ios.deployment_target  = '15.0'
  s.osx.deployment_target  = '12.0'
  s.swift_version    = '5.9'
  s.source_files     = 'Sources/K9OBarbican/**/*.swift'
  # The compiled engine is vendored as an xcframework (CI-built; a release
  # build has NO trust root and refuses every signed ruleset).
  s.vendored_frameworks = 'Frameworks/k9o_keep_core_ffi_uniffiFFI.xcframework'
  s.pod_target_xcconfig = { 'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => '$(inherited) K9O_NATIVE' }
  s.frameworks       = 'Foundation'
end
