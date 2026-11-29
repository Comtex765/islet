// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Label for the smooth scrolling wheel acceleration slider.
struct SmoothScrollAccelerationStrings {
    let label: String

    static func localized(_ language: AppLanguage) -> SmoothScrollAccelerationStrings {
        language == .es ? spanish : english
    }

    static let english = SmoothScrollAccelerationStrings(label: "Acceleration")
    static let spanish = SmoothScrollAccelerationStrings(label: "Aceleración")
}
