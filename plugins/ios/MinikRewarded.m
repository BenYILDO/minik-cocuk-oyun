// Linked only in the AdMob demo build. No real ad unit or publisher account.
#import <UIKit/UIKit.h>
#import <GoogleMobileAds/GoogleMobileAds.h>
#import <UserMessagingPlatform/UserMessagingPlatform.h>

@interface MinikRewarded : NSObject <GADFullScreenContentDelegate>
@property(nonatomic,strong) GADRewardedAd *ad;
@property(nonatomic) BOOL earned;
@property(nonatomic) BOOL presenting;
@end

@implementation MinikRewarded
static MinikRewarded *current;
static int result;

+ (BOOL)available {
    NSString *app = [NSBundle.mainBundle objectForInfoDictionaryKey:@"GADApplicationIdentifier"];
    return [app isEqualToString:@"ca-app-pub-3940256099942544~1458002511"];
}

+ (int)takeResult {
    @synchronized(self) {
        int value = result;
        result = 0;
        return value;
    }
}

- (void)finish:(int)value {
    @synchronized(MinikRewarded.class) {
        if (current != self) return;
        result = value;
        self.ad = nil;
        current = nil;
    }
}

+ (BOOL)beginReward {
    @synchronized(self) {
        if (current || result || ![self available]) return NO;
        MinikRewarded *request = [MinikRewarded new];
        current = request;
        dispatch_async(dispatch_get_main_queue(), ^{ [request start]; });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 45 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            if (!request.presenting) [request finish:-1];
        });
        return YES;
    }
}

- (UIViewController *)presenter {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive ||
            ![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) return window.rootViewController;
        }
    }
    return nil;
}

- (void)start {
    GADRequestConfiguration *config = GADMobileAds.sharedInstance.requestConfiguration;
    config.ageRestrictedTreatment = GADAgeRestrictedTreatmentChild;
    config.maxAdContentRating = GADMaxAdContentRatingGeneral;
    UMPRequestParameters *params = [UMPRequestParameters new];
    params.tagForUnderAgeOfConsent = YES;
    [UMPConsentInformation.sharedInstance requestConsentInfoUpdateWithParameters:params
        completionHandler:^(NSError *error) {
            if (current != self) return;
            if (error || !UMPConsentInformation.sharedInstance.canRequestAds ||
                UMPConsentInformation.sharedInstance.privacyOptionsRequirementStatus == UMPPrivacyOptionsRequirementStatusRequired) {
                [self finish:-1];
                return;
            }
            [GADMobileAds.sharedInstance startWithCompletionHandler:^(GADInitializationStatus *status) {
                if (current == self) [self loadReward];
            }];
        }];
}

- (void)loadReward {
    [GADRewardedAd loadWithAdUnitID:@"ca-app-pub-3940256099942544/1712485313"
        request:[GADRequest request] completionHandler:^(GADRewardedAd *ad, NSError *error) {
            if (current != self) return;
            UIViewController *vc = [self presenter];
            if (error || !ad || !vc || vc.presentedViewController) {
                [self finish:-1];
                return;
            }
            self.ad = ad;
            self.presenting = YES;
            ad.fullScreenContentDelegate = self;
            __weak MinikRewarded *weakSelf = self;
            [ad presentFromRootViewController:vc userDidEarnRewardHandler:^{ weakSelf.earned = YES; }];
        }];
}

- (void)adDidDismissFullScreenContent:(id<GADFullScreenPresentingAd>)ad {
    [self finish:self.earned ? 1 : -2];
}

- (void)ad:(id<GADFullScreenPresentingAd>)ad didFailToPresentFullScreenContentWithError:(NSError *)error {
    [self finish:-1];
}
@end
