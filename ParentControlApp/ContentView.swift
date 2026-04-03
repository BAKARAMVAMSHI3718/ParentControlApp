//
//  ContentView.swift
//  ParentControlApp
//
//  Created by Ahex-Tech on 01/04/26.
//

import SwiftUI
import FamilyControls

struct ContentView: View {
    @StateObject private var permissionManager = PermissionManager()
    var body: some View {
        NavigationStack {
            ZStack {
                // ✅ Full screen background
                Color(.white)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        
                        // Header
                        VStack(spacing: 10) {
                            Image(systemName: "shield.fill")
                                .font(.system(size: 60))
                                .foregroundColor(.blue)
                            
                            Text("Parent Controller")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                            
                            Text("Kid Safety & Control")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 20)
                        
                        // Permission Status Section
                        VStack(alignment: .leading, spacing: 15) {
                            Text("Permissions Status")
                                .font(.headline)
                            
                            PermissionRow(
                                title: "Camera",
                                icon: "camera.fill",
                                status: permissionManager.cameraPermissionStatus,
                                onRequest: { permissionManager.requestCameraPermission() }
                            )
                            
                            PermissionRow(
                                title: "Microphone",
                                icon: "mic.fill",
                                status: permissionManager.microphonePermissionStatus,
                                onRequest: { permissionManager.requestMicrophonePermission() }
                            )
                            
                            PermissionRow(
                                title: "Notifications",
                                icon: "bell.fill",
                                status: permissionManager.notificationPermissionStatus,
                                onRequest: { permissionManager.requestNotificationPermission() }
                            )
                            
                            PermissionRow(
                                title: "Location",
                                icon: "location.fill",
                                status: permissionManager.locationPermissionStatus,
                                onRequest: { permissionManager.requestLocationPermission() }
                            )
                            
                            PermissionRow(
                                title: "Contacts",
                                icon: "person.2.fill",
                                status: permissionManager.contactsPermissionStatus,
                                onRequest: { permissionManager.requestContactsPermission() }
                            )
                            PermissionRow(
                                title: "Screen Time",
                                icon: "hourglass",
                                status: permissionManager.screenTimePermissionGranted ? .authorized : .notDetermined,
                                onRequest: { permissionManager.requestScreenTimePermission() }
                            )
                        }
                        
                        // Device Settings Section
                        VStack(alignment: .leading, spacing: 15) {
                            Text("Device Settings")
                                .font(.headline)
                            
                            SettingsRow(
                                title: "Battery Optimization",
                                icon: "battery.100",
                                description: "Disable for background monitoring",
                                action: { permissionManager.openBatterySettings() }
                            )
                            
                            SettingsRow(
                                title: "Accessibility",
                                icon: "accessibility",
                                description: "Full device control",
                                action: { permissionManager.openAccessibilitySettings() }
                            )
                        }
                        
                        // Buttons
                        VStack(spacing: 15) {
                            
                            Button(action: {
                                permissionManager.requestAllPermissions()
                            }) {
                                HStack {
                                    Image(systemName: "checkmark.shield.fill")
                                    Text("Grant All Permissions")
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                            }
                            
                            Button(action: {
                                permissionManager.checkAllPermissions()
                            }) {
                                HStack {
                                    Image(systemName: "arrow.clockwise")
                                    Text("Refresh Status")
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                            }
                            
                            if permissionManager.allCriticalPermissionsGranted {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("All Permissions Granted")
                                        .fontWeight(.semibold)
                                }
                                .foregroundColor(.green)
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color.green.opacity(0.1))
                                .cornerRadius(10)
                            }
                            
                            NavigationLink(destination: DashboardView()) {
                                HStack {
                                    Image(systemName: "arrow.right.circle.fill")
                                    Text("Go to Dashboard")
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.purple)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                            }
                            .disabled(!permissionManager.allCriticalPermissionsGranted)
                            .opacity(permissionManager.allCriticalPermissionsGranted ? 1.0 : 0.6)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Parent Control")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden) // optional clean UI
            .onAppear {
                permissionManager.checkAllPermissions()
            }
        }
    }
}

// MARK: - Permission Row

struct PermissionRow: View {
    let title: String
    let icon: String
    let status: PermissionManager.PermissionStatus
    let onRequest: () -> Void
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(status == .authorized ? .green : .orange)
                .frame(width: 30)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(status.description)
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            if status == .notDetermined {
                Button("Request", action: onRequest)
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(6)
                
            } else if status == .denied || status == .restricted {
                Button("Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.orange)
                .foregroundColor(.white)
                .cornerRadius(6)
                
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            }
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }
}

// MARK: - Settings Row

struct SettingsRow: View {
    let title: String
    let icon: String
    let description: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(.blue)
                    .frame(width: 30)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundColor(.gray)
            }
            .padding()
            .background(Color.gray.opacity(0.1))
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ContentView()
}

