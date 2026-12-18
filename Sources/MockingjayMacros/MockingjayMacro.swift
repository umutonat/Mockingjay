import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct FixtureMacro: ExtensionMacro {
    public static func expansion(
        of _: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        let access = accessModifier(for: declaration)
        let members: [String]
        let genericParameters: GenericParameterClauseSyntax?

        if let structDecl = declaration.as(StructDeclSyntax.self) {
            members = initializerMembers(for: storedProperties(in: structDecl.memberBlock), access: access)
            genericParameters = structDecl.genericParameterClause
        } else if let classDecl = declaration.as(ClassDeclSyntax.self),
                  classDecl.modifiers.contains(where: { $0.name.tokenKind == .keyword(.final) })
        {
            members = initializerMembers(for: storedProperties(in: classDecl.memberBlock), access: access)
            genericParameters = classDecl.genericParameterClause
        } else if let enumDecl = declaration.as(EnumDeclSyntax.self) {
            members = try enumMembers(for: enumCases(in: enumDecl.memberBlock), access: access)
            genericParameters = enumDecl.genericParameterClause
        } else {
            throw MacroExpansionErrorMessage("@Fixture can only be applied to a struct, an enum or a final class")
        }

        let protocolName = protocols.first?.trimmedDescription ?? "Fixturable"
        let conformance = protocols.isEmpty ? "" : ": \(protocols.map(\.trimmedDescription).joined(separator: ", "))"
        let constraints = (genericParameters?.parameters ?? [])
            .filter { $0.specifier == nil }
            .map { "\($0.name.text): \(protocolName)" }
        let whereClause = constraints.isEmpty ? "" : " where \(constraints.joined(separator: ", "))"
        let body = members
            .map { $0.split(separator: "\n", omittingEmptySubsequences: false).map { "    \($0)" }.joined(separator: "\n") }
            .joined(separator: "\n\n")

        let extensionDecl: DeclSyntax = """
        extension \(type.trimmed)\(raw: conformance)\(raw: whereClause) {
        \(raw: body)
        }
        """

        guard let result = extensionDecl.as(ExtensionDeclSyntax.self) else {
            throw MacroExpansionErrorMessage("@Fixture failed to generate an extension for \(type.trimmedDescription)")
        }
        return [result]
    }

    // MARK: - Structs and classes

    private struct StoredProperty {
        let name: String
        let type: String
        let defaultValue: String
    }

    private static func initializerMembers(for properties: [StoredProperty], access: String) -> [String] {
        let arguments = properties.map { "\($0.name): \($0.name)" }.joined(separator: ", ")
        let randomArguments = properties.map { "\($0.name): .randomFixture(using: &generator)" }.joined(separator: ", ")
        let parameters = properties.map { "\($0.name): \($0.type) = \($0.defaultValue)" }.joined(separator: ", ")
        let random = """
        \(access)static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
            Self(\(randomArguments))
        }
        """

        guard !properties.isEmpty else {
            return [
                """
                \(access)static var fixture: Self {
                    Self()
                }
                """,
                random,
            ]
        }

        return [
            """
            \(access)static var fixture: Self {
                fixture()
            }
            """,
            """
            \(access)static func fixture(\(parameters)) -> Self {
                Self(\(arguments))
            }
            """,
            random,
        ]
    }

    /// Mirrors the memberwise initializer: skips static, lazy, computed and initialized `let` properties.
    private static func storedProperties(in memberBlock: MemberBlockSyntax) -> [StoredProperty] {
        var properties: [StoredProperty] = []

        for member in memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  !variable.modifiers.contains(where: { modifier in
                      [.keyword(.static), .keyword(.class), .keyword(.lazy)].contains(modifier.name.tokenKind)
                  })
            else {
                continue
            }

            let isLet = variable.bindingSpecifier.tokenKind == .keyword(.let)
            var sharedType: TypeSyntax?
            var bindingProperties: [StoredProperty] = []

            // In `var a, b: Int` only the last binding carries the type.
            for binding in variable.bindings.reversed() {
                if let annotation = binding.typeAnnotation {
                    sharedType = annotation.type
                } else if binding.initializer != nil {
                    sharedType = nil
                }

                guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self),
                      let type = sharedType,
                      !isComputed(binding),
                      !(isLet && binding.initializer != nil)
                else {
                    continue
                }

                bindingProperties.append(StoredProperty(
                    name: identifier.identifier.text,
                    type: type.trimmedDescription,
                    defaultValue: binding.initializer?.value.trimmedDescription ?? ".fixture"
                ))
            }

            properties.append(contentsOf: bindingProperties.reversed())
        }

        return properties
    }

    private static func isComputed(_ binding: PatternBindingSyntax) -> Bool {
        switch binding.accessorBlock?.accessors {
        case .none:
            false
        case .getter:
            true
        case let .accessors(accessors):
            accessors.contains { accessor in
                accessor.accessorSpecifier.tokenKind != .keyword(.willSet)
                    && accessor.accessorSpecifier.tokenKind != .keyword(.didSet)
            }
        }
    }

    // MARK: - Enums

    private struct EnumCase {
        let name: String
        let labels: [String?]

        func expression(value: String) -> String {
            guard !labels.isEmpty else {
                return ".\(name)"
            }

            let arguments = labels.map { label in label.map { "\($0): \(value)" } ?? value }
            return ".\(name)(\(arguments.joined(separator: ", ")))"
        }
    }

    private static func enumMembers(for cases: [EnumCase], access: String) throws -> [String] {
        guard let first = cases.first else {
            throw MacroExpansionErrorMessage("@Fixture requires an enum with at least one case")
        }

        let randomValue = ".randomFixture(using: &generator)"
        let randomBody: String

        if cases.count == 1 {
            randomBody = "    \(first.expression(value: randomValue))"
        } else {
            let branches = cases.enumerated().map { index, enumCase in
                let pattern = index == cases.count - 1 ? "default" : "case \(index)"
                return "    \(pattern):\n        \(enumCase.expression(value: randomValue))"
            }
            randomBody = """
                switch Int.random(in: 0 ..< \(cases.count), using: &generator) {
            \(branches.joined(separator: "\n"))
                }
            """
        }

        return [
            """
            \(access)static var fixture: Self {
                \(first.expression(value: ".fixture"))
            }
            """,
            """
            \(access)static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
            \(randomBody)
            }
            """,
        ]
    }

    private static func enumCases(in memberBlock: MemberBlockSyntax) -> [EnumCase] {
        memberBlock.members.flatMap { member -> [EnumCase] in
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else {
                return []
            }

            return caseDecl.elements.map { element in
                EnumCase(
                    name: element.name.text,
                    labels: element.parameterClause?.parameters.map { parameter in
                        guard let label = parameter.firstName, label.tokenKind != .wildcard else {
                            return nil
                        }
                        return label.text
                    } ?? []
                )
            }
        }
    }

    // MARK: - Access control

    private static func accessModifier(for declaration: some DeclGroupSyntax) -> String {
        for modifier in declaration.modifiers {
            switch modifier.name.tokenKind {
            case .keyword(.public), .keyword(.open):
                return "public "
            case .keyword(.package):
                return "package "
            default:
                continue
            }
        }
        return ""
    }
}

@main
struct MockingjayMacroPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        FixtureMacro.self,
    ]
}
