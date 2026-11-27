import QtQuick
import QtQuick.Shapes

// an arc around the center of its parent
Shape {
    id: ridge

    property real radius
    property real startAngle
    property real sweepAngle

    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: ridge.palette.highlight
        strokeWidth: 2.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: ridge.width / 2
            centerY: ridge.height / 2
            radiusX: ridge.radius
            radiusY: ridge.radius
            startAngle: ridge.startAngle
            sweepAngle: ridge.sweepAngle
        }
    }
}
