//
//  PantryWidgetsBundle.swift
//  PantryWidgets
//
//  Created by Filip Milotic on 2026-04-21.
//

import WidgetKit
import SwiftUI

@main
struct PantryWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PantryOverviewWidget()
        PantryCountWidget()
    }
}
