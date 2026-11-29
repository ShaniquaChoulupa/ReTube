// signin12.x
// TubeReplacer - cookie based sign-in for YouTube 12.x.
//
// 12.x replaced GTMOAuth2Authentication / GTMOAuth2SignInInternal with SSOLoginScopedAuthorization and
// SSOOAuth2SignIn. signin.x emulates a web session on the old classes; this does the same for the
// new ones (the hooks only attach when those classes exist).

#include <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <UIKit/UIKit.h>
#import <CommonCrypto/CommonDigest.h>
#include "appheaders.h"
#include "general.h"
#include "Translators/TRJSONUtils.h"

@interface SSOLoginScopedAuthorization : NSObject
- (NSString *)userEmail; - (void)setUserEmail:(NSString *)v;
- (NSString *)userID; - (void)setUserID:(NSString *)v;
- (void)setCode:(NSString *)v;
- (void)setAccessToken:(NSString *)v;
- (void)setRefreshToken:(NSString *)v;
- (void)setExpirationDate:(NSDate *)v;
- (void)tr_fillAccountInfo:(NSMutableDictionary *)p;
- (void)setParameters:(NSDictionary *)p;
@end

@interface NSObject (TRSignIn12)
- (id)authorization;
- (id)authorizationURL;
- (void)setAuthorizationURL:(NSURL *)u;
- (id)delegate;
- (void)authCodeObtained;
- (void)generateSelectAccountPageWithSID:(NSString *)sid hsid:(NSString *)hsid ssid:(NSString *)ssid sapisid:(NSString *)sapisid;
@end

static const char kTRParamsKey;
static NSString *const kTRDummy = @"this value shouldn't be seen. if you see this in a request, ping @Preloading with the request sent!";

// UIWebView (<= 13) or WKWebView (14 with enableWebKit); both take loadHTMLString:baseURL:
static id TRSignInWebView(id delegate) {
    @try {
        if ([delegate respondsToSelector:@selector(wkWebView)]) { id w = [delegate performSelector:@selector(wkWebView)]; if (w) return w; }
        if ([delegate respondsToSelector:@selector(webView)]) return [delegate performSelector:@selector(webView)];
        return [delegate valueForKey:@"webView"];
    } @catch (NSException *e) { return nil; }
}

static NSString *TRFormEncode(NSString *s) {
    NSString *r = (NSString *)CFURLCreateStringByAddingPercentEscapes(NULL, (CFStringRef)(s ?: @""), NULL, CFSTR("!*'();:@&=+$,/?%#[]"), kCFStringEncodingUTF8);
    return [r autorelease];
}

