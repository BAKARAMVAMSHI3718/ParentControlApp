//
//  DashboardView.swift
//  ParentControllerApp
//
//  Created by Ahex-Tech on 01/04/26.
//

import SwiftUI
import CoreLocation
import Combine
import FamilyControls
import DeviceActivity

struct DashboardView: View {
    
    @StateObject private var locationManager = LocationManager.shared
    @StateObject private var permissionManager = PermissionManager()
    @StateObject private var screenTimeManager = ScreenTimeManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // MARK: - Location
                    locationSection
                    
                    // MARK: - Controls
                    controlButtons
                    
                    // MARK: - Logs
                    logsSection
                    
                    // MARK: - Battery
                    batterySection

                    screenTimeSection
                }
                .padding()
            }
            .navigationTitle("Dashboard")
            .onAppear {
                permissionManager.checkLocationPermission()
            }
        }
    }
    
    @State private var isPickerPresented = false
    @State private var filter = DeviceActivityFilter(segment: .daily(during: Calendar.current.dateInterval(of: .day, for: .now)!))

    var screenTimeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            
            Text("Screen Time Control")
                .font(.headline)
            
            HStack {
                Button("Request Permission") {
                    screenTimeManager.requestPermission()
                }
                .buttonStyle(.bordered)
                
                if screenTimeManager.isMonitoring {
                    Button("Stop Monitoring") {
                        screenTimeManager.stopMonitoring()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
            }
            
            Button("Select Apps & Set Limit") {
                isPickerPresented = true
            }
            .buttonStyle(.borderedProminent)
            .familyActivityPicker(isPresented: $isPickerPresented, selection: $screenTimeManager.selection)
            .onChange(of: screenTimeManager.selection) { _ in
                screenTimeManager.setAppLimit()
            }
            
            if screenTimeManager.isMonitoring {
                Text("App & Web Usage Today")
                    .font(.subheadline)
                    .padding(.top, 5)
                
                // The DeviceActivityReport is isolated. It loads the Extension's view.
                DeviceActivityReport(.init(rawValue: "Total Activity"), filter: filter)
                    .frame(height: 300)
                    .background(Color.white)
                    .cornerRadius(12)
                    .shadow(radius: 2)
            } else {
                Text("Start monitoring to see app usage.")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color.purple.opacity(0.1))
        .cornerRadius(12)
    }
}



// MARK: - 📍 Location Section
extension DashboardView {
    
    var locationSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            
            Text("Location Tracking")
                .font(.title2)
                .bold()
            
            HStack {
                Image(systemName: permissionManager.locationPermissionStatus == .authorized ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(permissionManager.locationPermissionStatus == .authorized ? .green : .orange)
                
                Text("Permission: \(permissionManager.locationPermissionStatus.description)")
            }
            
            HStack {
                Image(systemName: locationManager.isTracking ? "location.fill" : "location.slash")
                Text("Tracking: \(locationManager.isTracking ? "Active" : "Inactive")")
            }
            
            if let location = locationManager.currentLocation {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Current Location")
                        .font(.headline)
                    
                    Text("Latitude: \(String(format: "%.6f", location.coordinate.latitude))")
                    Text("Longitude: \(String(format: "%.6f", location.coordinate.longitude))")
                    Text("Accuracy: \(String(format: "%.2f", location.horizontalAccuracy)) m")
                    Text("Speed: \(String(format: "%.2f", location.speed * 3.6)) km/h")
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(10)
            } else {
                Text("No location data available")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(14)
        .shadow(radius: 3)
    }
}

// MARK: - ▶️ Controls
extension DashboardView {
    
    var controlButtons: some View {
        VStack(spacing: 12) {
            
            Button {
                if permissionManager.locationPermissionStatus == .authorized {
                    locationManager.isTracking ?
                    locationManager.stopLocationTracking() :
                    locationManager.startLocationTracking()
                } else {
                    permissionManager.requestLocationPermission()
                }
            } label: {
                HStack {
                    Image(systemName: locationManager.isTracking ? "stop.circle.fill" : "play.circle.fill")
                    Text(locationManager.isTracking ? "Stop Tracking" : "Start Tracking")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(locationManager.isTracking ? Color.red : Color.green)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            
            if permissionManager.locationPermissionStatus != .authorized {
                Button {
                    permissionManager.requestLocationPermission()
                } label: {
                    Text("Request Location Permission")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.orange)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
            }
        }
    }
}

// MARK: - 📜 Logs Section
extension DashboardView {
    
    var logsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            
            Text("Location Logs (Persistent)")
                .font(.headline)
            
            ScrollView { // ✅ internal scroll
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(locationManager.locationLogs, id: \.self) { log in
                        Text(log)
                            .font(.system(.caption, design: .monospaced))
                            .padding(.vertical, 2)
                        
                        Divider()
                    }
                }
            }
            .frame(height: 80) // ✅ FIXED HEIGHT
            
            Button("Clear Logs") {
                UserDefaults.standard.removeObject(forKey: "location_persistent_logs")
                locationManager.locationLogs = []
            }
            .foregroundColor(.red)
            .padding(.top, 5)
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .cornerRadius(12)
    }
}

// MARK: - 🔋 Battery Section
extension DashboardView {
    
    var batterySection: some View {
        HStack(spacing: 20) {
            
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.01, locationManager.batteryLevel)))
                    .stroke(
                        locationManager.batteryLevel <= 0.15 ? Color.red :
                        locationManager.batteryLevel <= 0.4 ? Color.orange : Color.green,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                
                Text("\(Int(locationManager.batteryLevel * 100))%")
                    .font(.headline)
                    .bold()
            }
            .frame(width: 70, height: 70)
            
            VStack(alignment: .leading, spacing: 6) {
                Text("Battery Status")
                    .font(.headline)
                
                Text(getBatteryStateString(locationManager.batteryState))
                    .font(.subheadline)
                    .foregroundColor(.gray)
                
                if locationManager.isLowPowerModeEnabled {
                    Text("Low Power Mode ON")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
            
            Spacer()
            
            Button {
                locationManager.refreshBatteryInfo()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.title3)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(14)
        .shadow(radius: 3)
    }
}

// MARK: - Helper
extension DashboardView {
    
    private func getBatteryStateString(_ state: UIDevice.BatteryState) -> String {
        switch state {
        case .unplugged: return "Discharging 🔋"
        case .charging: return "Charging ⚡️"
        case .full: return "Full 🔌"
        case .unknown: return "Unknown ❓"
        @unknown default: return "Unknown"
        }
    }
}

#Preview {
    DashboardView()
}
