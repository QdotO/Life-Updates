//
//  DesignSystem.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/15/25.
//

import SwiftUI

// MARK: - Color Theme Extension

extension Color {
    // Design system colors based on upbeat, energetic, morning clarity theme
    
    // Primary palette
    static let sky = Color(red: 0x3B/255.0, green: 0xA3/255.0, blue: 0xFF/255.0) // #3BA3FF
    static let sun = Color(red: 0xFF/255.0, green: 0xE1/255.0, blue: 0x7A/255.0) // #FFE17A
    static let scarf = Color(red: 0xF9/255.0, green: 0x73/255.0, blue: 0x16/255.0) // #F97316
    static let cloud = Color.white // #FFFFFF
    static let slate = Color(red: 0x0F/255.0, green: 0x17/255.0, blue: 0x2A/255.0) // #0F172A
    
    // Status colors
    static let success = Color(red: 0x14/255.0, green: 0xB8/255.0, blue: 0xA6/255.0) // #14B8A6
    static let error = Color(red: 0xF4/255.0, green: 0x3F/255.0, blue: 0x5E/255.0) // #F43F5E
    
    // Status dot colors
    static let statusDone = Color.success // Teal
    static let statusPending = Color.sky // Sky
    static let statusMissed = Color.error // Rose
    
    // Background gradient colors
    static let gradientTop = Color(red: 0xD9/255.0, green: 0xF2/255.0, blue: 0xFF/255.0) // #D9F2FF
    static let gradientBottom = Color.sky // #3BA3FF
}

// MARK: - Background Components

struct SkyGradientBackground: View {
    var body: some View {
        LinearGradient(
            gradient: Gradient(colors: [Color.gradientTop, Color.gradientBottom]),
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(
            // Vignette effect at corners
            RadialGradient(
                gradient: Gradient(colors: [Color.clear, Color.black.opacity(0.08)]),
                center: .center,
                startRadius: 200,
                endRadius: 600
            )
        )
        .ignoresSafeArea()
    }
}

// MARK: - Design System Components

struct ProgressRingView: View {
    let progress: Double
    let size: CGFloat = 24
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.sky.opacity(0.3), lineWidth: 2)
            
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.sky, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.22), value: progress)
        }
        .frame(width: size, height: size)
    }
}

struct StatusDotView: View {
    enum Status {
        case done, pending, missed
        
        var color: Color {
            switch self {
            case .done: return .statusDone
            case .pending: return .statusPending
            case .missed: return .statusMissed
            }
        }
    }
    
    let status: Status
    
    var body: some View {
        Circle()
            .fill(status.color)
            .frame(width: 8, height: 8)
    }
}

// MARK: - Custom Button Styles

struct ScarfButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.cloud)
            .font(.system(size: 16, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.scarf)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct FloatingActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title2)
            .foregroundColor(.cloud)
            .frame(width: 56, height: 56)
            .background(Color.scarf)
            .clipShape(Circle())
            .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Card Styles

struct HabitCardStyle: ViewModifier {
    @State private var isPressed = false
    var onTap: () -> Void
    
    func body(content: Content) -> some View {
        content
            .background(Color.cloud)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: .black.opacity(0.12), radius: 9, x: 0, y: 6)
            .scaleEffect(isPressed ? 1.02 : 1.0)
            .offset(y: isPressed ? -2 : 0)
            .animation(.easeInOut(duration: 0.15), value: isPressed)
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.1)) {
                    isPressed = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        isPressed = false
                    }
                    onTap()
                }
            }
    }
}

extension View {
    func habitCardStyle(onTap: @escaping () -> Void) -> some View {
        self.modifier(HabitCardStyle(onTap: onTap))
    }
}