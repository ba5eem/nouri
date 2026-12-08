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
                        let eaten = f.eatenFraction < 1 ? " (ate \((f.eatenFraction * 100).safeInt)%)" : ""
                        return "\(f.name) — \(f.portionDescription)\(eaten)"
                    }.joined(separator: "\n")
                }
                func f(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }
                return [entry.day.formatted(.dateTime.month(.abbreviated).day().year()), entry.meal.name, foods,
                        String(n.calories.safeInt), f(n.fruit), f(n.vegetables), f(n.grains), f(n.protein), f(n.dairy)]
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
            let attrs: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: ink]
            func height(of row: [String]) -> CGFloat {
                zip(row, columns).map { text, col in
                    PDFExport.measure(text, width: col.width - 4, attrs: attrs)
                }.max() ?? 12
            }
            func draw(_ row: [String]) {
                let h = height(of: row)
                var x = margin
                for (text, col) in zip(row, columns) {
                    (text as NSString).draw(with: CGRect(x: x, y: y, width: col.width - 4, height: h),
                                            options: .usesLineFragmentOrigin, attributes: attrs, context: nil)
                    x += col.width
                }
                y += h + 4
                rule.setFill()
                UIRectFill(CGRect(x: margin, y: y, width: page.width - margin * 2, height: 0.5))
                y += 4
            }
            // Room for one row on a page after its column headings.
            let fullPage = page.height - margin * 2 - 30
            for row in rows {
                let h = height(of: row)
                if y + h + 8 <= page.height - margin {
                    draw(row)
                    continue
                }
                if h + 8 <= fullPage {
                    newPage(first: false)
                    draw(row)
                    continue
                }
                // Taller than a page: split the foods/note text into pieces that fit, repeating the date and meal (#32).
                let foodsColumn = 2
                let pieces = PDFExport.split(row[foodsColumn], width: columns[foodsColumn].width - 4,
                                             maxHeight: fullPage - 16, attrs: attrs)
                for (i, piece) in pieces.enumerated() {
                    var part = row
                    part[foodsColumn] = piece
                    if i > 0 {
                        part[1] = row[1] + " (cont.)"
                        for c in 3..<part.count { part[c] = "" }
                    }
                    if y + height(of: part) + 8 > page.height - margin { newPage(first: false) }
                    draw(part)
                }
            }
        }
        let stamp = Date.now.formatted(.iso8601.year().month().day())
        let url = try ExportFiles.write(data, named: "nouri-history-\(stamp).pdf")
        UsageLog.shared.record(.export, "pdf")
        return url
    }

    nonisolated static func measure(_ text: String, width: CGFloat, attrs: [NSAttributedString.Key: Any]) -> CGFloat {
        ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                             options: .usesLineFragmentOrigin, attributes: attrs, context: nil).height)
    }

    /// Splits text into pieces no taller than `maxHeight`, breaking between lines, then between words.
    nonisolated static func split(_ text: String, width: CGFloat, maxHeight: CGFloat, attrs: [NSAttributedString.Key: Any]) -> [String] {
        var pieces: [String] = []
        var current = ""
        func fits(_ candidate: String) -> Bool { measure(candidate, width: width, attrs: attrs) <= maxHeight }
        func add(_ token: String, separator: String) {
            let candidate = current.isEmpty ? token : current + separator + token
            if fits(candidate) {
                current = candidate
            } else {
                if !current.isEmpty { pieces.append(current) }
                current = token
            }
        }
        for line in text.components(separatedBy: "\n") {
            if fits(line) {
                add(line, separator: "\n")
                continue
            }
            // One very long line (a long note): go word by word.
            var first = true
            for word in line.split(separator: " ", omittingEmptySubsequences: false).map(String.init) {
                add(word, separator: first ? "\n" : " ")
                first = false
            }
        }
        if !current.isEmpty || pieces.isEmpty { pieces.append(current) }
        return pieces
    }
}
