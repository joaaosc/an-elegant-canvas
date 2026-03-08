//
//  DrawingView.swift
//  an-elegant-canvas
//
//  Created by João Pedro Torres on 07/03/26.
//

import AppKit
import Vision

final class DrawingView: NSView {

    var model: CanvasModel!
    private var wasCanvasEmptyAtStrokeStart = false

    private enum DrawnCommand {
        case rotatePreviewStep
        case driftPreviewRight
        case driftPreviewLeft
        case enableGradient
        case toggleHalo
        case stopDrift
        case toggleAutoRotate
        case togglePsychedelicGradient
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func mouseDown(with event: NSEvent) {
        wasCanvasEmptyAtStrokeStart = model.strokes.isEmpty && model.currentStroke == nil
        let sample = makeSample(from: event)
        model.currentStroke = CanvasModel.Stroke(samples: [sample])
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard var stroke = model.currentStroke else { return }
        let sample = makeSample(from: event)
        stroke.samples.append(sample)
        model.currentStroke = stroke
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard var stroke = model.currentStroke else { return }
        let sample = makeSample(from: event)
        stroke.samples.append(sample)

        if wasCanvasEmptyAtStrokeStart,
           model.strokes.isEmpty,
           let command = recognizeDrawnCommand(from: stroke.samples) {
            model.currentStroke = nil
            applyDrawnCommand(command)
            needsDisplay = true
            return
        }

        model.strokes.append(stroke)
        model.currentStroke = nil

        needsDisplay = true
    }
    
    override func rightMouseDown(with event: NSEvent) {
        // Treat right mouse down (e.g., Wacom pen button mapped to right click) as erase last stroke
        if !model.strokes.isEmpty {
            _ = model.strokes.popLast()
            needsDisplay = true
        }
    }

    override func otherMouseDown(with event: NSEvent) {
        // Accept only the pen side/scroll button from tablet events (e.g. Wacom CTL-472),
        // ignoring middle-click events from a regular mouse.
        guard isTabletScrollButton(event) else { return }

        // Commit current stroke (if any), move all canvas strokes to preview, and clear the canvas
        if let current = model.currentStroke {
            model.strokes.append(current)
            model.currentStroke = nil
        }
        model.commitCanvasToPreviewAndClear()
        needsDisplay = true
    }

    private func isTabletScrollButton(_ event: NSEvent) -> Bool {
        event.subtype == .tabletPoint && event.buttonNumber == 2
    }