// the account fields shared by the cookie jar, the keychain and the request signer
static NSMutableDictionary *TRParams(id auth) {
    NSMutableDictionary *d = objc_getAssociatedObject(auth, &kTRParamsKey);
    if (!d) { d = [NSMutableDictionary dictionary]; objc_setAssociatedObject(auth, &kTRParamsKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    return d;
}

// The account's cookie fields are also kept in the app's own plist: after a relaunch the identity comes back from the
// keychain without them on some versions (13.37), and every request then went out anonymous.
static NSString *TRAccountPath(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/dev.preloading.tubereplacer.account.plist"]; }
static BOOL TRAccountComplete(NSDictionary *p) {
    for (NSString *k in @[@"SID", @"HSID", @"SSID", @"SAPISID", @"DATASYNC_ID"]) if (![p[k] isKindOfClass:[NSString class]] || ![p[k] length]) return NO;
    return YES;
}
static void TRSaveAccount(NSDictionary *p) {
    if (!TRAccountComplete(p)) return;
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSString *k in p) if ([p[k] isKindOfClass:[NSString class]]) d[k] = p[k];
    [d writeToFile:TRAccountPath() atomically:YES];
}
static NSDictionary *TRSavedAccount(void) { return [NSDictionary dictionaryWithContentsOfFile:TRAccountPath()]; }

// a stand-alone authorizer built from the saved copy, for requests made before the app's own identity is ready
id TRSavedAccountAuth(void) {
    static id fallback = nil;
    NSDictionary *saved = TRSavedAccount();
    if (!TRAccountComplete(saved)) return nil;
    Class C = NSClassFromString(@"SSOLoginScopedAuthorization");
    if (!C) return nil;
    if (!fallback) fallback = [[C alloc] init];
    if (![[TRParams(fallback) objectForKey:@"SID"] length]) [TRParams(fallback) addEntriesFromDictionary:saved];
    return fallback;
}

static void TRMarkSignedIn(id auth) {
    NSMutableDictionary *p = TRParams(auth);
    @try {
        [auth setAccessToken:kTRDummy];
        [auth setRefreshToken:kTRDummy];
        [auth setExpirationDate:[NSDate dateWithTimeIntervalSinceNow:100000000]];
        if ([p[@"userEmail"] length]) [auth setUserEmail:p[@"userEmail"]];
        NSString *uid = [p[@"userID"] length] ? p[@"userID"] : p[@"DATASYNC_ID"];
        if ([uid length]) [auth setUserID:uid];
    } @catch (NSException *e) { NSLog(@"[TubeReplacer] signin12: mark failed %@", e); }
}

extern NSDictionary *gTRLastAccountParams;

%hook SSOLoginScopedAuthorization

%new
-(NSMutableDictionary*)parameters { return TRParams(self); }

%new
-(void)setParameters:(NSDictionary*)params {
    NSMutableDictionary *p = TRParams(self);
    [p removeAllObjects];
    if ([params isKindOfClass:[NSDictionary class]]) [p addEntriesFromDictionary:params];
    { NSDictionary *old = gTRLastAccountParams; gTRLastAccountParams = [p copy]; [old release]; }
    TRMarkSignedIn(self);
    TRSaveAccount(p);
}

%new
-(void)setKeysForResponseDictionary:(NSDictionary*)dict {
    [TRParams(self) addEntriesFromDictionary:dict];
    TRMarkSignedIn(self);
}

%new
-(NSString*)sid { return TRParams(self)[@"SID"]; }
%new
-(NSString*)hsid { return TRParams(self)[@"HSID"]; }
%new
-(NSString*)ssid { return TRParams(self)[@"SSID"]; }
%new
-(NSString*)sapisid { return TRParams(self)[@"SAPISID"]; }
%new
-(NSString*)sidcc { return TRParams(self)[@"SIDCC"]; }
%new
-(NSString*)datasyncID { return TRParams(self)[@"DATASYNC_ID"]; }
%new
-(NSString*)channelID { return TRParams(self)[@"CHANNEL_ID"]; }
%new
-(NSString*)pageID { return TRParams(self)[@"PAGE_ID"]; }
%new
-(NSString*)loginInfo { return TRParams(self)[@"LOGIN_INFO"]; }

-(BOOL)canAuthorize {
    NSMutableDictionary *p = TRParams(self);
    if (!TRAccountComplete(p) && [p count]) {   // restored without the cookie fields: fill them from the saved copy
        NSDictionary *saved = TRSavedAccount();
        if (TRAccountComplete(saved)) { for (NSString *k in saved) if (![p[k] length]) p[k] = saved[k]; TRMarkSignedIn(self); }
    }
    return [p[@"SID"] length] && [p[@"HSID"] length] && [p[@"SSID"] length] && [p[@"SAPISID"] length] && [p[@"DATASYNC_ID"] length];
}

-(BOOL)shouldRefreshAccessToken { return NO; }

%new
-(NSString*)persistenceResponseString {
    NSDictionary *p = TRParams(self);
    NSMutableDictionary *data = [NSMutableDictionary dictionary];
    for (NSString *k in @[@"SID", @"HSID", @"SSID", @"SAPISID", @"SIDCC", @"DATASYNC_ID", @"CHANNEL_ID", @"PAGE_ID", @"LOGIN_INFO", @"userEmail", @"fullName", @"avatar"])
        if ([p[k] length]) data[k] = p[k];
    if ([p[@"DATASYNC_ID"] length]) data[@"userID"] = p[@"DATASYNC_ID"];
    data[@"refresh_token"] = kTRDummy;
    data[@"access_token"] = kTRDummy;
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *k in data) [parts addObject:[NSString stringWithFormat:@"%@=%@", TRFormEncode(k), TRFormEncode(data[k])]];
    return [parts componentsJoinedByString:@"&"];
}

%new
-(BOOL)authorizeNSRequest:(NSMutableURLRequest **)request {
    NSMutableDictionary *p = TRParams(self);
    if (!TRAccountComplete(p)) {
        NSMutableArray *missing = [NSMutableArray array];
        for (NSString *k in @[@"SID", @"HSID", @"SSID", @"SAPISID", @"DATASYNC_ID"]) if (![p[k] length]) [missing addObject:k];
        NSDictionary *saved = TRSavedAccount();
        NSLog(@"[TubeReplacer] signin12: account fields missing [%@] (have %lu), %@", [missing componentsJoinedByString:@","], (unsigned long)[p count], TRAccountComplete(saved) ? @"restoring from the saved copy" : @"no saved copy");
        if (TRAccountComplete(saved)) { for (NSString *k in saved) if (![p[k] length]) p[k] = saved[k]; TRMarkSignedIn(self); }
    }
    NSString *sid = p[@"SID"], *hsid = p[@"HSID"], *ssid = p[@"SSID"], *sapisid = p[@"SAPISID"];
    NSString *sidcc = p[@"SIDCC"], *datasyncID = p[@"DATASYNC_ID"], *pageID = p[@"PAGE_ID"], *loginInfo = p[@"LOGIN_INFO"];
    if (![hsid length] || ![ssid length] || ![sapisid length] || ![sid length] || ![datasyncID length] || !*request) return NO;
    [*request setHTTPShouldHandleCookies:NO];
    NSMutableString *cookie = [NSMutableString stringWithFormat:@"hideBrowserUpgradeBox=true; HSID=%@; SSID=%@; SAPISID=%@; __Secure-3PAPISID=%@; SID=%@", hsid, ssid, sapisid, sapisid, sid];
    if ([sidcc length]) [cookie appendFormat:@"; SIDCC=%@", sidcc];
    if ([loginInfo length]) [cookie appendFormat:@"; LOGIN_INFO=%@", loginInfo];
    [*request setValue:cookie forHTTPHeaderField:@"Cookie"];
    NSURL *u = [*request URL];
    long now = (long)[[NSDate date] timeIntervalSince1970];
    NSString *toHash = nil;
    for (NSString *c in [datasyncID componentsSeparatedByString:@"||"]) if ([c length]) toHash = c;
    NSString *src = [NSString stringWithFormat:@"%@ %ld %@ %@://%@", toHash, now, sapisid, [u scheme], [u host]];
    NSData *sd = [src dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t dg[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1([sd bytes], (CC_LONG)[sd length], dg);
    NSMutableString *hex = [NSMutableString string];
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) [hex appendFormat:@"%02x", dg[i]];
    [*request setValue:[NSString stringWithFormat:@"SAPISIDHASH %ld_%@_u", now, hex] forHTTPHeaderField:@"Authorization"];
    [*request setValue:[NSString stringWithFormat:@"%@://%@", [u scheme], [u host]] forHTTPHeaderField:@"Origin"];
    if ([pageID length]) {
        [*request setValue:@"0" forHTTPHeaderField:@"X-Goog-AuthUser"];
        [*request setValue:pageID forHTTPHeaderField:@"X-Goog-PageId"];
    }
    return YES;
}

// 13.x: handler-style authorization, handler(error)
-(void)authorizeRequest:(NSMutableURLRequest*)request completionHandler:(void (^)(NSError *))handler {
    NSError *err = nil;
    if (![(id)self authorizeNSRequest:&request])
        err = [NSError errorWithDomain:@"com.google.sso" code:-1001 userInfo:nil];
    if (handler) handler(err);
}

// delegate-style authorization (some callers still use it directly)
-(void)authorizeRequest:(NSMutableURLRequest*)request delegate:(id)delegate didFinishSelector:(SEL)sel {
    NSError *err = nil;
    if (![(id)self authorizeNSRequest:&request])
        err = [NSError errorWithDomain:@"com.google.sso" code:-1001 userInfo:nil];
    if (delegate && sel) ((void (*)(id, SEL, id, id, id))objc_msgSend)(delegate, sel, self, request, err);
}

// "token fetch": the cookies are the credentials, so the only thing left to learn is who the account is
%new
-(void)tr_fillAccountInfo:(NSMutableDictionary*)params {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://m.youtube.com/getAccountSwitcherEndpoint"]];
    NSString *pageId = params[@"PAGE_ID"];
    NSMutableString *cookie = [NSMutableString stringWithFormat:@"hideBrowserUpgradeBox=true; HSID=%@; SSID=%@; SAPISID=%@; __Secure-3PAPISID=%@; SID=%@", params[@"HSID"], params[@"SSID"], params[@"SAPISID"], params[@"SAPISID"], params[@"SID"]];
    if ([params[@"SIDCC"] length]) [cookie appendFormat:@"; SIDCC=%@", params[@"SIDCC"]];
    [req setValue:cookie forHTTPHeaderField:@"Cookie"];
    params[@"userEmail"] = @"invalid@email.address";
    NSURLResponse *rsp = nil; NSError *err = nil;
    NSData *raw = [NSURLConnection sendSynchronousRequest:req returningResponse:&rsp error:&err];
    if (err || ![raw length]) { NSLog(@"[TubeReplacer] signin12: account info failed: %@", err); return; }
    NSData *clean = raw;
    const unsigned char *b = [raw bytes];
    if ([raw length] >= 5 && b[0] == ')' && b[1] == ']' && b[2] == '}' && b[3] == '\'' && b[4] == '\n') clean = [NSData dataWithBytes:b + 5 length:[raw length] - 5];
    id json = [NSJSONSerialization JSONObjectWithData:clean options:NSJSONReadingMutableContainers error:nil];
    NSDictionary *hdr = [TRJSONUtils dictFromJSON:json keyPath:@"data.actions[0].getMultiPageMenuAction.menu.multiPageMenuRenderer.sections[0].accountSectionListRenderer.header.googleAccountHeaderRenderer"];
    NSString *email = hdr[@"email"][@"simpleText"], *name = hdr[@"name"][@"simpleText"];
    if ([email length]) { params[@"userEmail"] = email; params[@"email"] = email; }
    if ([name length]) params[@"fullName"] = name;
    NSArray *accounts = [TRJSONUtils arrayFromJSON:json keyPath:@"data.actions[0].getMultiPageMenuAction.menu.multiPageMenuRenderer.sections[0].accountSectionListRenderer.contents[0].accountItemSectionRenderer.contents"];
    for (NSDictionary *a in accounts) {
        NSString *ap = [TRJSONUtils stringFromJSON:a keyPath:@"accountItem.serviceEndpoint.selectActiveIdentityEndpoint.supportedTokens[0].pageIdToken"];
        if ((!ap && ![pageId length]) || [ap isEqualToString:pageId]) {
            NSString *photo = [TRJSONUtils stringFromJSON:a keyPath:@"accountItem.accountPhoto.thumbnails[0].url"];
            if (photo) params[@"avatar"] = photo;
            break;
        }
    }
}

-(id)beginTokenFetchWithDelegate:(id)delegate didFinishSelector:(SEL)sel {
    NSLog(@"[TubeReplacer] signin12: token fetch (datasync=%@)", [TRParams(self) objectForKey:@"DATASYNC_ID"]);
    if ([[TRParams(self) objectForKey:@"DATASYNC_ID"] length]) return nil; // already complete: also the refresh path
    SSOLoginScopedAuthorization *me = [(id)self retain];
    id dg = [delegate retain];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://m.youtube.com/feed/library?app=mobile"]];
    NSDictionary *p0 = TRParams(self);
    NSMutableString *cookie = [NSMutableString stringWithFormat:@"hideBrowserUpgradeBox=true; HSID=%@; SSID=%@; SAPISID=%@; __Secure-3PAPISID=%@; SID=%@", p0[@"HSID"], p0[@"SSID"], p0[@"SAPISID"], p0[@"SAPISID"], p0[@"SID"]];
    if ([p0[@"LOGIN_INFO"] length]) [cookie appendFormat:@"; LOGIN_INFO=%@", p0[@"LOGIN_INFO"]];
    if ([p0[@"SIDCC"] length]) [cookie appendFormat:@"; SIDCC=%@", p0[@"SIDCC"]];
    [req setValue:cookie forHTTPHeaderField:@"Cookie"];
    [req setValue:@"https://accounts.google.com/" forHTTPHeaderField:@"Referer"];
    if ([p0[@"PAGE_ID"] length]) { [req setValue:@"0" forHTTPHeaderField:@"X-Goog-AuthUser"]; [req setValue:p0[@"PAGE_ID"] forHTTPHeaderField:@"X-Goog-PageId"]; }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSURLResponse *rsp = nil; NSError *err = nil;
        NSData *data = [NSURLConnection sendSynchronousRequest:req returningResponse:&rsp error:&err];
        NSMutableDictionary *params = [NSMutableDictionary dictionaryWithDictionary:TRParams(me)];
        NSString *html = [data length] ? [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease] : nil;
        NSString *datasync = nil, *channel = nil;
        if (html) {
            NSRange r = [html rangeOfString:@"\"datasyncId\":\""];
            if (r.location != NSNotFound) {
                NSUInteger s = r.location + r.length;
                NSRange e = [html rangeOfString:@"\"," options:0 range:NSMakeRange(s, [html length] - s)];
                if (e.location != NSNotFound) datasync = [html substringWithRange:NSMakeRange(s, e.location - s)];
            }
            NSRange endR = [html rangeOfString:@"\\x22,\\x22webPageType\\x22:\\x22WEB_PAGE_TYPE_CHANNEL\\x22" options:NSBackwardsSearch];
            if (endR.location != NSNotFound) {
                NSRange sr = [html rangeOfString:@"\\/channel\\/" options:NSBackwardsSearch range:NSMakeRange(0, endR.location)];
                if (sr.location != NSNotFound) {
                    NSInteger is = sr.location + sr.length, il = endR.location - is;
                    if (il > 0) channel = [[html substringWithRange:NSMakeRange(is, il)] stringByReplacingOccurrencesOfString:@"\\/" withString:@"/"];
                }
            }
            if (!channel) {
                NSRange f = [html rangeOfString:@"\"url\":\"/channel/"];
                if (f.location != NSNotFound) {
                    NSUInteger s = f.location + f.length;
                    NSRange e = [html rangeOfString:@"/videos\"" options:0 range:NSMakeRange(s, [html length] - s)];
                    if (e.location != NSNotFound) channel = [html substringWithRange:NSMakeRange(s, e.location - s)];
                }
            }
        }
        NSLog(@"[TubeReplacer] signin12: library page %lu bytes err=%@ datasync=%@ channel=%@", (unsigned long)[data length], err, datasync, channel);
        NSError *outErr = err;
        if ([datasync length]) {
            params[@"DATASYNC_ID"] = datasync; params[@"userID"] = datasync;
            if ([channel length]) params[@"CHANNEL_ID"] = channel;
            NSLog(@"[TubeReplacer] signin12: reading account details");
            [me tr_fillAccountInfo:params];
            NSLog(@"[TubeReplacer] signin12: account details email=%@ name=%@", params[@"userEmail"], params[@"fullName"]);
            for (NSHTTPCookie *c in [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:[NSURL URLWithString:@"https://www.youtube.com"]])
                if ([c.name isEqualToString:@"SIDCC"]) params[@"SIDCC"] = c.value;
            outErr = nil;
        } else if (!outErr) {
            outErr = [NSError errorWithDomain:@"com.google.sso" code:-1002 userInfo:@{ NSLocalizedDescriptionKey: @"Could not read the account." }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            NSLog(@"[TubeReplacer] signin12: token fetch done err=%@, calling the sign-in delegate", outErr);
            if (!outErr) [me setParameters:params];
            if (dg && sel) ((void (*)(id, SEL, id, id, id))objc_msgSend)(dg, sel, me, nil, outErr);
            [dg release]; [me release];
        });
    });
    return nil;
}

