import AppDesignSystem
import SwiftUI

enum AvatarExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "shapes": AvatarShapes()
        case "sizes": AvatarSizes()
        case "sizes-ios": SymbolsInRows()
        case "names": AvatarNames()
        case "people": PeopleOfWorkshop()
        case "people-list": WorkshopPeople()
        default: MissingExample(id: id)
        }
    }
}

private struct AvatarShapes: View {
    var body: some View {
        List {
            Section("人") {
                ForEach(SampleData.people) { person in
                    ItemRow(person.name, subtitle: person.team) { Avatar(.image(person.face, name: person.name)) }
                }
            }
            Section("物品") {
                ForEach(SampleData.equipment.prefix(3)) { item in
                    ItemRow(item.name, subtitle: item.place.name) {
                        Avatar(.symbol(item.symbol, hue: item.hue), shape: .thing)
                    }
                }
                ItemRow("星空攝影展", subtitle: "活動中心") {
                    Avatar(.image(nil, name: "星空攝影展"), shape: .thing)
                }
            }
        }
    }
}

private struct AvatarNames: View {
    private let people = [
        Person(id: "ming", name: "陳小明", team: "屋頂菜園"),
        Person(id: "amy", name: "Amy Chen", team: "櫃台志工"),
        Person(id: "he", name: "小禾", team: "週末木工班"),
    ]

    var body: some View {
        List {
            ForEach(people) { person in
                ItemRow(person.name, subtitle: person.team) { Avatar(.name(person.name)) }
            }
            ItemRow("東館文具行", subtitle: "合作的店家") {
                Avatar(.name("東館文具行"), shape: .thing)
            }
        }
    }
}

private struct AvatarSizes: View {
    private let people = SampleData.people
    private let items = SampleData.equipment

    var body: some View {
        List {
            Section("只說它是哪一種") {
                ItemRow(items[0].name) {
                    Avatar(.symbol(items[0].symbol, hue: items[0].hue), shape: .thing, size: .inline)
                }
            }
            Section("兩行字的列，有人的列") {
                ItemRow(people[1].name, subtitle: people[1].team) {
                    Avatar(.image(people[1].face, name: people[1].name))
                }
                ItemRow(items[1].name, subtitle: items[1].place.name) {
                    Avatar(.symbol(items[1].symbol, hue: items[1].hue), shape: .thing)
                }
            }
            Section("列尾的人") {
                ItemRow("擦乾望遠鏡的鏡頭", people: faces(people.prefix(1)))
                ItemRow("把天幕收進倉庫", people: faces(people.prefix(3)))
            }
            Section("修改紀錄") {
                ChangeRow("新增了這件器材", by: people[2].item, at: SampleData.today)
            }
            Section("詳情頁開頭") {
                HStack {
                    Avatar(.image(people[0].face, name: people[0].name), size: .header)
                    Avatar(.symbol(items[2].symbol, hue: items[2].hue), shape: .thing, size: .header)
                }
            }
        }
    }

    private func faces(_ people: ArraySlice<Person>) -> [Avatar] {
        people.map { Avatar(.image($0.face, name: $0.name), size: .inline) }
    }
}

private struct SymbolsInRows: View {
    var body: some View {
        List {
            Label("攝影棚", systemImage: "camera.aperture")
            Label {
                Text("補光燈")
                Text("三樓的攝影棚")
            } icon: {
                Image(systemName: "shippingbox")
            }
        }
    }
}

/// Who takes part is a number in the row, and the page behind it has everybody.
private struct PeopleOfWorkshop: View {
    var body: some View {
        List {
            Section("認識春天的星座") {
                LabeledContent("時間", value: "\(SampleData.day(11, .long)) \(SampleData.time(19))")
                LabeledContent("地點", value: "圖書室")
                LabeledContent("帶領的人", value: "林以澄")
                NavigationLink {
                    WorkshopPeople()
                } label: {
                    LabeledContent("參加的人") {
                        Text("\(Volunteers.all.count)").accessibilityLabel("\(Volunteers.all.count)位")
                    }
                }
            }
        }
    }
}

private struct WorkshopPeople: View {
    var body: some View {
        List(Volunteers.all) { person in
            ItemRow(person.name, subtitle: person.subtitle) { Avatar(person.avatar) }
        }
        .navigationTitle("參加的人")
        .navigationBarTitleDisplayMode(.inline)
    }
}
