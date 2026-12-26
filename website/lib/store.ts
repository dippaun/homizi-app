/** Shared mutable state between the scroll timeline, the 3D scene and the overlay. */
export const journey = {
  target: 0, // raw scroll progress 0..1
  p: 0, // damped progress
  drag: 0, // user pan offset (radians)
  dragTarget: 0,
};
if (typeof window !== 'undefined') (window as unknown as { __journey: typeof journey }).__journey = journey;
