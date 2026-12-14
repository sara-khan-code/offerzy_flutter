#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint offerzy.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'offerzy'
  s.version          = '0.2.0'
  s.summary          = 'Offerzy offerwall for Flutter apps (Android and iOS)'
  s.description      = <<-DESC
Opens the Offerzy offerwall with the Offerzy iOS SDK, which is compiled into this plugin.
                       DESC
  s.homepage         = 'https://documentation.offerzy.io/sdk/flutter'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Zyrova Labs (SMC-Private) Limited' => 'sara@offerzy.io' }
  s.source           = { :path => '.' }
  s.source_files = 'offerzy/Sources/offerzy/**/*.swift'
  s.frameworks = 'UIKit', 'WebKit', 'SafariServices', 'Network'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'

  # The SDK's privacy manifest, for the app's privacy report.
  s.resource_bundles = {'offerzy_privacy' => ['offerzy/Sources/offerzy/PrivacyInfo.xcprivacy']}
end
