import SwiftUI

/// The only place colours and sizes are defined. The values are those of the mockups' `tokens.css`.
public enum Theme {
    /// The window's size.
    public static let windowSize = CGSize(width: 1180, height: 740)

    /// The app's colours.
    public enum Palette {
        /// The darkest background.
        public static let bgDeep = Color(hex: 0x06111B)
        /// The lit part of the background.
        public static let bgLit = Color(hex: 0x12344D)
        /// The wash of a card.
        public static let surface = Color(hex: 0xA0D7FF, opacity: 0.06)
        /// The background of a dialog.
        public static let surfaceRaised = Color(hex: 0x12344D)
        /// Card borders.
        public static let line = Color(hex: 0x2B5878)
        /// Faint dividers.
        public static let lineSoft = Color(hex: 0x1D4260)
        /// Button and notice borders.
        public static let lineStrong = Color(hex: 0x3D7299)
        /// The track of a switch that is off.
        public static let switchOff = Color(hex: 0x35556F)
        /// Ordinary text.
        public static let text = Color(hex: 0xD8EFFF)
        /// Headings.
        public static let textBright = Color(hex: 0xEAF7FF)
        /// Quiet text.
        public static let textMute = Color(hex: 0x8FB6D2)
        /// Text on a light background.
        public static let textOnLight = Color(hex: 0x072033)
        /// Healthy.
        public static let healthy = Color(hex: 0x7DF0C4)
        /// Needs attention.
        public static let warn = Color(hex: 0xFFC861)
        /// Serious.
        public static let bad = Color(hex: 0xFF7D6E)
        /// Not checked.
        public static let unknown = Color(hex: 0x9AA9B8)
        /// The lines of the picture of the Mac.
        public static let scan = Color(hex: 0x9FD6FF)
        /// Behind a dialog.
        public static let scrim = Color(hex: 0x030A11, opacity: 0.72)
    }

    /// The doctor's colours.
    public enum Dog {
        /// Outlines and eyes.
        public static let ink = Color(hex: 0x0B1D2E)
        /// Coat and white fur.
        public static let coat = Color(hex: 0xFBFDFF)
        /// Brown fur.
        public static let fur = Color(hex: 0xC98A4B)
        /// Shading of the fur.
        public static let furShade = Color(hex: 0xA96E36)
        /// Bow, stethoscope and glasses.
        public static let mint = Color(hex: 0x4FD9AB)
        /// Shirt.
        public static let shirt = Color(hex: 0xBFE0F5)
        /// Chest piece.
        public static let metal = Color(hex: 0xDFE9F2)
        /// Tongue.
        public static let tongue = Color(hex: 0xFF8FA3)
        /// Wet eyes.
        public static let water = Color(hex: 0x8FD8FF)
        /// The light in the eyes.
        public static let glint = Color(hex: 0xFFFFFF)
        /// The fur of the grey menu bar icon.
        public static let greyFur = Color(hex: 0x8B9097)
        /// The bow, stethoscope and disc of the grey menu bar icon.
        public static let greyMint = Color(hex: 0xC3C8CF)
    }

    /// Gaps between things.
    public enum Space {
        /// 4 points.
        public static let xsmall: CGFloat = 4
        /// 8 points.
        public static let small: CGFloat = 8
        /// 12 points.
        public static let medium: CGFloat = 12
        /// 16 points.
        public static let large: CGFloat = 16
        /// 24 points.
        public static let xlarge: CGFloat = 24
        /// 32 points.
        public static let xxlarge: CGFloat = 32
    }

    /// Corner roundness.
    public enum Radius {
        /// 6 points.
        public static let small: CGFloat = 6
        /// 10 points.
        public static let medium: CGFloat = 10
        /// 14 points.
        public static let large: CGFloat = 14
        /// 18 points.
        public static let xlarge: CGFloat = 18
    }
}

extension Color {
    /// A colour written as in a style sheet.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}
