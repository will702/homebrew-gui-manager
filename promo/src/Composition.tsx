import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { TransitionSeries, linearTiming } from "@remotion/transitions";
import { fade } from "@remotion/transitions/fade";
import { CalculateMetadataFunction, Composition } from "remotion";

const AMBER = "#C47A3A";
const TEAL = "#2DD4BF";
const BG = "#12141A";
const CARD = "#1C1F28";
const TEXT = "#F4F1EC";
const MUTED = "#9AA0AD";

const ease = Easing.bezier(0.16, 1, 0.3, 1);

const fontFamily =
  'ui-sans-serif, system-ui, -apple-system, "Segoe UI", Helvetica, Arial, sans-serif';

type Props = Record<string, never>;

const Background: React.FC = () => {
  return (
    <AbsoluteFill
      style={{
        backgroundColor: BG,
        backgroundImage:
          "radial-gradient(ellipse 80% 60% at 50% 0%, rgba(196,122,58,0.22), transparent 60%), radial-gradient(ellipse 50% 40% at 85% 80%, rgba(45,212,191,0.12), transparent 55%)",
      }}
    />
  );
};

const SceneHero: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const logoOpacity = interpolate(frame, [0, 0.5 * fps], [0, 1], {
    extrapolateRight: "clamp",
    easing: ease,
  });
  const logoScale = interpolate(frame, [0, 0.7 * fps], [0.86, 1], {
    extrapolateRight: "clamp",
    easing: ease,
  });
  const titleOpacity = interpolate(frame, [0.35 * fps, 0.9 * fps], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: ease,
  });
  const titleY = interpolate(frame, [0.35 * fps, 0.9 * fps], [28, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: ease,
  });
  const subOpacity = interpolate(frame, [0.7 * fps, 1.2 * fps], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: ease,
  });

  return (
    <AbsoluteFill>
      <Background />
      <AbsoluteFill
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          gap: 28,
          padding: "0 120px",
        }}
      >
        <Img
          src={staticFile("logo.png")}
          style={{
            width: 220,
            height: 220,
            borderRadius: 48,
            opacity: logoOpacity,
            scale: logoScale,
            boxShadow: "0 30px 80px rgba(0,0,0,0.45)",
          }}
        />
        <div
          style={{
            opacity: titleOpacity,
            translate: `0px ${titleY}px`,
            color: TEXT,
            fontSize: 92,
            fontWeight: 750,
            letterSpacing: "-0.03em",
            fontFamily,
            textAlign: "center",
            lineHeight: 1.05,
          }}
        >
          Homebrew Manager
        </div>
        <div
          style={{
            opacity: subOpacity,
            color: MUTED,
            fontSize: 40,
            fontFamily,
            textAlign: "center",
            maxWidth: 1100,
            lineHeight: 1.3,
          }}
        >
          Native macOS GUI for everyday brew maintenance
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

const SceneProblem: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const lines = [
    "$ brew outdated",
    "$ brew upgrade",
    "$ brew autoremove --dry-run",
    "$ brew cleanup",
    "$ brew services list",
    "$ brew doctor",
  ];

  const titleOpacity = interpolate(frame, [0, 0.4 * fps], [0, 1], {
    extrapolateRight: "clamp",
    easing: ease,
  });

  return (
    <AbsoluteFill>
      <Background />
      <AbsoluteFill
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          gap: 36,
          padding: "0 120px",
        }}
      >
        <div
          style={{
            opacity: titleOpacity,
            color: TEXT,
            fontSize: 64,
            fontWeight: 700,
            fontFamily,
            textAlign: "center",
            letterSpacing: "-0.02em",
          }}
        >
          Tired of juggling brew commands?
        </div>
        <div
          style={{
            width: 980,
            backgroundColor: CARD,
            borderRadius: 28,
            padding: "36px 44px",
            border: "1px solid rgba(255,255,255,0.06)",
            boxShadow: "0 24px 60px rgba(0,0,0,0.4)",
            fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
            fontSize: 34,
            lineHeight: 1.55,
            color: "#D7DBE5",
          }}
        >
          {lines.map((line, i) => {
            const start = 0.35 * fps + i * 0.22 * fps;
            const opacity = interpolate(frame, [start, start + 0.25 * fps], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: ease,
            });
            const x = interpolate(frame, [start, start + 0.25 * fps], [24, 0], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: ease,
            });
            return (
              <div
                key={line}
                style={{
                  opacity,
                  translate: `${x}px 0px`,
                  color: i === 0 ? TEAL : "#D7DBE5",
                }}
              >
                {line}
              </div>
            );
          })}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

const FEATURES = [
  { label: "Upgrade outdated", color: AMBER },
  { label: "Cleanup & autoremove", color: TEAL },
  { label: "Services & taps", color: "#7C9CFF" },
  { label: "Doctor + live console", color: "#F0A6CA" },
];

