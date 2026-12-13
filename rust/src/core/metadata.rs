//! Turns each service's JSON into the unified models. Ported from the Dart
//! MetadataNormalizer and the per-service adapters.

use chrono::{DateTime, NaiveDate, NaiveDateTime};
use serde_json::Value;

use super::models::*;

fn s(v: &Value, path: &[&str]) -> Option<String> {
    get(v, path).and_then(|x| match x {
        Value::String(s) => Some(s.clone()),
        Value::Number(n) => Some(n.to_string()),
        _ => None,
    })
}

fn get<'a>(v: &'a Value, path: &[&str]) -> Option<&'a Value> {
    path.iter().try_fold(v, |v, k| match k.parse::<usize>() {
        Ok(i) if v.is_array() => v.get(i),
        _ => v.get(k),
    })
}

fn arr<'a>(v: &'a Value, path: &[&str]) -> &'a [Value] {
    get(v, path)
        .and_then(Value::as_array)
        .map(Vec::as_slice)
        .unwrap_or(&[])
}

fn i(v: &Value, path: &[&str]) -> Option<i64> {
    get(v, path).and_then(|x| x.as_i64().or_else(|| x.as_f64().map(|f| f as i64)))
}

fn strings(v: &Value, path: &[&str]) -> Vec<String> {
    arr(v, path)
        .iter()
        .filter_map(|x| x.as_str().map(str::to_string))
        .collect()
}

fn new_id() -> String {
    uuid::Uuid::new_v4().to_string()
}

/// Parses the date shapes the services send: RFC 3339, `YYYY-MM-DD`,
/// `YYYY-MM` and `YYYY` (Spotify's release-date precision).
pub fn parse_date_ms(raw: Option<&str>) -> Option<i64> {
    let raw = raw?.trim();
    if raw.is_empty() {
        return None;
    }
    if let Ok(d) = DateTime::parse_from_rfc3339(raw) {
        return Some(d.timestamp_millis());
    }
    if let Ok(d) = NaiveDateTime::parse_from_str(raw, "%Y-%m-%dT%H:%M:%S") {
        return Some(d.and_utc().timestamp_millis());
    }
    let padded = match raw.len() {
        4 => format!("{raw}-01-01"),
        7 => format!("{raw}-01"),
        _ => raw.to_string(),
    };
    NaiveDate::parse_from_str(&padded, "%Y-%m-%d")
        .ok()
        .map(|d| d.and_hms_opt(0, 0, 0).unwrap().and_utc().timestamp_millis())
}

fn first_image(v: &Value, path: &[&str]) -> Option<String> {
    arr(v, path).first().and_then(|x| s(x, &["url"]))
}

fn last_image(v: &Value, path: &[&str]) -> Option<String> {
    arr(v, path).last().and_then(|x| s(x, &["url"]))
}

// --- Spotify ----------------------------------------------------------------

pub fn spotify_track(json: &Value) -> Option<Track> {
    let source_id = s(json, &["id"])?;
    let album = json.get("album").unwrap_or(&Value::Null);
    let album_id = s(album, &["id"]).unwrap_or_default();
    Some(Track {
        id: new_id(),
        source_id,
        platform: Platform::Spotify,
        title: s(json, &["name"]).unwrap_or_default(),
        artists: arr(json, &["artists"])
            .iter()
            .map(|a| spotify_artist(a, false))
            .collect(),
        album: Album {
            id: album_id.clone(),
            source_id: album_id,
            platform: Platform::Spotify,
            title: s(album, &["name"]).unwrap_or_default(),
            cover_url: first_image(album, &["images"]).unwrap_or_default(),
            release_date_ms: parse_date_ms(s(album, &["release_date"]).as_deref()),
            tracks: vec![],
        },
        duration_ms: i(json, &["duration_ms"]).unwrap_or(0),
        genres: vec![],
        bitrate: 320,
        format: AudioFormat::Mp3,
        stream_url: None,
        audio_features: None,
    })
}

pub fn spotify_artist(json: &Value, with_details: bool) -> Artist {
    let id = s(json, &["id"]).unwrap_or_default();
    Artist {
        id: id.clone(),
        source_id: id,
        platform: Platform::Spotify,
        name: s(json, &["name"]).unwrap_or_default(),
        image_url: if with_details {
            first_image(json, &["images"])
        } else {
            None
        },
        genres: if with_details {
            strings(json, &["genres"])
        } else {
            vec![]
        },
    }
}

