//
//  FavoritesBackgroundView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//

import AppKit

final class FavoritesBackgroundView: NSView {

    init() {
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        layer?.backgroundColor = NSColor.gray.withAlphaComponent(0.2).cgColor
        layer?.borderColor = NSColor.gray.withAlphaComponent(0.4).cgColor
        layer?.borderWidth = 1
        layer?.cornerRadius = 12
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        guard let superview else { return }

        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: superview.topAnchor),
            bottomAnchor.constraint(equalTo: superview.bottomAnchor),
            leadingAnchor.constraint(equalTo: superview.leadingAnchor),
            trailingAnchor.constraint(equalTo: superview.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}
