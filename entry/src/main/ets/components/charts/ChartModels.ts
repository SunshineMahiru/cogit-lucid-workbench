/** Shared shapes for the remote analytics dashboard. */
export interface ChartPoint {
  label: string;
  value: number;
  note: string;
  x?: number;
}

export interface ChartSeries {
  name: string;
  color: number;
  points: ChartPoint[];
}

export interface ChartSlice {
  label: string;
  value: number;
  color: number;
}

export interface HeatCell {
  row: number;
  column: number;
  value: number;
}

export interface HeatmapData {
  rows: string[];
  columns: string[];
  cells: HeatCell[];
  legend: string;
}

/** One confidence band on a reliability diagram; rates are fractions in 0..1. */
export interface ScatterBucket {
  label: string;
  predicted: number;
  actual: number;
  samples: number;
}
