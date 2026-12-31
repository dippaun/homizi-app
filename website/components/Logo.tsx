export function Mark({ size = 34, color = '#F75620', bg = 'transparent' }: { size?: number; color?: string; bg?: string }) {
  // HOMIZI mark: ring + 2x2 rounded squares with knocked-out dots (proportions from homizi_mark.dart)
  const s = 100, stroke = 5, outer = 46, sq = 20, gap = 4.8, span = sq * 2 + gap, l = 50 - span / 2;
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" aria-hidden>
      <defs>
        <mask id="hz-dots">
          <rect width={s} height={s} fill="white" />
          {[0, 1].map((r) => [0, 1].map((c) => <circle key={`${r}${c}`} cx={l + c * (sq + gap) + sq / 2} cy={l + r * (sq + gap) + sq / 2} r={sq * 0.16} fill="black" />))}
        </mask>
      </defs>
      {bg !== 'transparent' && <rect width={s} height={s} rx={22} fill={bg} />}
      <circle cx={50} cy={50} r={outer - stroke / 2} fill="none" stroke={color} strokeWidth={stroke} />
      <g mask="url(#hz-dots)">
        {[0, 1].map((r) => [0, 1].map((c) => <rect key={`${r}${c}`} x={l + c * (sq + gap)} y={l + r * (sq + gap)} width={sq} height={sq} rx={sq * 0.22} fill={color} />))}
      </g>
    </svg>
  );
}

export function Wordmark({ className = '' }: { className?: string }) {
  return (
    <span className={`font-display font-extrabold tracking-[0.08em] ${className}`}>
      H<span className="text-logo">O</span>MIZI
    </span>
  );
}
