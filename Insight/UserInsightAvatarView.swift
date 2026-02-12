//
//  UserInsightAvatarView.swift
//  Insight
//
//  Created by Caiu on 12/02/2026.
//

import SwiftUI
import MetalKit

final class StrongDelegateMTKView: MTKView {
    var strongDelegate: MTKViewDelegate?
}

struct UserInsightAvatarView: UIViewRepresentable {
    var insightType: Int   // 0 sleep, 1 stress, 2 hormones
    var strength: Float = 1

    func makeUIView(context: Context) -> StrongDelegateMTKView {
        let view = StrongDelegateMTKView()
        view.colorPixelFormat = .bgra8Unorm
        view.isOpaque = false
        view.backgroundColor = .clear
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.layer.isOpaque = false
        view.layer.backgroundColor = UIColor.clear.cgColor

        guard let renderer = UserInsightAvatarRenderer(mtkView: view) else { return view }
        renderer.insightType = Float(insightType)
        renderer.strength = strength

        view.delegate = renderer
        view.strongDelegate = renderer
        return view
    }

    func updateUIView(_ uiView: StrongDelegateMTKView, context: Context) {
        guard let r = uiView.strongDelegate as? UserInsightAvatarRenderer else { return }
        r.insightType = Float(insightType)
        r.strength = strength
    }
}
