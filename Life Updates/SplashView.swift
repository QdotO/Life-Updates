//
//  SplashView.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/15/25.
//

import SwiftUI

struct SplashView: View {
    @State private var scarfAnimation = false
    @State private var titleOpacity = 0.0
    @State private var showMainContent = false
    
    var body: some View {
        ZStack {
            // Full sky gradient background
            SkyGradientBackground()
            
            VStack(spacing: 24) {
                // Owl icon placeholder (would be replaced with actual owl image)
                ZStack {
                    Circle()
                        .fill(Color.slate.opacity(0.1))
                        .frame(width: 120, height: 120)
                    
                    // Simple owl representation using SF Symbols
                    Image(systemName: "bird.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.slate)
                    
                    // Animated scarf effect
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.scarf)
                        .frame(width: 40, height: 8)
                        .offset(x: 30, y: -10)
                        .rotationEffect(.degrees(scarfAnimation ? 15 : -15))
                        .animation(
                            .easeInOut(duration: 0.3)
                            .repeatCount(1, autoreverses: false),
                            value: scarfAnimation
                        )
                }
                
                // App title
                VStack(spacing: 8) {
                    Text("Life Updates")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.slate)
                        .opacity(titleOpacity)
                    
                    Text("Track your journey")
                        .font(.title3)
                        .fontWeight(.medium)
                        .foregroundColor(.slate.opacity(0.7))
                        .opacity(titleOpacity)
                }
                .animation(.easeIn(duration: 0.5).delay(0.3), value: titleOpacity)
            }
        }
        .onAppear {
            // Start scarf animation immediately
            scarfAnimation = true
            
            // Start title fade in after scarf animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                titleOpacity = 1.0
            }
            
            // Show main content after animations complete
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                showMainContent = true
            }
        }
        .fullScreenCover(isPresented: $showMainContent) {
            ContentView()
        }
    }
}

#Preview {
    SplashView()
}