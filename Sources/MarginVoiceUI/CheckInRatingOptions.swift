import MarginVoiceCore
import SwiftUI

public struct CheckInRatingOptions: View {
    private let style: CheckInStyle
    private let select: (Int) -> Void

    public init(style: CheckInStyle, select: @escaping (Int) -> Void) {
        self.style = style
        self.select = select
    }

    public var body: some View {
        Section {
            ForEach(1...10, id: \.self) { rating in
                Button(style.ratingOptionLabel(rating)) { select(rating) }
            }
        } header: {
            Text(style.ratingQuestion)
        }
    }
}
