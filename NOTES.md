# random notes

- ML stands for medialib
- the l(@"") function handles proper underscore placement between different versions.
- to find the callstack of a function w/o using a debugger, you can use
```objc
#import <execinfo.h>
#import <mach-o/dyld.h>

intptr_t slide = _dyld_get_image_vmaddr_slide(0);
NSLog(@"ASLR Slide Offset: 0x%lx\n", (unsigned long)slide);
void *callstack[128];
int frames = backtrace(callstack, 128);
char **symbols = backtrace_symbols(callstack, frames);
NSMutableString *callstackString = [NSMutableString stringWithFormat:@"uwu >_<"];
for (int i = 0; i < frames; i++) {
  [callstackString appendFormat:@"%s\n", symbols[i]];
}
NSLog(@"%@", callstackString);
```

## ReTube 1.4 notes (untested on a device when written)
- 720p: `TRStartHDJob` (innertube.x, started first thing in the 'player' endpoint) runs `TRHDRun` on a global queue: for spec 0 (android client, its own UA) then spec 1 (android VR client, UA
  `com.google.android.apps.youtube.vr.oculus/1.60.19 ...`, X-YouTube-Client-Name 28) it POSTs /player (`TRHDFetchPlayerSync`), `TRHDPick` takes the 720p `video/mp4` avc1 stream (30 fps before 60) and the AAC
  `audio/mp4` stream (itag 140 first) that have url + initRange + indexRange, `TRHDProbeURL` asks 2 bytes of each (200/206 needed), `TRMuxCreateRefreshing` (common/SABR/TRMuxer.m) builds the progressive MP4 plan
  (reads every fragment header; <= 1500 sidx refs) and serves it on 127.0.0.1; `TRHDMakeFormat` shapes an itag-22 entry like YouTube's itag 18 one. `TRFetchHDFormatsJSON` waits <= 15 s and the 'player' endpoint inserts it at
  the front of `streamingData.formats` (the `muxed` marker is removed there). The 360p entry stays behind it as the fallback.
- Link refresh: `TRMuxPlan refreshTrack:staleURL:` calls the refresh block (same client, same itags) on a non-200/206 range answer; max 20 refreshes per plan, 3 attempts per range.
- Skips: live, > 1500 s, off in settings / custom stream server / hd720 off, 3 failures in a row -> pause 5 min. Failure counts only when streams existed but probe/merge failed. Log prefix `hd:`, `mux:`.
- Unknowns: whether android / android VR adaptive links work without a PO token (the probe decides; `hd:` lines show the HTTP codes), whether the muxer output is accepted by the 12.11.6 player, whether the app picks the itag-22 entry.
- Related videos: `TRExtendRelatedSync` finds the last `continuationItemRenderer` token anywhere below `secondaryResults.secondaryResults` (signed-in answers nest it), follows it twice (blocking, on the bridge worker) and appends the items to `results`
  before `TRNormalizeResponse`; caps 90, dedup by videoId. Logs `related:` incl. why nothing was added.
- Tiles: v13fixes.x `TRBigTileIn` (cell or view -> `TRFindTileRow` finds the view with a thumbnail-shaped direct child -> `TRBigTile` enlarges it by up to 1.25 if the row is tall enough). Hooks: YTCompactVideoView, YTCompactSuggestedVideoCell,
  YTCompactVideoCell, YTSuggestedVideoCell (`sizeThatFits:` adds the height once, `gTRInSize`). Dump of the first 4 view trees (`tile #n (class)`).

## ReTube 1.5 notes (new base, untested on a device when written)
- Base is TubeReplacer 2.0.294. Merge method: `git merge-file` of upstream 2.0.294 (current), upstream 2.0.200 (base) and ReTube 1.4.1 (other) for innertube.x, playerservice.x, v13fixes.x, general.m, classicapp/classic.x, googleapp/Makefile. Files only ReTube changed (TRMuxer.*, crashreporter.x, general.x, preferences, icons, diag14.m, workflow, docs) were copied over; files only upstream changed were taken as they are.
- innertube.x conflicts resolved by keeping both sides: (1) upstream's share panel block + ReTube's Trending/home-feed block (a closing brace had to be added after the upstream block), (2) upstream's Music/Gaming post-processing + ReTube's `TRShuffleHomeVideos(TRExtendHomeFeed(norm))` line.
- Bundle filter (TubeReplacerGoogle.plist) now also lists com.google.ios.youtubemusic, youtubekids, youtubegaming. Upstream's Music support targets YouTube Music 1.10. 1.6 adds a separate path for Music 3.x (see below); ReMusic (the old standalone tweak) is not part of this package.
- Not compiled here: Logos files cannot be built on this machine (bracket balance and duplicate-definition checks only).


## 1.6: YouTube Music 3.47.4 (untested)
Why upstream's Music code does nothing on 3.47.4: it hooks the 10.x Apiary transport and builds the 1.10 tabbed layout (musicList/Narrow/WideVideoRenderer rows). 3.47.4 has no YTBaseApiaryService and only the `service:` transport selector, and its shelves are the newer musicCarouselShelfRenderer / musicTwoRowItemRenderer / musicResponsiveListItemRenderer family.
Design: hook the `service:` transport, `TRBridgeIntercept` -> `TRBridgeRun` -> `TRNewMusicRun`. The request body is decoded from the app's protobuf (browseId, params, continuation, query, videoId, playlistId, ...), only those keys go to music.youtube.com/youtubei/v1/<endpoint> as WEB_REMIX, and the JSON answer is encoded into the response class (`YTIBrowseResponse`, `YTISearchResponse`, `YTIWatchNextResponse`) with TRParseJSONInto.
Things that can go wrong, and where the log shows it:
- the hook never fires: no `music: transport call` lines. Then the app uses another path (e.g. gRPC / the valueHandler variant) and the `music: diag:` line says what exists.
- server refuses (HTTP 400/403): `music: ... failed body:` shows the first 400 bytes. The client version can be overridden with the `MusicClientVersion` plist key.
- the app does not draw the result: `bridge music <endpoint>: N field(s) set, M unknown key(s) dropped (top: ...)` and the in/out renderer summaries show which renderers the app's message could not hold.


## 1.7: YouTube 14.x sign-in (untested)
The upstream 14.x sign-in (2.0.294) answers `SSORPCService requestAuthAdviceReauthenticating:service:callback:` with the lite login address and turns `SSOConfiguration enableWebKit` off. If 14.44.3 asks for its sign-in address another way those hooks do nothing and the app loads Google's modern sign-in page (Next does nothing). 1.7 adds a second layer that does not depend on the method names: the web view's `loadRequest:` itself. If this still does not reach the lite login, the `diag:` lines in the log (`sign-in hooks without a method to attach to`, the method lists) say what 14.44.3 calls things, and `signin12: sign-in page ... -> lite login` appears when the swap fires.