const SceneFeatures: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const titleOpacity = interpolate(frame, [0, 0.35 * fps], [0, 1], {
    extrapolateRight: "clamp",
    easing: ease,
  });

  return (
    <AbsoluteFill>
      <Background />
      <AbsoluteFill
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          gap: 40,
          padding: "0 120px",
        }}
      >
        <div
          style={{
            opacity: titleOpacity,
            color: TEXT,
            fontSize: 64,
            fontWeight: 700,
            fontFamily,
            textAlign: "center",
            letterSpacing: "-0.02em",
          }}
        >
          One app. Full maintainer toolkit.
        </div>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr",
            gap: 22,
            width: 1100,
          }}
        >
          {FEATURES.map((feature, i) => {
            const start = 0.3 * fps + i * 0.28 * fps;
            const opacity = interpolate(frame, [start, start + 0.3 * fps], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: ease,
            });
            const y = interpolate(frame, [start, start + 0.3 * fps], [30, 0], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
              easing: ease,
            });
            return (
              <div
                key={feature.label}
                style={{
                  opacity,
                  translate: `0px ${y}px`,
                  backgroundColor: CARD,
                  borderRadius: 24,
                  padding: "32px 36px",
                  border: "1px solid rgba(255,255,255,0.07)",
                  display: "flex",
                  alignItems: "center",
                  gap: 20,
                }}
              >
                <div
                  style={{
                    width: 18,
                    height: 18,
                    borderRadius: 99,
                    backgroundColor: feature.color,
                    flexShrink: 0,
                  }}
                />
                <div
                  style={{
                    color: TEXT,
                    fontSize: 36,
                    fontWeight: 650,
                    fontFamily,
                  }}
                >
                  {feature.label}
                </div>
              </div>
            );
          })}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

const SceneCTA: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const opacity = interpolate(frame, [0, 0.4 * fps], [0, 1], {
    extrapolateRight: "clamp",
    easing: ease,
  });
  const y = interpolate(frame, [0, 0.5 * fps], [24, 0], {
    extrapolateRight: "clamp",
    easing: ease,
  });
  const pulse = interpolate(
    frame % (1.6 * fps),
    [0, 0.8 * fps, 1.6 * fps],
    [1, 1.03, 1],
    { easing: ease },
  );

  return (
    <AbsoluteFill>
      <Background />
      <AbsoluteFill
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          gap: 32,
          padding: "0 120px",
          opacity,
          translate: `0px ${y}px`,
        }}
      >
        <Img
          src={staticFile("logo.png")}
          style={{
            width: 140,
            height: 140,
            borderRadius: 32,
            scale: pulse,
          }}
        />
        <div
          style={{
            color: TEXT,
            fontSize: 60,
            fontWeight: 750,
            fontFamily,
            textAlign: "center",
            letterSpacing: "-0.02em",
          }}
        >
          Install in one line
        </div>
        <div
          style={{
            backgroundColor: CARD,
            borderRadius: 22,
            padding: "28px 40px",
            border: `1px solid ${AMBER}55`,
            boxShadow: `0 0 0 1px ${AMBER}22, 0 24px 60px rgba(0,0,0,0.35)`,
            fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace',
            fontSize: 34,
            color: TEAL,
            maxWidth: 1400,
            textAlign: "center",
          }}
        >
          brew install --cask will702/tap/homebrew-manager
        </div>
        <div
          style={{
            color: MUTED,
            fontSize: 32,
            fontFamily,
            textAlign: "center",
          }}
        >
          github.com/will702/homebrew-gui-manager
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

const SCENE = 90; // 3s @ 30fps
const TRANSITION = 12;

export const HomebrewPromo: React.FC = () => {
  return (
    <TransitionSeries>
      <TransitionSeries.Sequence durationInFrames={SCENE}>
        <SceneHero />
      </TransitionSeries.Sequence>
      <TransitionSeries.Transition
        presentation={fade()}
        timing={linearTiming({ durationInFrames: TRANSITION })}
      />
      <TransitionSeries.Sequence durationInFrames={SCENE + 15}>
        <SceneProblem />
      </TransitionSeries.Sequence>
      <TransitionSeries.Transition
        presentation={fade()}
        timing={linearTiming({ durationInFrames: TRANSITION })}
      />
      <TransitionSeries.Sequence durationInFrames={SCENE + 20}>
        <SceneFeatures />
      </TransitionSeries.Sequence>
      <TransitionSeries.Transition
        presentation={fade()}
        timing={linearTiming({ durationInFrames: TRANSITION })}
      />
      <TransitionSeries.Sequence durationInFrames={SCENE + 10}>
        <SceneCTA />
      </TransitionSeries.Sequence>
    </TransitionSeries>
  );
};

// TransitionSeries shortens timeline: sum(scenes) - (n-1)*transition
// 90+105+110+100 - 3*12 = 405 - 36 = 369
const DURATION = SCENE + (SCENE + 15) + (SCENE + 20) + (SCENE + 10) - TRANSITION * 3;

const calculateMetadata: CalculateMetadataFunction<Props> = () => {
  return {
    durationInFrames: DURATION,
    props: {},
  };
};

export const MyComposition = () => {
  return (
    <Composition
      id="HomebrewPromo"
      component={HomebrewPromo}
      durationInFrames={DURATION}
      fps={30}
      width={1920}
      height={1080}
      defaultProps={{}}
      calculateMetadata={calculateMetadata}
    />
  );
};
