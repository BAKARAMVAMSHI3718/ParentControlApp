//
//  LocationManager.swift
//  ParentControlApp
//
//  Created by Ahex-Tech on 01/04/26.
//

import Foundation
import CoreLocation
import UserNotifications
import Combine
import UIKit

class LocationManager: NSObject, CLLocationManagerDelegate, ObservableObject {
    
    static let shared = LocationManager()
    
    private let locationManager = CLLocationManager()
    private var locationTimer: Timer?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private let trackingStateKey = "isLocationTrackingActive"
    private var geofenceRegion: CLCircularRegion?
    private let geofenceRadius: Double = 100.0 // 100 meters
    private var hasSetInitialLocation = false
    private var isAppActive = true
    
    // Hybrid tracking strategy
    private enum TrackingMode {
        case precise          // High-frequency updates when app is active
        case significant      // Significant changes when app is backgrounded
        case visits          // Visits API as additional fallback
        case geofence        // Geofence monitoring
    }
    
    private var currentTrackingMode: TrackingMode = .precise
    
    @Published var currentLocation: CLLocation?
    @Published var isTracking = false {
        didSet {
            UserDefaults.standard.set(isTracking, forKey: trackingStateKey)
        }
    }
    @Published var locationLogs: [String] = []
    @Published var batteryLevel: Float = 0.0
    @Published var batteryState: UIDevice.BatteryState = .unknown
    @Published var isLowPowerModeEnabled: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    
    private let maxLogCount = 100
    private let logKey = "location_persistent_logs"
    private var batteryTimer: Timer?
    
