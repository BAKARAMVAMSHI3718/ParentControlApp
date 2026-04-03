//
//  ParentControlAppApp.swift
//  ParentControlApp
//
//  Created by Ahex-Tech on 01/04/26.
//

import SwiftUI
import UIKit

@main
struct ParentControlAppApp: App {
    
    init() {
        setupLocationNotifications()
        handleAppLaunch()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    // Ensure location tracking is properly initialized
                    LocationManager.shared.loadTrackingState()
                }
        }
    }
    
    private func setupLocationNotifications() {
        let notificationCenter = NotificationCenter.default
        
        // Register for app lifecycle notifications
        notificationCenter.addObserver(
            LocationManager.shared,
            selector: #selector(LocationManager.applicationDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        
        notificationCenter.addObserver(
            LocationManager.shared,
            selector: #selector(LocationManager.applicationWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        
        notificationCenter.addObserver(
            LocationManager.shared,
            selector: #selector(LocationManager.applicationDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        
        notificationCenter.addObserver(
            LocationManager.shared,
            selector: #selector(LocationManager.applicationWillTerminate),
            name: UIApplication.willTerminateNotification,
            object: nil
        )
    }
    
    private func handleAppLaunch() {
        // Check if location tracking was active before app termination
        let wasTracking = UserDefaults.standard.bool(forKey: "isLocationTrackingActive")
        if wasTracking {
            print("🚀 App launched - location tracking was active, will resume...")
        }
    }
}