%end

static BOOL TRProcessSignInCookies(id signIn, id cookieStorage, NSArray *extra) {
    NSURL *url = [NSURL URLWithString:@"https://m.youtube.com/ytscframe"];
    NSArray *cookies = [cookieStorage cookiesForURL:url];
    if ([extra count]) {   // 14.x WebKit sign-in: the cookies come from WKWebView, not the shared jar
        NSMutableDictionary *byName = [NSMutableDictionary dictionary];
        for (NSHTTPCookie *c in cookies) byName[[c name]] = c;
        for (NSHTTPCookie *c in extra) {
            if (![c isKindOfClass:[NSHTTPCookie class]]) continue;
            NSString *d = [c domain] ?: @"";
            if ([d rangeOfString:@"youtube"].location == NSNotFound && [d rangeOfString:@"google"].location == NSNotFound) continue;
            byName[[c name]] = c;
        }
        cookies = [byName allValues];
    }
    NSHTTPCookie *sid = nil, *hsid = nil, *ssid = nil, *sapisid = nil, *sidcc = nil, *logininfo = nil, *pageid = nil;
    for (NSHTTPCookie *c in cookies) {
        NSString *n = [c name];
        if ([n isEqual:@"SID"]) sid = c;
        else if ([n isEqual:@"HSID"]) hsid = c;
        else if ([n isEqual:@"SSID"]) ssid = c;
        else if ([n isEqual:@"SAPISID"] || [n isEqual:@"__Secure-3PAPISID"]) sapisid = c;
        else if ([n isEqual:@"SIDCC"]) sidcc = c;
        else if ([n isEqual:@"LOGIN_INFO"]) logininfo = c;
        else if ([n isEqual:@"tubereplacer_account_selected"]) pageid = c;
    }
    {
        NSMutableArray *names = [NSMutableArray array];
        for (NSHTTPCookie *c in cookies) [names addObject:[c name]];
        NSLog(@"[TubeReplacer] signin12: cookiesChanged: %lu cookies for ytscframe [%@] SID=%d HSID=%d SSID=%d SAPISID=%d selected=%d",
              (unsigned long)[cookies count], [names componentsJoinedByString:@","], sid != nil, hsid != nil, ssid != nil, sapisid != nil, pageid != nil);
    }
    if (!(sid && hsid && ssid && sapisid)) return NO;
    if (!pageid) {
        id webView = TRSignInWebView([signIn delegate]);
        NSURL *curURL = [webView respondsToSelector:@selector(request)] ? [[webView request] URL] : ([webView respondsToSelector:@selector(URL)] ? [webView URL] : nil);
        if (![[curURL absoluteString] isEqualToString:@"https://m.youtube.com/ytscframe?tubereplacer_next_login=1"]) {
            NSLog(@"[TubeReplacer] signin12: cookies ready, showing the account selector");
            [webView loadHTMLString:@"Loading..." baseURL:[NSURL URLWithString:@"https://m.youtube.com/ytscframe?tubereplacer_next_login=1"]];
            [signIn generateSelectAccountPageWithSID:[sid value] hsid:[hsid value] ssid:[ssid value] sapisid:[sapisid value]];
        }
        return NO;
    }
    NSString *pageValue = [pageid value];
    if ([pageValue isEqualToString:@"None"]) pageValue = nil;
    NSMutableDictionary *code = [@{ @"SID": [sid value], @"HSID": [hsid value], @"SSID": [ssid value], @"SAPISID": [sapisid value] } mutableCopy];
    if (pageValue) code[@"PAGE_ID"] = pageValue;
    if ([logininfo value]) code[@"LOGIN_INFO"] = [logininfo value];
    if ([sidcc value]) code[@"SIDCC"] = [sidcc value];
    NSLog(@"[TubeReplacer] signin12: account chosen (page %@)", pageValue ?: @"main");
    id auth = [signIn authorization];
    [auth setKeysForResponseDictionary:code];
    [code release];
    [signIn authCodeObtained];
    [cookieStorage deleteCookie:sid];
    return YES;
}

