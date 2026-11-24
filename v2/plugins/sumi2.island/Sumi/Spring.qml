import QtQuick

// A spring in Apple's terms, because that is what makes an island feel alive
// rather than animated:
// - `response`: how quickly it arrives, in milliseconds. Not a duration — a
//   spring has none; it settles when it settles.
// - `bounce`: how far past the target it goes, 0 to 1. 0 arrives dead flat,
//   0.15 reads as a soft physical arrival, 0.4 is a pop.
//
// It always moves on from wherever it is and however fast it is going, so
// reversing mid-flight (closing while it opens) turns around smoothly instead
// of jumping back. It draws frames only while moving, and starts at its first
// target instead of springing in from zero.
Item {
  id: spring
  visible: false

  property real target: 0
  property real value: 0
  property real velocity: 0
  property real response: 240
  property real bounce: 0.15
  property bool animated: true
  readonly property bool moving: frames.running

  // Jump to `to` and rest there. Only for springs driven from code: on one
  // whose `target` is bound, assigning it would break the binding.
  function snap(to) {
    frames.stop()
    velocity = 0
    value = to
    if (target !== to) target = to
  }

  // The damping ratio behind `bounce`: 1 is critical, below 1 overshoots.
  readonly property real dampingRatio: bounce >= 0 ? 1 - bounce : 1 / (1 + bounce)

  onTargetChanged: {
    if (!animated) {
      frames.stop()
      velocity = 0
      value = target
      return
    }
    if (value !== target || velocity !== 0) frames.running = true
  }

  onAnimatedChanged: if (!animated) snap(target)

  Component.onCompleted: {
    value = target
    velocity = 0
  }

  FrameAnimation {
    id: frames
    onTriggered: {
      // A long frame (the shell busy, a surface just mapped) shouldn't throw
      // the spring off; integrate in small fixed steps either way.
      var dt = Math.min(Math.max(frameTime, 0), 1 / 30)
      var omega = 2 * Math.PI / Math.max(spring.response, 1) * 1000
      var stiffness = omega * omega
      var damping = 2 * Math.max(spring.dampingRatio, 0.05) * omega
      var steps = Math.max(1, Math.ceil(dt * 240))
      var h = dt / steps
      var x = spring.value - spring.target
      var v = spring.velocity
      for (var i = 0; i < steps; i++) {
        v += (-stiffness * x - damping * v) * h
        x += v * h
      }
      // At rest once what is left is under a fraction of a pixel (or of an
      // opacity step) at this scale.
      var scale = Math.max(1, Math.abs(spring.target))
      if (Math.abs(x) < 0.0005 * scale && Math.abs(v) < 0.01 * scale) {
        stop()
        spring.velocity = 0
        spring.value = spring.target
        return
      }
      spring.velocity = v
      spring.value = spring.target + x
    }
  }
}
