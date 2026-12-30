import Foundation

// Keep this independent of SwiftUI so CI can test the actual sizing logic.
struct GridSizing {
    let columns: Int
    let rows: Int
    let tileWidth: CGFloat
    let tileHeight: CGFloat
    let gap: CGFloat

    init(count: Int, width: CGFloat, height: CGFloat, spacing: CGFloat = 6) {
        let safeCount = max(1, count)
        let landscape = width >= height
        let cols: Int
        switch safeCount {
        case 1: cols = 1
        case 2: cols = landscape ? 2 : 1
        case 4: cols = 2
        case 6: cols = landscape ? 3 : 2
        case 9: cols = 3
        case 12: cols = landscape ? 4 : 3
        default: cols = max(1, Int(ceil(sqrt(Double(safeCount)))))
        }
        columns = cols
        rows = (safeCount + cols - 1) / cols
        gap = max(0, min(spacing, min(width / CGFloat(cols), height / CGFloat(rows)) * 0.25))
        tileWidth = max(0, (width - CGFloat(cols - 1) * gap) / CGFloat(cols))
        tileHeight = max(0, (height - CGFloat(rows - 1) * gap) / CGFloat(rows))
    }

    func center(index: Int) -> CGPoint {
        CGPoint(x: CGFloat(index % columns) * (tileWidth + gap) + tileWidth / 2,
                y: CGFloat(index / columns) * (tileHeight + gap) + tileHeight / 2)
    }
}
