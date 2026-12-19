import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
const encre = "#110E20";
export const Essai: React.FC = () => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  const saut = spring({ frame: f - 10, fps, config: { damping: 9 } });
  const y = interpolate(saut, [0, 1], [500, 0]);
  const mot = (i: number) => spring({ frame: f - 40 - i * 6, fps, config: { damping: 14 } });
  const mots = ["Trois", "séances", "par", "semaine"];
  return (
    <AbsoluteFill style={{ background: "#8652E6", alignItems: "center", justifyContent: "center", fontFamily: "sans-serif" }}>
      <svg width="240" height="420" viewBox="0 0 4 7" style={{ transform: `translateY(${y}px)` }}>
        <path d="M0 7 V2 A2 2 0 0 1 4 2 V7 Z" fill={encre} />
        <rect x="2.6" y="3" width="0.25" height="3.6" fill="#fff" />
      </svg>
      <div style={{ display: "flex", gap: 28, marginTop: 120 }}>
        {mots.map((m, i) => (
          <span key={m} style={{ fontSize: 84, color: encre, opacity: mot(i), transform: `translateY(${(1 - mot(i)) * 60}px)` }}>{m}</span>
        ))}
      </div>
    </AbsoluteFill>
  );
};
