# Mockingjay

![SPM](https://github.com/umutonat/Mockingjay/actions/workflows/swift.yml/badge.svg)

Mockingjay generates test fixtures for your Swift types at compile time. It uses no reflection.

## Usage

Annotate a struct, enum or final class with `@Fixture`.

``` swift
import Mockingjay

@Fixture
enum CatStatus {
    case sleeping
    case zooming
}

@Fixture
struct CatParent {
    let parentId: String
    let toys: [String]
}

@Fixture
struct Cat {
    let age: Int
    let name: String
    var speed: Double = 1.5
    let nickname: String?
    let status: CatStatus
    let parent: CatParent
}

let cat = Cat.fixture
// Cat(age: 0, name: "", speed: 1.5, nickname: nil, status: .sleeping, parent: CatParent(parentId: "", toys: []))

let tom = Cat.fixture(name: "Tom", parent: .fixture(parentId: "p1"))
```

`fixture` is deterministic:

- Numbers are `0`. Strings are `""`. Booleans are `false`.
- Optionals are `nil`, and collections are empty.
- Enums use their first case.
- Declared default values, such as `speed` above, are kept.

Pass only the properties a test cares about.

## Random Fixtures

``` swift
let cat = Cat.randomFixture(seed: 42) // same value for the same seed

var generator = SeededRandomNumberGenerator(seed: 42)
let cats = (0 ..< 10).map { _ in Cat.randomFixture(using: &generator) }
```

- Integers are random in `0 ... 1000`, clamped to the type's maximum.
- Floating-point values are random in `0 ..< 1000`.
- Strings are 8 random lowercase letters.
- Enums pick a random case.
- Optionals stay `nil` and collections stay empty, so recursive types always terminate.

Seeded output is stable within a Swift toolchain. The standard library's `random(in:using:)` mapping may change between releases.

## Generated Code

For `Cat` above, `@Fixture` expands to:

``` swift
extension Cat: Fixturable {
    static var fixture: Self {
        fixture()
    }

    static func fixture(age: Int = .fixture, name: String = .fixture, speed: Double = 1.5, nickname: String? = .fixture, status: CatStatus = .fixture, parent: CatParent = .fixture) -> Self {
        Self(age: age, name: name, speed: speed, nickname: nickname, status: status, parent: parent)
    }

    static func randomFixture(using generator: inout some RandomNumberGenerator) -> Self {
        Self(age: .randomFixture(using: &generator), ...)
    }
}
```

## Requirements

- Every stored property's type must conform to `Fixturable`.
  - Built-in conformances: integers, `Double`, `Float`, `Decimal`, `Bool`, `Character`, `String`, `Date`, `UUID`, `Data`, `URL`, `Optional`, `Array`, `Set`, and `Dictionary`.
  - Generic parameters are constrained to `Fixturable` automatically.
- A struct needs its memberwise initializer, or an `init` whose labels match its stored properties.
- A final class needs an `init` whose labels match its stored properties.

Conform any other type manually:

``` swift
extension Money: Fixturable {
    static var fixture: Money { Money(cents: 0, currency: "EUR") }
}
```

`randomFixture(using:)` defaults to `fixture` unless you implement it.

## Platform Requirements

Swift 6.2 toolchain. macOS 10.15, iOS 13, tvOS 13, watchOS 6, Mac Catalyst 13 or newer.
