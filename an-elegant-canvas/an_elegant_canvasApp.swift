//
//  an_elegant_canvasApp.swift
//  an-elegant-canvas
//
//  Created by João Pedro Torres on 07/03/26.
//

import SwiftUI
import AppKit

@main
struct an_elegant_canvasApp: App {

    @StateObject private var model = CanvasModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {

        WindowGroup("Canvas") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1120, minHeight: 560)
        }
        .defaultSize(width: 1120, height: 560)
        .windowResizability(.contentMinSize)
    }
}
