import type { ReactNode } from "react";

export interface Cell { name: string; show?: ReactNode; tone?: "on" | "soft" | "spark"; off?: boolean }
export function Cells({ cols, cells, onPick, round }: { cols: number; cells: Cell[]; onPick?: (i: number) => void; round?: boolean }) {
  return <div className={"cells" + (round ? " round" : "")} style={{ gridTemplateColumns: "repeat(" + cols + ", minmax(0, 1fr))", maxWidth: Math.min(420, cols * 74) }}>
    {cells.map((cell, i) => <button key={i} type="button" className={cell.tone ?? ""} disabled={cell.off || !onPick} aria-label={cell.name} onClick={() => onPick?.(i)}>{cell.show}</button>)}
  </div>;
}
