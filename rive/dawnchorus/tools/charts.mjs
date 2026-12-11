// Chart reduction and checking for Dawn Chorus (contract 3.2).
// Pure functions over a song JSON; no file or CLI knowledge lives here.

export const TICKS_PER_BEAT = 12;
export const ANY_MIN_MS = 85;

export const LEVELS = [
  { name: "virtuoso", lanes: 4, laneMinMs: 150, windowMax: 10 },
  { name: "rhythm", lanes: 2, laneMinMs: 190, windowMax: 6 },
  { name: "cruise", lanes: 2, laneMinMs: 300, windowMax: 3, averageMax: 2.6 },
];

const SCALES = {
  major: [0, 2, 4, 5, 7, 9, 11],
  minor: [0, 2, 3, 5, 7, 8, 10],
};

const KEY_PCS = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };

export function parseKey(key) {
  const match = /^([A-G])([#b]?)\s+(major|minor)$/i.exec(String(key).trim());
  if (!match) throw new Error(`unreadable key "${key}" (want e.g. "A minor")`);
  let tonic = KEY_PCS[match[1].toUpperCase()];
  if (match[2] === "#") tonic += 1;
  if (match[2] === "b") tonic -= 1;
  return { tonicPc: (tonic + 12) % 12, mode: match[3].toLowerCase() };
}

export function msToTicks(ms, bpm) {
  return (ms * bpm * TICKS_PER_BEAT) / 60000;
}

export function ticksPerSecond(bpm) {
  return (bpm * TICKS_PER_BEAT) / 60;
}

export function songTicks(song) {
  return song.bars * song.beatsPerBar * TICKS_PER_BEAT;
}

export function songSeconds(song) {
  return (song.bars * song.beatsPerBar * 60) / song.bpm;
}

// Scale degree index (0 = tonic) modulo the four lanes. A diatonic step moves
// one lane, a repeated pitch lands on the same lane, so a repeated phrase lands
// on the same lanes.
export function laneForPitch(pitch, key) {
  const { tonicPc, mode } = parseKey(key);
  const scale = SCALES[mode].map((iv) => (iv + tonicPc) % 12);
  const pc = ((pitch % 12) + 12) % 12;
  let degree = scale.indexOf(pc);
  if (degree < 0) {
    let best = 0;
    let bestDistance = 99;
    for (let i = 0; i < scale.length; i++) {
      let delta = ((pc - scale[i] + 6) % 12) - 6;
      if (Math.abs(delta) < bestDistance) {
        best = i;
        bestDistance = Math.abs(delta);
      }
    }
    degree = best;
  }
  return degree % 4;
}

function lanesForChord(pitches, key) {
  const sorted = [...pitches].sort((a, b) => a - b);
  const used = new Set();
  const lanes = [];
  for (const pitch of sorted) {
    let lane = laneForPitch(pitch, key);
    if (used.has(lane)) {
      for (const offset of [1, -1, 2, -2, 3, -3]) {
        const candidate = lane + offset;
        if (candidate >= 0 && candidate < 4 && !used.has(candidate)) {
          lane = candidate;
          break;
        }
      }
    }
    used.add(lane);
    lanes.push(lane);
  }
  return lanes;
}

function groupByTick(lead) {
  const groups = new Map();
  for (const note of lead) {
    if (!groups.has(note.t)) groups.set(note.t, []);
    groups.get(note.t).push(note);
  }
  return [...groups.entries()].sort((a, b) => a[0] - b[0]);
}

export function entriesLanes(entry) {
  return entry.chord ? entry.chord : [entry.lane];
}

function entrySides(entry) {
  return [...new Set(entriesLanes(entry).map((lane) => (lane < 2 ? 0 : 1)))].sort(
    (a, b) => a - b,
  );
}

function tier(t) {
  if (t % 12 === 0) return 3;
  if (t % 6 === 0) return 2;
  if (t % 3 === 0) return 1;
  return 0;
}

class GateState {
  constructor(level, bpm) {
    this.level = level;
    this.laneMinTicks = msToTicks(level.laneMinMs, bpm);
    this.anyMinTicks = msToTicks(ANY_MIN_MS, bpm);
    this.windowTicks = ticksPerSecond(bpm);
    this.lastTick = -Infinity;
    this.lastByLane = [-Infinity, -Infinity, -Infinity, -Infinity];
    this.recent = [];
  }

  canPlace(t, lanes) {
    if (t > this.lastTick && t - this.lastTick < this.anyMinTicks) return false;
    for (const lane of lanes) {
      if (t - this.lastByLane[lane] < this.laneMinTicks) return false;
    }
    const inWindow = this.recent.filter((tick) => tick > t - this.windowTicks && tick <= t);
    return inWindow.length + lanes.length <= this.level.windowMax;
  }

  commit(t, lanes) {
    this.lastTick = t;
    for (const lane of lanes) this.lastByLane[lane] = t;
    for (const lane of lanes) this.recent.push(t);
  }
}

export function buildVirtuoso(song) {
  const notes = [];
  for (const [t, group] of groupByTick(song.lead)) {
    const lanes = [...new Set(lanesForChord(group.map((note) => note.pitch), song.key))];
    lanes.sort((a, b) => a - b);
    const len = Math.max(...group.map((note) => note.len));
    const entry = { t, lane: lanes[0], len };
    if (lanes.length > 1) entry.chord = lanes;
    notes.push(entry);
  }
  return { lanes: 4, notes };
}

function makeTwoLaneEntry(virtEntry, sides) {
  const entry = { t: virtEntry.t, lane: sides[0], len: virtEntry.len };
  if (sides.length > 1) entry.chord = [...sides];
  return entry;
}

export function reduceRhythm(song, virtuoso) {
  const level = LEVELS[1];
  const totalLaneNotes = virtuoso.notes.reduce((sum, entry) => sum + entriesLanes(entry).length, 0);
  const target = Math.round(totalLaneNotes * 0.8);
  const gate = new GateState(level, song.bpm);
  const candidates = virtuoso.notes.map((entry) => ({
    entry,
    tier: tier(entry.t),
    sides: entrySides(entry),
  }));
  const chosen = new Map();

  const tryKeep = (candidate) => {
    const { entry, sides } = candidate;
    if (chosen.has(entry.t) || gate.canPlace(entry.t, sides) === false) return 0;
    chosen.set(entry.t, makeTwoLaneEntry(entry, sides));
    gate.commit(entry.t, sides);
    return sides.length;
  };

  const notesByTier = [0, 0, 0, 0];
  for (const candidate of candidates) notesByTier[candidate.tier] += candidate.sides.length;
  let wanted = Math.max(0, target - notesByTier[3]);
  const rate = [0, 0, 0, 1];
  for (const wantedTier of [2, 1, 0]) {
    const available = notesByTier[wantedTier];
    rate[wantedTier] = available > 0 ? Math.min(1, wanted / available) : 0;
    wanted = Math.max(0, wanted - rate[wantedTier] * available);
  }

  const credit = [0, 0, 0, 0];
  for (const candidate of candidates) {
    let keep = candidate.tier === 3;
    if (!keep) {
      credit[candidate.tier] += rate[candidate.tier];
      if (credit[candidate.tier] >= 1) {
        credit[candidate.tier] -= 1;
        keep = true;
      }
    }
    if (!keep) continue;
    if (tryKeep(candidate) === 0 && candidate.tier !== 3) credit[candidate.tier] += 1;
  }

  const notes = [...chosen.values()].sort((a, b) => a.t - b.t);
  return { lanes: 2, notes };
}

export function reduceCruise(song, rhythm) {
  const level = LEVELS[2];
  const gate = new GateState(level, song.bpm);
  const notes = [];
  let previousLane = -1;

  for (const entry of rhythm.notes) {
    if (entry.t % 12 !== 0) continue;
    let lane;
    if (entry.chord) {
      lane = previousLane === 0 ? 1 : 0;
    } else {
      lane = entry.lane;
    }
    if (!gate.canPlace(entry.t, [lane])) continue;
    gate.commit(entry.t, [lane]);
    notes.push({ t: entry.t, lane, len: entry.len });
    previousLane = lane;
  }

  return { lanes: 2, notes };
}

export function densityFor(chart, song) {
  const laneNotes = chart.notes.reduce((sum, entry) => sum + entriesLanes(entry).length, 0);
  return laneNotes / songSeconds(song);
}

export function checkSong(song, charts) {
  const errors = [];
  const total = songTicks(song);

  if (!Number.isInteger(song.bars) || song.bars <= 0) errors.push("bars must be a positive integer");
  if (!(song.bpm > 0)) errors.push("bpm must be positive");
  if (song.beatsPerBar !== 4) errors.push("beatsPerBar must be 4 for the challenge build");
  if (!Array.isArray(song.lead) || song.lead.length === 0) errors.push("lead is empty");
  parseKey(song.key);

  for (const [index, note] of (song.lead || []).entries()) {
    if (!Number.isInteger(note.t) || note.t < 0) errors.push(`lead[${index}]: bad t`);
    if (!Number.isInteger(note.len) || note.len <= 0) errors.push(`lead[${index}]: bad len`);
    if (!Number.isInteger(note.pitch) || note.pitch < 0 || note.pitch > 127)
      errors.push(`lead[${index}]: bad pitch`);
    if (!Number.isInteger(note.phrase) || note.phrase < 1) errors.push(`lead[${index}]: bad phrase`);
    if (note.t + note.len > total) errors.push(`lead[${index}]: ends after the song`);
  }

  const seenPhrases = new Set((song.lead || []).map((n) => n.phrase));
  for (const musician of song.musicians || []) {
    if (!seenPhrases.has(musician.wakeAtPhrase))
      errors.push(`musician ${musician.id}: wakeAtPhrase ${musician.wakeAtPhrase} has no notes`);
  }

  const [virtuoso, rhythm, cruise] = [charts.virtuoso, charts.rhythm, charts.cruise];
  if (!virtuoso || !rhythm || !cruise) {
    errors.push("missing chart");
    return errors;
  }

  for (const [name, chart] of Object.entries(charts)) {
    const level = LEVELS.find((entry) => entry.name === name);
    const gate = new GateState(level, song.bpm);
    let previousTick = -Infinity;
    for (const entry of chart.notes) {
      if (entry.t <= previousTick) errors.push(`${name}: ticks are not strictly increasing at ${entry.t}`);
      previousTick = entry.t;
      const lanes = entriesLanes(entry);
      if (new Set(lanes).size !== lanes.length) errors.push(`${name} @${entry.t}: repeated lane`);
      for (const lane of lanes) {
        if (!Number.isInteger(lane) || lane < 0 || lane >= chart.lanes)
          errors.push(`${name} @${entry.t}: lane ${lane} outside 0..${chart.lanes - 1}`);
      }
      if (!Number.isInteger(entry.len) || entry.len <= 0) errors.push(`${name} @${entry.t}: bad len`);
      if (entry.t + entry.len > total) errors.push(`${name} @${entry.t}: ends after the song`);
      if (!gate.canPlace(entry.t, lanes))
        errors.push(`${name} @${entry.t}: hand gate (lane ${level.laneMinMs} ms / any ${ANY_MIN_MS} ms / ${level.windowMax} per second)`);
      gate.commit(entry.t, lanes);
    }
  }

  const sideOf = (lane, lanes) => (lanes === 2 ? lane : lane < 2 ? 0 : 1);
  const subset = (lower, upper, lowerName, upperName) => {
    const upperSides = new Map();
    for (const entry of upper.notes) {
      const sides = new Set(entriesLanes(entry).map((lane) => sideOf(lane, upper.lanes)));
      upperSides.set(entry.t, sides);
    }
    for (const entry of lower.notes) {
      const sides = upperSides.get(entry.t);
      for (const lane of entriesLanes(entry)) {
        const side = sideOf(lane, lower.lanes);
        if (!sides || !sides.has(side))
          errors.push(`${lowerName} @${entry.t}: lane ${lane} (side ${side}) is not a ${upperName} note`);
      }
    }
  };
  subset(rhythm, virtuoso, "rhythm", "virtuoso");
  subset(cruise, rhythm, "cruise", "rhythm");

  const dVirt = densityFor(virtuoso, song);
  const dRhythm = densityFor(rhythm, song);
  const dCruise = densityFor(cruise, song);
  if (!(dVirt > dRhythm)) errors.push(`density: virtuoso ${dVirt.toFixed(2)}/s is not above rhythm ${dRhythm.toFixed(2)}/s`);
  if (!(dRhythm > dCruise)) errors.push(`density: rhythm ${dRhythm.toFixed(2)}/s is not above cruise ${dCruise.toFixed(2)}/s`);
  if (dCruise > LEVELS[2].averageMax)
    errors.push(`density: cruise ${dCruise.toFixed(2)}/s is above the ${LEVELS[2].averageMax}/s cap`);

  const faithful = (song.lead || []).every((note) =>
    virtuoso.notes.some((entry) => entry.t === note.t),
  );
  if (!faithful) errors.push("virtuoso is missing a lead tick");

  return errors;
}
