import CoreData

extension NSManagedObject {
    
    
    /// True if the object passes Core Data insertion rules without throwing.
    public var isValidForInsert: Bool {
        do {
            try validateForInsert()
            return true
        } catch {
            return false
        }
    }
    
    public var isValidForUpdate: Bool {
        do {
            try validateForUpdate()
            return true
        } catch {
            return false
        }
    }
    
    /// Resolves `self` inside a target context, obtaining a permanent ID first if needed, since
    /// another context can't resolve a temporary one.
    public func inContext(_ targetContext: NSManagedObjectContext) throws -> Self {
        if objectID.isTemporaryID, let managedObjectContext {
            try managedObjectContext.obtainPermanentIDs(for: [self])
        }
        // object(with:) returns an instance of the ID's entity class, which is this class.
        return targetContext.object(with: objectID) as! Self
    }
    
  
    
}



// 1. Declare a protocol for Core Data entities
public protocol KeyPathRootAnchored: NSManagedObject {}

// 2. Extend NSManagedObject to conform by default
extension NSManagedObject: KeyPathRootAnchored {}

/// Thrown when a key path has no Key-Value Coding string, i.e. it isn't to an `@objc` property.
public struct NonKVCKeyPathError: Error {
    /// The key path's description, e.g. `\Item.count`.
    public let keyPath: String
}

// 3. Put KeyPath helpers in a constrained protocol extension
extension KeyPathRootAnchored {
    
    /// Generates a type-safe, optimized database-level SELECT DISTINCT query for a specific field.
    /// - Parameter keyPath: The Swift KeyPath of the attribute you want unique values for.
    /// - Returns: An NSFetchRequest configured to return arrays of distinct dictionaries.
    public static func fetchRequestForUniqueValues<Value>(
        _ keyPath: KeyPath<Self, Value>
    ) -> NSFetchRequest<NSDictionary> {
        
        // 1. Convert the Swift KeyPath into a Core Data string key path
        let expression = NSExpression(forKeyPath: keyPath)
        let propertyName = expression.keyPath
        
        // 2. Initialize the dictionary-style request, for this class's entity, which may be named
        // differently from the class.
        let request = NSFetchRequest<NSDictionary>()
        request.entity = entity()
        request.resultType = .dictionaryResultType
        request.returnsDistinctResults = true
        
        // 3. Target only the requested attribute column
        request.propertiesToFetch = [propertyName]
        
        // 4. Order the results sequentially
        request.sortDescriptors = [NSSortDescriptor(key: propertyName, ascending: true)]
        
        return request
    }
    
    public func validateValue<Value>(
        _ value: Value?,
        for keyPath: KeyPath<Self, Value>
    ) throws {
        guard let key = keyPath._kvcKeyPathString else {
            throw NonKVCKeyPathError(keyPath: "\(keyPath)")
        }
        var valueToValidate: AnyObject? = value as AnyObject?
        try self.validateValue(&valueToValidate, forKey: key)
    }
    
    /// Subscript that validates incoming values against Core Data KVC rules.
    /// If validation fails, the assignment is rejected and the property remains unchanged.
    public subscript<Value>(validated keyPath: ReferenceWritableKeyPath<Self, Value>) -> Value {
        get {
            return self[keyPath: keyPath]
        }
        set {
            do {
                // 1. Validate the candidate value using your existing thrower
                try validateValue(newValue, for: keyPath)
                
                // 2. Assign only if validation passed
                self[keyPath: keyPath] = newValue
            } catch {
                print("⚠️ [KeyPath validation failed] Property '\(keyPath._kvcKeyPathString ?? "\(keyPath)")' rejected value '\(newValue)': \(error.localizedDescription)")
                // Value assignment is skipped, preserving managed object context integrity.
            }
        }
    }
    
        
    public func committedValueIfChanged<Wrapped: Equatable>(for keyPath: KeyPath<Self, Wrapped?>) -> Wrapped? {
        // 1. Safely get the KVC key string
        let key = NSExpression(forKeyPath: keyPath).keyPath
        
        // 2. Check Core Data's built-in changedValues() dictionary first.
        // If the key isn't in here, the property hasn't changed at all!
        let changes = changedValues()
        guard changes.keys.contains(key) else {
            return nil
        }
        
        // 3. Fetch the original committed value
        let dict = committedValues(forKeys: [key])
        guard let rawValue = dict[key], !(rawValue is NSNull) else {
            return nil
        }
        
        guard let committed = rawValue as? Wrapped else {
            return nil
        }
        
        // 4. Get the current value
        let current = self[keyPath: keyPath]
        
        // 5. Return the committed value ONLY if it is genuinely different
        if committed != current {
            return committed
        }
        
        return nil
    }
    
    
    /// Returns the committed value from the persistent store snapshot for a single keypath.
    /// By constraining `Value` to be the Wrapped type inside an Optional:
    ///  Warning uses private api
    public func committedValue<Wrapped>(for keyPath: KeyPath<Self, Wrapped?>) -> Wrapped? {
        guard let key = keyPath._kvcKeyPathString else { return nil }
        let dict = committedValues(forKeys: [key])
        
        guard let rawValue = dict[key], !(rawValue is NSNull) else {
            return nil
        }
        // This casts directly to the non-optional Wrapped type (e.g., String)
        return rawValue as? Wrapped
    }

