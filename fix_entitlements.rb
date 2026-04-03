require 'xcodeproj'

project_path = 'ParentControlApp.xcodeproj'
project = Xcodeproj::Project.open(project_path)
target = project.targets.find { |t| t.name == 'UsageReportExtension' }

if target
  puts "Found target: #{target.name}"
  
  target.build_configurations.each do |config|
    config.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'UsageReportExtension/UsageReportExtension.entitlements'
  end
  
  # Also add the file to the project group if not there
  group = project.main_group.find_subpath('UsageReportExtension', true)
  file_reference = group.files.find { |f| f.path == 'UsageReportExtension.entitlements' }
  unless file_reference
    file_reference = group.new_file('UsageReportExtension.entitlements')
  end
  
  project.save
  puts "Successfully linked entitlements."
else
  puts "Target not found: UsageReportExtension"
end
