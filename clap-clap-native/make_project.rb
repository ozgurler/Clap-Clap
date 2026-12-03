# Builds ClapClap.xcodeproj from the files on disk. Run again after adding or removing files:
#   gem install xcodeproj && ruby make_project.rb
require 'xcodeproj'

root = File.expand_path(__dir__)
path = File.join(root, 'ClapClap.xcodeproj')
FileUtils.rm_rf(path)
project = Xcodeproj::Project.new(path)
target = project.new_target(:application, 'ClapClap', :ios, '16.0')

app_group = project.main_group.new_group('ClapClap', 'ClapClap')
%w[Core Game UI].each do |name|
  group = app_group.new_group(name, name)
  Dir.glob(File.join(root, 'ClapClap', name, '*.swift')).sort.each do |file|
    target.add_file_references([group.new_file(File.basename(file))])
  end
end
resources = app_group.new_group('Resources', 'Resources')
Dir.glob(File.join(root, 'ClapClap', 'Resources', '*')).sort.each do |file|
  target.add_resources([resources.new_file(File.basename(file))])
end
target.add_resources([app_group.new_file('Assets.xcassets')])
app_group.new_file('Info.plist')

settings = {
  'PRODUCT_BUNDLE_IDENTIFIER' => 'com.emre.clapclap',
  'PRODUCT_NAME' => 'ClapClap',
  'MARKETING_VERSION' => '1.2',
  'CURRENT_PROJECT_VERSION' => '7',
  'INFOPLIST_FILE' => 'ClapClap/Info.plist',
  'GENERATE_INFOPLIST_FILE' => 'NO',
  'SWIFT_VERSION' => '5.0',
  'IPHONEOS_DEPLOYMENT_TARGET' => '16.0',
  'TARGETED_DEVICE_FAMILY' => '1,2',
  'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon',
  'DEVELOPMENT_TEAM' => '22JVUL9DM8',
  'CODE_SIGN_STYLE' => 'Automatic',
  'ENABLE_USER_SCRIPT_SANDBOXING' => 'YES',
  'SWIFT_EMIT_LOC_STRINGS' => 'NO',
  'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'],
}
target.build_configurations.each do |config|
  config.build_settings.merge!(settings)
  config.build_settings['SWIFT_OPTIMIZATION_LEVEL'] = config.name == 'Debug' ? '-Onone' : '-O'
end
project.build_configurations.each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0' }
project.save

scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(target, nil)
scheme.save_as(path, 'ClapClap', true)
puts "wrote #{path} with #{target.source_build_phase.files.count} source files and #{target.resources_build_phase.files.count} resources"
