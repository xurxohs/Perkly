// Горизонтальный ряд чипсов-фильтров (окна времени, тип момента). Высота не меньше 44 pt.
import SwiftUI

struct NowChipBar<Value: Hashable & Identifiable>: View {
    let values: [Value]
    @Binding var selection: Value
    let title: (Value) -> String
    let icon: (Value) -> String?

    @Namespace private var namespace

    init(
        values: [Value],
        selection: Binding<Value>,
        title: @escaping (Value) -> String,
        icon: @escaping (Value) -> String? = { _ in nil }
    ) {
        self.values = values
        self._selection = selection
        self.title = title
        self.icon = icon
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(values) { value in
                    let selected = value == selection
                    Button {
                        withAnimation(.snappy(duration: 0.25)) { selection = value }
                        HapticManager.shared.playSelection()
                    } label: {
                        HStack(spacing: 6) {
                            if let icon = icon(value) {
                                Image(systemName: icon).imageScale(.small)
                            }
                            Text(title(value))
                        }
                        .font(NowFont.chip)
                        .foregroundStyle(selected ? NowColor.onAccent : NowColor.textPrimary)
                        .padding(.horizontal, NowComponent.Chip.horizontalPadding)
                        .frame(minHeight: NowComponent.Chip.height)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(NowColor.accentGradient)
                                    .matchedGeometryEffect(id: "chip", in: namespace)
                            } else {
                                Capsule().fill(NowColor.surface)
                                    .overlay(Capsule().stroke(NowColor.border, lineWidth: 1))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }
}
