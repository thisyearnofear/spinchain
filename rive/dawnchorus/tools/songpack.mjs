// Encoder/decoder for music/songs.bin, the one blob Core and Music read.
// Little-endian throughout; strings are ULEB128 length + UTF-8.
// Version 1 layout is documented in docs/handoffs/lead-to-core-music-tools-songs-bin.md;
// version 2 appends the precomputed daily-ride charts (date, song index, 3 levels).

export const MAGIC = 0x31435344; // "DSC1"
export const VERSION = 2;
export const LEVEL_ORDER = ["virtuoso", "rhythm", "cruise"];

const TERRAIN = ["flat", "hills", "descent", "climb", "ridge", "storm"];
const ROLES = ["bass", "melody", "chord", "perc"];

const textEncoder = new TextEncoder();
const textDecoder = new TextDecoder("utf-8", { fatal: true });

function fail(message) {
  throw new Error(`songs.bin: ${message}`);
}

class Writer {
  constructor() {
    this.chunks = [];
    this.length = 0;
    this.scratch = Buffer.alloc(8);
  }

  bytes(buffer) {
    this.chunks.push(buffer);
    this.length += buffer.length;
  }

  u8(value) {
    this.scratch.writeUInt8(this.check(value, 0xff, "u8"), 0);
    this.bytes(Buffer.from(this.scratch.subarray(0, 1)));
  }

  u16(value) {
    this.scratch.writeUInt16LE(this.check(value, 0xffff, "u16"), 0);
    this.bytes(Buffer.from(this.scratch.subarray(0, 2)));
  }

  u32(value) {
    this.scratch.writeUInt32LE(value >>> 0, 0);
    this.bytes(Buffer.from(this.scratch.subarray(0, 4)));
  }

  f32(value) {
    this.scratch.writeFloatLE(value, 0);
    this.bytes(Buffer.from(this.scratch.subarray(0, 4)));
  }

  uleb(value) {
    const out = [];
    do {
      let byte = value & 0x7f;
      value >>>= 7;
      if (value !== 0) byte |= 0x80;
      out.push(byte);
    } while (value !== 0);
    this.bytes(Buffer.from(out));
  }

  string(value) {
    const bytes = textEncoder.encode(value ?? "");
    this.uleb(bytes.length);
    this.bytes(Buffer.from(bytes));
  }

  check(value, max, kind) {
    if (!Number.isInteger(value) || value < 0 || value > max) fail(`${value} does not fit a ${kind}`);
    return value;
  }

  finish() {
    return Buffer.concat(this.chunks, this.length);
  }
}

class Reader {
  constructor(buffer) {
    this.buffer = buffer;
    this.offset = 0;
  }

  need(count) {
    if (this.offset + count > this.buffer.length) fail("truncated");
  }

  u8() {
    this.need(1);
    return this.buffer.readUInt8(this.offset++);
  }

  u16() {
    this.need(2);
    const value = this.buffer.readUInt16LE(this.offset);
    this.offset += 2;
    return value;
  }

  u32() {
    this.need(4);
    const value = this.buffer.readUInt32LE(this.offset);
    this.offset += 4;
    return value;
  }

  f32() {
    this.need(4);
    const value = this.buffer.readFloatLE(this.offset);
    this.offset += 4;
    return value;
  }

  uleb() {
    let value = 0;
    let shift = 0;
    for (let i = 0; i < 5; i++) {
      const byte = this.u8();
      value |= (byte & 0x7f) << shift;
      if ((byte & 0x80) === 0) return value >>> 0;
      shift += 7;
    }
    fail("ULEB128 string length does not terminate");
  }

  string() {
    const length = this.uleb();
    this.need(length);
    const bytes = this.buffer.subarray(this.offset, this.offset + length);
    this.offset += length;
    try {
      return textDecoder.decode(bytes);
    } catch {
      fail("string is not UTF-8");
    }
  }

  get done() {
    return this.offset === this.buffer.length;
  }
}

function lanesOf(entry) {
  return entry.chord ? entry.chord : [entry.lane];
}

function maskOf(entry) {
  return lanesOf(entry).reduce((mask, lane) => mask | (1 << lane), 0);
}

function entryFromMask(t, mask, len) {
  const lanes = [];
  for (let lane = 0; lane < 8; lane++) if (mask & (1 << lane)) lanes.push(lane);
  if (lanes.length === 0) fail(`chart note at ${t} has an empty lane mask`);
  const entry = { t, lane: lanes[0], len };
  if (lanes.length > 1) entry.chord = lanes;
  return entry;
}

function enumValue(list, value, label) {
  const index = list.indexOf(value);
  if (index < 0) fail(`unknown ${label} "${value}" (one of ${list.join(", ")})`);
  return index;
}

function enumName(list, index, label) {
  if (index >= list.length) fail(`unknown ${label} index ${index}`);
  return list[index];
}

