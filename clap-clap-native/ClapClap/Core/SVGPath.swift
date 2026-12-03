import Foundation

/// One drawing instruction, in absolute coordinates.
public enum PathCommand: Equatable {
    case move(Double, Double)
    case line(Double, Double)
    case quad(cx: Double, cy: Double, x: Double, y: Double)
    case cubic(c1x: Double, c1y: Double, c2x: Double, c2y: Double, x: Double, y: Double)
    case close
}

/// Reads the subset of SVG path text the artwork uses: M L H V C Q Z, upper and lower case.
public func parseSVGPath(_ text: String) -> [PathCommand] {
    var tokens: [String] = []
    var number = ""
    func flush() { if !number.isEmpty { tokens.append(number); number = "" } }
    for ch in text {
        if ch.isLetter && ch != "e" && ch != "E" {
            flush(); tokens.append(String(ch))
        } else if ch == "-" {
            // A minus starts a new number unless it follows an exponent.
            if let last = number.last, last != "e", last != "E" { flush() }
            number.append(ch)
        } else if ch == "," || ch == " " || ch == "\n" || ch == "\t" {
            flush()
        } else {
            number.append(ch)
        }
    }
    flush()

    var out: [PathCommand] = []
    var i = 0
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0
    var command: Character = "M"
    func isCommand(_ t: String) -> Bool { t.count == 1 && t.first!.isLetter }
    func take() -> Double? {
        guard i < tokens.count, !isCommand(tokens[i]), let v = Double(tokens[i]) else { return nil }
        i += 1
        return v
    }
    while i < tokens.count {
        if isCommand(tokens[i]) { command = tokens[i].first!; i += 1 }
        let relative = command.isLowercase
        let bx = relative ? x : 0, by = relative ? y : 0
        switch command {
        case "M", "m":
            guard let px = take(), let py = take() else { return out }
            x = bx + px; y = by + py; startX = x; startY = y
            out.append(.move(x, y))
            command = relative ? "l" : "L"   // further pairs are lines
        case "L", "l":
            guard let px = take(), let py = take() else { return out }
            x = bx + px; y = by + py
            out.append(.line(x, y))
        case "H", "h":
            guard let px = take() else { return out }
            x = bx + px
            out.append(.line(x, y))
        case "V", "v":
            guard let py = take() else { return out }
            y = by + py
            out.append(.line(x, y))
        case "Q", "q":
            guard let cx = take(), let cy = take(), let px = take(), let py = take() else { return out }
            out.append(.quad(cx: bx + cx, cy: by + cy, x: bx + px, y: by + py))
            x = bx + px; y = by + py
        case "C", "c":
            guard let a = take(), let b = take(), let c = take(), let d = take(),
                  let px = take(), let py = take() else { return out }
            out.append(.cubic(c1x: bx + a, c1y: by + b, c2x: bx + c, c2y: by + d, x: bx + px, y: by + py))
            x = bx + px; y = by + py
        case "Z", "z":
            out.append(.close)
            x = startX; y = startY
        default:
            return out   // unsupported command: stop rather than draw garbage
        }
    }
    return out
}
