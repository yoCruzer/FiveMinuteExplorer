import SwiftUI

enum FieldStyle {
  static let blue = Color(red: 0.08, green: 0.26, blue: 0.56)
  static let deepBlue = Color(red: 0.04, green: 0.14, blue: 0.36)
  static let amber = Color(red: 1, green: 0.79, blue: 0.40)

  static func symbol(_ world: String) -> String {
    switch world {
    case "Hidden Design": "square.on.square.dashed"
    case "Human Traces": "shoeprints.fill"
    case "Patterns & Exceptions": "circle.grid.3x3"
    case "Space & Boundaries": "viewfinder"
    case "Nature Around You": "leaf"
    case "Listen & Sense": "waveform"
    case "Move a Little": "figure.walk"
    case "Imagine & Create": "pencil.and.scribble"
    case "Pause": "pause"
    default: "eye"
    }
  }
}

/// A flight path with the amber paper plane from the app icon. All strokes
/// are relative to the plane's position, so the graphic can crop at the edges.
struct FlightPathArt: View {
  var body: some View {
    GeometryReader { proxy in
      let x = proxy.size.width * 0.74
      let y = proxy.size.height * 0.41
      Canvas { context, size in
        let frost = Color.white
        for dx in stride(from: CGFloat(10), to: size.width, by: 19) {
          for dy in stride(from: CGFloat(9), to: size.height, by: 19) {
            context.fill(Path(ellipseIn: CGRect(x: dx, y: dy, width: 1.6, height: 1.6)),
                         with: .color(frost.opacity(0.19)))
          }
        }
        for radius: CGFloat in [44, 68, 94] {
          context.stroke(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)),
                         with: .color(frost.opacity(0.16)), lineWidth: 0.8)
        }
        var trail = Path()
        trail.move(to: CGPoint(x: -10, y: size.height + 12))
        trail.addQuadCurve(to: CGPoint(x: x - 30, y: y + 31),
                           control: CGPoint(x: x * 0.61, y: size.height + 5))
        context.stroke(trail, with: .color(FieldStyle.amber.opacity(0.86)),
                       style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [4, 6]))
        func point(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
        func triangle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ color: Color) {
          var path = Path()
          path.move(to: a)
          path.addLine(to: b)
          path.addLine(to: c)
          path.closeSubpath()
          context.fill(path, with: .color(color))
        }
        let nose = point(30, -29)
        triangle(nose, point(-32, -3), point(-10, 4), Color(red: 1, green: 0.92, blue: 0.67))
        triangle(nose, point(-10, 4), point(-11, 22), Color(red: 0.85, green: 0.50, blue: 0.13))
        triangle(nose, point(-6, 9), point(9, 21), FieldStyle.amber)
        triangle(nose, point(-11, 22), point(-6, 9), .white)
      }
    }
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }
}
