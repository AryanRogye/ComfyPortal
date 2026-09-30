import SwiftUI

/// Measures the preview and full text at the same width, then reveals the
/// already-laid-out body. Changing a Text's lineLimit cannot interpolate.
@Animatable
struct EmailRevealLayout: Layout {
    var progress: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let textProposal = ProposedViewSize(width: proposal.width, height: nil)
        let preview = subviews[0].sizeThatFits(textProposal)
        let full = subviews[1].sizeThatFits(textProposal)
        return CGSize(
            width: proposal.width ?? max(preview.width, full.width),
            height: preview.height + (full.height - preview.height) * progress
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let textProposal = ProposedViewSize(width: bounds.width, height: nil)
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: textProposal)
        }
    }
}
