// Screenshot sizes App Store Connect accepts for the devices Plinx captures, portrait; landscape is the same, turned.
export const ACCEPTED = {
  'iPhone 6.9"': [[1320, 2868], [1290, 2796], [1260, 2736]],
  'iPad 13"': [[2064, 2752], [2048, 2732]],
  'iPhone Duo, outer display': [[1398, 2034]],
  'iPhone Duo, inner display': [[2007, 2853]],
};

/** The accepted size within `tolerance` pixels of (w, h), in the same orientation, with its device. */
export function acceptedSize(w, h, tolerance = 0) {
  for (const [device, sizes] of Object.entries(ACCEPTED)) {
    for (const [a, b] of sizes) {
      for (const [x, y] of [[a, b], [b, a]]) {
        if (Math.abs(x - w) <= tolerance && Math.abs(y - h) <= tolerance) return {device, width: x, height: y};
      }
    }
  }
  return undefined;
}