    // non-private api version
//    public func committedValue<Wrapped>(for keyPath: KeyPath<Self, Wrapped?>) -> Wrapped? {
//        // Safe, public way to get the KVC key string from a KeyPath
//        let key = NSExpression(forKeyPath: keyPath).keyPath
//        
//        let dict = committedValues(forKeys: [key])
//        
//        guard let rawValue = dict[key], !(rawValue is NSNull) else {
//            return nil
//        }
//        
//        // Casts directly to the non-optional Wrapped type (e.g., String)
//        return rawValue as? Wrapped
//    }
    
    /// Read-only subscript returning the committed value from the persistent store snapshot for a keypath.
    /// Returns `nil` if the value has not been saved, is `NSNull`, or cannot be cast to `Value`.
//    public subscript<Value>(committed keyPath: KeyPath<Self, Value>) -> Value? {
//        guard let key = keyPath._kvcKeyPathString else { return nil }
//        let dict = committedValues(forKeys: [key])
//        
//        guard let rawValue = dict[key], !(rawValue is NSNull) else {
//            return nil
//        }
//        return rawValue as? Value
//    }
    
    /// Generic KeyPath subscript for non-optional UI projections and live sanitization
    public subscript(sanitized keyPath: ReferenceWritableKeyPath<Self, String?>) -> String {
        get {
            self[keyPath: keyPath] ?? ""
        }
        set {
            self[keyPath: keyPath] = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    
    /// Allows TextField("Name", text: $item[\.name, default: "Fallback"])
    public subscript(unwrapping keyPath: ReferenceWritableKeyPath<Self, String?>, default defaultValue: String = "") -> String {
        get { self[keyPath: keyPath] ?? defaultValue }
        set { self[keyPath: keyPath] = newValue }
    }
   
    /// String representation subscript for optional native Swift properties (e.g., \.countInt).
    public subscript<Value, Format: ParseableFormatStyle>(
        _ keyPath: ReferenceWritableKeyPath<Self, Value?>,
        format format: Format
    ) -> String
    where Format.FormatOutput == String, Format.FormatInput == Value {
        get {
            if let value = self[keyPath: keyPath] {
                return format.format(value)
            } else {
                return ""
            }
        }
        set {
            if newValue.isEmpty {
                self[keyPath: keyPath] = nil
            } else {
                do {
                    let parsedValue = try format.parseStrategy.parse(newValue)
                    
                    // STRICT ROUND-TRIP CHECK:
                    // Re-format the parsed value back to a string and compare against raw text
                    let reformatted = format.format(parsedValue)
                    guard reformatted == newValue else {
                        // "34a" re-formatted to "34" -> Mismatch! Force nil.
                        self[keyPath: keyPath] = nil
                        return
                    }
                    
                    //if self.isValid(parsedValue, for: keyPath) {
                        self[keyPath: keyPath] = parsedValue
                  //  } else {
                  //      self[keyPath: keyPath] = nil
                  //  }
                } catch {
                    self[keyPath: keyPath] = nil
                }
            }
        }
    }
}

// Helper to convert generic Numeric types back to double/int values suitable for NSNumber initialization
private func dynamicCastToNumber<T: Numeric>(_ value: T) -> Double {
    if let doubleVal = value as? Double { return doubleVal }
    if let intVal = value as? Int { return Double(intVal) }
    if let floatVal = value as? Float { return Double(floatVal) }
    if let int64Val = value as? Int64 { return Double(int64Val) }
    return 0.0
}

