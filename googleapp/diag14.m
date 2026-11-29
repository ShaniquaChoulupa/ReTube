// diag14.m
// ReTube 1.4.1: one line in the log (at app start) saying which app, which iOS and which of the classes ReTube hooks are
// missing from this YouTube version. Written for YouTube 14.x, which ReTube was not written for.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

__attribute__((constructor)) static void TRDiagInit(void) {
    @autoreleasepool {
        @try {
            NSDictionary *info = [[NSBundle mainBundle] infoDictionary];
            NSString *bid = info[@"CFBundleIdentifier"];
            if (![bid hasPrefix:@"com.google.ios.youtube"]) return;
            NSArray *names = @[
        @"GIPFeedback",
        @"GIPSpeechController",
        @"GTMHTTPFetcher",
        @"GTMOAuth2Authentication",
        @"GTMOAuth2SignIn",
        @"GTMOAuth2SignInInternal",
        @"GTMOAuth2ViewControllerTouch",
        @"KUDeviceAuthorizer",
        @"MLPassThroughProxy",
        @"MLPlayer",
        @"SSOAuthorizationImpl",
        @"SSOIdentityPrivate",
        @"SSOInterfaceController",
        @"SSOKeychain",
        @"SSOLoginScopedAuthorization",
        @"SSOOAuth2SignIn",
        @"SSOProfileSource",
        @"SSOService",
        @"SSOSignInViewController",
        @"YTApiaryDeviceAuthenticator",
        @"YTApiaryRequestFactory",
        @"YTBaseApiaryService",
        @"YTBaseInnerTubeService",
        @"YTBaseNetworkService",
        @"YTBaseService",
        @"YTBaseSubtitlesController",
        @"YTC4TabbedHeaderView",
        @"YTC4TabbedHeaderViewController",
        @"YTCaptionService",
        @"YTChannelParser",
        @"YTChannelViewController",
        @"YTClientConfiguration",
        @"YTCommentBaseCellController",
        @"YTCommentPageParser",
        @"YTCommentParser",
        @"YTCommentThreadCellController",
        @"YTCommentsFeedTableSectionController",
        @"YTCompactSuggestedVideoCell",
        @"YTCompactVideoCell",
        @"YTCompactVideoView",
        @"YTDeviceAuthorizer",
        @"YTDeviceRegistrationService",
        @"YTDistillerCommentsFeedSectionController",
        @"YTDistillerDataSource",
        @"YTDistillerService",
        @"YTEditLightweightVideoViewController",
        @"YTEditVideoViewController",
        @"YTElementsCellController",
        @"YTEventsFeedController",
        @"YTGDataRequest",
        @"YTGDataRequestFactory",
        @"YTGDataService",
        @"YTGlobalConfig",
        @"YTGuideFeedController",
        @"YTIdentity",
        @"YTInnerTubeCollectionViewController",
        @"YTItemListHeader",
        @"YTPBStreamingData",
        @"YTPage",
        @"YTPageParser",
        @"YTPlayer",
        @"YTPlayerController",
        @"YTPlayerService",
        @"YTPlayerViewController",
        @"YTPlaylistParser",
        @"YTSectionController",
        @"YTSectionListController",
        @"YTSectionListViewController",
        @"YTSettings",
        @"YTSettingsTableController",
        @"YTSettingsViewController",
        @"YTShelfSectionController",
        @"YTSlimVideoMetadataCell",
        @"YTSlimVideoMetadataCellController",
        @"YTSplashScreenViewController",
        @"YTStream",
        @"YTSubscriptionParser",
        @"YTSubtitlesController",
        @"YTSubtitlesParser",
        @"YTSubtitlesService",
        @"YTSuggestedVideoCell",
        @"YTTBParser",
        @"YTUIUtils",
        @"YTUserProfileParser",
        @"YTUtils",
        @"YTVideo",
        @"YTVideoInfoCell",
        @"YTVideoInfoCell_iPhone",
        @"YTVideoInfoLeftView_iPad",
        @"YTVideoListView",
        @"YTVideoMetadataCellController",
        @"YTVideoParser",
        @"YTVideoStatsService",
        @"YTVideosFeedController",
        @"YTWatchNextResultsViewController",
        @"YTWatchViewController_iPhone"
            ];
            NSMutableArray *missing = [NSMutableArray array];
            for (NSString *n in names) if (!NSClassFromString(n)) [missing addObject:n];
            BOOL apiary = NSClassFromString(@"YTBaseApiaryService") != nil || NSClassFromString(@"YTBaseInnerTubeService") != nil;
            BOOL bridge = apiary && NSClassFromString(@"YTVideosFeedController") == nil;
            NSLog(@"[TubeReplacer] diag: YouTube %@ (build %@, %@) on iOS %@, bridge=%d, %lu of %lu classes missing: %@",
                  info[@"CFBundleShortVersionString"], info[@"CFBundleVersion"], bid, [[UIDevice currentDevice] systemVersion], bridge,
                  (unsigned long)[missing count], (unsigned long)[names count], [missing componentsJoinedByString:@" "]);
            if ([bid isEqualToString:@"com.google.ios.youtubemusic"]) {
                // ReTube 1.6: what the Music app is made of, so one log shows whether the 3.x path applies
                NSMutableArray *have = [NSMutableArray array], *lack = [NSMutableArray array];
                for (NSString *n in @[ @"YTBaseInnerTubeService", @"YTBaseApiaryService", @"YTInnerTubeRequestor", @"YTMInnerTubeRequestor", @"YTGRPCFetcherService",
                                       @"YTIMusicCarouselShelfRenderer", @"YTIMusicTwoRowItemRenderer", @"YTIMusicResponsiveListItemRenderer", @"YTIMusicShelfRenderer",
                                       @"YTIMusicListVideoRenderer", @"YTIMusicNarrowVideoRenderer", @"YTIMusicWideVideoRenderer", @"YTIWatchNextResponse", @"YTINextResponse",
                                       @"YTIBrowseResponse", @"YTISearchResponse", @"YTIPlayerResponse" ])
                    [(NSClassFromString(n) ? have : lack) addObject:n];
                Class svc = NSClassFromString(@"YTBaseInnerTubeService");
                BOOL v15 = svc && class_getInstanceMethod(svc, NSSelectorFromString(@"performHTTPRequest:service:withIdentity:dataBlock:errorBlock:retryEnabled:nilIdentityIsSignedOut:"));
                NSLog(@"[TubeReplacer] music: diag: transport(service:)=%d have=%@ missing=%@", v15, [have componentsJoinedByString:@" "], [lack componentsJoinedByString:@" "]);
            }
        } @catch (NSException *e) {}
    }
}
