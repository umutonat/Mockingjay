import Foundation
import Mockingjay
import Testing

@Fixture
enum CatStatus: String {
    case sleeping
    case zooming
    case hunting
}

@Fixture
enum PaymentState: Equatable {
    case pending(amount: Int)
    case paid(Decimal, receipt: String?)
    case refunded
}

@Fixture
struct CatParent: Equatable {
    let parentId: String
    let toys: [String]
}

@Fixture
struct Cat: Equatable {
    static let species = "Felis catus"

    let id: UUID
    let age: Int
    let name: String
    var speed: Double = 1.5
    let kind = "cat"
    let aliases: [String]
    let scores: Set<Int>
    let attributes: [String: Double]
    let nickname: String?
    let status: CatStatus
    let paymentState: PaymentState
    let parent: CatParent
    let birthday: Date
    let homepage: URL

    var doubledAge: Int {
        age * 2
    }
}

@Fixture
struct Node: Equatable {
    let value: Int
    let children: [Node]
}

@Fixture
struct Box<Value> {
    let value: Value
}

@Fixture
final class Owner {
    let name: String
    let cats: [Cat]

    init(name: String, cats: [Cat]) {
        self.name = name
        self.cats = cats
    }
}

struct FixtureTests {
    @Test func fixtureIsDeterministic() {
        let cat = Cat.fixture

        #expect(cat == Cat.fixture)
        #expect(cat.id == UUID(uuidString: "00000000-0000-0000-0000-000000000000"))
        #expect(cat.age == 0)
        #expect(cat.name.isEmpty)
        #expect(cat.speed == 1.5)
        #expect(cat.aliases.isEmpty)
        #expect(cat.nickname == nil)
        #expect(cat.status == .sleeping)
        #expect(cat.paymentState == .pending(amount: 0))
        #expect(cat.parent == CatParent(parentId: "", toys: []))
        #expect(cat.birthday == Date(timeIntervalSince1970: 0))
        #expect(cat.homepage == URL(string: "https://example.com"))
    }

    @Test func fixtureOverridesSelectedProperties() {
        let cat = Cat.fixture(name: "Tom", nickname: "Tommy", parent: .fixture(parentId: "p1"))

        #expect(cat.name == "Tom")
        #expect(cat.nickname == "Tommy")
        #expect(cat.parent.parentId == "p1")
        #expect(cat.age == 0)
    }

    @Test func supportsRecursiveGenericAndClassTypes() {
        #expect(Node.fixture.children.isEmpty)
        #expect(Node.fixture(children: [.fixture(value: 1)]).children.map(\.value) == [1])
        #expect(Box<Int>.fixture.value == 0)
        #expect(Box<Cat>.fixture(value: .fixture(age: 3)).value.age == 3)
        #expect(Owner.fixture(name: "Ana").name == "Ana")
        #expect(Owner.fixture.cats.isEmpty)
    }

    @Test func randomFixtureIsReproducibleForSeed() {
        #expect(Cat.randomFixture(seed: 42) == Cat.randomFixture(seed: 42))
        #expect(Cat.randomFixture(seed: 1) != Cat.randomFixture(seed: 2))
    }

    @Test func randomNumbersStayInSmallNonNegativeRange() {
        for seed in UInt64(0) ..< 200 {
            #expect((0 ... 1000).contains(Int.randomFixture(seed: seed)))
            #expect((0 ..< 1000).contains(Double.randomFixture(seed: seed)))
        }
    }

    @Test func randomEnumFixtureCoversAllCases() {
        let statuses = Set((UInt64(0) ..< 100).map { CatStatus.randomFixture(seed: $0) })

        #expect(statuses == [.sleeping, .zooming, .hunting])
    }
}
