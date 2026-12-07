import UIKit

/// The full meal history as a table, like Portion Size's PDF export. The trend chart stays out, as in the original.
@MainActor
enum PDFExport {
    static func makeFile(entries: [MealEntry], targets: PlateTargets) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)  // US Letter
        let margin: CGFloat = 40
        let columns: [(title: String, width: CGFloat)] = [
            ("Date", 70), ("Meal", 82), ("Foods", 190), ("kcal", 40), ("Fruit", 34), ("Veg", 34), ("Grain", 36), ("Prot", 34), ("Dairy", 32)
        ]
        let titleFont = UIFont.systemFont(ofSize: 20, weight: .bold)
        let headFont = UIFont.systemFont(ofSize: 8.5, weight: .semibold)
        let bodyFont = UIFont.systemFont(ofSize: 8.5)
        let ink = UIColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)
        let muted = UIColor(red: 0.37, green: 0.35, blue: 0.32, alpha: 1)
        let rule = UIColor(red: 0.94, green: 0.91, blue: 0.84, alpha: 1)

        let rows = entries
            .sorted { ($0.day, $0.meal.order) > ($1.day, $1.meal.order) }
            .map { entry -> [String] in
                let n = entry.nutrients
                let foods: String
                if entry.skipped { foods = "Didn't eat" }
                else if entry.foods.isEmpty { foods = entry.note.isEmpty ? "Photo (\(entry.itemCount) items)" : entry.note }
                else {
                    foods = entry.sortedFoods.map { f in
                        let eaten = f.eatenFraction < 1 ? " (ate \((f.eatenFraction * 100).integerText(rounding: .towardZero))%)" : ""
                        return "\(f.name) — \(f.portionDescription)\(eaten)"
                    }.joined(separator: "\n")
                }
                func f(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }
                return [entry.day.formatted(.dateTime.month(.abbreviated).day().year()), entry.meal.name, foods,
                        n.calories.integerText(), f(n.fruit), f(n.vegetables), f(n.grains), f(n.protein), f(n.dairy)]
            }

        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let data = renderer.pdfData { ctx in
            var y: CGFloat = 0
            func newPage(first: Bool) {
                ctx.beginPage()
                y = margin
                if first {
                    ("Nouri — meal history" as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: titleFont, .foregroundColor: ink])
                    y += 28
                    let sub = "Exported \(Date.now.formatted(date: .long, time: .shortened)) · Daily target about \(targets.calories) kcal · Food groups in cup- and ounce-equivalents"
                    (sub as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: bodyFont, .foregroundColor: muted])
                    y += 22
                }
                var x = margin
                for col in columns {
                    (col.title as NSString).draw(in: CGRect(x: x, y: y, width: col.width - 4, height: 12),
                                                 withAttributes: [.font: headFont, .foregroundColor: muted])
                    x += col.width
                }
                y += 14
                rule.setFill()
                UIRectFill(CGRect(x: margin, y: y, width: page.width - margin * 2, height: 1))
                y += 4
            }
            newPage(first: true)
            if rows.isEmpty {
                ("No meals logged yet." as NSString).draw(at: CGPoint(x: margin, y: y + 6), withAttributes: [.font: bodyFont, .foregroundColor: muted])
            }
            for row in rows {
                let attrs: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: ink]
                let height = zip(row, columns).map { text, col in
                    (text as NSString).boundingRect(with: CGSize(width: col.width - 4, height: .greatestFiniteMagnitude),
                                                    options: .usesLineFragmentOrigin, attributes: attrs, context: nil).height
                }.max() ?? 12
                if y + height + 8 > page.height - margin { newPage(first: false) }
                var x = margin
                for (text, col) in zip(row, columns) {
                    (text as NSString).draw(with: CGRect(x: x, y: y, width: col.width - 4, height: height),
                                            options: .usesLineFragmentOrigin, attributes: attrs, context: nil)
                    x += col.width
                }
                y += height + 4
                rule.setFill()
                UIRectFill(CGRect(x: margin, y: y, width: page.width - margin * 2, height: 0.5))
                y += 4
            }
        }
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nouri-history-\(stamp).pdf")
        try data.write(to: url, options: .atomic)
        UsageLog.shared.record(.export, "pdf")
        return url
    }
}
