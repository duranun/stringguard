Pod::Spec.new do |s|
  s.name             = 'stringguard_flutter'
  s.version          = '1.1.0'
  s.summary          = 'StringGuard runtime self-protection and device attestation for Flutter.'
  s.description      = <<-DESC
Flutter plugin exposing StringGuard's runtime self-protection (RASP) and device
attestation to Dart. Proprietary; see LICENSE.
                       DESC
  s.homepage         = 'https://github.com/duranun/stringguard'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Duran Un' => 'duranun@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files = 'stringguard_flutter/Sources/stringguard_flutter/**/*'
  s.vendored_frameworks = 'stringguard_flutter/StringGuard.xcframework'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  s.resource_bundles = {'stringguard_flutter_privacy' => ['stringguard_flutter/Sources/stringguard_flutter/PrivacyInfo.xcprivacy']}
end
