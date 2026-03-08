//
//  PreviewWindowView.swift
//  an-elegant-canvas
//
//  Created by João Pedro Torres on 07/03/26.
//

import SwiftUI

struct PreviewWindowView: View {

    @EnvironmentObject var model: CanvasModel

    var body: some View {

        ZStack {

            Color.black.ignoresSafeArea()

            Canvas { context, size in

                // Flip the coordinate system to match AppKit's bottom-left origin
                context.translateBy(x: 0, y: size.height)
                context.scaleBy(x: 1, y: -1)

                // Apply preview transforms: offset and rotation around canvas center
                context.translateBy(x: model.previewOffset.width, y: model.previewOffset.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                context.translateBy(x: center.x, y: center.y)
                context.rotate(by: .degrees(model.previewRotationDegrees))
                context.translateBy(x: -center.x, y: -center.y)

                // Choose shading for strokes (gradient or solid)
                let shading: GraphicsContext.Shading = {
                    if model.useRandomGradient {
                        let gradient: Gradient
                        if model.psychedelicGradientEnabled {
                            gradient = animatedPsychedelicGradient(phase: model.animationPhase)
                        } else {
                            gradient = Gradient(colors: model.gradientColors)
                        }
                        return .linearGradient(
                            gradient,
                            startPoint: .zero,
                            endPoint: CGPoint(x: size.width, y: size.height)
                        )
                    } else {
                        return .color(.white)
                    }
                }()

                // Draw persisted preview strokes first
                for stroke in model.previewStrokes {
                    drawStroke(
                        stroke.samples,
                        in: &context,
                        shading: shading,
                        haloEnabled: model.haloEnabled,
                        phase: model.animationPhase
                    )
                }

                for stroke in model.strokes {
                    drawStroke(
                        stroke.samples,
                        in: &context,
                        shading: shading,
                        haloEnabled: model.haloEnabled,
                        phase: model.animationPhase
                    )
                }

                if let current = model.currentStroke {
                    drawStroke(
                        current.samples,
                        in: &context,
                        shading: shading,
                        haloEnabled: model.haloEnabled,
                        phase: model.animationPhase
                    )
                }

            }

        }
    }

    private func drawStroke(
        _ samples: [CanvasModel.StrokeSample],
        in context: inout GraphicsContext,
        shading: GraphicsContext.Shading,
        haloEnabled: Bool,
        phase: Double
    ) {

        guard samples.count > 1 else { return }

        for i in 1..<samples.count {

            let a = samples[i-1]
            let b = samples[i]

            var path = Path()
            path.move(to: a.point)
            path.addLine(to: b.point)

            let pressure = (a.pressure + b.pressure) * 0.5
            let width = brushWidth(pressure)

            if haloEnabled {
                let hueBase = wrappedHue((phase * 0.16) + (Double(i) * 0.03))
                let cyan = Color(hue: hueBase, saturation: 1.0, brightness: 1.0)
                let magenta = Color(hue: wrappedHue(hueBase + 0.17), saturation: 1.0, brightness: 1.0)
                let lime = Color(hue: wrappedHue(hueBase + 0.34), saturation: 1.0, brightness: 1.0)

                var glowContext = context
                glowContext.blendMode = .plusLighter

                glowContext.stroke(
                    path,
                    with: .color(cyan.opacity(0.25)),
                    style: StrokeStyle(
                        lineWidth: width + 24,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )

                glowContext.stroke(
                    path,
                    with: .color(magenta.opacity(0.32)),
                    style: StrokeStyle(
                        lineWidth: width + 14,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )

                glowContext.stroke(
                    path,
                    with: .color(lime.opacity(0.38)),
                    style: StrokeStyle(
                        lineWidth: width + 8,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
            }

            context.stroke(
                path,
                with: shading,
                style: StrokeStyle(
                    lineWidth: width,
                    lineCap: .round,
                    lineJoin: .round
                )
            )
        }
    }

    private func brushWidth(_ pressure: CGFloat) -> CGFloat {

        let minWidth: CGFloat = 0.8
        let maxWidth: CGFloat = 10.0

        let curved = pow(max(pressure,0),0.7)

        return minWidth + (maxWidth-minWidth)*curved
    }

    private func wrappedHue(_ value: Double) -> Double {
        let unit = value.truncatingRemainder(dividingBy: 1)
        return unit < 0 ? unit + 1 : unit
    }

    private func animatedPsychedelicGradient(phase: Double) -> Gradient {
        let base = wrappedHue(phase * 0.08)
        return Gradient(colors: [
            Color(hue: wrappedHue(base + 0.00), saturation: 1.0, brightness: 1.0),
            Color(hue: wrappedHue(base + 0.18), saturation: 1.0, brightness: 1.0),
            Color(hue: wrappedHue(base + 0.36), saturation: 1.0, brightness: 1.0),
            Color(hue: wrappedHue(base + 0.56), saturation: 1.0, brightness: 1.0)
        ])
    }
}