export function encodeSongpack(songs, dailies = []) {
  const writer = new Writer();
  writer.u32(MAGIC);
  writer.u16(VERSION);
  writer.u16(songs.length);

  for (const song of songs) {
    writer.string(song.id);
    writer.string(song.title);
    writer.string(song.key);
    writer.f32(song.bpm);
    writer.u8(song.beatsPerBar);
    writer.u16(song.bars);

    writer.u8(song.sections.length);
    for (const section of song.sections) {
      writer.string(section.name);
      writer.u16(section.startBar);
      writer.u16(section.bars);
      writer.u8(enumValue(TERRAIN, section.terrain, "terrain"));
      writer.u8(section.gate ? 1 : 0);
    }

    writer.u8(song.musicians.length);
    for (const musician of song.musicians) {
      writer.string(musician.id);
      writer.u8(enumValue(ROLES, musician.role, "musician role"));
      writer.string(musician.stem ?? "");
      writer.u8(musician.wakeAtPhrase);
    }

    writer.u8(song.stems.length);
    for (const stem of song.stems) {
      writer.string(stem.name);
      writer.string(stem.file);
      writer.u16(stem.bars);
      writer.u8(stem.loop ? 1 : 0);
    }

    const lead = [...song.lead].sort((a, b) => a.t - b.t);
    writer.u16(lead.length);
    for (const note of lead) {
      writer.u16(note.t);
      writer.u16(note.len);
      writer.u8(note.pitch);
      writer.u8(note.phrase);
      writer.u8(note.accent ? 1 : 0);
    }

    writer.u8(LEVEL_ORDER.length);
    for (const levelName of LEVEL_ORDER) {
      const chart = song.charts[levelName];
      if (!chart) fail(`${song.id} is missing the ${levelName} chart`);
      writer.string(levelName);
      writer.u8(chart.lanes);
      writer.u16(chart.notes.length);
      for (const entry of chart.notes) {
        writer.u16(entry.t);
        writer.u8(maskOf(entry));
        writer.u16(entry.len);
      }
    }
  }

  // v2: precomputed daily rides (tools/daily.mjs), one per calendar date.
  writer.u16(dailies.length);
  for (const daily of dailies) {
    writer.string(daily.date);
    writer.u8(daily.songIndex);
    writer.u8(LEVEL_ORDER.length);
    for (const levelName of LEVEL_ORDER) {
      const chart = daily.charts[levelName];
      if (!chart) fail(`daily ${daily.date} is missing the ${levelName} chart`);
      writer.string(levelName);
      writer.u8(chart.lanes);
      writer.u16(chart.notes.length);
      for (const entry of chart.notes) {
        writer.u16(entry.t);
        writer.u8(maskOf(entry));
        writer.u16(entry.len);
      }
    }
  }

  return writer.finish();
}

export function decodeSongpackFile(buffer) {
  const reader = new Reader(buffer);
  if (reader.u32() !== MAGIC) fail("bad magic (not a Dawn Chorus song pack)");
  const version = reader.u16();
  if (version !== VERSION) fail(`version ${version} is not supported (want ${VERSION})`);
  const songCount = reader.u16();
  const songs = [];

  for (let s = 0; s < songCount; s++) {
    const song = {
      id: reader.string(),
      title: reader.string(),
      key: reader.string(),
      bpm: reader.f32(),
      beatsPerBar: reader.u8(),
      bars: reader.u16(),
      sections: [],
      musicians: [],
      stems: [],
      lead: [],
      charts: {},
    };

    const sectionCount = reader.u8();
    for (let i = 0; i < sectionCount; i++) {
      song.sections.push({
        name: reader.string(),
        startBar: reader.u16(),
        bars: reader.u16(),
        terrain: enumName(TERRAIN, reader.u8(), "terrain"),
        gate: reader.u8() !== 0,
      });
    }

    const musicianCount = reader.u8();
    for (let i = 0; i < musicianCount; i++) {
      song.musicians.push({
        id: reader.string(),
        role: enumName(ROLES, reader.u8(), "musician role"),
        stem: reader.string(),
        wakeAtPhrase: reader.u8(),
      });
    }

    const stemCount = reader.u8();
    for (let i = 0; i < stemCount; i++) {
      song.stems.push({
        name: reader.string(),
        file: reader.string(),
        bars: reader.u16(),
        loop: reader.u8() !== 0,
      });
    }

    const leadCount = reader.u16();
    for (let i = 0; i < leadCount; i++) {
      song.lead.push({
        t: reader.u16(),
        len: reader.u16(),
        pitch: reader.u8(),
        phrase: reader.u8(),
        accent: reader.u8() !== 0,
      });
    }

    const levelCount = reader.u8();
    for (let i = 0; i < levelCount; i++) {
      const name = reader.string();
      const lanes = reader.u8();
      const noteCount = reader.u16();
      const notes = [];
      for (let n = 0; n < noteCount; n++) {
        const t = reader.u16();
        const mask = reader.u8();
        const len = reader.u16();
        notes.push(entryFromMask(t, mask, len));
      }
      song.charts[name] = { lanes, notes };
    }

    songs.push(song);
  }

  const dailyCount = reader.u16();
  const dailies = [];
  for (let d = 0; d < dailyCount; d++) {
    const date = reader.string();
    const songIndex = reader.u8();
    const levelCount = reader.u8();
    const charts = {};
    for (let i = 0; i < levelCount; i++) {
      const name = reader.string();
      const lanes = reader.u8();
      const noteCount = reader.u16();
      const notes = [];
      for (let n = 0; n < noteCount; n++) {
        const t = reader.u16();
        const mask = reader.u8();
        const len = reader.u16();
        notes.push(entryFromMask(t, mask, len));
      }
      charts[name] = { lanes, notes };
    }
    dailies.push({ date, songIndex, charts });
  }

  if (!reader.done) fail(`${buffer.length - reader.offset} trailing bytes`);
  return { songs, dailies };
}

export function decodeSongpack(buffer) {
  return decodeSongpackFile(buffer).songs;
}