// ---- the "Choose an account" page: robust account discovery ----
static BOOL gTRSelFallback = NO;
static void TRCollectAccountItemsInto(id n, NSMutableArray *out, int depth) {
    if (depth > 24) return;
    if ([n isKindOfClass:[NSDictionary class]]) {
        if ([n[@"accountItem"] isKindOfClass:[NSDictionary class]]) { [out addObject:n]; return; }
        for (id k in n) TRCollectAccountItemsInto(n[k], out, depth + 1);
    } else if ([n isKindOfClass:[NSArray class]]) { for (id e in n) TRCollectAccountItemsInto(e, out, depth + 1); }
}
static NSArray *TRCollectAccountItems(id json) { NSMutableArray *a = [NSMutableArray array]; TRCollectAccountItemsInto(json, a, 0); return a; }
static NSString *TRYouTubeCookieHeader(NSString *sid, NSString *hsid, NSString *ssid, NSString *sapisid) {
    NSMutableDictionary *m = [NSMutableDictionary dictionaryWithObjectsAndKeys:@"true", @"hideBrowserUpgradeBox", hsid ?: @"", @"HSID", ssid ?: @"", @"SSID", sapisid ?: @"", @"SAPISID", sapisid ?: @"", @"__Secure-3PAPISID", sid ?: @"", @"SID", nil];
    for (NSString *u in @[ @"https://m.youtube.com/ytscframe", @"https://www.youtube.com/", @"https://accounts.google.com/" ]) {
        for (NSHTTPCookie *c in [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:[NSURL URLWithString:u]]) {
            NSString *n = [c name]; NSString *v = [c value];
            if ([n length] && [v length] && ![n isEqual:@"tubereplacer_account_selected"] && !m[n]) m[n] = v;
        }
    }
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *k in m) [parts addObject:[NSString stringWithFormat:@"%@=%@", k, m[k]]];
    return [parts componentsJoinedByString:@"; "];
}
static NSString *TRSapisidHash(NSString *sapisid, NSString *origin) {
    long now = (long)[[NSDate date] timeIntervalSince1970];
    NSData *sd = [[NSString stringWithFormat:@"%ld %@ %@", now, sapisid, origin] dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t dg[CC_SHA1_DIGEST_LENGTH]; CC_SHA1([sd bytes], (CC_LONG)[sd length], dg);
    NSMutableString *hex = [NSMutableString string];
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) [hex appendFormat:@"%02x", dg[i]];
    return [NSString stringWithFormat:@"SAPISIDHASH %ld_%@", now, hex];
}

