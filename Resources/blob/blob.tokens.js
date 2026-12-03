// Erzeugt aus blob.tokens.json mit utils/blob_tokens.py. Nicht von Hand ändern.
// Längen in px, Zeiten in ms, Federn als response (ms) + dampingFraction und umgerechnet in stiffness/damping/mass.
const BLOB_TOKENS = {
 "color": {
  "light": {
   "pill": "rgba(23, 23, 23, 1)",
   "onPill": "rgba(255, 255, 255, 1)",
   "onPillSecondary": "rgba(255, 255, 255, 0.8)",
   "onPillTertiary": "rgba(255, 255, 255, 0.6)",
   "hot": "rgba(255, 255, 255, 0.12)",
   "line": "rgba(255, 255, 255, 0.2)",
   "field": "rgba(255, 255, 255, 0.08)",
   "signal": "rgba(179, 65, 46, 1)",
   "focus": "rgba(107, 107, 107, 1)"
  },
  "dark": {
   "pill": "rgba(245, 245, 245, 1)",
   "onPill": "rgba(13, 13, 13, 1)",
   "onPillSecondary": "rgba(0, 0, 0, 0.72)",
   "onPillTertiary": "rgba(0, 0, 0, 0.55)",
   "hot": "rgba(0, 0, 0, 0.08)",
   "line": "rgba(0, 0, 0, 0.14)",
   "field": "rgba(0, 0, 0, 0.05)",
   "signal": "rgba(224, 138, 116, 1)",
   "focus": "rgba(163, 163, 163, 1)"
  },
  "orb": {
   "body": "rgba(13, 13, 13, 1)",
   "rim": "rgba(255, 255, 255, 0.12)",
   "gloss": "rgba(255, 255, 255, 0.28)",
   "eye": "rgba(250, 250, 250, 1)",
   "coral": "rgba(249, 92, 75, 1)",
   "apricot": "rgba(243, 159, 90, 1)",
   "rose": "rgba(232, 188, 185, 1)"
  },
  "iosFace": {
   "disc": "rgba(13, 13, 13, 1)"
  }
 },
 "shadow": {
  "light": "0px 0px 0px 1px rgba(0, 0, 0, 0.08), 0px 8px 24px 0px rgba(0, 0, 0, 0.1)",
  "dark": "0px 0px 0px 1px rgba(255, 255, 255, 0.1), 0px 8px 24px 0px rgba(0, 0, 0, 0.5)"
 },
 "size": {
  "height": 40,
  "restWidth": 56,
  "awakeWidth": 124,
  "panelWidth": 280,
  "dockDepth": 36,
  "dockHoverGrow": 4,
  "face": 28,
  "faceInset": 6,
  "ringStroke": 1,
  "eyeWidth": 4,
  "eyeHeight": 8,
  "eyeGap": 4,
  "eyeRadius": 2,
  "joyWidth": 6,
  "joyHeight": 3.5,
  "joyStroke": 1.6,
  "eyeTravelX": 2,
  "eyeTravelY": 1.6,
  "eyeSink": 2,
  "lidOffset": 1.4,
  "labelGap": 8,
  "labelPadding": 22,
  "labelMax": 200,
  "noticeDot": 4,
  "badgeInset": 8,
  "menuEdge": 8,
  "menuRow": 28,
  "menuRowPadding": 12,
  "separatorInset": 12,
  "separatorSpace": 4,
  "menuMinHeight": 160,
  "field": 40,
  "control": 28,
  "chip": 24,
  "stepDot": 7,
  "spinnerStroke": 1.5,
  "focusRing": 2,
  "focusOffset": 1,
  "hitMin": 44,
  "wordInBlur": 3,
  "wordInLift": 2,
  "levelHeight": 24,
  "levelDotGap": 4
 },
 "radius": {
  "pill": 20,
  "row": 14,
  "notice": 8
 },
 "distance": {
  "edge": 16,
  "wake": 212,
  "wakeHold": 40,
  "eyeFollow": 200,
  "eyeFollowRamp": 40,
  "flingMin": 48,
  "dragStart": 3,
  "home": 200,
  "magnet": 140,
  "magnetPull": 0.45,
  "iosHomeBand": 160,
  "iosHomeHalfWidth": 90,
  "iosHomeLift": 20
 },
 "duration": {
  "width": 240,
  "grow": 520,
  "flight": 416,
  "toggle": 200,
  "labelDelay": 80,
  "eyes": 320,
  "blink": 140,
  "blinkInterval": 3000,
  "wink": 1700,
  "hop": 420,
  "shake": 480,
  "pulse": 1800,
  "moodHold": 1400,
  "bloom": 300,
  "spinner": 800,
  "orbFrame": 50,
  "orbOrbit1": 7000,
  "orbOrbit2": 9000,
  "orbOrbit3": 11000,
  "sleepAfter": 60000,
  "menuReelDelay": 34,
  "reelStagger": 40,
  "reelTransform": 600,
  "rowSequence": 360,
  "menuHover": 160,
  "searchUnroll": 900,
  "releaseSpan": 16,
  "lift": 350,
  "doubleTap": 280,
  "wordIn": 320,
  "streamFrame": 33,
  "quiet": 420
 },
 "easing": {
  "standard": [
   0.2,
   0.8,
   0.2,
   1
  ],
  "flight": [
   0.2,
   1.15,
   0.3,
   1
  ],
  "grow": [
   0.22,
   1.08,
   0.36,
   1
  ],
  "bloom": [
   0.3,
   1.42,
   0.4,
   1
  ],
  "easeOut": [
   0,
   0,
   0.58,
   1
  ],
  "easeIn": [
   0.42,
   0,
   1,
   1
  ],
  "easeInOut": [
   0.42,
   0,
   0.58,
   1
  ],
  "linear": [
   0,
   0,
   1,
   1
  ]
 },
 "spring": {
  "follow": {
   "response": 60,
   "dampingFraction": 1,
   "stiffness": 10966.23,
   "damping": 209.44,
   "mass": 1
  },
  "lift": {
   "response": 260,
   "dampingFraction": 1,
   "stiffness": 584.0,
   "damping": 48.33,
   "mass": 1
  },
  "drop": {
   "response": 400,
   "dampingFraction": 1,
   "stiffness": 246.74,
   "damping": 31.42,
   "mass": 1
  },
  "settle": {
   "response": 500,
   "dampingFraction": 0.45,
   "stiffness": 157.91,
   "damping": 11.31,
   "mass": 1
  }
 },
 "transition": {
  "width": {
   "duration": "{blob.duration.width}",
   "easing": "{blob.easing.standard}",
   "delay": 0
  },
  "grow": {
   "duration": "{blob.duration.grow}",
   "easing": "{blob.easing.grow}",
   "delay": 0
  },
  "flight": {
   "duration": "{blob.duration.flight}",
   "easing": "{blob.easing.flight}",
   "delay": 0
  },
  "label": {
   "duration": "{blob.duration.toggle}",
   "easing": "{blob.easing.standard}",
   "delay": 80
  },
  "eyes": {
   "duration": "{blob.duration.eyes}",
   "easing": "{blob.easing.standard}",
   "delay": 0
  },
  "bloom": {
   "duration": "{blob.duration.bloom}",
   "easing": "{blob.easing.bloom}",
   "delay": 0
  },
  "reel": {
   "duration": "{blob.duration.reelTransform}",
   "easing": "{blob.easing.standard}",
   "delay": 0
  }
 },
 "scale": {
  "press": 0.96,
  "lift": 1.06,
  "eyeShut": 0.15,
  "eyeLow": 0.55,
  "eyeListen": 1.15,
  "blink": 0.1,
  "wink": 0.08,
  "pulse": 2,
  "bloomFrom": 0.72
 },
 "motion": {
  "hop": 3,
  "shake": 2,
  "shakes": 3,
  "flingSpeed": 900,
  "stretchPerSpeed": 0.00012,
  "stretchMax": 0.16,
  "deceleration": 0.998,
  "releaseSamples": 6,
  "reelTilt": 60,
  "reelPerspective": 600,
  "reelMax": 14,
  "lidBlinkTurn": 0.5,
  "lidWinkShut": 0.44,
  "lidWinkOpen": 0.68,
  "pulsePeakAt": 0.5
 },
 "orb": {
  "spotShare": 0.58,
  "orbitShare": 0.24,
  "glowBlur": 2.4,
  "glossX": 0.35,
  "glossY": 0.28,
  "glossStop": 0.45,
  "eyeBox": 28,
  "eyeGap": 8,
  "glow": {
   "open": 0.55,
   "curious": 0.75,
   "listen": 0.95,
   "joy": 0.72,
   "low": 0.12,
   "busy": 1.0,
   "sleep": 0.14
  },
  "pace": {
   "open": 1,
   "curious": 1.4,
   "listen": 2.3,
   "joy": 1.25,
   "low": 0.375,
   "busy": 3.3,
   "sleep": 0.25
  },
  "curve": {
   "open": [
    10,
    12,
    10,
    14,
    10,
    16,
    3.6
   ],
   "curious": [
    10,
    11.2,
    10,
    14,
    10,
    16.8,
    3.6
   ],
   "sleep": [
    8,
    16.2,
    10,
    16.2,
    12,
    16.2,
    1.5
   ],
   "closed": [
    8,
    14.5,
    10,
    14.5,
    12,
    14.5,
    1.5
   ],
   "listen": [
    8,
    12.8,
    10,
    16.6,
    12,
    12.8,
    1.5
   ],
   "joy": [
    8,
    15.6,
    10,
    11.6,
    12,
    15.6,
    1.5
   ],
   "low": [
    10,
    15,
    10,
    16.1,
    10,
    17.2,
    3.6
   ]
  },
  "look": {
   "file": [
    2,
    -1.2
   ],
   "typing": [
    0.6,
    0.2
   ],
   "work": [
    0.4,
    1.5
   ],
   "think": [
    -1.4,
    -1.5
   ],
   "notice": [
    1.6,
    -1.4
   ]
  }
 },
 "layer": {
  "toast": 4,
  "blob": 6,
  "drag": 8
 }
};
if (typeof module !== "undefined") module.exports = BLOB_TOKENS;
