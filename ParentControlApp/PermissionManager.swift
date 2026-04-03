//
//  PermissionManager.swift
//  ParentControllerApp
//
//  Created by Ahex-Tech on 01/04/26.
//

import Foundation
import AVFoundation
import Contacts
import CoreLocation
import UserNotifications
import UIKit
import Combine

import FamilyControls
import DeviceActivity
import ManagedSettings

class PermissionManager: ObservableObject {
    @Published var screenTimePermissionGranted: Bool = false
    // MARK: - Permission Status Enum
    enum PermissionStatus {
        case authorized
        case denied
        case notDetermined
        case restricted
        case limited
        
        var description: String {
            switch self {
            case .authorized:
                return "Granted"
            case .denied:
                return "Denied"
            case .notDetermined:
                return "Not Requested"
            case .restricted:
                return "Restricted"
            case .limited:
                return "Limited Access"
            }
        }
    }
    
    // MARK: - Published Properties
    @Published var cameraPermissionStatus: PermissionStatus = .notDetermined
    @Published var microphonePermissionStatus: PermissionStatus = .notDetermined
    @Published var notificationPermissionStatus: PermissionStatus = .notDetermined
    @Published var locationPermissionStatus: PermissionStatus = .notDetermined
    @Published var contactsPermissionStatus: PermissionStatus = .notDetermined
    
    // MARK: - Camera Permission
    func requestCameraPermission() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            DispatchQueue.main.async {
                self?.cameraPermissionStatus = granted ? .authorized : .denied
            }
        }
    }
    
    func checkCameraPermission() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        DispatchQueue.main.async {
            switch status {
            case .authorized:
                self.cameraPermissionStatus = .authorized
            case .denied:
                self.cameraPermissionStatus = .denied
            case .notDetermined:
                self.cameraPermissionStatus = .notDetermined
            case .restricted:
                self.cameraPermissionStatus = .restricted
            @unknown default:
                self.cameraPermissionStatus = .notDetermined
            }
        }
    }
    
    // MARK: - Microphone Permission
    func requestMicrophonePermission() {
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                self?.microphonePermissionStatus = granted ? .authorized : .denied
            }
        }
    }
    
    func checkMicrophonePermission() {
        let status = AVAudioSession.sharedInstance().recordPermission
        DispatchQueue.main.async {
            switch status {
            case .granted:
                self.microphonePermissionStatus = .authorized
            case .denied:
                self.microphonePermissionStatus = .denied
            case .undetermined:
                self.microphonePermissionStatus = .notDetermined
            @unknown default:
                self.microphonePermissionStatus = .notDetermined
            }
        }
    }
    
    // MARK: - Notification Permission
    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("Notification permission error: \(error)")
                }
                self?.notificationPermissionStatus = granted ? .authorized : .denied
            }
        }
    }
    
    func checkNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized:
                    self?.notificationPermissionStatus = .authorized
                case .denied:
                    self?.notificationPermissionStatus = .denied
                case .notDetermined:
                    self?.notificationPermissionStatus = .notDetermined
                case .provisional:
                    self?.notificationPermissionStatus = .limited
                case .ephemeral:
                    self?.notificationPermissionStatus = .limited
                @unknown default:
                    self?.notificationPermissionStatus = .notDetermined
                }
            }
        }
    }
    func requestScreenTimePermission() {
        Task {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                print("✅ Screen Time Permission Granted")
            } catch {
                print("❌ Screen Time not supported without Apple approval")
            }
        }
    }
    
    // MARK: - Location Permission
    func requestLocationPermission() {
        let locationManager = CLLocationManager()
        locationManager.requestAlwaysAuthorization()
        
        // Check status after a delay to allow system to process
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.checkLocationPermission()
        }
    }
    
    func checkLocationPermission() {
        let status = CLLocationManager().authorizationStatus
        DispatchQueue.main.async {
            switch status {
            case .authorizedAlways:
                self.locationPermissionStatus = .authorized
            case .authorizedWhenInUse:
                self.locationPermissionStatus = .limited
            case .denied:
                self.locationPermissionStatus = .denied
            case .notDetermined:
                self.locationPermissionStatus = .notDetermined
            case .restricted:
                self.locationPermissionStatus = .restricted
            @unknown default:
                self.locationPermissionStatus = .notDetermined
            }
        }
    }
    
    // MARK: - Contacts Permission
    func requestContactsPermission() {
        let store = CNContactStore()
        store.requestAccess(for: .contacts) { [weak self] granted, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("Contacts permission error: \(error)")
                }
                self?.contactsPermissionStatus = granted ? .authorized : .denied
            }
        }
    }
    
    func checkContactsPermission() {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        DispatchQueue.main.async {
            switch status {
            case .authorized:
                self.contactsPermissionStatus = .authorized
            case .denied:
                self.contactsPermissionStatus = .denied
            case .notDetermined:
                self.contactsPermissionStatus = .notDetermined
            case .restricted:
                self.contactsPermissionStatus = .restricted
            case .limited:
                self.contactsPermissionStatus = .limited
            @unknown default:
                self.contactsPermissionStatus = .notDetermined
            }
        }
    }
    
    // MARK: - Battery Optimization (iOS doesn't have direct API)
    func openBatterySettings() {
        guard let settingsUrl = URL(string: UIApplication.openSettingsURLString) else { return }
        if UIApplication.shared.canOpenURL(settingsUrl) {
            UIApplication.shared.open(settingsUrl)
        }
    }
    
    // MARK: - Accessibility
    func openAccessibilitySettings() {
        guard let settingsUrl = URL(string: UIApplication.openSettingsURLString) else { return }
        if UIApplication.shared.canOpenURL(settingsUrl) {
            UIApplication.shared.open(settingsUrl)
        }
    }
    
    // MARK: - Check All Permissions
    func checkAllPermissions() {
        checkCameraPermission()
        checkMicrophonePermission()
        checkNotificationPermission()
        checkLocationPermission()
        checkContactsPermission()
    }
    
    // MARK: - Request All Permissions
    func requestAllPermissions() {
        requestCameraPermission()
        requestMicrophonePermission()
        requestNotificationPermission()
        requestLocationPermission()
        requestContactsPermission()
    }
    
    // MARK: - Check if all critical permissions are granted
    var allCriticalPermissionsGranted: Bool {
        return cameraPermissionStatus == .authorized &&
               microphonePermissionStatus == .authorized &&
               notificationPermissionStatus == .authorized &&
               locationPermissionStatus == .authorized &&
               contactsPermissionStatus == .authorized
    }
}
//
class ScreenTimeManager: ObservableObject {
    
    static let shared = ScreenTimeManager()
    
    @Published var selection = FamilyActivitySelection()
    
    private let store = ManagedSettingsStore()
    
    func requestPermission() {
        Task {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                print("✅ Screen Time Permission Granted")
            } catch {
                print("❌ Screen Time not available. Apple entitlement required.")
            }
        }
    }
    
    func setAppLimit() {
        // Just log for now (real blocking needs entitlement)
        print("📱 Selected Apps: \(selection.applicationTokens)")
        print("⏱️ Limit set (simulation only)")
    }
}
