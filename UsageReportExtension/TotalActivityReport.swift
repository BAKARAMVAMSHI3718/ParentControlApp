import DeviceActivity
import SwiftUI

// MARK: - App Report Model
struct AppReport: Identifiable {
    var id: String
    var token: ApplicationToken?
    var name: String? // Fallback or extracted name if available securely
    var duration: TimeInterval
}

// MARK: - Activity Report Model (Passed to View)
struct ActivityReport {
    let totalDuration: TimeInterval
    let apps: [AppReport]
}

// MARK: - Report Scene definition
struct TotalActivityReport: DeviceActivityReportScene {
    
    // The Context must match the one used in the Main App
    let context: DeviceActivityReport.Context = .init(rawValue: "Total Activity")
    
    // Defines the view based on parsed data representation
    let content: (ActivityReport) -> TotalActivityView
    
    // Parse data safely for UI and try to print for debug context as requested
    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> ActivityReport {
        var totalDuration: TimeInterval = 0
        var apps: [AppReport] = []
        
        for await d in data {
            for await activity in d.activitySegments {
                totalDuration += activity.totalActivityDuration
                
                for await category in activity.categories {
                    for await app in category.applications {
                        let duration = app.totalActivityDuration
                        let token = app.application.token
                        
                        if duration > 0 {
                            let report = AppReport(id: UUID().uuidString,
                                                   token: token,
                                                   name: "App",
                                                   duration: duration)
                            apps.append(report)
                        }
                    }
                }
            }
        }
        
        // Sort by longest duration
        apps.sort(by: { $0.duration > $1.duration })
        
        return ActivityReport(totalDuration: totalDuration, apps: apps)
    }
}
