//
//  HealthKitManager.swift
//  Life Updates
//
//  Created by GitHub Copilot on 9/11/25.
//

import Foundation
import HealthKit

@MainActor
final class HealthKitManager: ObservableObject {
    static let shared = HealthKitManager()
    private let healthStore = HKHealthStore()
    
    @Published var isAvailable: Bool = HKHealthStore.isHealthDataAvailable()
    @Published var isAuthorized: Bool = false
    
    private init() {}
    
    private var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        if let steps = HKQuantityType.quantityType(forIdentifier: .stepCount) { types.insert(steps) }
        if let water = HKQuantityType.quantityType(forIdentifier: .dietaryWater) { types.insert(water) }
        if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
        return types
    }
    
    private var writeTypes: Set<HKSampleType> {
        var types = Set<HKSampleType>()
        if let water = HKQuantityType.quantityType(forIdentifier: .dietaryWater) { types.insert(water) }
        return types
    }
    
    func requestAuthorization() async {
        guard isAvailable else { return }
        do {
            try await healthStore.requestAuthorization(toShare: writeTypes, read: readTypes)
            isAuthorized = true
        } catch {
            isAuthorized = false
        }
    }
    
    func writeWater(amountInOunces: Double, at date: Date = Date()) async {
        guard isAuthorized,
              let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else { return }
        let quantity = HKQuantity(unit: .fluidOunceUS(), doubleValue: amountInOunces)
        let sample = HKQuantitySample(type: waterType, quantity: quantity, start: date, end: date)
        do { try await healthStore.save(sample) } catch { }
    }
}
