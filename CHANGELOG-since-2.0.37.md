# ReTube 1.7
- YouTube 14.x: `signin12.x` swaps a first-load request for Google's normal sign-in page (accounts.google.com ServiceLogin / signin / o/oauth2 / AccountChooser, no body, no `WebLiteSignIn`) for the lite login, in UIWebView and WKWebView (`TRLiteLoginRequest`, groups TRLiteWebUI / TRLiteWebWK, installed when SSOSignInViewController or SSORPCService exists).
- Account chooser: empty list -> "Continue / Use your main account" button that sets `tubereplacer_account_selected=None` and goes on directly; plain fallback page when `account_selector.html` cannot be read; the template's `selectAccount` skips the extra request for "None".
- diag14.m: `diag: sign-in hooks without a method to attach to: ...` and the method lists of SSORPCService / SSOSignInViewController / SSOOAuth2SignIn.

# ReTube 1.6
- YouTube Music 3.x (3.47.4): new transport hook `tr_v15` on `YTBaseInnerTubeService performHTTPRequest:service:withIdentity:dataBlock:errorBlock:retryEnabled:nilIdentityIsSignedOut:`, routed to the existing bridge. `TRIsNewMusic()` = Music bundle, no `YTBaseApiaryService`, `YTIMusicCarouselShelfRenderer` present; the 1.10 code (`TRMusicBrowse`, `TRMusicPostProcess`) is only used when that is false.
- browse / search / next / get_search_suggestions of the 3.x app are posted to music.youtube.com (`TRPostMusic`: WEB_REMIX context with a date-based clientVersion, cookie + SAPISIDHASH for the music origin when signed in, `SOCS=CAI` when not) and the JSON (formatted strings turned into runs) is encoded straight into the app's response class by the existing schema-reflection encoder. `guide` is answered empty. Player, like, playlist edit etc. keep using the existing YouTube paths.
- Logging: `music: app asks`, `music: POST`, `music: ... answered http=`, renderer summaries (`raw` / `in` / `out`), unknown-key counts, and one `music: diag:` line at launch (classes present/missing, whether the `service:` transport exists).

# ReTube 1.5
- New base: TubeReplacer 2.0.294 (was 2.0.200), merged with ReTube 1.4.1's changes by a three-way merge (two overlaps, both kept: the share panel + Trending tab blocks, and the Music/Gaming post-processing + home-feed shuffle).
- From upstream: signout.x, YouTube Music / Kids / Gaming (filter + bridge code), YouTube 14.x in isSupportedVersion, signed-in player retry (TRFetchPlayerEx), newer signin.x / signin12.x / keychainfallback.x / plusme.x / channelheader.x / resumables.x.
- Kept from ReTube: package id com.retube.lol, name and icons, 720p merge code (off by default), more suggested videos (signed-in fix), tile hooks + dump, diag14.m, TRMuxer link refresh, settings switches, the GitHub build workflow.

# ReTube 1.4.1
- YouTube 14.x passes isSupportedVersion() (no "not supported" popup); new diag14.m logs `diag: YouTube <ver> ... N of M classes missing: ...` at launch. 720p default off (EnableHD must be on).

# ReTube 1.4 (on top of 1.3)
- 720p reworked: the iPhone-client HLS list is gone (YouTube answers `hls=no`), so the 720p H.264 video-only + AAC audio-only streams of the android client (fallback: android VR client) are merged locally by TRMuxer into one MP4 (itag 22 entry next to the 360p one). Links are probed first; TRMuxCreateRefreshing re-fetches the player response and swaps in new links when YouTube answers 403 mid-playback. Videos over 25 minutes and live streams are skipped. Failures count (3 in a row pause HD for 5 min).
- Suggested videos: the "more" token is searched in the whole list (signed-in answers wrap it), extra items are appended to the same list; log line when no token is found.
- Tiles: also hooks YTCompactSuggestedVideoCell / YTCompactVideoCell / YTSuggestedVideoCell (layoutSubviews + sizeThatFits, outermost call only); finds the picture anywhere below the cell; dumps the first 4 view trees to the log.

