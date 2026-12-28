export interface CircuitPartInput {
  id: string;
  state?: Record<string, unknown>;
}

export interface CircuitLinkInput {
  partA: string;
  portA: string;
  partB: string;
  portB: string;
}

export interface CircuitSimResult {
  status: 'open' | 'lit' | 'short';
  litParts: string[];
  hasPowerSource: boolean;
}

class UnionFind {
  private parent = new Map<string, string>();

  public find(x: string): string {
    if (!this.parent.has(x)) {
      this.parent.set(x, x);
      return x;
    }
    let root = x;
    while (this.parent.get(root) !== root) {
      root = this.parent.get(root)!;
    }
    let cur = x;
    while (cur !== root) {
      const next = this.parent.get(cur)!;
      this.parent.set(cur, root);
      cur = next;
    }
    return root;
  }

  public union(a: string, b: string): void {
    const ra = this.find(a);
    const rb = this.find(b);
    if (ra !== rb) this.parent.set(ra, rb);
  }
}

function key(partId: string, portId: string): string {
  return `${partId}:${portId}`;
}

export function simulateCircuit(
  parts: CircuitPartInput[],
  links: CircuitLinkInput[]
): CircuitSimResult {
  const partMap = new Map<string, CircuitPartInput>();
  for (const p of parts) partMap.set(p.id, p);

  const uf = new UnionFind();

  // Merge wire endpoints internally
  for (const p of parts) {
    if (p.id.startsWith('wire_')) {
      uf.union(key(p.id, 'end_a'), key(p.id, 'end_b'));
    }
  }

  // Merge connected clip-terminal links
  for (const l of links) {
    uf.union(key(l.partA, l.portA), key(l.partB, l.portB));
  }

  const holder = partMap.get('battery_holder');
  if (!holder) {
    return { status: 'open', litParts: [], hasPowerSource: false };
  }

  // Check if battery_holder has both cell_1 and cell_2 populated
  const hasCell1 = links.some(
    (l) =>
      (l.partA === 'battery_holder' && l.portA === 'cell_1') ||
      (l.partB === 'battery_holder' && l.portB === 'cell_1')
  );
  const hasCell2 = links.some(
    (l) =>
      (l.partA === 'battery_holder' && l.portA === 'cell_2') ||
      (l.partB === 'battery_holder' && l.portB === 'cell_2')
  );
  const hasPowerSource = hasCell1 && hasCell2;
  if (!hasPowerSource) {
    return { status: 'open', litParts: [], hasPowerSource: false };
  }

  const posNet = uf.find(key('battery_holder', 'term_pos'));
  const negNet = uf.find(key('battery_holder', 'term_neg'));

  // Build conductive edges (switch closed = zero-resistance edge)
  const conductiveAdj = new Map<string, string[]>();
  const addCondEdge = (u: string, v: string) => {
    if (!conductiveAdj.has(u)) conductiveAdj.set(u, []);
    if (!conductiveAdj.has(v)) conductiveAdj.set(v, []);
    conductiveAdj.get(u)!.push(v);
    conductiveAdj.get(v)!.push(u);
  };

  const sw = partMap.get('switch');
  if (sw && sw.state?.on !== false) {
    // Default switch state is ON unless explicitly false
    const n1 = uf.find(key('switch', 't1'));
    const n2 = uf.find(key('switch', 't2'));
    addCondEdge(n1, n2);
  }

  // Check if posNet reaches negNet strictly via conductive edges (short circuit!)
  const isShort = bfsReachable(posNet, negNet, conductiveAdj);
  if (isShort) {
    return { status: 'short', litParts: [], hasPowerSource: true };
  }

  // Now include load edges
  interface LoadEdge {
    partId: string;
    n1: string;
    n2: string;
  }
  const loads: LoadEdge[] = [];

  const bulbSocket = partMap.get('bulb_socket');
  const hasBulbMounted = links.some(
    (l) =>
      (l.partA === 'bulb_socket' && l.portA === 'socket') ||
      (l.partB === 'bulb_socket' && l.portB === 'socket')
  );
  if (bulbSocket && hasBulbMounted) {
    loads.push({
      partId: 'bulb',
      n1: uf.find(key('bulb_socket', 't1')),
      n2: uf.find(key('bulb_socket', 't2')),
    });
  }

  const led = partMap.get('led_module');
  if (led) {
    loads.push({
      partId: 'led_module',
      n1: uf.find(key('led_module', 't1')),
      n2: uf.find(key('led_module', 't2')),
    });
  }

  if (loads.length === 0) {
    return { status: 'open', litParts: [], hasPowerSource: true };
  }

  const fullAdj = new Map<string, string[]>();
  for (const [k, list] of conductiveAdj.entries()) {
    fullAdj.set(k, [...list]);
  }
  for (const ld of loads) {
    if (!fullAdj.has(ld.n1)) fullAdj.set(ld.n1, []);
    if (!fullAdj.has(ld.n2)) fullAdj.set(ld.n2, []);
    fullAdj.get(ld.n1)!.push(ld.n2);
    fullAdj.get(ld.n2)!.push(ld.n1);
  }

  const litParts: string[] = [];
  for (const ld of loads) {
    // Load is lit if removing no other load isn't required; more precisely:
    // Is there a simple path from posNet to negNet passing through this load edge?
    if (edgeOnSimplePath(posNet, negNet, ld.n1, ld.n2, fullAdj)) {
      litParts.push(ld.partId);
    }
  }

  return {
    status: litParts.length > 0 ? 'lit' : 'open',
    litParts,
    hasPowerSource: true,
  };
}