pub fn spotify_playlist(json: &Value) -> Option<Playlist> {
    let id = s(json, &["id"])?;
    Some(Playlist {
        id: id.clone(),
        source_id: id,
        platform: Platform::Spotify,
        name: s(json, &["name"]).unwrap_or_default(),
        description: s(json, &["description"]),
        cover_url: first_image(json, &["images"]).unwrap_or_else(|| PLACEHOLDER_COVER.into()),
        track_count: i(json, &["tracks", "total"]).unwrap_or(0),
        is_owner: s(json, &["owner", "id"]).as_deref() == Some("me"),
        collaborative: get(json, &["collaborative"])
            .and_then(Value::as_bool)
            .unwrap_or(false),
        last_modified_ms: None,
    })
}

pub fn spotify_album(json: &Value) -> Option<Album> {
    let id = s(json, &["id"])?;
    Some(Album {
        id: id.clone(),
        source_id: id,
        platform: Platform::Spotify,
        title: s(json, &["name"]).unwrap_or_default(),
        cover_url: first_image(json, &["images"]).unwrap_or_else(|| PLACEHOLDER_COVER.into()),
        release_date_ms: parse_date_ms(s(json, &["release_date"]).as_deref()),
        tracks: arr(json, &["tracks", "items"])
            .iter()
            .filter_map(spotify_track)
            .collect(),
    })
}

pub fn spotify_audio_features(json: &Value) -> Option<AudioFeatures> {
    let f = |k: &str| json.get(k).and_then(Value::as_f64);
    Some(AudioFeatures {
        danceability: f("danceability")?,
        energy: f("energy")?,
        valence: f("valence")?,
        acousticness: f("acousticness")?,
        tempo: f("tempo")?,
    })
}

// --- YouTube Music -----------------------------------------------------------

/// From a `/player` style `videoDetails` object.
pub fn ytm_video_details(details: &Value) -> Track {
    let video_id = s(details, &["videoId"]).unwrap_or_default();
    let title = s(details, &["title"]).unwrap_or_default();
    let channel = s(details, &["channelId"]).unwrap_or_default();
    Track {
        id: new_id(),
        source_id: video_id.clone(),
        platform: Platform::YoutubeMusic,
        title: title.clone(),
        artists: vec![Artist {
            id: channel.clone(),
            source_id: channel,
            platform: Platform::YoutubeMusic,
            name: s(details, &["author"]).unwrap_or_default(),
            image_url: None,
            genres: vec![],
        }],
        album: Album {
            id: video_id.clone(),
            source_id: video_id,
            platform: Platform::YoutubeMusic,
            title,
            cover_url: last_image(details, &["thumbnail", "thumbnails"])
                .or_else(|| last_image(details, &["thumbnails"]))
                .unwrap_or_default(),
            release_date_ms: parse_date_ms(s(details, &["uploadDate"]).as_deref()),
            tracks: vec![],
        },
        duration_ms: parse_duration_ms(&s(details, &["lengthSeconds"]).unwrap_or_default()),
        genres: vec![],
        bitrate: 320,
        format: AudioFormat::Mp4,
        stream_url: None,
        audio_features: None,
    }
}

/// "215" seconds, or "3:35" / "1:02:03" clock text.
pub fn parse_duration_ms(raw: &str) -> i64 {
    let parts: Vec<i64> = raw
        .trim()
        .split(':')
        .map(|p| p.trim().parse::<i64>().unwrap_or(0))
        .collect();
    parts.iter().fold(0, |acc, p| acc * 60 + p) * 1000
}

fn ytm_text(v: &Value, key: &str) -> Option<String> {
    s(v, &[key, "simpleText"]).or_else(|| s(v, &[key, "runs", "0", "text"]))
}

fn ytm_browse_items(resp: &Value) -> Vec<&Value> {
    arr(
        resp,
        &[
            "contents",
            "singleColumnBrowseResultsRenderer",
            "tabs",
            "0",
            "tabRenderer",
            "content",
            "sectionListRenderer",
            "contents",
        ],
    )
    .iter()
    .flat_map(|section| {
        get(section, &["musicPlaylistShelfRenderer", "contents"])
            .or_else(|| get(section, &["musicShelfRenderer", "contents"]))
            .and_then(Value::as_array)
            .map(|v| v.iter().collect::<Vec<_>>())
            .unwrap_or_default()
    })
    .collect()
}