# ReTube 1.3 (on top of TubeReplacer 2.0.73 + ReTube 1.2)
- (HLS 720p, replaced in 1.4.)
- Suggested videos: two continuation pages of the watch-next list are followed (cap 40 -> 90, duplicates removed).
- Suggested-video tiles ~25% larger when the row has room (YTCompactVideoView), settings switch BigTiles; layout dump of the first rows in the log.

# TubeReplacer changelog since 2.0.37 (2.0.38 → 2.0.73)

## YouTube 12.x
- 2.0.38–2.0.39  First InnerTube bridge for 12.x (YTBaseInnerTubeService transport); fixed launch crash (missing NSURLConnection requestWithRequest:).
- 2.0.40–2.0.47  12.x /next response class; web-cookie sign-in (SSOLoginScopedAuthorization / SSOOAuth2SignIn pointed at the web login); identity-based auth in the bridge; sign-in callback ordering fix; sign-in tracing.
- 2.0.48–2.0.52  accounts_list answered locally from the signed-in account (no more empty-list crash), correct item-section level, self-check of the generated response.
- 2.0.53 + follow-ups  Channel tab crash fixed, Channels tab, community posts as text, mix playlists via /next, inline channel tab contents (tabs no longer spin), channel header/subscribe buttons/grid flattening/timestamps.

## YouTube 11.x
- 2.0.56  Real subscribe/like forwarding to YouTube, like button in /next, drop empty channel tabs.
- 2.0.62  11.10.9 launch crash fixed (+[NSURLConnection userAgent] missing).
- Sign-in on 11.10.9 / 11.19.7 fixed: setParameters/completionHandler crashes, user profile supplied to the sign-in handler, sign-in callback looked up late (it was nil), identity saved (2.0.67).
- 2.0.68–2.0.69  accounts_list answered locally / returns an error instead of an empty list (crash after sign-in and on the Accounts tab).
- Playlist thumbnails (thumbnailRenderer) on compact playlists (2.0.63).
- 2.0.70–2.0.72  Signed-in auth captured through SSOIdentityPrivate (fixes "error fetching channel list" and anonymous requests); account name/photo loaded from the web account menu.

## YouTube 13.x
- 2.0.57  First-pass 13.x support: channel header layout, banners, button width.
- 2.0.58  Header avatar below banner, theme-coloured subscribe button, title fix, duration overlay.
- 2.0.59  Schema reflection for Google's GPB runtime (dataType/fieldType/enum names).
- 2.0.60–2.0.61  /next uses slimVideoMetadataRenderer (title, subtitle, owner, like/dislike); correct like/dislike icon types.

## Home feed
- Signed-out home feed now shows the curated trending playlist (VLPLbgMm37FwiYk, honours the TrendingBrowseId preference) instead of searching "trending"; search kept as last resort (2.0.70–2.0.71).

## Comments (11.x / 13.x apps that have the comment cells)
- Comments loaded in /next from the web's comment threads (first page + continuation).
- Comments header with count and "Add a public comment…" box; posting works and the new comment appears (uses the real comment returned by YouTube).
- Replies: first replies of the first threads shown inline.
- Like/dislike buttons no longer drawn as liked (vote status sent as INDIFFERENT).
- Fixed a memory blow-up (jetsam) caused by scanning the whole response per comment.
- Skipped on 2.9.3 / 10.x (older comment system) and 2.3.1 (no InnerTube comments).

## Classic / old apps
- Classic YouTube on iOS 5.1.1: object-subscripting polyfill (fixes crash).
- 2.0.37 and earlier work (≤2.2.0 /next, NSURL refs) unchanged.

## Channels / UI
- Classic (non-"newer") subscribe button style on v11+.

## Known gaps
- "View all replies" tap, comment liking/disliking, reply styling.
- Captions/HD on 2.1.0+, upload on 12.x, validation of v10/v13 channel behaviour.
