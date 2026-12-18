import SwiftSyntax
import SwiftSyntaxMacroExpansion
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

#if canImport(MockingjayMacros)
    import MockingjayMacros

    private let macroSpecs: [String: MacroSpec] = [
        "Fixture": MacroSpec(type: FixtureMacro.self, conformances: ["Fixturable"]),
    ]
#endif

final class MockingjayMacroTests: XCTestCase {
    func testStructExpansion() throws {
        #if canImport(MockingjayMacros)
            assertMacroExpansion(
                """
                @Fixture
                public struct Cat {
                    static let species = "cat"
                    let id: UUID
                    var speed: Double = 1.5
                    let kind = "cat"
                    var first, last: String
                    var doubled: Double { speed * 2 }
                    var age: Int {
                        didSet {}
                    }
                }
                """,
                expandedSource: """
                public struct Cat {
                    static let species = "cat"
                    let id: UUID
                    var speed: Double = 1.5
                    let kind = "cat"
                    var first, last: String
                    var doubled: Double { speed * 2 }
                    var age: Int {
                        didSet {}
                    }
                }

                extension Cat: Fixturable {
                    public static var fixture: Self {
                        fixture()
                    }

                    public static func fixture(id: UUID = .fixture, speed: Double = 1.5, first: String = .fixture, last: String = .fixture, age: Int = .fixture) -> Self {
                        Self(id: id, speed: speed, first: first, last: last, age: age)
                    }

                    public static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
                        Self(id: .randomFixture(using: &generator), speed: .randomFixture(using: &generator), first: .randomFixture(using: &generator), last: .randomFixture(using: &generator), age: .randomFixture(using: &generator))
                    }
                }
                """,
                macroSpecs: macroSpecs
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testEmptyGenericStructExpansion() throws {
        #if canImport(MockingjayMacros)
            assertMacroExpansion(
                """
                @Fixture
                struct Marker<Value: Equatable> {
                }
                """,
                expandedSource: """
                struct Marker<Value: Equatable> {
                }

                extension Marker: Fixturable where Value: Fixturable {
                    static var fixture: Self {
                        Self()
                    }

                    static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
                        Self()
                    }
                }
                """,
                macroSpecs: macroSpecs
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testEnumExpansion() throws {
        #if canImport(MockingjayMacros)
            assertMacroExpansion(
                """
                @Fixture
                enum PaymentState {
                    case pending(amount: Int, _ note: String)
                    case paid(Decimal), refunded
                }
                """,
                expandedSource: """
                enum PaymentState {
                    case pending(amount: Int, _ note: String)
                    case paid(Decimal), refunded
                }

                extension PaymentState: Fixturable {
                    static var fixture: Self {
                        .pending(amount: .fixture, .fixture)
                    }

                    static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
                        switch Int.random(in: 0 ..< 3, using: &generator) {
                        case 0:
                            .pending(amount: .randomFixture(using: &generator), .randomFixture(using: &generator))
                        case 1:
                            .paid(.randomFixture(using: &generator))
                        default:
                            .refunded
                        }
                    }
                }
                """,
                macroSpecs: macroSpecs
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }

    func testRejectsUnsupportedDeclarations() throws {
        #if canImport(MockingjayMacros)
            assertMacroExpansion(
                """
                @Fixture
                class Owner {
                }
                """,
                expandedSource: """
                class Owner {
                }
                """,
                diagnostics: [
                    DiagnosticSpec(message: "@Fixture can only be applied to a struct, an enum or a final class", line: 1, column: 1),
                ],
                macroSpecs: macroSpecs
            )
        #else
            throw XCTSkip("macros are only supported when running tests for the host platform")
        #endif
    }
}