pub fn ytm_playlists(resp: &Value) -> Vec<Playlist> {
    ytm_browse_items(resp)
        .into_iter()
        .filter_map(|item| {
            item.get("musicPlaylistRenderer")
                .or_else(|| item.get("musicTwoRowItemRenderer"))
        })
        .map(|p| {
            let id = s(p, &["playlistId"]).unwrap_or_default();
            Playlist {
                id: id.clone(),
                source_id: id,
                platform: Platform::YoutubeMusic,
                name: ytm_text(p, "title").unwrap_or_default(),
                description: s(p, &["description", "simpleText"]),
                cover_url: s(p, &["thumbnails", "0", "url"])
                    .unwrap_or_else(|| PLACEHOLDER_COVER.into()),
                track_count: s(p, &["itemCount"])
                    .and_then(|c| c.replace(',', "").parse().ok())
                    .unwrap_or(0),
                is_owner: true,
                collaborative: false,
                last_modified_ms: None,
            }
        })
        .collect()
}

pub fn ytm_playlist_tracks(resp: &Value) -> Vec<Track> {
    ytm_browse_items(resp)
        .into_iter()
        .filter_map(|item| {
            item.get("musicPlaylistRenderer")
                .or_else(|| item.get("musicTwoRowItemRenderer"))
        })
        .map(|t| {
            ytm_video_details(&serde_json::json!({
                "videoId": s(t, &["videoId"]).unwrap_or_default(),
                "title": ytm_text(t, "title").unwrap_or_default(),
                "author": ytm_text(t, "artist").unwrap_or_default(),
                "channelId": s(t, &["artistId"]).unwrap_or_default(),
                "lengthSeconds": s(t, &["duration", "simpleText"]).unwrap_or_else(|| "0".into()),
                "thumbnails": get(t, &["thumbnails"]).cloned().unwrap_or(Value::Array(vec![])),
            }))
        })
        .collect()
}

fn ytm_search_rows(resp: &Value) -> impl Iterator<Item = (&Value, &Value)> {
    arr(resp, &["contents", "sectionListRenderer", "contents"])
        .iter()
        .filter_map(|section| {
            get(section, &["musicShelfRenderer", "contents"]).and_then(Value::as_array)
        })
        .flatten()
        .filter_map(|item| {
            item.get("musicResponsiveListItemRenderer")
                .map(|r| (item, r))
        })
}

fn flex_text(renderer: &Value, col: usize) -> Option<String> {
    let c = col.to_string();
    s(
        renderer,
        &[
            "flexColumns",
            &c,
            "musicResponsiveListItemFlexColumnRenderer",
            "text",
            "runs",
            "0",
            "text",
        ],
    )
}

pub fn ytm_search(resp: &Value, limit: usize) -> Vec<Track> {
    let mut out = Vec::new();
    for (item, r) in ytm_search_rows(resp) {
        let Some(title) = flex_text(r, 0).filter(|t| !t.is_empty()) else {
            continue;
        };
        let artist = flex_text(r, 1).unwrap_or_default();
        let video_id = s(item, &["videoId"])
            .or_else(|| s(r, &["playlistItemData", "videoId"]))
            .unwrap_or_default();
        let cover = last_image(
            item,
            &[
                "thumbnail",
                "musicThumbnailRenderer",
                "thumbnail",
                "thumbnails",
            ],
        )
        .or_else(|| {
            last_image(
                r,
                &[
                    "thumbnail",
                    "musicThumbnailRenderer",
                    "thumbnail",
                    "thumbnails",
                ],
            )
        })
        .unwrap_or_else(|| PLACEHOLDER_COVER.into());
        let (aid, aname) = if artist.is_empty() {
            ("unknown".to_string(), "Unknown Artist".to_string())
        } else {
            (artist.clone(), artist)
        };
        out.push(Track {
            id: new_id(),
            source_id: video_id.clone(),
            platform: Platform::YoutubeMusic,
            title: title.clone(),
            artists: vec![Artist {
                id: aid.clone(),
                source_id: aid,
                platform: Platform::YoutubeMusic,
                name: aname,
                image_url: None,
                genres: vec![],
            }],
            album: Album {
                id: video_id.clone(),
                source_id: video_id,
                platform: Platform::YoutubeMusic,
                title,
                cover_url: cover,
                release_date_ms: None,
                tracks: vec![],
            },
            duration_ms: 0,
            genres: vec![],
            bitrate: 320,
            format: AudioFormat::Mp4,
            stream_url: None,
            audio_features: None,
        });
        if out.len() >= limit {
            break;
        }
    }
    out
}

