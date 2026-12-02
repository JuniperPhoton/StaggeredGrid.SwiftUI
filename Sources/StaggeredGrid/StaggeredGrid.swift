import Foundation
import SwiftUI

/// A view to layout children in a staggered way.
///
/// With enough space:
///
///  [View1] [View2] [View3]
///
///  [View4]
///
/// With not enough space:
///
///  [View1] [View2]
///
///  [View3] [View4]
///
/// When the width changes, it would invalidate the layout automatically.
///
/// Use `horizontalSpacing` and `verticalSpacing` to add spacing between items and between rows.
/// Spacing is only applied between items, never around the outer edges, so the grid's size
/// matches its content exactly.
///
/// Items in the same row are vertically centered within that row.
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
public struct StaggeredGrid<Content: View>: View {
    private var animated: Bool
    private var horizontalSpacing: CGFloat
    private var verticalSpacing: CGFloat
    @State private var width: CGFloat? = nil
    
    private var content: () -> Content
    
    /// Creates a new StaggeredGrid with its content.
    ///
    /// - parameter animated: Whether the width change should be animated.
    /// - parameter horizontalSpacing: The spacing between items in the same row.
    /// - parameter verticalSpacing: The spacing between rows.
    /// - parameter content: The content of the StaggeredGrid.
    public init(
        animated: Bool = true,
        horizontalSpacing: CGFloat = 0,
        verticalSpacing: CGFloat = 0,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.animated = animated
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.content = content
    }
    
    public var body: some View {
        ZStack(alignment: .leading) {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size.width) { newValue in
                    if animated {
                        withAnimation {
                            self.width = newValue
                        }
                    } else {
                        self.width = newValue
                    }
                }
            }.frame(maxHeight: 0)
            
            StaggeredGridLayout(
                horizontalSpacing: horizontalSpacing,
                verticalSpacing: verticalSpacing
            ) {
                content()
            }.frame(maxWidth: width == nil ? nil: width! - 5, maxHeight: nil, alignment: .leading)
        }
    }
}

@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
fileprivate struct StaggeredGridLayout: Layout {
    static var layoutProperties: LayoutProperties {
        var properties = LayoutProperties()
        properties.stackOrientation = .horizontal
        return properties
    }
    
    var horizontalSpacing: CGFloat
    var verticalSpacing: CGFloat
    
    /// Splits the item sizes into rows that fit in `maxWidth`.
    /// Each row is a list of subview indices. An item wider than `maxWidth` gets its own row.
    private func rows(for sizes: [CGSize], maxWidth: CGFloat) -> [[Int]] {
        var rows: [[Int]] = []
        var current: [Int] = []
        var currentWidth: CGFloat = 0
        
        for (index, size) in sizes.enumerated() {
            let neededWidth = current.isEmpty ? size.width : currentWidth + horizontalSpacing + size.width
            if current.isEmpty || neededWidth <= maxWidth {
                current.append(index)
                currentWidth = neededWidth
            } else {
                rows.append(current)
                current = [index]
                currentWidth = size.width
            }
        }
        
        if !current.isEmpty {
            rows.append(current)
        }
        
        return rows
    }
    
    private func rowWidth(_ row: [Int], sizes: [CGSize]) -> CGFloat {
        row.reduce(0) { $0 + sizes[$1].width } + horizontalSpacing * CGFloat(max(row.count - 1, 0))
    }
    
    private func rowHeight(_ row: [Int], sizes: [CGSize]) -> CGFloat {
        row.map { sizes[$0].height }.max() ?? 0
    }
    
    private func size(of rows: [[Int]], sizes: [CGSize]) -> CGSize {
        let width = rows.map { rowWidth($0, sizes: sizes) }.max() ?? 0
        let height = rows.reduce(0) { $0 + rowHeight($1, sizes: sizes) }
            + verticalSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        
        let maxWidth: CGFloat
        if proposal.width == nil || proposal.width == .infinity {
            // For ideal width, all items are laid out in one line
            maxWidth = .infinity
        } else if proposal.width == 0 {
            // For min size, the layout behaves like VStack
            maxWidth = 0
        } else {
            maxWidth = proposal.width!
        }
        
        let result = size(of: rows(for: sizes, maxWidth: maxWidth), sizes: sizes)
        return CGSize(width: ceil(result.width), height: ceil(result.height))
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        
        // Start positioning by the origin point, which should not be assumed to (0,0)
        var y = bounds.minY
        
        for row in rows(for: sizes, maxWidth: bounds.width) {
            let height = rowHeight(row, sizes: sizes)
            var x = bounds.minX
            
            for index in row {
                // Vertically center each item within its row
                subviews[index].place(
                    at: CGPoint(x: x, y: y + height / 2),
                    anchor: .leading,
                    proposal: .unspecified
                )
                x += sizes[index].width + horizontalSpacing
            }
            
            y += height + verticalSpacing
        }
    }
}
