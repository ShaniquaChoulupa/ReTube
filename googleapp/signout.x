// Sign-out: forget the account the tweak keeps on its own (see TRClearAccountState in innertube.x).
#import <Foundation/Foundation.h>

extern void TRClearAccountState(void);
extern void TRKeychainMirrorWipe(void);

%hook YTIdentityController
-(void)signOut { TRClearAccountState(); %orig; }
-(void)signOutWithError:(id)error { TRClearAccountState(); %orig; }
%end

%hook YTDefaultIdentityStrategy
-(void)signOutWithTransaction:(id)t withError:(id)e { TRClearAccountState(); %orig; }
%end

%hook YTInlineIdentityStrategy
-(void)signOutWithTransaction:(id)t withError:(id)e { TRClearAccountState(); %orig; }
%end

%hook YTInlineSignInController
-(void)dismissAndSignOut { TRClearAccountState(); %orig; }
%end

// 10.x - 13.x: the account selector's "remove / sign out" ends in SSOKeychain removeIdentity: (class method)
%hook SSOKeychain
+(BOOL)removeIdentity:(id)ident error:(NSError **)err {
    BOOL r = %orig;
    NSLog(@"[TubeReplacer] sign-out: SSOKeychain removeIdentity -> %d", r);
    TRClearAccountState(); TRKeychainMirrorWipe();
    return r;
}
+(BOOL)deleteIdentity:(id)ident restricted:(BOOL)restricted error:(NSError **)err {
    BOOL r = %orig;
    NSLog(@"[TubeReplacer] sign-out: SSOKeychain deleteIdentity -> %d", r);
    TRClearAccountState(); TRKeychainMirrorWipe();
    return r;
}
%end

%hook SSOAccountSelectorViewController
-(void)removeIdentityDidConfirm:(id)x { NSLog(@"[TubeReplacer] sign-out: account removal confirmed"); %orig; }
-(void)singleAppSignOutButtonDidTap:(id)x { NSLog(@"[TubeReplacer] sign-out: sign-out button tapped"); %orig; }
%end

%hook SSOService
-(void)forgetIdentity:(id)ident callback:(id)cb { NSLog(@"[TubeReplacer] sign-out: SSOService forgetIdentity"); TRClearAccountState(); TRKeychainMirrorWipe(); %orig; }
%end
%hook SSOInterfaceController
-(void)accountSelector:(id)sel removeIdentity:(id)ident callback:(id)cb { NSLog(@"[TubeReplacer] sign-out: accountSelector removeIdentity"); %orig; }
%end
%hook SSOAccountSelectorViewController
-(void)removeIdentity:(id)x { NSLog(@"[TubeReplacer] sign-out: removeIdentity tapped"); %orig; }
-(void)confirmRemoveIdentity:(id)x { NSLog(@"[TubeReplacer] sign-out: confirmRemoveIdentity"); %orig; }
%end
%hook SSOIdentityPrivate
-(void)revokeToken:(id)x { NSLog(@"[TubeReplacer] sign-out: revokeToken"); %orig; }
%end

// 10.x/11.x: the account switcher's sign-out row reports "switched to nobody" and the app ends up in -unAuthenticate
%hook YTUserAuthenticator
-(void)unAuthenticate { NSLog(@"[TubeReplacer] sign-out: YTUserAuthenticator unAuthenticate"); TRClearAccountState(); %orig; }
%end

// YouTube Music / Gaming: other sign-out entry points
%hook YTMIdentityStrategy
-(void)signOutWithTransaction:(id)t withError:(id)e { NSLog(@"[TubeReplacer] sign-out: YTMIdentityStrategy"); TRClearAccountState(); %orig; }
%end
%hook YTIdentityController
-(void)forceSignOutFromError:(id)e forID:(id)i { NSLog(@"[TubeReplacer] sign-out: forceSignOut (music)"); TRClearAccountState(); %orig; }
-(void)forceSignOutFromError:(id)e { NSLog(@"[TubeReplacer] sign-out: forceSignOut (gaming)"); TRClearAccountState(); %orig; }
%end
%hook YTInlineSignInViewController
-(void)didTapSignOut { NSLog(@"[TubeReplacer] sign-out: inline sign-in sign out tapped"); TRClearAccountState(); %orig; }
%end
%hook YTGAccountView
-(void)didTapSignOut { NSLog(@"[TubeReplacer] sign-out: gaming account sign out tapped"); TRClearAccountState(); %orig; }
%end

%ctor { NSLog(@"[TubeReplacer] 2.0.294 loaded (sign-out hooks)"); }