pub fn ytm_suggestions(resp: &Value, limit: usize) -> Vec<String> {
    ytm_search_rows(resp)
        .filter_map(|(_, r)| flex_text(r, 0).filter(|t| !t.is_empty()))
        .take(limit)
        .collect()
}

/// Picks the best HIGH/MEDIUM audio-only format from a `/player` response.
pub fn ytm_stream(resp: &Value, now_ms: i64) -> Option<StreamConfig> {
    let formats = get(resp, &["streamingData", "formats"])
        .and_then(Value::as_array)
        .filter(|a| !a.is_empty())
        .or_else(|| get(resp, &["streamingData", "adaptiveFormats"]).and_then(Value::as_array))?;
    let mut audio: Vec<&Value> = formats
        .iter()
        .filter(|f| s(f, &["mimeType"]).is_some_and(|m| m.starts_with("audio/")))
        .filter(|f| {
            matches!(
                s(f, &["audioQuality"]).as_deref(),
                Some("HIGH" | "MEDIUM" | "AUDIO_QUALITY_HIGH" | "AUDIO_QUALITY_MEDIUM")
            )
        })
        .filter(|f| s(f, &["url"]).is_some())
        .collect();
    audio.sort_by_key(|f| std::cmp::Reverse(i(f, &["bitrate"]).unwrap_or(0)));
    let best = audio.first()?;
    let mime = s(best, &["mimeType"]).unwrap_or_default();
    let format = if mime.contains("mp4") {
        AudioFormat::Mp4
    } else {
        AudioFormat::Aac
    };
    let bits = i(best, &["bitrate"]).unwrap_or(256_000);
    // The API reports bit/s; the app works in kbit/s.
    let kbps = if bits > 10_000 {
        (bits / 1000) as i32
    } else {
        bits as i32
    };
    Some(StreamConfig {
        url: s(best, &["url"])?,
        bitrate: kbps,
        format: format.name().into(),
        expires_at_ms: now_ms + 3_600_000,
        streams: audio
            .iter()
            .filter_map(|f| {
                let b = i(f, &["bitrate"]).unwrap_or(0);
                Some(StreamOption {
                    url: s(f, &["url"])?,
                    bitrate: if b > 10_000 {
                        (b / 1000) as i32
                    } else {
                        b as i32
                    },
                    format: if s(f, &["mimeType"]).unwrap_or_default().contains("mp4") {
                        "mp4".into()
                    } else {
                        "aac".into()
                    },
                    mime_type: s(f, &["mimeType"]),
                })
            })
            .collect(),
    })
}

// --- Apple Music ------------------------------------------------------------

pub fn apple_artwork(url: Option<String>, size: u32) -> Option<String> {
    url.map(|u| {
        u.replace("{w}x{h}", &format!("{size}x{size}"))
            .replace("{w}", &size.to_string())
            .replace("{h}", &size.to_string())
    })
}

pub fn apple_song(item: &Value) -> Option<Track> {
    let source_id = s(item, &["id"])?;
    let a = item.get("attributes").unwrap_or(&Value::Null);
    let artist = s(a, &["artistName"]).unwrap_or_default();
    let album = s(a, &["albumName"]).unwrap_or_default();
    Some(Track {
        id: new_id(),
        source_id,
        platform: Platform::AppleMusic,
        title: s(a, &["name"]).unwrap_or_default(),
        artists: vec![Artist {
            id: artist.clone(),
            source_id: artist.clone(),
            platform: Platform::AppleMusic,
            name: artist,
            image_url: None,
            genres: vec![],
        }],
        album: Album {
            id: album.clone(),
            source_id: album.clone(),
            platform: Platform::AppleMusic,
            title: album,
            cover_url: apple_artwork(s(a, &["artwork", "url"]), 300).unwrap_or_default(),
            release_date_ms: parse_date_ms(s(a, &["releaseDate"]).as_deref()),
            tracks: vec![],
        },
        duration_ms: i(a, &["durationInMillis"]).unwrap_or(0),
        genres: strings(a, &["genreNames"]),
        bitrate: 256,
        format: AudioFormat::Aac,
        stream_url: None,
        audio_features: None,
    })
}

