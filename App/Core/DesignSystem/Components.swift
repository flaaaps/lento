import LentoCore
import SwiftUI

/// The one main action of a screen.
struct PrimaryButtonStyle: ButtonStyle {
    enum Ground { case page, stage }
    var ground: Ground = .page
    var fillsWidth = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 54)
            .foregroundStyle(ground == .stage ? Brand.forest.color : .lentoOnAction)
            .background(ground == .stage ? Brand.lime.color : .lentoAction, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1) : 0.4)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    var ground: PrimaryButtonStyle.Ground = .page

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(ground == .stage ? .lentoOnStageSecondary : .lentoAccent)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A choice that can be on or off. Marked with a tick as well as with colour.
struct Choice: View {
    enum Look { case page, stage }
    var title: String
    var isOn: Bool
    var look: Look = .page
    var action: () -> Void
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isOn, differentiate { Image(systemName: "checkmark").font(.footnote.weight(.semibold)) }
                Text(title)
            }
            .font(.callout.weight(isOn ? .medium : .regular))
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: 22, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(border, lineWidth: 1) }
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }

    private var foreground: Color {
        switch look {
        case .page: isOn ? .lentoOnAction : .lentoText
        case .stage: isOn ? Brand.forest.color : .lentoOnStage
        }
    }

    private var background: Color {
        switch look {
        case .page: isOn ? .lentoAction : .clear
        case .stage: isOn ? Brand.lime.color : .clear
        }
    }

    private var border: Color {
        if isOn { return .clear }
        return look == .page ? .lentoSecondary.opacity(0.45) : Brand.sage.color.opacity(0.45)
    }
}

/// Lays out choices in lines, as many as fit.
nonisolated struct Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var items: [(Int, CGSize)] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > width { size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            let needed = rows[rows.count - 1].items.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].items.isEmpty { rows.append(Row()) }
            let isFirst = rows[rows.count - 1].items.isEmpty
            rows[rows.count - 1].items.append((index, size))
            rows[rows.count - 1].width += size.width + (isFirst ? 0 : spacing)
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

/// Five steps, drawn as one to five rings. More rings, more of it.
struct LevelPicker: View {
    var title: LocalizedStringKey
    var value: Int?
    var label: (Int) -> String
    var low: LocalizedStringKey
    var high: LocalizedStringKey
    var select: (Int) -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(1...5, id: \.self) { level in
                    Button { select(level) } label: {
                        RingLevel(level: level, isOn: value == level)
                            .frame(width: 40, height: 40)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label(level))
                    .accessibilityValue(Text("\(level) of 5"))
                    .accessibilityAddTraits(value == level ? .isSelected : [])
                    .accessibilityIdentifier("level-\(level)")
                }
            }
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.footnote)
            .foregroundStyle(.lentoSecondary)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .sensoryFeedback(.selection, trigger: value)
    }
}

private struct RingLevel: View {
    var level: Int
    var isOn: Bool

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let full = size.width / 2 - 1
            func circle(_ radius: Double) -> Path { Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)) }
            if isOn { context.fill(circle(full), with: .color(.lentoAction)) }
            let ink: Color = isOn ? .lentoOnAction : .lentoAccent
            for ring in 1...level { context.stroke(circle(full * (0.12 + 0.155 * Double(ring))), with: .color(ink), lineWidth: 1.6) }
            context.fill(circle(1.8), with: .color(ink))
        }
    }
}

/// How well something is studied, as text with a small picture. Never as a colour alone.
struct EvidenceLabel: View {
    var level: EvidenceLevel

    private var filled: Int {
        switch level {
        case .wellStudied: 3
        case .promising: 2
        case .limited: 1
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { index in
                    Circle().strokeBorder(.lentoAccent, lineWidth: 1.4)
                        .background(Circle().fill(index < filled ? Color.lentoAccent : .clear))
                        .frame(width: 9, height: 9)
                }
            }
            .accessibilityHidden(true)
            Text(Copy.evidence(level)).font(.subheadline.weight(.medium))
        }
        .accessibilityElement(children: .combine)
    }
}

struct SectionTitle: View {
    var title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.lentoTitle)
            .foregroundStyle(.lentoText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A system form on the brand's surfaces instead of the system greys.
struct LentoForm<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { Form { Group { content }.listRowBackground(Color.lentoSurface) }.scrollContentBackground(.hidden) }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(.lentoBorder).frame(height: 1).accessibilityHidden(true) }
}

/// A picker for lengths, as used in the library, the routine and the check-in.
struct MinutesPicker: View {
    var options: [Int]
    var selection: Int?
    var select: (Int) -> Void

    var body: some View {
        Flow {
            ForEach(options, id: \.self) { minutes in
                Choice(title: Copy.minutes(minutes), isOn: selection == minutes) { select(minutes) }
                    .accessibilityIdentifier("minutes-\(minutes)")
            }
        }
    }
}

extension View {
    /// The main action, fixed to the bottom. Text fades out before it reaches the button.
    func bottomAction(ground: Color = .lentoBackground, @ViewBuilder content: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            content()
                .padding(.horizontal, Spacing.gutter)
                .padding(.top, 28)
                .padding(.bottom, 10)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .background {
                    LinearGradient(stops: [.init(color: ground.opacity(0), location: 0), .init(color: ground, location: 0.3)], startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }
        }
    }

    /// Page background and readable width, also on iPad.
    func lentoPage() -> some View {
        frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

/// A time of day bound to the system picker.
extension Binding where Value == TimeOfDay {
    var date: Binding<Date> {
        Binding<Date>(get: { wrappedValue.date(on: Date(timeIntervalSinceReferenceDate: 0), calendar: .current) }, set: { wrappedValue = TimeOfDay(date: $0, calendar: .current) })
    }
}