function bfsReachable(
  start: string,
  target: string,
  adj: Map<string, string[]>
): boolean {
  if (start === target) return true;
  const visited = new Set<string>([start]);
  const queue = [start];
  while (queue.length > 0) {
    const cur = queue.shift()!;
    for (const nxt of adj.get(cur) ?? []) {
      if (nxt === target) return true;
      if (!visited.has(nxt)) {
        visited.add(nxt);
        queue.push(nxt);
      }
    }
  }
  return false;
}

function edgeOnSimplePath(
  source: string,
  sink: string,
  u: string,
  v: string,
  adj: Map<string, string[]>
): boolean {
  if (u === v) return false;
  // Simple path source -> u -> v -> sink OR source -> v -> u -> sink
  return (
    hasDisjointPaths(source, u, v, sink, adj) ||
    hasDisjointPaths(source, v, u, sink, adj)
  );
}

function hasDisjointPaths(
  s1: string,
  t1: string,
  s2: string,
  t2: string,
  adj: Map<string, string[]>
): boolean {
  // Small graph (< 15 nodes): DFS simple path from s1 to t1, then check s2->t2 avoiding visited nodes
  const visited = new Set<string>([s1]);
  const dfs1 = (cur: string): boolean => {
    if (cur === t1) {
      // Check path from s2 to t2 avoiding nodes in visited
      if (visited.has(s2) || visited.has(t2)) return false;
      const v2 = new Set<string>(visited);
      v2.add(s2);
      const q = [s2];
      while (q.length > 0) {
        const c = q.shift()!;
        if (c === t2) return true;
        for (const nxt of adj.get(c) ?? []) {
          if (!v2.has(nxt)) {
            v2.add(nxt);
            q.push(nxt);
          }
        }
      }
      return false;
    }
    for (const nxt of adj.get(cur) ?? []) {
      if (nxt === s2 || nxt === t2) {
        // Avoid consuming t2/s2 unless it's allowed? Wait: s2 and t2 cannot be internal to s1..t1
        if (nxt !== t1) continue;
      }
      if (!visited.has(nxt)) {
        visited.add(nxt);
        if (dfs1(nxt)) return true;
        visited.delete(nxt);
      }
    }
    return false;
  };
  return dfs1(s1);
}
