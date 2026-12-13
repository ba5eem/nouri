import SwiftUI

/// Chunky button with a hard offset "slab" shadow that compresses when pressed.
struct SlabButtonStyle: ButtonStyle {
    var fill: Color = Palette.softBlack
    var slab: Color = Palette.slabBlack
    var foreground: Color = .white
    var depth: CGFloat = 5
    var radius: CGFloat = 999

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(Typo.headline)
            .foregroundStyle(foreground)
            .padding(.horizontal, 20)
            .frame(minHeight: 52)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(slab)
                        .offset(y: depth)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                        .offset(y: pressed ? depth * 0.7 : 0)
                }
            )
            .offset(y: pressed ? depth * 0.7 : 0)
            .animation(Motion.snappy, value: pressed)
    }
}

/// A soft rounded chip used for portions, meals and filters.
struct ChipStyle: ButtonStyle {
    var selected: Bool
    var tint: Color = Palette.butter
    var ink: Color = Palette.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.callout.weight(.semibold))
            .foregroundStyle(selected ? ink : Palette.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(
                Capsule().fill(selected ? tint : Palette.surface)
            )
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Palette.rim, lineWidth: 1.5))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

/// A rounded card surface.
struct Card<Content: View>: View {
    var padding: CGFloat = Spacing.m
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).fill(Palette.surface))
    }
}

/// The main logging button: "Add {meal}" plus a camera zone.
struct AddMealButton<More: View>: View {
    let meal: Meal
    var onAdd: () -> Void
    var onCamera: () -> Void
    /// The meal's extras (other meals, a recent meal, "didn't eat"), in a ⋯ menu at the end (#133).
    @ViewBuilder var more: () -> More
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onAdd) {
                HStack(spacing: 10) {
                    MealGlyph(meal: meal, size: 24)
                    // Wraps at accessibility sizes instead of cutting the meal's name off (#136).
                    Text("Add \(meal.name.lowercased())")
                        .font(Typo.headline)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 22)
                .padding(.vertical, typeSize.isAccessibilitySize ? 12 : 0)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Add \(meal.name)")

            divider

            Button(action: onCamera) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 60)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Add \(meal.name) with a photo")

            divider

            Menu {
                more()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 52)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More for \(meal.name)")
            .accessibilityHint("Pick another meal, log a recent meal, or mark it as not eaten")
            .padding(.trailing, 6)
        }
        .foregroundStyle(.white)
        .frame(minHeight: 64)
        .fixedSize(horizontal: false, vertical: true)
        .background(
            ZStack {
                Capsule().fill(Palette.slabBlack).offset(y: 5)
                Capsule().fill(Palette.softBlack)
            }
        )
        .buttonStyle(PressDownStyle())
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.18)).frame(width: 1, height: 30)
    }
}

/// Subtle press feedback for plain buttons.
struct PressDownStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(Motion.effect, value: configuration.isPressed)
    }
}

enum NouriTab: String, CaseIterable, Identifiable {
    case today, diary, insights, me
    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .diary: return "Diary"
        case .insights: return "Insights"
        case .me: return "Me"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sun.max"
        case .diary: return "calendar"
        case .insights: return "alternatingcurrent"
        case .me: return "person"
        }
    }

    /// Every tab sits on a whole, closed shape.
    var blob: (SoftShape.Kind, Color) {
        switch self {
        case .today: return (.sunny, Color(hex: 0xFFCB7C))
        case .diary: return (.puff, Color(hex: 0xD5C6E7))
        case .insights: return (.pebble, Color(hex: 0xA8BF8A))
        case .me: return (.blossom, Color(hex: 0xF296BD))
        }
    }
}

/// Floating capsule tab bar. The active tab sits on its own soft shape and shows its name.
struct NouriTabBar: View {
    @Binding var selection: NouriTab
    var tabs: [NouriTab] = NouriTab.allCases

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let active = tab == selection
                Button {
                    guard !active else { return }
                    Haptics.tick()
                    UsageLog.shared.screen(tab.title)
                    withAnimation(Motion.snappy) { selection = tab }
                } label: {
                    VStack(spacing: 1) {
                        ZStack {
                            if active {
                                SoftShape(kind: tab.blob.0, seed: 11, wobble: 0)
                                    .fill(tab.blob.1)
                                    .frame(width: 46, height: 46)
                                    .transition(.scale.combined(with: .opacity))
                            }
                            Image(systemName: tab.icon)
                                .font(.system(size: 19, weight: active ? .bold : .medium))
                                .foregroundStyle(active ? Palette.ink : Palette.ink2)
                        }
                        .frame(height: 44)
                        if active {
                            Text(tab.title)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(Palette.ink)
                                .transition(.opacity)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Palette.surface)
                .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
        )
        .padding(.horizontal, Spacing.screen)
    }
}

/// Small section header in the rounded type.
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Typo.caption)
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(Palette.ink2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}
