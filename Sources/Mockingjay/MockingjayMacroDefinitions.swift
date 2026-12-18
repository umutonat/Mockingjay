/// Adds `Fixturable` conformance with `fixture`, `fixture(<stored properties>)` and `randomFixture(using:)`.
@attached(extension, conformances: Fixturable, names: named(fixture), named(randomFixture))
public macro Fixture() = #externalMacro(module: "MockingjayMacros", type: "FixtureMacro")
