// Reader for songs.bin, the one blob Core and Music share (contract 3.2).
// Tools writes the blob; this module owns the layout of its bytes.
export class SongPack {
    songCount: i32 = 0;
}
