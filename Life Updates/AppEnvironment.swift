//
//  AppEnvironment.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import Foundation
import SwiftData

final class AppEnvironment {
    static let shared = AppEnvironment()
    private init() {}
    
    var modelContainer: ModelContainer?
    @MainActor
    func getMainContext() -> ModelContext? { modelContainer?.mainContext }
}