%hook SSOOAuth2SignIn

%new
-(void)generateSelectAccountPageWithSID:(NSString*)sid hsid:(NSString*)hsid ssid:(NSString*)ssid sapisid:(NSString*)sapisid {
  NSMutableURLRequest *request;
  if (gTRSelFallback) { // the mobile switcher page gave no accounts: ask the web accounts list instead
    NSString *origin = @"https://www.youtube.com";
    request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://www.youtube.com/youtubei/v1/account/accounts_list?prettyPrint=false&key=AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"]];
    [request setHTTPMethod:@"POST"];
    [request setHTTPBody:[NSJSONSerialization dataWithJSONObject:@{ @"context": @{ @"client": @{ @"clientName": @"WEB", @"clientVersion": @"2.20241001.00.00", @"hl": @"en" } } } options:0 error:nil]];
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:origin forHTTPHeaderField:@"Origin"];
    [request setValue:origin forHTTPHeaderField:@"X-Origin"];
    [request setValue:TRSapisidHash(sapisid, origin) forHTTPHeaderField:@"Authorization"];
    [request setValue:@"0" forHTTPHeaderField:@"X-Goog-AuthUser"];
  } else {
    request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://m.youtube.com/getAccountSwitcherEndpoint"]];
    [request setValue:TRSapisidHash(sapisid, @"https://m.youtube.com") forHTTPHeaderField:@"Authorization"];
    [request setValue:@"https://m.youtube.com" forHTTPHeaderField:@"Origin"];
  }
  [request setHTTPShouldHandleCookies:NO];
  [request setValue:TRYouTubeCookieHeader(sid, hsid, ssid, sapisid) forHTTPHeaderField:@"Cookie"];

  [NSURLConnection sendAsynchronousRequest:request 
                                      queue:[NSOperationQueue mainQueue] 
                          completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
      NSString *htmlString = @"";
      if (error) {
          htmlString = [NSString stringWithFormat:@"<html><body>Something went wrong. %@", error];
          NSLog(@"Error: %@", error.localizedDescription);
      } else {
          const char *rawBytes = (const char *)[data bytes]; NSUInteger skip = ([data length] > 5 && rawBytes[0] == ')') ? 5 : 0;
          NSData *cleanData = [NSData dataWithBytes:rawBytes + skip length:[data length] - skip];
          NSDictionary *json = [NSJSONSerialization JSONObjectWithData:cleanData options:NSJSONReadingMutableContainers error:nil];

          NSArray *accounts = [TRJSONUtils arrayFromJSON:json keyPath:@"data.actions[0].getMultiPageMenuAction.menu.multiPageMenuRenderer.sections[0].accountSectionListRenderer.contents[0].accountItemSectionRenderer.contents"];

          NSArray *generic = TRCollectAccountItems(json);
          NSLog(@"[TubeReplacer] signin12: account switcher%@ http=%ld bytes=%lu path=%lu generic=%lu keys=%@", gTRSelFallback ? @" (accounts_list)" : @"", (long)([response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0), (unsigned long)[data length], (unsigned long)[accounts count], (unsigned long)[generic count], [json isKindOfClass:[NSDictionary class]] ? [[json allKeys] componentsJoinedByString:@","] : @"(not json)");
          if (![accounts count]) accounts = generic;
          if (![accounts count] && !gTRSelFallback) { gTRSelFallback = YES; [self generateSelectAccountPageWithSID:sid hsid:hsid ssid:ssid sapisid:sapisid]; return; }
          gTRSelFallback = NO;
          // int index = -1;
          
          NSMutableString *allAccountsHTML = [[NSMutableString alloc] init];
          for (NSDictionary *account in accounts) {
              if (![TRJSONUtils stringFromJSON:account keyPath:@"accountItem.accountName.simpleText"]) continue;
              NSLog(@"account -> %@", account);
              // index++;

              NSString *pageId = [TRJSONUtils stringFromJSON:account keyPath:@"accountItem.serviceEndpoint.selectActiveIdentityEndpoint.supportedTokens[0].pageIdToken.pageId"];
              if (!pageId) {
                pageId = @"None";
              }

              NSString *accountElement = [NSString stringWithFormat:@"<li class=\"active-session-account\">"
                                  "<button onclick=\"javascript:selectAccount('%@')\">"
                                  "<img class=\"account-image\" alt=\"\" src=\"%@\">" // photo
                                  "<span class=\"account-name\">%@</span>" // name
                                  "<span class=\"account-email\">%@</span>" // handle
                                  "</button>"
                                  "</li>", 
                                  pageId,
                                  [TRJSONUtils stringFromJSON:account keyPath:@"accountItem.accountPhoto.thumbnails[0].url"],
                                  [TRJSONUtils stringFromJSON:account keyPath:@"accountItem.accountName.simpleText"],
                                  [TRJSONUtils stringFromJSON:account keyPath:@"accountItem.channelHandle.simpleText"]
              ];

              [allAccountsHTML appendString:accountElement];
          }
          if (![allAccountsHTML length]) {
              // ReTube 1.7: nothing could be read from Google's answer (it changed before and may again): still let the sign-in go on with the
              // main account. The button sets the "account chosen" cookie itself and goes on, with none of the extra web request.
              [allAccountsHTML appendString:@"<li class=\"active-session-account\"><button onclick=\"document.cookie='tubereplacer_account_selected=None'; window.location.href='https://www.youtube.com/ytscframe';\">"
                                  "<span class=\"account-name\">Continue</span><span class=\"account-email\">Use your main account</span></button></li>"];
              NSLog(@"[TubeReplacer] signin12: no accounts could be read from the answer, offering the main account");
          }
          NSError *err = nil;
          NSString *baseHTML = [NSString stringWithContentsOfFile:@"/Library/Application Support/TubeReplacer/account_selector.html" encoding:NSUTF8StringEncoding error:&err];
          if (![baseHTML length]) {
              NSLog(@"[TubeReplacer] signin12: account_selector.html could not be read (%@), using a plain page", err);
              baseHTML = @"<html><head><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"></head><body><h2>Choose an account</h2><ol>{{ SPECIAL_TUBEREPLACER_ACCOUNTS_FIELD }}</ol>"
                         "<script>function selectAccount(id){ document.cookie='tubereplacer_account_selected='+id; window.location.href='https://www.youtube.com/ytscframe'; }</script></body></html>";
          }
          htmlString = [baseHTML stringByReplacingOccurrencesOfString:@"{{ SPECIAL_TUBEREPLACER_ACCOUNTS_FIELD }}" withString:allAccountsHTML];


          htmlString = [htmlString stringByReplacingOccurrencesOfString:@"{{ SPECIAL_TUBEREPLACER_SIDCC_FIELD }}" withString:allAccountsHTML]; // hack!
        }

        // gets rid of some... problematic cookies for setting profile.
        NSHTTPCookieStorage *browserCookies = [NSHTTPCookieStorage sharedHTTPCookieStorage];
        NSArray<NSHTTPCookie*> *urlCookies = [browserCookies cookiesForURL:[NSURL URLWithString:@"https://m.youtube.com/ytscframe"]];

        for (NSHTTPCookie* cookie in urlCookies) {
            NSString *cookieName = [cookie name];
            if ([cookieName isEqual:@"SID"]) {
                continue;
            }
            if ([cookieName isEqual:@"HSID"]) {
                continue;
            }
            if ([cookieName isEqual:@"SSID"]) {
                continue;
            }
            if ([cookieName isEqual:@"SAPISID"]) {
                continue;
            }
            if ([cookieName isEqual:@"SIDCC"]) {
                continue;
            }
            if ([cookieName isEqual:@"__Secure-3PAPISID"]) { // same value as sapisid
                continue;
            }
            if ([cookieName isEqual:@"tubereplacer_account_selected"]) {
                continue;
            }
            if ([cookieName isEqual:@"LOGIN_INFO"]) {
                continue;
            }
            [browserCookies deleteCookie:cookie];
        }

        // render
        id webView = TRSignInWebView([(id)self delegate]);
        [webView loadHTMLString:htmlString baseURL:[NSURL URLWithString:@"https://m.youtube.com/ytscframe?tubereplacer_next_login=1"]];
  }];

  


}

