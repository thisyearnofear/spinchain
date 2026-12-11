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

// Phrase-relative lane mapping (contract 3.2). Within each phrase the distinct
// pitches, sorted ascending, are spread over the four lanes:
// - 1 pitch  -> lane 1
// - 2 pitches -> lanes {1, 2}
// - 3 pitches -> three of {0,1,2,3}, the empty lane sitting where the larger
//   melodic interval is (equal splits leave lane 2 free)
// - 4 pitches -> lanes {0, 1, 2, 3} in pitch order
// - more -> rank over the range: floor((pitch - lowest) / (highest - lowest + 1) * 4)
// A pitch always lands on the same lane inside its phrase, so a repeated
// phrase lands on the same lanes.
export function phraseLaneMap(notes) {
  const pitches = [...new Set(notes.map((note) => note.pitch))].sort((a, b) => a - b);
  const map = new Map();
  const count = pitches.length;
  if (count === 0) return map;
  if (count === 1) {
    map.set(pitches[0], 1);
  } else if (count === 2) {
    map.set(pitches[0], 1);
    map.set(pitches[1], 2);
  } else if (count === 3) {
    const lowerGap = pitches[1] - pitches[0];
    const upperGap = pitches[2] - pitches[1];
    const lanes = lowerGap > upperGap ? [0, 2, 3] : [0, 1, 3];
    pitches.forEach((pitch, i) => map.set(pitch, lanes[i]));
  } else if (count === 4) {
    pitches.forEach((pitch, i) => map.set(pitch, i));
  } else {
    const lowest = pitches[0];
    const span = pitches[count - 1] - lowest + 1;
    for (const pitch of pitches) {
      map.set(pitch, Math.min(3, Math.floor(((pitch - lowest) / span) * 4)));
    }
  }
  return map;
}

// Per-phrase pitch->lane maps for a whole song: Map<phrase, Map<pitch, lane>>.
export function phraseLaneMaps(song) {
  const byPhrase = new Map();
  for (const note of song.lead) {
    if (!byPhrase.has(note.phrase)) byPhrase.set(note.phrase, []);
    byPhrase.get(note.phrase).push(note);
  }
  const maps = new Map();
  for (const [phrase, notes] of byPhrase) maps.set(phrase, phraseLaneMap(notes));
  return maps;
}

// Lane for one pitch given its phrase's map. Only reachable when a phrase map
// exists for the note's phrase, so a miss is a build bug, not a fallback.
export function laneForPitch(pitch, phraseMap) {
  const lane = phraseMap.get(pitch);
  if (lane === undefined) throw new Error(`pitch ${pitch} is not in its phrase map`);
  return lane;
}

