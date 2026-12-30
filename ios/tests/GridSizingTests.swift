import Foundation

@main struct GridSizingTests {
    static func main() {
        // Small phone, landscape phone, tablet and wide/resizable windows.
        let sizes: [(CGFloat, CGFloat)] = [(320, 560), (390, 680), (760, 280),
          (880, 510), (700, 900), (1260, 740), (300, 200),
          // Compact outer display and wider inner display, including toolbar space.
          (450, 530), (935, 562), (653, 830), (650, 580), (850, 650)]
        var tested = 0
        for (width, height) in sizes {
            for count in [1, 2, 4, 6, 9, 12] {
                let g = GridSizing(count: count, width: width, height: height)
                precondition(g.columns * g.rows == count)
                precondition(g.tileWidth > 0 && g.tileHeight > 0)
                let actualWidth = CGFloat(g.columns) * g.tileWidth + CGFloat(g.columns - 1) * g.gap
                let actualHeight = CGFloat(g.rows) * g.tileHeight + CGFloat(g.rows - 1) * g.gap
                precondition(abs(actualWidth - width) < 0.01)
                precondition(abs(actualHeight - height) < 0.01)
                for i in 0..<count {
                    let c = g.center(index: i)
                    precondition(c.x - g.tileWidth / 2 >= -0.01)
                    precondition(c.y - g.tileHeight / 2 >= -0.01)
                    precondition(c.x + g.tileWidth / 2 <= width + 0.01)
                    precondition(c.y + g.tileHeight / 2 <= height + 0.01)
                }
                tested += 1
            }
        }
        print("PASS: \(tested) grid layouts fill the available width and height without overflow")
    }
}
