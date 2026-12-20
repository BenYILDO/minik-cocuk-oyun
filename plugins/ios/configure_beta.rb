# Run inside the disposable Godot Xcode export. Only the demo SDK is linked.
require 'xcodeproj'
require 'fileutils'
project = Xcodeproj::Project.open('MinikDunya.xcodeproj')
target = project.targets.find { |t| t.product_type == 'com.apple.product-type.application' }
abort 'Application target missing' unless target
objects = Xcodeproj::Project::Object
package = project.new(objects::XCRemoteSwiftPackageReference)
package.repositoryURL = 'https://github.com/googleads/swift-package-manager-google-mobile-ads.git'
package.requirement = { 'kind' => 'exactVersion', 'version' => '13.13.0' }
project.root_object.package_references << package
product = project.new(objects::XCSwiftPackageProductDependency)
product.package = package
product.product_name = 'GoogleMobileAds'
target.package_product_dependencies << product
link = project.new(objects::PBXBuildFile)
link.product_ref = product
target.frameworks_build_phase.files << link
FileUtils.cp(File.join(__dir__, 'MinikRewarded.m'), '.')
source = target.source_build_phase.add_file_reference(project.main_group.new_file('MinikRewarded.m'))
source.settings = { 'COMPILER_FLAGS' => '-fobjc-arc -fmodules' }
target.build_configurations.each do |config|
  config.build_settings['CLANG_ENABLE_MODULES'] = 'YES'
  config.build_settings['ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES'] = 'YES'
end
project.save
info = Dir.glob('MinikDunya/*Info.plist').first
abort 'Missing Info.plist' unless info
# Godot exports blank usage descriptions for permissions this game does not use.
plist = Xcodeproj::Plist.read_from_path(info)
%w[NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription].each do |key|
  if plist[key] == ''
    system('plutil', '-remove', key, info, exception: true)
  end
end
def set_value(info, key, value)
  system('plutil', '-replace', key, '-string', value, info, exception: true)
end
set_value(info, 'CFBundleDisplayName', 'Minik Dünya')
set_value(info, 'CFBundleVersion', ENV.fetch('BETA_BUILD'))
set_value(info, 'GADApplicationIdentifier', 'ca-app-pub-3940256099942544~1458002511')
