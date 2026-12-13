import QtQuick
import "ParticleField.js" as Particles

Item {
    id: sculpture

    required property real diameter
    property bool reducedMotion: false
    property real intensity: 0.85
    property real touchX: 0
    property real touchY: 0
    property real response: 0
    property real playbackPulse: 0
    property bool held: false

    function react(scenePosition, pressed) {
        const local = mapFromItem(parent, scenePosition.x, scenePosition.y);
        held = pressed && Math.hypot(local.x - field.centerX, local.y - height / 2) < diameter * 0.78;
        if (held) {
            touchX = local.x;
            touchY = local.y;
            response = 1;
        }
    }

    Canvas {
        id: field
        objectName: "jivaParticleCanvas"
        anchors.fill: parent
        renderStrategy: Canvas.Immediate
        readonly property real centerX: width / 2
        property real phase: 0
        property real pulse: 0
        property var points: Particles.create(5900)
        property var buckets: Array.from({ length: Particles.opacitySteps * 2 }, () => [])
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const context = getContext("2d");
            context.clearRect(0, 0, width, height);
            Particles.paint(context, points, buckets,
                { centerX: centerX, centerY: height / 2, diameter: sculpture.diameter },
                phase, { x: sculpture.touchX, y: sculpture.touchY, strength: sculpture.response },
                !sculpture.reducedMotion, sculpture.intensity, pulse);
        }
    }

    onReducedMotionChanged: {
        response = 0;
        field.pulse = 0;
        field.requestPaint();
    }
    onIntensityChanged: field.requestPaint()
    onDiameterChanged: field.requestPaint()

    // A bounded canvas avoids uploading a full-desktop texture every frame.
    FrameAnimation {
        id: motion
        running: sculpture.visible && !sculpture.reducedMotion
        property real pendingTime: 0
        onTriggered: {
            pendingTime += Math.min(frameTime, 0.05);
            if (pendingTime < 0.027)
                return;
            field.phase += pendingTime;
            const rate = sculpture.playbackPulse > field.pulse ? 14 : 6;
            field.pulse += (sculpture.playbackPulse - field.pulse) * (1 - Math.exp(-pendingTime * rate));
            if (!sculpture.held)
                sculpture.response *= Math.exp(-pendingTime * 5.2);
            pendingTime = 0;
            field.requestPaint();
        }
    }
}
