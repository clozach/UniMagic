import CoreGraphics

func moonPath(disc: CGRect, bite: CGRect) -> CGPath {
  CGPath(ellipseIn: disc, transform: nil).subtracting(CGPath(ellipseIn: bite, transform: nil))
}
