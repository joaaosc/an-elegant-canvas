//
//  ContentView.swift
//  an-elegant-canvas
//
//  Created by João Pedro Torres on 07/03/26.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var model: CanvasModel

    var body: some View {
        HSplitView {
            PreviewWindowView()
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)

            CanvasView(model: model)
                .background(Color.white)
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 1120, minHeight: 560)
    }
}
