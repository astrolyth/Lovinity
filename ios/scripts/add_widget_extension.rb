# Idempotent: adds the LovinityWidget WidgetKit extension target to Runner.xcodeproj.
# Run from anywhere: `ruby ios/scripts/add_widget_extension.rb`.
require 'xcodeproj'

proj_path = File.expand_path('../Runner.xcodeproj', __dir__)
proj = Xcodeproj::Project.open(proj_path)
exit 0 if proj.targets.any? { |t| t.name == 'LovinityWidget' }

runner = proj.targets.find { |t| t.name == 'Runner' }
ext = proj.new_target(:app_extension, 'LovinityWidget', :ios, '15.0')

group = proj.main_group.new_group('LovinityWidget', 'LovinityWidget')
sources = %w[LovinityWidget.swift LovinitySnapshot.swift].map { |f| group.new_file(f) }
group.new_file('Info.plist')
group.new_file('LovinityWidget.entitlements')
ext.add_file_references(sources)

# The app's fonts, referenced in place (no copy) and listed in UIAppFonts.
fonts = %w[SpaceGrotesk-Medium Inter-Regular Inter-Medium Amiri-Regular].map do |f|
  group.new_file("../assets/fonts/#{f}.ttf", :project)
end
ext.add_resources(fonts)

# Supplies FLUTTER_BUILD_NAME/NUMBER for the version keys (no Pods/Flutter linking).
gen = proj.files.find { |f| f.path == 'Flutter/Generated.xcconfig' }
ext.build_configurations.each do |c|
  c.base_configuration_reference = gen
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.lovinity.lovinity.LovinityWidget'
  s['INFOPLIST_FILE'] = 'LovinityWidget/Info.plist'
  s['CODE_SIGN_ENTITLEMENTS'] = 'LovinityWidget/LovinityWidget.entitlements'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['MARKETING_VERSION'] = '$(FLUTTER_BUILD_NAME)'
  s['CURRENT_PROJECT_VERSION'] = '$(FLUTTER_BUILD_NUMBER)'
  s['SKIP_INSTALL'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['SWIFT_OPTIMIZATION_LEVEL'] = '-Onone' if c.name == 'Debug'
end

# Foundation links implicitly; new_target hard-codes an SDK-versioned path.
ext.frameworks_build_phase.files.dup.each(&:remove_from_project)
proj.files.select { |f| f.path.to_s.end_with?('Foundation.framework') }.each(&:remove_from_project)

runner.add_dependency(ext)
# Share the embed phase add_share_extension.rb created (already before "Thin Binary").
embed = runner.copy_files_build_phases.find { |p| p.name == 'Embed Foundation Extensions' }
unless embed
  embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
  embed.symbol_dst_subfolder_spec = :plug_ins
  phases = runner.build_phases
  phases.delete(embed)
  phases.insert(phases.index { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }, embed)
end
bf = embed.add_file_reference(ext.product_reference)
bf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

proj.save
