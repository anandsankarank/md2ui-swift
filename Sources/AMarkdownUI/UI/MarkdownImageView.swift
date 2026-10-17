//
//  MarkdownImageView.swift
//  MarkdownUI
//
import SwiftUI

struct MarkdownImageView: View {
    let alt: String
    let url: String

    var body: some View {
        if let imageURL = URL(string: url) {
            AsyncImage(url: imageURL) { phase in
                switch phase {
                case .success(let image):
                    image.resizable()
                case .failure:
                    placeholder
                case .empty:
                    placeholder
                @unknown default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Label(alt.isEmpty ? "Image" : alt, systemImage: "photo")
            .foregroundStyle(.secondary)
            .font(.caption)
            .frame(maxWidth: .infinity, minHeight: 44)
    }
}