-(BOOL)cookiesChanged:(id)cookieStorage {
    return TRProcessSignInCookies(self, cookieStorage, nil);
}

// 13.x: the sign-in screen hands over the cookie array and looks for an oauth_code cookie itself
-(void)cookiesDidUpdate:(id)cookies {
    TRProcessSignInCookies(self, [NSHTTPCookieStorage sharedHTTPCookieStorage], [cookies isKindOfClass:[NSArray class]] ? cookies : nil);
}

-(void)authCodeObtained {
    if ([[self valueForKey:@"_hasHandledCallback"] boolValue]) return;
    [self setValue:@YES forKey:@"_hasHandledCallback"];
    NSLog(@"[TubeReplacer] signin12: fetching account details");
    ((id (*)(id, SEL, id, SEL))objc_msgSend)([(id)self authorization], NSSelectorFromString(@"beginTokenFetchWithDelegate:didFinishSelector:"), self, NSSelectorFromString(@"auth:finishedWithFetcher:error:"));
}

-(void)auth:(id)a finishedWithFetcher:(id)f error:(NSError*)e {
    NSLog(@"[TubeReplacer] signin12: auth:finishedWithFetcher err=%@", e);
    %orig;
    NSLog(@"[TubeReplacer] signin12: auth:finishedWithFetcher returned");
}

-(void)invokeFinalCallbackWithError:(NSError*)e {
    NSLog(@"[TubeReplacer] signin12: final callback err=%@ delegate=%@", e, [(id)self delegate]);
    %orig;
    NSLog(@"[TubeReplacer] signin12: final callback returned");
}

-(void)startSigningIn {
    // 12.x's auth advice has no URL we can set (it is built from the dead server's answer), so the
    // sign-in is pointed at the YouTube web login here
    NSLog(@"[TubeReplacer] signin12: start signing in (advice url: %@)", [(id)self authorizationURL]);
    [(id)self setAuthorizationURL:[NSURL URLWithString:@"https://accounts.google.com/ServiceLogin?service=youtube&uilel=3&passive=true&continue=https://m.youtube.com/ytscframe&app=m&hl=en&next=%2F&hl=en&flowName=WebLiteSignIn"]];
    %orig;
}

%end

%hook SSOSignInViewController

-(BOOL)webView:(UIWebView*)wv shouldStartLoadWithRequest:(NSURLRequest*)req navigationType:(int)t {
    NSLog(@"[TubeReplacer] signin12: web load %@", [[req URL] absoluteString]);
    return %orig;
}
-(void)webViewDidFinishLoad:(UIWebView*)wv {
    NSLog(@"[TubeReplacer] signin12: web finished %@", [[[wv request] URL] absoluteString]);
    %orig;
}
-(void)webView:(UIWebView*)wv didFailLoadWithError:(NSError*)e {
    NSLog(@"[TubeReplacer] signin12: web failed %@", e);
    %orig;
}

// start every sign-in from a clean browser, like GTMOAuth2ViewControllerTouch does in signin.x
-(void)viewWillAppear:(BOOL)animated {
    NSHTTPCookieStorage *storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    for (NSString *u in @[@"https://m.youtube.com/", @"https://accounts.youtube.com/", @"https://accounts.google.com/"])
        for (NSHTTPCookie *c in [[storage cookiesForURL:[NSURL URLWithString:u]] copy]) [storage deleteCookie:c];
    NSLog(@"[TubeReplacer] signin12: sign-in screen");
    %orig;
}

%end

