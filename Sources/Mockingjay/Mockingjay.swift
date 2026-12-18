import Foundation

/// A type that provides a deterministic placeholder value and a random one for tests.
public protocol Fixturable {
    static var fixture: Self { get }
    static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self
}

public extension Fixturable {
    static func randomFixture(using _: inout some RandomNumberGenerator) -> Self {
        fixture
    }

    static func randomFixture(seed: UInt64) -> Self {
        var generator = SeededRandomNumberGenerator(seed: seed)
        return randomFixture(using: &generator)
    }
}

/// SplitMix64. Output is stable per seed; standard library `random(in:using:)` mapping may differ across Swift releases.
public struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

// MARK: - Numbers

public extension Fixturable where Self: FixedWidthInteger {
    static var fixture: Self {
        0
    }

    static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
        .random(in: 0 ... Self(clamping: 1000), using: &generator)
    }
}

public extension Fixturable where Self: BinaryFloatingPoint, Self.RawSignificand: FixedWidthInteger {
    static var fixture: Self {
        0
    }

    static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
        .random(in: 0 ..< 1000, using: &generator)
    }
}

extension Int: Fixturable {}
extension Int8: Fixturable {}
extension Int16: Fixturable {}
extension Int32: Fixturable {}
extension Int64: Fixturable {}
extension UInt: Fixturable {}
extension UInt8: Fixturable {}
extension UInt16: Fixturable {}
extension UInt32: Fixturable {}
extension UInt64: Fixturable {}
extension Double: Fixturable {}
extension Float: Fixturable {}

extension Decimal: Fixturable {
    public static var fixture: Decimal {
        0
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> Decimal {
        Decimal(Int.random(in: 0 ... 100_000, using: &generator)) / 100
    }
}

// MARK: - Text and values

extension Bool: Fixturable {
    public static var fixture: Bool {
        false
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> Bool {
        .random(using: &generator)
    }
}

extension Character: Fixturable {
    public static var fixture: Character {
        "a"
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> Character {
        "abcdefghijklmnopqrstuvwxyz".randomElement(using: &generator) ?? fixture
    }
}

extension String: Fixturable {
    public static var fixture: String {
        ""
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> String {
        String((0 ..< 8).map { _ in Character.randomFixture(using: &generator) })
    }
}

extension Date: Fixturable {
    public static var fixture: Date {
        Date(timeIntervalSince1970: 0)
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> Date {
        Date(timeIntervalSince1970: .random(in: 0 ..< 2_000_000_000, using: &generator))
    }
}

extension UUID: Fixturable {
    public static var fixture: UUID {
        UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> UUID {
        let bytes = (generator.next(), generator.next())
        return withUnsafeBytes(of: bytes) { UUID(uuid: $0.load(as: uuid_t.self)) }
    }
}

extension Data: Fixturable {
    public static var fixture: Data {
        Data()
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> Data {
        Data((0 ..< 8).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
    }
}

extension URL: Fixturable {
    public static var fixture: URL {
        URL(string: "https://example.com")!
    }

    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> URL {
        fixture.appendingPathComponent(String.randomFixture(using: &generator))
    }
}

// MARK: - Containers

/// Empty or nil, so recursive types terminate.
extension Optional: Fixturable {
    public static var fixture: Wrapped? {
        nil
    }
}

extension Array: Fixturable {
    public static var fixture: [Element] {
        []
    }
}

extension Set: Fixturable {
    public static var fixture: Set<Element> {
        []
    }
}

extension Dictionary: Fixturable {
    public static var fixture: [Key: Value] {
        [:]
    }
}
