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

// MARK: - Schema V4 (adds ShoppingList; ShoppingListItem gains list + category)

enum PantrySchemaV4: VersionedSchema {
    static var versionIdentifier = Schema.Version(4, 0, 0)
    static var models: [any PersistentModel.Type] {
        [PantryItem.self, ConsumptionLog.self, ShoppingListItem.self, ShoppingList.self]
    }
}

// MARK: - Schema V5 (adds SavedRecipe)

enum PantrySchemaV5: VersionedSchema {
    static var versionIdentifier = Schema.Version(5, 0, 0)
    static var models: [any PersistentModel.Type] {
        [PantryItem.self, ConsumptionLog.self, ShoppingListItem.self, ShoppingList.self, SavedRecipe.self]
    }
}

// MARK: - Migration Plan

enum PantryMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [PantrySchemaV1.self, PantrySchemaV2.self, PantrySchemaV3.self, PantrySchemaV4.self, PantrySchemaV5.self]
    }
    static var stages: [MigrationStage] {
        // Lightweight throughout: every added field is optional or has a default,
        // and ShoppingList is a new model. Relationships cannot be populated by a
        // lightweight stage — existing items are adopted into a default list by
        // ShoppingList.ensureDefaultList at launch instead.
        [
            MigrationStage.lightweight(fromVersion: PantrySchemaV1.self, toVersion: PantrySchemaV2.self),
            MigrationStage.lightweight(fromVersion: PantrySchemaV2.self, toVersion: PantrySchemaV3.self),
            MigrationStage.lightweight(fromVersion: PantrySchemaV3.self, toVersion: PantrySchemaV4.self),
            MigrationStage.lightweight(fromVersion: PantrySchemaV4.self, toVersion: PantrySchemaV5.self)
        ]
    }
}
