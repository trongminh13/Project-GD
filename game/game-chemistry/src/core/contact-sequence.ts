/** Runs the observable contact first and commits the chemistry result afterward. */
export async function runContactSequence<T>(
  approach: () => Promise<void>,
  makeContact: () => Promise<boolean>,
  commit: () => T,
  isCurrent: () => boolean = () => true
): Promise<T | undefined> {
  await approach();
  if (!isCurrent() || !(await makeContact()) || !isCurrent()) return undefined;
  return commit();
}

export function isPourAngleReady(angleRadians: number, thresholdRadians = 0.9): boolean {
  return Math.abs(angleRadians) >= thresholdRadians;
}