%hook SSOSignInViewController
-(void)signIn:(id)si finishedWithAuth:(id)a error:(NSError*)e {
    NSLog(@"[TubeReplacer] signin12: view controller signIn:finishedWithAuth err=%@", e);
    %orig;
    NSLog(@"[TubeReplacer] signin12: view controller signIn:finishedWithAuth returned");
}
%end

%hook SSOService
-(BOOL)writeAndAuthorizeIdentity:(id)ident outputIdentity:(id*)out error:(NSError**)err {
    NSLog(@"[TubeReplacer] signin12: writeAndAuthorizeIdentity %@", ident);
    BOOL r = %orig;
    NSLog(@"[TubeReplacer] signin12: writeAndAuthorizeIdentity -> %d err=%@", r, err ? *err : nil);
    return r;
}
-(BOOL)updateKeychainForIdentity:(id)ident error:(NSError**)err {
    BOOL r = %orig;
    NSLog(@"[TubeReplacer] signin12: updateKeychain -> %d err=%@", r, err ? *err : nil);
    return r;
}
-(void)markIdentityAsSelected:(id)ident {
    NSLog(@"[TubeReplacer] signin12: markIdentityAsSelected");
    %orig;
}
-(void)postIdentityListChangedNotificationWithUserInfo:(id)ui {
    NSLog(@"[TubeReplacer] signin12: identity list changed");
    %orig;
}
%end

%hook SSOIdentityPrivate
-(void)signIn:(id)si finishedWithAuth:(id)a error:(NSError*)e {
    NSLog(@"[TubeReplacer] signin12: identity signIn:finishedWithAuth err=%@ email=%@", e, [a respondsToSelector:@selector(userEmail)] ? [a userEmail] : nil);
    %orig;
    NSLog(@"[TubeReplacer] signin12: identity signIn:finishedWithAuth returned");
}
-(void)requestTokenForScopes:(id)sc clientID:(id)cid extraParameters:(id)ex callback:(id)cb callbackQueue:(id)q {
    NSLog(@"[TubeReplacer] signin12: identity requestTokenForScopes %@ client=%@", sc, cid);
    %orig;
}
-(void)requestTokenForService:(id)svc callback:(id)cb {
    NSLog(@"[TubeReplacer] signin12: identity requestTokenForService %@", svc);
    %orig;
}
-(void)writeLibraryAccessToken {
    NSLog(@"[TubeReplacer] signin12: writeLibraryAccessToken");
    %orig;
    NSLog(@"[TubeReplacer] signin12: writeLibraryAccessToken returned");
}
%end

@interface NSObject (TRIface)
- (id)signInContext;
- (id)signInCallback;
@end

%hook SSOInterfaceController
-(void)service:(id)svc willBeginSignInWithCallback:(id)cb {
    NSLog(@"[TubeReplacer] signin12: willBeginSignIn callback=%@ context=%@", cb, [(id)self signInContext]);
    %orig;
    NSLog(@"[TubeReplacer] signin12: willBeginSignIn done; context callback=%@", [[(id)self signInContext] signInCallback]);
}
-(void)service:(id)svc startSignInWithAuthAdvice:(id)advice callback:(id)cb {
    NSLog(@"[TubeReplacer] signin12: startSignInWithAuthAdvice(callback) code=%@ uri=%@", [advice valueForKey:@"adviceCode"], [advice valueForKey:@"URI"]);
    %orig;
}
-(void)service:(id)svc startSignInWithAuthAdvice:(id)advice {
    NSLog(@"[TubeReplacer] signin12: startSignInWithAuthAdvice context=%@ callback=%@ code=%@", [(id)self signInContext], [[(id)self signInContext] signInCallback], [advice valueForKey:@"adviceCode"]);
    %orig;
}
-(id)signInViewControllerWithService:(id)svc completionHandler:(id)h {
    NSLog(@"[TubeReplacer] signin12: creating sign-in view controller handler=%@", h);
    return %orig;
}
%end

// 12.x: say why an InnerTube call failed (the app only shows a generic message)
%hook YTBaseInnerTubeService
-(void)processErrorResponseWithRequestState:(id)state error:(NSError*)error {
    NSLog(@"[TubeReplacer] innertube error: %@", error);
    %orig;
}
%end

// 13.37 / 14: the sign-in screen is a WKWebView with a non persistent data store. That store is only readable
// through WKHTTPCookieStore (iOS 11+), and the tweak's account selector page and cookie swap were written for the
// UIWebView of 12.x / 13.02 (shared cookie jar), which the app still has: ask for that one.
%hook SSOConfiguration
-(BOOL)enableWebKit { return NO; }
%end

// 14.x moved the sign-in advice, token and cookie requests into SSORPCService. Without an answer here the app asks
// Google's real server, which sends the modern login page that old iOS web views cannot run (Next does nothing).
%hook SSORPCService
-(void)requestAuthAdviceReauthenticating:(id)a service:(id)s callback:(void (^)(id, NSError *))callback {
    NSLog(@"[TubeReplacer] signin12: rpc auth advice requested (14.x), answering locally");
    id advice = [[NSClassFromString(@"SSOAuthAdvice") alloc] init];
    [advice setValue:[NSURL URLWithString:@"https://accounts.google.com/ServiceLogin?service=youtube&uilel=3&passive=true&continue=https://m.youtube.com/ytscframe&app=m&hl=en&next=%2F&hl=en&flowName=WebLiteSignIn"] forKey:l(@"URI")];
    [advice setValue:@(2) forKey:l(@"adviceCode")];
    [advice setValue:@"ChIiEAiDoPbg0jIQ-tua6twzGCESAzAuMQ" forKey:l(@"clientState")];
    @try { [NSClassFromString(@"SSOKeychain") setAuthAdviceState:@"ChIiEAiDoPbg0jIQ-tua6twzGCESAzAuMQ" error:nil]; } @catch (NSException *e) {}
    void (^cb)(id, NSError *) = [callback copy];
    dispatch_async(dispatch_get_main_queue(), ^{ if (cb) cb(advice, nil); [cb release]; [advice release]; });
}
-(void)requestTokenForIdentity:(id)ident scopes:(id)sc clientID:(id)cid extraParameters:(id)ex callback:(id)cb callbackQueue:(id)q {
    NSLog(@"[TubeReplacer] signin12: rpc token request scopes=%@ client=%@", sc, cid);
    %orig;
}
-(void)requestCookiesForIdentity:(id)ident targetURLs:(id)urls callback:(id)cb {
    NSLog(@"[TubeReplacer] signin12: rpc cookies request %@", urls);
    %orig;
}
-(void)exchangeAuthorizationCode:(id)code verifier:(id)v callback:(id)cb {
    NSLog(@"[TubeReplacer] signin12: rpc code exchange");
    %orig;
}
%end

