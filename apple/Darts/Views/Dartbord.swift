import SwiftUI

/// Hetzelfde bordje in het kopje en op een leeg beginscherm.
struct Dartbord: View {
    var body: some View {
        Canvas { context, size in
            let straal = min(size.width, size.height) / 2
            let midden = CGPoint(x: size.width / 2, y: size.height / 2)
            let zwart = Color(red: 0.08, green: 0.12, blue: 0.11)
            let ivoor = Color(red: 0.98, green: 0.94, blue: 0.83)
            let groen = Color(red: 0.04, green: 0.54, blue: 0.32)
            let rood = Color(red: 0.82, green: 0.18, blue: 0.20)

            func cirkel(_ deel: CGFloat) -> Path {
                let r = straal * deel
                return Path(ellipseIn: CGRect(x: midden.x - r, y: midden.y - r, width: 2 * r, height: 2 * r))
            }
            context.fill(cirkel(1), with: .color(zwart))
            for i in 0..<20 {
                let hoek = Double(i * 18 - 90)
                let even = i.isMultiple(of: 2)
                for (r, kleur) in [(0.88, even ? rood : groen), (0.79, even ? zwart : ivoor),
                                    (0.55, even ? rood : groen), (0.46, even ? zwart : ivoor)] {
                    var vak = Path()
                    vak.move(to: midden)
                    vak.addArc(center: midden, radius: straal * CGFloat(r),
                               startAngle: .degrees(hoek - 9), endAngle: .degrees(hoek + 9), clockwise: false)
                    vak.closeSubpath()
                    context.fill(vak, with: .color(kleur))
                }
            }
            context.fill(cirkel(0.13), with: .color(groen))
            context.fill(cirkel(0.065), with: .color(rood))
        }
        .accessibilityHidden(true)
    }
}
