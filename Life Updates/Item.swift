//
//  Item.swift
//  Life Updates
//
//  Created by Quincy Obeng on 9/11/25.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