// Lanes for the sorted pitches of a chord at one tick. Map collisions (only
// possible in phrases with >4 pitches) are nudged to the nearest free lane so
// a chord always keeps distinct lanes.
function lanesForChord(pitches, phraseMap) {
  const sorted = [...pitches].sort((a, b) => a - b);
  const used = new Set();
  const lanes = [];
  for (const pitch of sorted) {
    let lane = laneForPitch(pitch, phraseMap);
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
  const laneMaps = phraseLaneMaps(song);
  const notes = [];
  for (const [t, group] of groupByTick(song.lead)) {
    const lanes = [...new Set(lanesForChord(group.map((note) => note.pitch), laneMaps.get(group[0].phrase)))];
    lanes.sort((a, b) => a - b);
    const len = Math.max(...group.map((note) => note.len));
    const entry = { t, lane: lanes[0], len };
    if (lanes.length > 1) entry.chord = lanes;
    notes.push(entry);
  }
  return { lanes: 4, notes };
}

function makeTwoLaneEntry(virtEntry, lanes) {
  const entry = { t: virtEntry.t, lane: lanes[0], len: virtEntry.len };
  if (lanes.length > 1) entry.chord = [...lanes];
  return entry;
}

// Two-lane pedaling (contract 3.2): notes form a run while the gap to the
// previous kept note is at most one beat; inside a run the sides strictly
// alternate. A run's first note takes its side from pitch (at or under the
// phrase median goes left). A chord plays both sides and the run continues
// from the opposite of the side before the chord.
class Pedal {
  constructor(song) {
    const byPhrase = new Map();
    for (const note of song.lead) {
      if (!byPhrase.has(note.phrase)) byPhrase.set(note.phrase, []);
      byPhrase.get(note.phrase).push(note.pitch);
    }
    this.medians = new Map();
    for (const [phrase, pitches] of byPhrase) {
      const distinct = [...new Set(pitches)].sort((a, b) => a - b);
      this.medians.set(phrase, distinct[Math.floor((distinct.length - 1) / 2)]);
    }
    this.byTick = new Map();
    for (const note of song.lead) {
      const info = this.byTick.get(note.t);
      if (!info) this.byTick.set(note.t, { phrase: note.phrase, top: note.pitch });
      else info.top = Math.max(info.top, note.pitch);
    }
    this.prevT = -Infinity;
    this.nextSide = 0;
    this.lastSide = -1;
    this.pending = null;
  }

  pitchSide(t) {
    const info = this.byTick.get(t);
    if (!info) return 0;
    const median = this.medians.get(info.phrase);
    return info.top <= median ? 0 : 1;
  }

  // Lanes for the entry at t, and the pedal state that follows it. Call
  // commit() to accept that state (kept note) or drop it (gate rejected).
  preview(t, isChord) {
    let nextSide = this.nextSide;
    let lastSide = this.lastSide;
    if (t - this.prevT > TICKS_PER_BEAT) {
      nextSide = this.pitchSide(t);
      lastSide = -1;
    }
    if (isChord) {
      const before = lastSide >= 0 ? lastSide : this.pitchSide(t);
      this.pending = { prevT: t, nextSide: 1 - before, lastSide: before };
      return [0, 1];
    }
    this.pending = { prevT: t, nextSide: 1 - nextSide, lastSide: nextSide };
    return [nextSide];
  }

  commit() {
    this.prevT = this.pending.prevT;
    this.nextSide = this.pending.nextSide;
    this.lastSide = this.pending.lastSide;
    this.pending = null;
  }

  drop() {
    this.pending = null;
  }
}

export function reduceRhythm(song, virtuoso) {
  const level = LEVELS[1];
  const totalLaneNotes = virtuoso.notes.reduce((sum, entry) => sum + entriesLanes(entry).length, 0);
  const target = Math.round(totalLaneNotes * 0.8);
  const gate = new GateState(level, song.bpm);
  const pedal = new Pedal(song);
  const candidates = virtuoso.notes.map((entry) => ({
    entry,
    tier: tier(entry.t),
    width: entriesLanes(entry).length,
    isChord: Boolean(entry.chord),
  }));
  const chosen = new Map();

  const tryKeep = (candidate) => {
    const { entry } = candidate;
    const lanes = pedal.preview(entry.t, candidate.isChord);
    if (chosen.has(entry.t) || gate.canPlace(entry.t, lanes) === false) {
      pedal.drop();
      return 0;
    }
    chosen.set(entry.t, makeTwoLaneEntry(entry, lanes));
    gate.commit(entry.t, lanes);
    pedal.commit();
    return lanes.length;
  };

  const notesByTier = [0, 0, 0, 0];
  for (const candidate of candidates) notesByTier[candidate.tier] += candidate.width;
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
  const pedal = new Pedal(song);
  const notes = [];

  for (const entry of rhythm.notes) {
    if (entry.t % 12 !== 0) continue;
    const lanes = pedal.preview(entry.t, Boolean(entry.chord));
    if (!gate.canPlace(entry.t, lanes)) {
      pedal.drop();
      continue;
    }
    gate.commit(entry.t, lanes);
    pedal.commit();
    notes.push(makeTwoLaneEntry(entry, lanes));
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

    const laneUse = new Array(chart.lanes).fill(0);
    let laneNotes = 0;
    for (const entry of chart.notes) {
      for (const lane of entriesLanes(entry)) {
        laneUse[lane] += 1;
        laneNotes += 1;
      }
    }
    for (let lane = 0; lane < chart.lanes; lane++) {
      const share = laneNotes === 0 ? 0 : laneUse[lane] / laneNotes;
      if (share < 0.08)
        errors.push(`${name}: lane ${lane} is only ${(share * 100).toFixed(1)}% of notes (minimum 8%)`);
    }
  }

  const subset = (lower, upper, lowerName, upperName) => {
    const upperTicks = new Set(upper.notes.map((entry) => entry.t));
    for (const entry of lower.notes) {
      if (!upperTicks.has(entry.t))
        errors.push(`${lowerName} @${entry.t}: not a ${upperName} tick`);
    }
  };
  subset(rhythm, virtuoso, "rhythm", "virtuoso");
  subset(cruise, rhythm, "cruise", "rhythm");

  // Two-lane pedaling: inside a run (gaps of one beat or less) the sides
  // strictly alternate, and both sides carry 40-60% of the notes.
  for (const [name, chart] of Object.entries(charts)) {
    if (chart.lanes !== 2) continue;
    let prevT = -Infinity;
    let prevSide = -1;
    let pairs = 0;
    let alternated = 0;
    let leftN = 0;
    let rightN = 0;
    for (const entry of chart.notes) {
      const lanes = entriesLanes(entry);
      for (const lane of lanes) (lane === 0 ? leftN++ : rightN++);
      if (lanes.length === 1) {
        if (entry.t - prevT <= TICKS_PER_BEAT && prevSide >= 0) {
          pairs += 1;
          if (lanes[0] !== prevSide) alternated += 1;
        }
        prevSide = lanes[0];
      }
      prevT = entry.t;
    }
    if (pairs > 0 && alternated / pairs < 0.75)
      errors.push(`${name}: only ${((alternated / pairs) * 100).toFixed(1)}% of run notes alternate (minimum 75%)`);
    const sideNotes = leftN + rightN;
    if (sideNotes > 0) {
      const share = leftN / sideNotes;
      if (share < 0.4 || share > 0.6)
        errors.push(`${name}: side balance ${(share * 100).toFixed(1)}% left (want 40-60%)`);
    }
  }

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

  // Within a phrase, pitch -> lane must be a function: the same pitch never
  // plays on two lanes. Reconstruct each note's lane from the virtuoso entry
  // at its tick (sorted pitches pair with sorted chord lanes).
  const virtByTick = new Map(virtuoso.notes.map((entry) => [entry.t, entry]));
  const laneByPhrasePitch = new Map();
  for (const note of song.lead || []) {
    const entry = virtByTick.get(note.t);
    if (!entry) continue;
    const group = (song.lead || []).filter((other) => other.t === note.t);
    const rank = [...group].sort((a, b) => a.pitch - b.pitch).indexOf(note);
    const lane = entriesLanes(entry)[rank];
    const key = `${note.phrase}:${note.pitch}`;
    if (laneByPhrasePitch.has(key) && laneByPhrasePitch.get(key) !== lane) {
      errors.push(`phrase ${note.phrase}: pitch ${note.pitch} plays on lanes ${laneByPhrasePitch.get(key)} and ${lane}`);
    } else {
      laneByPhrasePitch.set(key, lane);
    }
  }

  return errors;
}