    override func keyDown(with event: NSEvent) {
        super.keyDown(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        dirtyRect.fill()

        NSColor.black.setStroke()
        NSColor.black.setFill()

        for stroke in model.strokes {
            drawStroke(stroke.samples, color: .black)
        }

        if let currentStroke = model.currentStroke {
            drawStroke(currentStroke.samples, color: .black)
        }
    }

    private func drawStroke(_ samples: [CanvasModel.StrokeSample], color: NSColor) {
        guard !samples.isEmpty else { return }

        color.setStroke()
        color.setFill()

        if samples.count == 1 {
            let s = samples[0]
            let width = brushWidth(for: s.pressure)
            let rect = CGRect(
                x: s.point.x - width / 2,
                y: s.point.y - width / 2,
                width: width,
                height: width
            )
            NSBezierPath(ovalIn: rect).fill()
            return
        }

        for i in 1..<samples.count {
            let a = samples[i - 1]
            let b = samples[i]

            let path = NSBezierPath()
            path.move(to: a.point)
            path.line(to: b.point)
            path.lineCapStyle = .round
            path.lineJoinStyle = .round

            let avgPressure = (a.pressure + b.pressure) * 0.5
            path.lineWidth = brushWidth(for: avgPressure)
            path.stroke()
        }
    }

    private func makeSample(from event: NSEvent) -> CanvasModel.StrokeSample {
        let point = convert(event.locationInWindow, from: nil)
        let pressure = normalizedPressure(from: event)
        return CanvasModel.StrokeSample(point: point, pressure: pressure)
    }

    private func normalizedPressure(from event: NSEvent) -> CGFloat {
        let p = CGFloat(event.pressure)
        if p > 0 {
            return min(max(p, 0.0), 1.0)
        } else {
            return 0.5
        }
    }

    private func brushWidth(for pressure: CGFloat) -> CGFloat {
        let minWidth: CGFloat = 0.8
        let maxWidth: CGFloat = 10.0
        let curved = pow(max(pressure, 0.0), 0.7)
        return minWidth + (maxWidth - minWidth) * curved
    }

    private func recognizeDrawnCommand(from samples: [CanvasModel.StrokeSample]) -> DrawnCommand? {
        guard samples.count >= 6 else { return nil }
        guard let image = makeCommandProbeImage(from: samples, side: 256) else { return nil }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.customWords = ["1", "2", "3", "4", "5", "6", "7", "8"]
        request.minimumTextHeight = 0.2

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let results = request.results else { return nil }
        let candidates = results.flatMap { observation in
            observation.topCandidates(5).map(\.string)
        }

        return mapRecognizedCandidatesToCommand(candidates)
    }

    private func mapRecognizedCandidatesToCommand(_ candidates: [String]) -> DrawnCommand? {
        for candidate in candidates {
            let token = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else { continue }

            if let digit = token.first(where: \.isNumber),
               let command = commandForDigit(digit) {
                return command
            }

            let fallback = token.lowercased()
            switch fallback {
            case "i", "l", "|":
                return .rotatePreviewStep
            case "z":
                return .driftPreviewRight
            case "e":
                return .driftPreviewLeft
            case "a":
                return .enableGradient
            case "s":
                return .toggleHalo
            case "g":
                return .stopDrift
            case "t":
                return .toggleAutoRotate
            case "b":
                return .togglePsychedelicGradient
            default:
                break
            }
        }

        return nil
    }

    private func commandForDigit(_ digit: Character) -> DrawnCommand? {
        switch digit {
        case "1":
            return .rotatePreviewStep
        case "2":
            return .driftPreviewRight
        case "3":
            return .driftPreviewLeft
        case "4":
            return .enableGradient
        case "5":
            return .toggleHalo
        case "6":
            return .stopDrift
        case "7":
            return .toggleAutoRotate
        case "8":
            return .togglePsychedelicGradient
        default:
            return nil
        }
    }

    private func applyDrawnCommand(_ command: DrawnCommand) {
        switch command {
        case .rotatePreviewStep:
            model.previewRotationDegrees += 15
        case .driftPreviewRight:
            model.startHorizontalDrift(direction: 1)
        case .driftPreviewLeft:
            model.startHorizontalDrift(direction: -1)
        case .enableGradient:
            model.useRandomGradient = true
            if !model.psychedelicGradientEnabled {
                model.randomizeGradientColors()
            }
        case .toggleHalo:
            model.haloEnabled.toggle()
        case .stopDrift:
            model.stopPreviewDrift()
        case .toggleAutoRotate:
            model.toggleAutoRotation()
        case .togglePsychedelicGradient:
            model.togglePsychedelicGradient()
        }
    }

    private func makeCommandProbeImage(
        from samples: [CanvasModel.StrokeSample],
        side: CGFloat
    ) -> CGImage? {
        let points = samples.map(\.point)
        guard let first = points.first else { return nil }

        var minX = first.x
        var maxX = first.x
        var minY = first.y
        var maxY = first.y

        for point in points {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }

        let width = max(maxX - minX, 1)
        let height = max(maxY - minY, 1)
        let padding = side * 0.18
        let drawWidth = max(side - (padding * 2), 1)
        let drawHeight = max(side - (padding * 2), 1)
        let scale = min(drawWidth / width, drawHeight / height)

        let pixelSide = Int(side)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSide,
            pixelsHigh: pixelSide,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }

        guard let graphics = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics

        let bounds = NSRect(x: 0, y: 0, width: side, height: side)
        NSColor.white.setFill()
        bounds.fill()

        let offsetX = padding + (drawWidth - (width * scale)) * 0.5
        let offsetY = padding + (drawHeight - (height * scale)) * 0.5

        let path = NSBezierPath()
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.lineWidth = max(8, side * 0.06)

        for (index, point) in points.enumerated() {
            let normalized = CGPoint(
                x: ((point.x - minX) * scale) + offsetX,
                y: ((point.y - minY) * scale) + offsetY
            )
            if index == 0 {
                path.move(to: normalized)
            } else {
                path.line(to: normalized)
            }
        }

        NSColor.black.setStroke()
        path.stroke()

        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage
    }
}