pub fn apple_playlist(item: &Value) -> Option<Playlist> {
    let id = s(item, &["id"])?;
    let a = item.get("attributes").unwrap_or(&Value::Null);
    Some(Playlist {
        id: id.clone(),
        source_id: id,
        platform: Platform::AppleMusic,
        name: s(a, &["name"]).unwrap_or_default(),
        description: s(a, &["description", "standard"]),
        cover_url: apple_artwork(s(a, &["artwork", "url"]), 300)
            .unwrap_or_else(|| PLACEHOLDER_COVER.into()),
        track_count: i(a, &["trackCount"]).unwrap_or(0),
        is_owner: true,
        collaborative: false,
        last_modified_ms: parse_date_ms(s(a, &["lastModifiedDate"]).as_deref()),
    })
}

pub fn apple_album(item: &Value) -> Option<Album> {
    let id = s(item, &["id"])?;
    let a = item.get("attributes").unwrap_or(&Value::Null);
    Some(Album {
        id: id.clone(),
        source_id: id,
        platform: Platform::AppleMusic,
        title: s(a, &["name"]).unwrap_or_default(),
        cover_url: apple_artwork(s(a, &["artwork", "url"]), 300).unwrap_or_default(),
        release_date_ms: parse_date_ms(s(a, &["releaseDate"]).as_deref()),
        tracks: vec![],
    })
}