// The signed-in cookies are the credentials and there is no token server to refresh against, so a failed refresh
// or an "invalid grant" must not forget the account (13.37 would mark it as needing re-authentication, which is
// what logged the account out again after every launch).
%hook SSOService
// YouTube Studio: signing in a picked identity asks Google for new auth advice (a dead server), fails and drops back to the
// "sign in" screen. The keychain identity already holds the signed-in cookies, so treat it as signed in straight away.
-(void)signInIdentity:(id)ident callback:(id)cb {
    if ([[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.google.ios.ytcreator"] && ident && cb) {
        NSLog(@"[TubeReplacer] signin12: Studio signInIdentity %@ -> signed in locally", ident);
        @try { SEL ms = NSSelectorFromString(@"markIdentityAsSignedIn:updateAuthAdvice:"); if ([self respondsToSelector:ms]) ((void (*)(id, SEL, id, BOOL))objc_msgSend)(self, ms, ident, NO); } @catch (NSException *e) { NSLog(@"[TubeReplacer] signin12: markIdentityAsSignedIn threw %@", e); }
        void (^c)(id, id) = [[cb copy] autorelease];
        dispatch_async(dispatch_get_main_queue(), ^{ c(ident, nil); });
        return;
    }
    %orig;
}
-(void)handleInvalidGrantForAuth:(id)auth {
    NSLog(@"[TubeReplacer] signin12: ignoring invalid grant for %@", [auth respondsToSelector:@selector(userEmail)] ? [auth userEmail] : auth);
}
-(void)accessTokenRefreshFailed:(id)note {
    NSLog(@"[TubeReplacer] signin12: ignoring failed token refresh %@", [note respondsToSelector:@selector(userInfo)] ? [note userInfo] : note);
}
-(void)finishEmbeddedSignInWithAuth:(id)auth expectedEmail:(id)email error:(NSError*)err callback:(id)cb {
    NSLog(@"[TubeReplacer] signin12: finishEmbeddedSignIn err=%@ email=%@", err, email);
    %orig;
}
%end

%hook SSOKeychain
+(id)identitiesForConfiguration:(id)cfg error:(NSError**)err {
    id r = %orig;
    NSLog(@"[TubeReplacer] signin12: keychain identities: %lu err=%@", (unsigned long)[r count], err ? *err : nil);
    return r;
}
%end

// The account switcher's "Manage accounts" row: 10.x takes it as an argument of startSwitchAccount, 11 - 13 from this configuration flag
%hook SSOConfiguration
-(BOOL)enableManageOptionInAccountSelector { return YES; }
%end
%hook SSOAccountSelectorViewController
-(BOOL)disableAccountManagement { return NO; }
// 11.x reads the instance variable behind disableAccountManagement directly, so decide at this level (not while removing accounts)
-(BOOL)shouldShowAccountManagerOption {
    if ([self respondsToSelector:@selector(isRemoving)] && ((BOOL (*)(id, SEL))objc_msgSend)(self, @selector(isRemoving))) return %orig;
    return YES;
}
%end
%hook SSOInterfaceController
-(void)startSwitchAccount:(id)ident completed:(id)cb {
    SEL withManage = NSSelectorFromString(@"startSwitchAccount:showManageOption:completed:");
    if ([self respondsToSelector:withManage]) { ((void (*)(id, SEL, id, BOOL, id))objc_msgSend)(self, withManage, ident, YES, cb); return; }
    %orig;
}
%end

// ======================================================================================
// ReTube 1.7: YouTube 14.x, "does not bring me to the lite login".
// The hooks above give the sign-in screen the lite login address, but each app version finds that address its own way
// (12.x / 13.x: startSigningIn, 14.x: SSORPCService, anything else: Google's own answer, which is the modern login page that
// old iOS web views cannot run: Next does nothing). Whatever the way, the page ends up in a web view as a plain request, so the
// request itself is swapped here: Google's sign-in address without the lite flow name becomes the lite login. Only the first
// load is touched (a request without a body, a Google accounts address that has none of the lite markers).
// ======================================================================================
static NSString *const kTRLiteLoginURL = @"https://accounts.google.com/ServiceLogin?service=youtube&uilel=3&passive=true&continue=https://m.youtube.com/ytscframe&app=m&hl=en&next=%2F&hl=en&flowName=WebLiteSignIn";
static NSURLRequest *TRLiteLoginRequest(NSURLRequest *req) {
    @try {
        NSURL *u = [req URL];
        if (![[u host] isEqualToString:@"accounts.google.com"]) return req;
        NSString *abs = [u absoluteString];
        if ([abs rangeOfString:@"WebLiteSignIn"].location != NSNotFound) return req;
        if ([[req HTTPBody] length]) return req;
        NSString *path = [u path] ?: @"";
        if (!([path hasPrefix:@"/ServiceLogin"] || [path hasPrefix:@"/signin"] || [path hasPrefix:@"/v3/signin"] || [path hasPrefix:@"/o/oauth2"] || [path hasPrefix:@"/AccountChooser"])) return req;
        NSLog(@"[TubeReplacer] signin12: sign-in page %@ -> lite login", abs);
        return [NSURLRequest requestWithURL:[NSURL URLWithString:kTRLiteLoginURL]];
    } @catch (NSException *e) { return req; }
}

%group TRLiteWebUI
%hook UIWebView
-(void)loadRequest:(NSURLRequest *)request { %orig(TRLiteLoginRequest(request)); }
%end
%end

%group TRLiteWebWK
%hook WKWebView
-(id)loadRequest:(NSURLRequest *)request { return %orig(TRLiteLoginRequest(request)); }
%end
%end

%ctor {
    @autoreleasepool {
        %init;
        if (NSClassFromString(@"SSOSignInViewController") || NSClassFromString(@"SSORPCService")) {
            %init(TRLiteWebUI);
            if (NSClassFromString(@"WKWebView")) { %init(TRLiteWebWK); }
            NSLog(@"[TubeReplacer] signin12: lite login enforcement installed (UIWebView%@)", NSClassFromString(@"WKWebView") ? @" + WKWebView" : @"");
        }
    }
}
