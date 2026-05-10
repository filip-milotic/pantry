import SwiftData

// MARK: - Schema V1 (original)

enum PantrySchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [PantryItem.self, ConsumptionLog.self, ShoppingListItem.self]
    }
}

// MARK: - Schema V2 (adds needsDateTriage, source, purchaseDate)

enum PantrySchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] {
        [PantryItem.self, ConsumptionLog.self, ShoppingListItem.self]
    }
}

// MARK: - Schema V3 (adds frozenDate, defrostedDate, postFreezeExpiryDays, originalExpiryDate)

enum PantrySchemaV3: VersionedSchema {
    static var versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] {
        [PantryItem.self, ConsumptionLog.self, ShoppingListItem.self]
    }
}

// MARK: - Migration Plan

enum PantryMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [PantrySchemaV1.self, PantrySchemaV2.self, PantrySchemaV3.self]
    }
    static var stages: [MigrationStage] {
        // Lightweight: the three new fields are optional/Bool=false — SwiftData handles this automatically.
        [
            MigrationStage.lightweight(fromVersion: PantrySchemaV1.self, toVersion: PantrySchemaV2.self),
            MigrationStage.lightweight(fromVersion: PantrySchemaV2.self, toVersion: PantrySchemaV3.self)
        ]
    }
}
