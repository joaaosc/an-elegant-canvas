//
//  CanvasView.swift
//  an-elegant-canvas
//
//  Created by João Pedro Torres on 07/03/26.
//
import SwiftUI

struct CanvasView: NSViewRepresentable {
    @ObservedObject var model: CanvasModel

    func makeNSView(context: Context) -> DrawingView {
        let view = DrawingView()
        view.model = model
        return view
    }

    func updateNSView(_ nsView: DrawingView, context: Context) {
        nsView.model = model
        nsView.needsDisplay = true
    }
}
