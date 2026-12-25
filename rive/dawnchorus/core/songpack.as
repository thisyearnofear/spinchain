// Reader for music/songs.bin (contract 3.2, layout in
// docs/handoffs/lead-to-core-music-tools-songs-bin.md). Tools writes the blob;
// this module owns how its bytes are read. Music may import it too.

import { Context } from "rive/host";
import { BinaryReader } from "rive/binary_reader";

export class Section {
    name: string = "";
    startBar: i32 = 0;
    bars: i32 = 0;
    terrain: i32 = 0;
    gate: bool = false;
}

export class Musician {
    id: string = "";
    role: i32 = 0;
    stem: string = "";
    wakeAtPhrase: i32 = 0;
}

export class Stem {
    name: string = "";
    file: string = "";
    bars: i32 = 0;
    loop: bool = false;
}

export class LeadNote {
    t: i32 = 0;
    len: i32 = 0;
    pitch: i32 = 0;
    phrase: i32 = 0;
    accent: bool = false;
}

export class ChartNote {
    t: i32 = 0;
    len: i32 = 0;
    laneMask: i32 = 0;
}

export class Chart {
    name: string = "";
    lanes: i32 = 0;
    notes: Array<ChartNote> = [];

    laneCount(): i32 {
        let count = 0;
        for (let i = 0; i < this.notes.length; i++) {
            let mask = this.notes[i].laneMask;
            for (let lane = 0; lane < 8; lane++) {
                if ((mask & (1 << lane)) != 0) {
                    count++;
                }
            }
        }
        return count;
    }
}

export class Song {
    id: string = "";
    title: string = "";
    key: string = "";
    bpm: f64 = 120;
    beatsPerBar: i32 = 4;
    bars: i32 = 0;
    sections: Array<Section> = [];
    musicians: Array<Musician> = [];
    stems: Array<Stem> = [];
    lead: Array<LeadNote> = [];
    charts: Array<Chart> = [];

    seconds(): f64 {
        return (this.bars * this.beatsPerBar * 60) / this.bpm;
    }

    totalTicks(): i32 {
        return this.bars * this.beatsPerBar * 12;
    }

    chart(name: string): Chart? {
        for (let i = 0; i < this.charts.length; i++) {
            if (this.charts[i].name == name) {
                return this.charts[i];
            }
        }
        return null;
    }

    // Level: 0 cruise, 1 rhythm, 2 virtuoso (the view model's `level`).
    chartForLevel(level: i32): Chart? {
        if (level <= 0) {
            return this.chart("cruise");
        }
        if (level == 1) {
            return this.chart("rhythm");
        }
        return this.chart("virtuoso");
    }

    sectionIndexAt(bar: i32): i32 {
        for (let i = 0; i < this.sections.length; i++) {
            let section = this.sections[i];
            if (bar >= section.startBar && bar < section.startBar + section.bars) {
                return i;
            }
        }
        return this.sections.length > 0 ? this.sections.length - 1 : -1;
    }
}

function readText(reader: BinaryReader): string {
    return reader.readString(reader.readVarUint32());
}

// A precomputed daily ride (songs.bin v2): a date, the route it derives from
// and one chart per level. Core picks the entry matching today's date.
export class DailyEntry {
    date: string = "";
    songIndex: i32 = 0;
    charts: Array<Chart> = [];

    chart(name: string): Chart? {
        for (let i = 0; i < this.charts.length; i++) {
            if (this.charts[i].name == name) {
                return this.charts[i];
            }
        }
        return null;
    }

    // Level: 0 cruise, 1 rhythm, 2 virtuoso (the view model's `level`).
    chartForLevel(level: i32): Chart? {
        if (level <= 0) {
            return this.chart("cruise");
        }
        if (level == 1) {
            return this.chart("rhythm");
        }
        return this.chart("virtuoso");
    }
}

export class SongPack {
    songs: Array<Song> = [];
    dailies: Array<DailyEntry> = [];
    loaded: bool = false;

