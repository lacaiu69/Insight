//
//  ContentView.swift
//  Insight
//
//  Created by Caiu on 12/02/2026.
//

import SwiftUI

struct ContentView: View {
    @State private var type = 0

    var body: some View {
        VStack(spacing: 16) {
            UserInsightAvatarView(insightType: type, strength: 1)
                .frame(width: 128, height: 128)
                .padding(36) 

            Picker("Insight", selection: $type) {
                Text("Sleep").tag(0)
                Text("Stress").tag(1)
                Text("Hormones").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white.opacity(0.95))
            .ignoresSafeArea()
    }
}