pub fn apple_data(resp: &Value) -> &[Value] {
    arr(resp, &["data"])
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn spotify_track_normalises() {
        let t = spotify_track(&json!({
            "id": "3n3Ppam7vgaVa1iaRUc9Lp", "name": "Mr. Brightside", "duration_ms": 222075,
            "artists": [{ "id": "0C0XlULifJtAgn6ZNCW2eu", "name": "The Killers" }],
            "album": { "id": "4OHNH3sDzIxnmUADXzv2kT", "name": "Hot Fuss",
                       "images": [{ "url": "https://i.scdn.co/a.jpg" }, { "url": "https://i.scdn.co/b.jpg" }],
                       "release_date": "2004" }
        }))
        .unwrap();
        assert_eq!(t.title, "Mr. Brightside");
        assert_eq!(t.artists[0].name, "The Killers");
        assert_eq!(t.album.cover_url, "https://i.scdn.co/a.jpg");
        assert_eq!(t.album.release_date_ms, Some(1_072_915_200_000));
        assert_eq!(t.duration_ms, 222_075);
        assert_eq!(t.format, AudioFormat::Mp3);
        assert_eq!(t.id.len(), 36);
        assert!(spotify_track(&json!({ "name": "no id" })).is_none());
    }

    #[test]
    fn spotify_playlist_and_album() {
        let p = spotify_playlist(&json!({ "id": "p1", "name": "Mix", "images": [], "tracks": { "total": 12 }, "owner": { "id": "me" } })).unwrap();
        assert_eq!(
            (
                p.cover_url.as_str(),
                p.track_count,
                p.is_owner,
                p.collaborative
            ),
            (PLACEHOLDER_COVER, 12, true, false)
        );
        let a = spotify_album(
            &json!({ "id": "a1", "name": "LP", "release_date": "2020-05-01",
            "tracks": { "items": [{ "id": "t1", "name": "One", "artists": [] }] } }),
        )
        .unwrap();
        assert_eq!(a.tracks.len(), 1);
    }

    #[test]
    fn dates() {
        assert_eq!(parse_date_ms(Some("1970-01-02")), Some(86_400_000));
        assert_eq!(parse_date_ms(Some("1970-02")), Some(31 * 86_400_000));
        assert_eq!(
            parse_date_ms(Some("2024-01-01T00:00:00Z")),
            Some(1_704_067_200_000)
        );
        assert_eq!(parse_date_ms(Some("")), None);
        assert_eq!(parse_date_ms(Some("soon")), None);
        assert_eq!(parse_date_ms(None), None);
    }

    #[test]
    fn durations() {
        assert_eq!(parse_duration_ms("215"), 215_000);
        assert_eq!(parse_duration_ms("3:35"), 215_000);
        assert_eq!(parse_duration_ms("1:02:03"), 3_723_000);
        assert_eq!(parse_duration_ms("?"), 0);
    }

    #[test]
    fn ytm_search_parses_shelves() {
        let resp = json!({ "contents": { "sectionListRenderer": { "contents": [
            { "musicShelfRenderer": { "contents": [
                { "videoId": "v1", "musicResponsiveListItemRenderer": { "flexColumns": [
                    { "musicResponsiveListItemFlexColumnRenderer": { "text": { "runs": [{ "text": "Song" }] } } },
                    { "musicResponsiveListItemFlexColumnRenderer": { "text": { "runs": [{ "text": "Band" }] } } }
                ] } },
                { "musicResponsiveListItemRenderer": { "flexColumns": [
                    { "musicResponsiveListItemFlexColumnRenderer": { "text": { "runs": [{ "text": "Other" }] } } }
                ] } }
            ] } },
            { "itemSectionRenderer": {} }
        ] } } });
        let t = ytm_search(&resp, 10);
        assert_eq!(t.len(), 2);
        assert_eq!(
            (t[0].source_id.as_str(), t[0].artists[0].name.as_str()),
            ("v1", "Band")
        );
        assert_eq!(t[1].artists[0].name, "Unknown Artist");
        assert_eq!(ytm_search(&resp, 1).len(), 1);
        assert_eq!(ytm_suggestions(&resp, 5), vec!["Song", "Other"]);
    }

    #[test]
    fn ytm_stream_picks_best_audio() {
        let resp = json!({ "streamingData": { "adaptiveFormats": [
            { "mimeType": "video/mp4", "url": "https://v", "bitrate": 900000, "audioQuality": "HIGH" },
            { "mimeType": "audio/mp4; codecs=\"mp4a.40.2\"", "url": "https://a1", "bitrate": 130000, "audioQuality": "AUDIO_QUALITY_MEDIUM" },
            { "mimeType": "audio/webm", "url": "https://a2", "bitrate": 160000, "audioQuality": "AUDIO_QUALITY_HIGH" },
            { "mimeType": "audio/webm", "url": "https://a3", "bitrate": 50000, "audioQuality": "AUDIO_QUALITY_LOW" }
        ] } });
        let s = ytm_stream(&resp, 0).unwrap();
        assert_eq!(
            (s.url.as_str(), s.bitrate, s.format.as_str()),
            ("https://a2", 160, "aac")
        );
        assert_eq!(s.streams.len(), 2);
        assert_eq!(s.expires_at_ms, 3_600_000);
        assert!(ytm_stream(&json!({}), 0).is_none());
    }

    #[test]
    fn apple_song_normalises() {
        let t = apple_song(&json!({ "id": "i.1", "attributes": {
            "name": "Song", "artistName": "Artist", "albumName": "Album", "durationInMillis": 200000,
            "genreNames": ["Pop"], "releaseDate": "2021-03-04", "artwork": { "url": "https://x/{w}x{h}bb.jpg" } } })).unwrap();
        assert_eq!(t.album.cover_url, "https://x/300x300bb.jpg");
        assert_eq!(
            (t.bitrate, t.format, t.genres.clone()),
            (256, AudioFormat::Aac, vec!["Pop".to_string()])
        );
    }

    #[test]
    fn ytm_playlists_parse() {
        let resp = json!({ "contents": { "singleColumnBrowseResultsRenderer": { "tabs": [{ "tabRenderer": { "content": {
            "sectionListRenderer": { "contents": [{ "musicShelfRenderer": { "contents": [
                { "musicTwoRowItemRenderer": { "playlistId": "PL1", "title": { "runs": [{ "text": "Liked" }] }, "itemCount": "1,204" } },
                { "somethingElse": {} }
            ] } }] } } } }] } } });
        let p = ytm_playlists(&resp);
        assert_eq!(p.len(), 1);
        assert_eq!((p[0].name.as_str(), p[0].track_count), ("Liked", 1204));
    }
}