    load(context: Context): bool {
        let blob = context.blob("songs");
        if (blob == null) {
            context.log("songpack: no songs blob");
            return false;
        }
        let reader = new BinaryReader(blob!.toArrayBuffer());
        let magic = reader.readUint32();
        if (magic != <u32>826495812) {
            context.log("songpack: bad magic");
            return false;
        }
        let version = reader.readUint16();
        if (version != 1 && version != 2) {
            context.log("songpack: unsupported version " + (<i32>version).toString());
            return false;
        }
        let count = <i32>reader.readUint16();
        for (let i = 0; i < count; i++) {
            let song = new Song();
            song.id = readText(reader);
            song.title = readText(reader);
            song.key = readText(reader);
            song.bpm = <f64>reader.readFloat32();
            song.beatsPerBar = <i32>reader.readByte();
            song.bars = <i32>reader.readUint16();

            let sectionCount = <i32>reader.readByte();
            for (let s = 0; s < sectionCount; s++) {
                let section = new Section();
                section.name = readText(reader);
                section.startBar = <i32>reader.readUint16();
                section.bars = <i32>reader.readUint16();
                section.terrain = <i32>reader.readByte();
                section.gate = reader.readByte() != 0;
                song.sections.push(section);
            }

            let musicianCount = <i32>reader.readByte();
            for (let m = 0; m < musicianCount; m++) {
                let musician = new Musician();
                musician.id = readText(reader);
                musician.role = <i32>reader.readByte();
                musician.stem = readText(reader);
                musician.wakeAtPhrase = <i32>reader.readByte();
                song.musicians.push(musician);
            }

            let stemCount = <i32>reader.readByte();
            for (let s = 0; s < stemCount; s++) {
                let stem = new Stem();
                stem.name = readText(reader);
                stem.file = readText(reader);
                stem.bars = <i32>reader.readUint16();
                stem.loop = reader.readByte() != 0;
                song.stems.push(stem);
            }

            let leadCount = <i32>reader.readUint16();
            for (let n = 0; n < leadCount; n++) {
                let note = new LeadNote();
                note.t = <i32>reader.readUint16();
                note.len = <i32>reader.readUint16();
                note.pitch = <i32>reader.readByte();
                note.phrase = <i32>reader.readByte();
                note.accent = reader.readByte() != 0;
                song.lead.push(note);
            }

            let levelCount = <i32>reader.readByte();
            for (let l = 0; l < levelCount; l++) {
                let chart = new Chart();
                chart.name = readText(reader);
                chart.lanes = <i32>reader.readByte();
                let noteCount = <i32>reader.readUint16();
                for (let n = 0; n < noteCount; n++) {
                    let note = new ChartNote();
                    note.t = <i32>reader.readUint16();
                    note.laneMask = <i32>reader.readByte();
                    note.len = <i32>reader.readUint16();
                    chart.notes.push(note);
                }
                song.charts.push(chart);
            }

            this.songs.push(song);
        }
        if (version >= 2) {
            let dailyCount = <i32>reader.readUint16();
            for (let d = 0; d < dailyCount; d++) {
                let entry = new DailyEntry();
                entry.date = readText(reader);
                entry.songIndex = <i32>reader.readByte();
                let dailyLevels = <i32>reader.readByte();
                for (let l = 0; l < dailyLevels; l++) {
                    let chart = new Chart();
                    chart.name = readText(reader);
                    chart.lanes = <i32>reader.readByte();
                    let noteCount = <i32>reader.readUint16();
                    for (let n = 0; n < noteCount; n++) {
                        let note = new ChartNote();
                        note.t = <i32>reader.readUint16();
                        note.laneMask = <i32>reader.readByte();
                        note.len = <i32>reader.readUint16();
                        chart.notes.push(note);
                    }
                    entry.charts.push(chart);
                }
                this.dailies.push(entry);
            }
        }
        if (reader.didOverflow) {
            context.log("songpack: blob overflow");
            return false;
        }
        this.loaded = this.songs.length > 0;
        return this.loaded;
    }

    dailyFor(date: string): DailyEntry? {
        for (let i = 0; i < this.dailies.length; i++) {
            if (this.dailies[i].date == date) {
                return this.dailies[i];
            }
        }
        return null;
    }

    find(id: string): Song? {
        for (let i = 0; i < this.songs.length; i++) {
            if (this.songs[i].id == id) {
                return this.songs[i];
            }
        }
        return null;
    }

    first(): Song? {
        return this.songs.length > 0 ? this.songs[0] : null;
    }
}
