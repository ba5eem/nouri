import SwiftUI

/// Choose Pip's shape and color. Collapsed to one row until opened (issue #53).
struct PipLookPicker: View {
    @Binding var character: PipCharacter
    @Binding var color: PipColor
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            choices
        } label: {
            HStack(spacing: Spacing.m) {
                PipView(mood: .content, size: 30, daydreams: false)
                    .environment(\.pipLook, PipLook(character: character, color: color))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                Text("Pip’s look")
                Spacer()
                Text("\(color.label) \(character.label)").foregroundStyle(Palette.ink2)
            }
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                Spacer()
                PipView(mood: .content, size: 64, daydreams: false)
                    .environment(\.pipLook, PipLook(character: character, color: color))
                    .padding(.top, 36)
                Spacer()
            }
            Text("Character").font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink2)
            HStack(spacing: Spacing.s) {
                ForEach(PipCharacter.allCases) { option in
                    characterButton(option)
                }
            }
            Text("Color").font(Typo.callout.weight(.semibold)).foregroundStyle(Palette.ink2)
            HStack(spacing: Spacing.s) {
                ForEach(PipColor.allCases) { option in
                    colorButton(option)
                }
            }
        }
        .padding(.vertical, Spacing.s)
    }

    private func characterButton(_ option: PipCharacter) -> some View {
        let selected = option == character
        return Button {
            Haptics.tick()
            withAnimation(Motion.snappy) { character = option }
        } label: {
            VStack(spacing: 4) {
                SoftShape(kind: PipLook(character: option, color: color).shape, seed: 7, wobble: 0.03, phase: 0)
                    .fill(Color(hex: color.hex.body))
                    .frame(width: 34, height: 34)
                Text(option.label).font(Typo.caption).foregroundStyle(Palette.ink)
                Text(option.personality).font(.caption2).foregroundStyle(Palette.ink2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? Palette.ink : Palette.rim, lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.label), \(option.personality.lowercased())")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func colorButton(_ option: PipColor) -> some View {
        let selected = option == color
        return Button {
            Haptics.tick()
            withAnimation(Motion.snappy) { color = option }
        } label: {
            Circle()
                .fill(Color(hex: option.hex.body))
                .frame(width: 34, height: 34)
                .overlay(Circle().strokeBorder(selected ? Palette.ink : Color.clear, lineWidth: 2).padding(-4))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