    override init() {
        super.init()
        loadTrackingState()
        loadPersistentLogs()
        setupLocationManager()
        setupBatteryMonitoring()
        startBatteryMonitoring() // Start independently of tracking
        
        // Immediately start ALL fallback mechanisms if tracking was active
        if isTracking && CLLocationManager.authorizationStatus() == .authorizedAlways {
            logToConsoleAndStorage("🔄 Resuming location tracking from previous session...")
            
            // Start all fallback mechanisms immediately
            locationManager.startMonitoringSignificantLocationChanges()
            locationManager.startMonitoringVisits()
            
            // If we have a saved geofence, restart it
            if let savedCenter = UserDefaults.standard.object(forKey: "geofenceCenter") as? [String: Double],
               let savedRadius = UserDefaults.standard.object(forKey: "geofenceRadius") as? Double {
                let center = CLLocationCoordinate2D(latitude: savedCenter["lat"]!, longitude: savedCenter["lon"]!)
                let region = CLCircularRegion(center: center, radius: savedRadius, identifier: "RestoredGeofence")
                region.notifyOnEntry = false
                region.notifyOnExit = true
                locationManager.startMonitoring(for: region)
                geofenceRegion = region
                logToConsoleAndStorage("✅ Restored geofence from previous session")
            }
            
            logToConsoleAndStorage("✅ All fallback mechanisms started immediately")
            
            // Start full tracking after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                self?.startLocationTracking()
            }
        }
    }
    
    // MARK: - Battery Monitoring
    private func setupBatteryMonitoring() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        NotificationCenter.default.addObserver(self, selector: #selector(batteryStateDidChange), name: UIDevice.batteryStateDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(batteryLevelDidChange), name: UIDevice.batteryLevelDidChangeNotification, object: nil)
        if #available(iOS 16.0, *) {
//            NotificationCenter.default.addObserver(self, selector: #selector(lowPowerModeDidChange), name: ProcessInfo.powerStateDidChangeNotification, object: nil)
        } else {
            NotificationCenter.default.addObserver(self, selector: #selector(lowPowerModeDidChange), name: Notification.Name.NSProcessInfoPowerStateDidChange, object: nil)
        }
        updateBatteryInfo()
    }
    
    func startBatteryMonitoring() {
        batteryTimer?.invalidate()
        batteryTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            self?.logBatteryStatus()
        }
        // Initial log
        logBatteryStatus()
    }
    
    func refreshBatteryInfo() {
        updateBatteryInfo()
        logBatteryStatus()
        logToConsoleAndStorage("🔄 Manual battery status refresh requested")
    }
    
    private func stopBatteryMonitoring() {
        batteryTimer?.invalidate()
        batteryTimer = nil
    }
    
    @objc private func batteryStateDidChange(_ notification: Notification) {
        updateBatteryInfo()
        logBatteryStatus()
    }
    
    @objc private func batteryLevelDidChange(_ notification: Notification) {
        updateBatteryInfo()
        if batteryLevel <= 0.15 && batteryLevel > 0 {
            logToConsoleAndStorage("⚠️ LOW BATTERY ALERT: \(Int(batteryLevel * 100))%")
        }
    }
    
    @objc private func lowPowerModeDidChange(_ notification: Notification) {
        DispatchQueue.main.async {
            self.isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        logToConsoleAndStorage("🔋 Low Power Mode: \(ProcessInfo.processInfo.isLowPowerModeEnabled ? "Enabled" : "Disabled")")
    }
    
    private func updateBatteryInfo() {
        DispatchQueue.main.async {
            self.batteryLevel = UIDevice.current.batteryLevel
            self.batteryState = UIDevice.current.batteryState
            self.isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
    
    private func logBatteryStatus() {
        let level = UIDevice.current.batteryLevel
        let state = UIDevice.current.batteryState
        let isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        
        var stateString = "Unknown"
        switch state {
        case .unplugged: stateString = "Discharging 🔋"
        case .charging: stateString = "Charging ⚡️"
        case .full: stateString = "Full 🔌"
        case .unknown: stateString = "Unknown ❓"
        @unknown default: stateString = "Unknown"
        }
        
        let levelPercentage = level > 0 ? Int(level * 100) : 0
        let lpString = isLowPower ? " (Low Power Mode: ON)" : ""
        logToConsoleAndStorage("🔋 Battery: \(levelPercentage)%, Status: \(stateString)\(lpString)")
        
        if level <= 0.15 && level > 0 && state != .charging {
            logToConsoleAndStorage("🚨 CRITICAL: Battery is at \(levelPercentage)%. Please charge immediately!")
        }
    }
    
    private func logToConsoleAndStorage(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .medium)
        let fullMessage = "[\(timestamp)] \(message)"
        print(fullMessage)
        
        // Persist log so it can be viewed even after app is killed
        var logs = UserDefaults.standard.stringArray(forKey: logKey) ?? []
        logs.insert(fullMessage, at: 0)
        if logs.count > maxLogCount {
            logs = Array(logs.prefix(maxLogCount))
        }
        UserDefaults.standard.set(logs, forKey: logKey)
        
        DispatchQueue.main.async {
            self.locationLogs = logs
        }
    }
    
    private func loadPersistentLogs() {
        self.locationLogs = UserDefaults.standard.stringArray(forKey: logKey) ?? []
    }
    
    func loadTrackingState() {
        isTracking = UserDefaults.standard.bool(forKey: trackingStateKey)
    }
    
    private func setupLocationManager() {
        locationManager.delegate = self
        
        // 🔧 CRITICAL: Configure for maximum background persistence
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 10 // 10 meters - very sensitive
        
        // 🚀 Enable background location updates
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
        
        // Request permissions in proper sequence
        requestPermissionsInSequence()
        
        // Also set up significant location changes and visits for fallback
        setupSignificantLocationChanges()
        setupVisitsMonitoring()
    }
    
    private func requestPermissionsInSequence() {
        // First request WhenInUse, then upgrade to Always
        locationManager.requestWhenInUseAuthorization()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.locationManager.requestAlwaysAuthorization()
        }
    }
    
    private func setupSignificantLocationChanges() {
        locationManager.startMonitoringSignificantLocationChanges()
        logToConsoleAndStorage("✅ Significant location changes monitoring enabled")
    }
    
    private func setupVisitsMonitoring() {
        locationManager.startMonitoringVisits()
        logToConsoleAndStorage("✅ Visits API monitoring enabled")
    }
    
    func startLocationTracking() {
        guard CLLocationManager.authorizationStatus() == .authorizedAlways else {
            print("❌ Location tracking requires Always authorization")
            return
        }
        
        isTracking = true
        
        // 🧠 Smart Hybrid Strategy
        if isAppActive {
            // App is active - use precise tracking
            currentTrackingMode = .precise
            locationManager.startUpdatingLocation()
            logToConsoleAndStorage("🎯 PRECISE MODE: High-frequency location updates started")
        } else {
            // App is backgrounded - use fallback modes
            switchToFallbackTracking()
        }
        
        // Always enable geofencing for boundary detection
        locationManager.startMonitoringSignificantLocationChanges()
        locationManager.startMonitoringVisits()
        
        // Start timer for 10-second intervals (only in precise mode)
        if isAppActive {
            startLocationTimer()
        }
        
        // Start background task
        startBackgroundTask()
        
        logToConsoleAndStorage("✅ Hybrid location tracking started")
        logToConsoleAndStorage("   Mode: \(currentTrackingMode)")
        logToConsoleAndStorage("   Background updates: ✅")
        logToConsoleAndStorage("   Significant changes: ✅")
        logToConsoleAndStorage("   Visits API: ✅")
        logToConsoleAndStorage("   Geofencing: ✅")
    }
    
    private func switchToFallbackTracking() {
        // Stop precise updates to save battery
        locationManager.stopUpdatingLocation()
        locationTimer?.invalidate()
        
        // Enable all fallback mechanisms
        locationManager.startMonitoringSignificantLocationChanges()
        locationManager.startMonitoringVisits()
        
        currentTrackingMode = .significant
        logToConsoleAndStorage("🔄 FALLBACK MODE: Switched to significant changes + visits")
    }
    
    // MARK: - Geofencing Methods
    private func setupGeofence(from location: CLLocation) {
        // Remove existing geofence if any
        if let existingRegion = geofenceRegion {
            locationManager.stopMonitoring(for: existingRegion)
        }
        
        // Create new geofence region
        let region = CLCircularRegion(
            center: location.coordinate,
            radius: geofenceRadius,
            identifier: "HomeBase_\(Date().timeIntervalSince1970)"
        )
        
        region.notifyOnEntry = false
        region.notifyOnExit = true
        
        geofenceRegion = region
        
        // Save geofence data for persistence across app launches
        let geofenceData: [String: Any] = [
            "lat": location.coordinate.latitude,
            "lon": location.coordinate.longitude,
            "radius": geofenceRadius
        ]
        UserDefaults.standard.set(geofenceData, forKey: "geofenceCenter")
        UserDefaults.standard.set(geofenceRadius, forKey: "geofenceRadius")
        
        // Start monitoring the geofence
        locationManager.startMonitoring(for: region)
        
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logToConsoleAndStorage("🛡️ Geofence established at \(location.coordinate.latitude), \(location.coordinate.longitude)")
        logToConsoleAndStorage("   Radius: \(geofenceRadius) meters")
        logToConsoleAndStorage("   Will alert when user exits this area")
        logToConsoleAndStorage("   ✅ Geofence data saved for persistence")
        logToConsoleAndStorage("---")
    }
    
    private func removeGeofence() {
        if let region = geofenceRegion {
            locationManager.stopMonitoring(for: region)
            geofenceRegion = nil
            logToConsoleAndStorage("🛡️ Geofence removed")
        }
    }
    
    func stopLocationTracking() {
        isTracking = false
        
        // Stop all tracking methods
        locationManager.stopUpdatingLocation()
        locationManager.stopMonitoringSignificantLocationChanges()
        locationManager.stopMonitoringVisits()
        removeGeofence()
        
        locationTimer?.invalidate()
        locationTimer = nil
        endBackgroundTask()
        hasSetInitialLocation = false
        
        logToConsoleAndStorage("⏹️ All location tracking stopped:")
        logToConsoleAndStorage("   ✅ Precise updates: OFF")
        logToConsoleAndStorage("   ✅ Significant changes: OFF")
        logToConsoleAndStorage("   ✅ Visits API: OFF")
        logToConsoleAndStorage("   ✅ Geofencing: OFF")
        logToConsoleAndStorage("   ✅ Timer: OFF")
    }
    
    private func startLocationTimer() {
        locationTimer?.invalidate()
        
        locationTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
            self?.printCurrentLocation()
        }
    }
    
    private func printCurrentLocation() {
        guard let location = currentLocation else {
            logToConsoleAndStorage("📍 No location available")
            return
        }
        
        logToConsoleAndStorage("📍 Periodic Location Update: Lat: \(location.coordinate.latitude), Lon: \(location.coordinate.longitude), Acc: \(location.horizontalAccuracy)m")
    }
    
    // MARK: - Background Task Management
    private func startBackgroundTask() {
        endBackgroundTask()
        
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "LocationBackgroundTask") { [weak self] in
            self?.logToConsoleAndStorage("⚠️ Background task expired")
            self?.endBackgroundTask()
        }
    }
    
    private func endBackgroundTask() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }
    
    // MARK: - CLLocationManagerDelegate
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        currentLocation = location
        
        // Set up geofence on first location update
        if !hasSetInitialLocation {
            setupGeofence(from: location)
            hasSetInitialLocation = true
        }
        
        // Determine the type of location update
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        
        // Check if this is from significant location monitoring (app relaunched)
        if !isTracking {
            logToConsoleAndStorage("📍 APP RELAUNCHED - Significant Location Change at Lat: \(location.coordinate.latitude), Lon: \(location.coordinate.longitude)")
            
            // RESTART ALL TRACKING MECHANISMS IMMEDIATELY
            logToConsoleAndStorage("🔄 Restarting ALL location tracking after app relaunch...")
            isTracking = true
            
            // Start precise tracking
            locationManager.startUpdatingLocation()
            startLocationTimer()
            startBackgroundTask()
            
            // Ensure all fallback mechanisms are active
            locationManager.startMonitoringSignificantLocationChanges()
            locationManager.startMonitoringVisits()
            
            // Restore geofence if needed
            if geofenceRegion == nil {
                setupGeofence(from: location)
            } else {
                locationManager.startMonitoring(for: geofenceRegion!)
            }
            
            logToConsoleAndStorage("✅ ALL TRACKING MECHANISMS REACTIVATED")
        } else {
            // Regular location update
            logToConsoleAndStorage("📍 Location Update: Lat: \(location.coordinate.latitude), Lon: \(location.coordinate.longitude), Acc: \(location.horizontalAccuracy)m")
        }
    }
    
    // MARK: - Geofence Delegate Methods
    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        logToConsoleAndStorage("🛡️ ENTERED geofence region: \(region.identifier)")
    }
    
    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        logToConsoleAndStorage("🚨 EXITED geofence region: \(region.identifier)")
        logToConsoleAndStorage("   ⚠️ USER HAS CROSSED 100-METER RADIUS!")
        
        if let currentLoc = currentLocation,
           let fenceRegion = geofenceRegion {
            let distance = currentLoc.distance(from: CLLocation(latitude: fenceRegion.center.latitude, longitude: fenceRegion.center.longitude))
            logToConsoleAndStorage("   Actual distance: \(String(format: "%.2f", distance)) meters")
        }
    }
    
    func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {
        logToConsoleAndStorage("❌ Geofence monitoring failed for region \(region?.identifier ?? "unknown"): \(error.localizedDescription)")
    }
    
    func locationManager(_ manager: CLLocationManager, didStartMonitoringFor region: CLRegion) {
        logToConsoleAndStorage("✅ Started monitoring geofence region: \(region.identifier)")
    }
    
    // MARK: - Visits API Delegate Methods
    func locationManager(_ manager: CLLocationManager, didVisit visit: CLVisit) {
        logToConsoleAndStorage("🏠 VISIT DETECTED at \(visit.coordinate.latitude), \(visit.coordinate.longitude)")
        
        if visit.departureDate == Date.distantFuture {
            logToConsoleAndStorage("   Status: User arrived at this location")
        } else {
            logToConsoleAndStorage("   Status: User left this location")
        }
        
        // Update current location
        currentLocation = CLLocation(latitude: visit.coordinate.latitude, longitude: visit.coordinate.longitude)
        
        // Restart tracking if we were tracking before
        if !isTracking {
            logToConsoleAndStorage("🔄 Restarting tracking from visit detection...")
            isTracking = true
            startLocationTracking()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        logToConsoleAndStorage("❌ Location manager failed: \(error.localizedDescription)")
    }
    
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        switch status {
        case .authorizedAlways:
            logToConsoleAndStorage("✅ Location always authorized")
            if isTracking {
                startLocationTracking()
            }
        case .authorizedWhenInUse:
            logToConsoleAndStorage("⚠️ Location authorized when in use only")
        case .denied:
            logToConsoleAndStorage("❌ Location authorization denied")
            stopLocationTracking()
        case .restricted:
            logToConsoleAndStorage("❌ Location authorization restricted")
            stopLocationTracking()
        case .notDetermined:
            logToConsoleAndStorage("❓ Location authorization not determined")
        @unknown default:
            logToConsoleAndStorage("❓ Unknown location authorization status")
        }
    }
    
    // MARK: - App Lifecycle Methods
    @objc func applicationDidEnterBackground() {
        logToConsoleAndStorage("📱 App entered background - switching to fallback tracking")
        isAppActive = false
        
        if isTracking {
            switchToFallbackTracking()
        }
        
        startBackgroundTask()
    }
    
    @objc func applicationWillEnterForeground() {
        logToConsoleAndStorage("📱 App entering foreground - switching to precise tracking")
        isAppActive = true
        
        if isTracking {
            // Switch back to precise tracking
            currentTrackingMode = .precise
            locationManager.startUpdatingLocation()
            startLocationTimer()
            logToConsoleAndStorage("🎯 SWITCHED TO PRECISE MODE")
        }
        
        endBackgroundTask()
    }
    
    @objc func applicationDidBecomeActive() {
        logToConsoleAndStorage("📱 App became active")
        isAppActive = true
    }
    
    @objc func applicationWillTerminate() {
        logToConsoleAndStorage("📱 App will terminate - ensuring all fallback mechanisms are active")
        isAppActive = false
        
        // Force enable ALL fallback mechanisms for maximum post-termination tracking
        if CLLocationManager.authorizationStatus() == .authorizedAlways && isTracking {
            
            // 1. Significant Location Changes
            locationManager.startMonitoringSignificantLocationChanges()
            
            // 2. Visits API
            locationManager.startMonitoringVisits()
            
            // 3. Ensure geofence is active
            if let region = geofenceRegion {
                locationManager.startMonitoring(for: region)
                logToConsoleAndStorage("✅ Geofence monitoring confirmed active")
            } else if let savedCenter = UserDefaults.standard.object(forKey: "geofenceCenter") as? [String: Double],
                      let savedRadius = UserDefaults.standard.object(forKey: "geofenceRadius") as? Double {
                // Create emergency geofence from saved data
                let center = CLLocationCoordinate2D(latitude: savedCenter["lat"]!, longitude: savedCenter["lon"]!)
                let emergencyRegion = CLCircularRegion(center: center, radius: savedRadius, identifier: "EmergencyGeofence")
                emergencyRegion.notifyOnEntry = false
                emergencyRegion.notifyOnExit = true
                locationManager.startMonitoring(for: emergencyRegion)
                logToConsoleAndStorage("✅ Emergency geofence created from saved data")
            }
            
            // 4. Force save tracking state one more time
            UserDefaults.standard.set(true, forKey: trackingStateKey)
            UserDefaults.standard.synchronize()
            
            logToConsoleAndStorage("🚀 POST-TERMINATION TRACKING FULLY ENABLED:")
            logToConsoleAndStorage("   ✅ Significant location changes: ACTIVE")
            logToConsoleAndStorage("   ✅ Visits API: ACTIVE")
            logToConsoleAndStorage("   ✅ Geofencing: ACTIVE")
            logToConsoleAndStorage("   ✅ Tracking state: SAVED")
            logToConsoleAndStorage("   📍 iOS will relaunch app on ANY location event")
        } else {
            logToConsoleAndStorage("❌ Cannot enable post-termination tracking")
        }
        
        checkBackgroundRefreshStatus()
    }
    
    private func checkBackgroundRefreshStatus() {
        if #available(iOS 13.0, *) {
            let status = UIApplication.shared.backgroundRefreshStatus
            switch status {
            case .available:
                logToConsoleAndStorage("✅ Background App Refresh is enabled")
            case .denied:
                logToConsoleAndStorage("❌ Background App Refresh is disabled")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    self.promptToEnableBackgroundRefresh()
                }
            case .restricted:
                logToConsoleAndStorage("⚠️ Background App Refresh is restricted")
            @unknown default:
                logToConsoleAndStorage("❓ Unknown background refresh status")
            }
        }
    }
    
    private func promptToEnableBackgroundRefresh() {
        logToConsoleAndStorage("📱 Enable Background App Refresh in Settings for tracking after termination")
    }
}

