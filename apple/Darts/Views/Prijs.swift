import SwiftUI

/// Eén korte viering rond de beker, buiten de bediening.
struct Prijs: View {
    @Environment(\.accessibilityReduceMotion) private var minderBeweging
    @State private var gestart = false
    var grootte: CGFloat = 56

    var body: some View {
        Image(systemName: "trophy.fill")
            .font(.system(size: grootte))
            .foregroundStyle(Color.goud)
            .symbolEffect(.bounce, options: .nonRepeating, value: gestart)
            .background {
                if !minderBeweging {
                    ForEach(0..<14, id: \.self) { i in
                        snipper(i)
                    }
                }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .onAppear { gestart = !minderBeweging }
    }

    private func snipper(_ i: Int) -> some View {
        let richting: CGFloat = i.isMultiple(of: 2) ? 1 : -1
        let x = richting * CGFloat(50 + (i * 13) % 80)
        let y = CGFloat((i * 29) % 62) - 30
        return Capsule()
            .fill(i.isMultiple(of: 3) ? Color.goud : Color.accentColor)
            .frame(width: 4, height: 9)
            .rotationEffect(.degrees(gestart ? Double(i * 43) : 0))
            .offset(x: gestart ? x : 0, y: gestart ? y : 10)
            .animation(.easeOut(duration: 0.6), value: gestart)
            .opacity(gestart ? 0 : 1)
            .animation(.easeIn(duration: 0.4).delay(0.35), value: gestart)
    }
}
