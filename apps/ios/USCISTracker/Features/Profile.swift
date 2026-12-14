import SwiftUI

struct PriorityProfileFields: View {
    @AppStorage("category") private var category = "EB3"
    @AppStorage("country") private var country = "CN"
    @AppStorage("pd") private var pd = ""
    var body: some View {
        Picker("Visa category", selection: $category) { ForEach(categories, id: \.self) { Text(categoryName($0)).tag($0) } }
        Picker("Country of birth", selection: $country) { ForEach(countries, id: \.self) { Text(countryName($0)).tag($0) } }
        LabeledContent("Priority date") { TextField("YYYY-MM-DD", text: $pd).keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing).accessibilityLabel("Priority date") }
        if !pd.isEmpty && CalendarDate.parse(pd) == nil { Text("Enter a valid date in YYYY-MM-DD format.").font(.footnote).foregroundStyle(.orange) }
    }
}
struct ProfileView: View {
    var welcome = false
    var done: () -> Void
    @AppStorage("pd") private var pd = ""
    var body: some View {
        Form {
            if welcome { Section { Text("A little about your journey.").font(.title.bold()); Text("Choose the defaults for your priority date, bulletin and history.") } }
            Section { PriorityProfileFields() }
            Section {
                Button(welcome ? "Continue" : "Done", action: done).disabled(!pd.isEmpty && CalendarDate.parse(pd) == nil)
                Text("Usually based on birthplace, not citizenship.").font(.subheadline)
            }
        }.headerProminence(.increased).navigationTitle(welcome ? "Welcome" : "Priority Profile").navigationBarTitleDisplayMode(.large).background(NativeBackStyle().frame(width: 0, height: 0))
    }
}
let categories = ["EB1", "EB2", "EB3", "EW", "EB4", "EB4_RW", "EB5_UNRESERVED", "EB5_UNRESERVED_I5_R5", "EB5_RURAL", "EB5_HIGH_UNEMPLOYMENT", "EB5_INFRASTRUCTURE", "F1", "F2A", "F2B", "F3", "F4"]
let countries = ["CN", "IN", "MX", "PH", "ROW"]
func countryName(_ c: String) -> String { uiString(["CN":"China", "IN":"India", "MX":"Mexico", "PH":"Philippines", "ROW":"Rest of world"][c] ?? c) }
