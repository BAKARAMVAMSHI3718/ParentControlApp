import SwiftUI
import DeviceActivity
import FamilyControls

struct TotalActivityView: View {
    let report: ActivityReport
    
    // Formatter for time display
    var timeFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.zeroFormattingBehavior = .dropAll
        return formatter
    }()
    
    var body: some View {
        VStack(spacing: 20) {
            
            VStack(spacing: 5) {
                Text("Today's Total Screen Time")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text(timeFormatter.string(from: report.totalDuration) ?? "0m")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .foregroundColor(.indigo)
            }
            .padding(.top, 10)
            
            if report.apps.isEmpty {
                Spacer()
                Text("No data or waiting for usage data...")
                    .font(.caption)
                    .foregroundColor(.gray)
                Spacer()
            } else {
                List(report.apps.prefix(15)) { app in
                    HStack(spacing: 15) {
                        // Apple's special secure Label allows rendering the real App Name and Icon visually 
                        // without exposing the raw string to the code!
                        if let token = app.token {
                            Text("Restricted App Token")
                                .font(.body)
                                .foregroundColor(.primary)
                        } else {
                            Image(systemName: "questionmark.app")
                                .resizable()
                                .frame(width: 30, height: 30)
                            Text(app.name ?? "Unknown App")
                                .font(.body)
                        }
                        
                        Spacer()
                        
                        Text(timeFormatter.string(from: app.duration) ?? "0m")
                            .foregroundColor(.secondary)
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    .padding(.vertical, 6)
                }
                .listStyle(.plain)
            }
        }
        .background(Color(.systemGroupedBackground))
    }
}

// Helper style to render the Apple UI Token natively
struct AppLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.icon
                .frame(width: 32, height: 32)
                .cornerRadius(6)
            configuration.title
                .font(.body)
                .foregroundColor(.primary)
                .lineLimit(1)
        }
    }
}
