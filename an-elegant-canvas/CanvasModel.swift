//
//  CanvasModel.swift
//  an-elegant-canvas
//
//  Created by João Pedro Torres on 07/03/26.
//

import SwiftUI
import Combine
import CoreGraphics
import AppKit

final class CanvasModel: ObservableObject {

    struct StrokeSample: Hashable {
        let point: CGPoint
        let pressure: CGFloat
    }

    struct Stroke: Hashable {
        var samples: [StrokeSample]
    }

    @Published var strokes: [Stroke] = []

    @Published var currentStroke: Stroke? = nil

    // MARK: - Preview state
    @Published var previewStrokes: [Stroke] = []
    @Published var previewRotationDegrees: Double = 0
    @Published var previewOffset: CGSize = .zero
    @Published var previewDriftVelocity: CGSize = .zero
    @Published var useRandomGradient: Bool = false
    @Published var haloEnabled: Bool = false
    @Published var autoRotateEnabled: Bool = false
    @Published var psychedelicGradientEnabled: Bool = false
    @Published var animationPhase: Double = 0
    @Published var gradientColors: [Color] = [
        Color(hue: Double.random(in: 0...1), saturation: 0.8, brightness: 1.0),
        Color(hue: Double.random(in: 0...1), saturation: 0.8, brightness: 1.0),
        Color(hue: Double.random(in: 0...1), saturation: 0.8, brightness: 1.0)
    ]

    private var animationTicker: AnyCancellable?
    private var lastAnimationTick = Date()
    private var commandFlagsMonitor: Any?
    private var wasCommandPressed = false

    init() {
        startAnimationTicker()
        startCommandClearMonitor()
    }

    deinit {
        animationTicker?.cancel()
        if let commandFlagsMonitor {
            NSEvent.removeMonitor(commandFlagsMonitor)
        }
    }

    // Move current canvas strokes into the preview and clear the canvas
    func commitCanvasToPreviewAndClear() {
        if !strokes.isEmpty {
            previewStrokes.append(contentsOf: strokes)
        }
        strokes.removeAll()
        currentStroke = nil
    }

    // Clear only the editable canvas; keep preview untouched.
    func clearCanvasOnly() {
        strokes.removeAll()
        currentStroke = nil
    }

    // Move the current editable canvas content to preview, then clear only the canvas.
    func clearCanvasPreservingPreview() {
        var canvasStrokes = strokes
        if let currentStroke {
            canvasStrokes.append(currentStroke)
        }

        if !canvasStrokes.isEmpty {
            previewStrokes.append(contentsOf: canvasStrokes)
        }

        strokes.removeAll()
        currentStroke = nil
    }

    // Randomize gradient colors used in the preview when gradient mode is enabled
    func randomizeGradientColors(count: Int = 3) {
        gradientColors = (0..<count).map { _ in
            Color(hue: Double.random(in: 0...1), saturation: 0.8, brightness: 1.0)
        }
    }

    func startHorizontalDrift(direction: CGFloat, speed: CGFloat = 20) {
        let clampedDirection: CGFloat = direction >= 0 ? 1 : -1
        previewDriftVelocity = CGSize(width: clampedDirection * speed, height: 0)
    }

    func stopPreviewDrift() {
        previewDriftVelocity = .zero
    }

    func toggleAutoRotation() {
        autoRotateEnabled.toggle()
    }

    func togglePsychedelicGradient() {
        psychedelicGradientEnabled.toggle()
        if psychedelicGradientEnabled {
            useRandomGradient = true
        }
    }

    private var hasContinuousAnimation: Bool {
        previewDriftVelocity != .zero ||
        autoRotateEnabled ||
        psychedelicGradientEnabled ||
        haloEnabled
    }

    private func startAnimationTicker() {
        lastAnimationTick = Date()
        animationTicker = Timer
            .publish(every: 1.0 / 60.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.advanceAnimationFrame()
            }
    }

    private func startCommandClearMonitor() {
        commandFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let self else { return event }

            let isCommandPressed = event.modifierFlags.contains(.command)
            if isCommandPressed && !self.wasCommandPressed {
                self.clearCanvasPreservingPreview()
            }
            self.wasCommandPressed = isCommandPressed

            return event
        }
    }

    private func advanceAnimationFrame() {
        let now = Date()
        let dt = min(max(now.timeIntervalSince(lastAnimationTick), 0), 0.05)
        lastAnimationTick = now

        guard hasContinuousAnimation else { return }

        animationPhase += dt

        if previewDriftVelocity != .zero {
            previewOffset.width += previewDriftVelocity.width * dt
            previewOffset.height += previewDriftVelocity.height * dt
        }

        if autoRotateEnabled {
            previewRotationDegrees += 10 * dt
        }
    }
}
