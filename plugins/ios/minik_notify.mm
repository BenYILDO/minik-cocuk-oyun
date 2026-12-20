// MinikNotify - Godot 4.x iOS plugin: local notifications through UNUserNotificationCenter.
// Singleton "MinikNotify" with the same API as the Android plugin:
//   schedule(id:int, title:String, body:String, delay_s:int)
//   cancel(id:int), cancelAll(), requestPermission(), hasPermission() -> bool
// Local notifications need no push entitlement, so they work with a free Apple ID.

#import <Foundation/Foundation.h>
#import <UserNotifications/UserNotifications.h>

#include "core/config/engine.h"
#include "core/object/class_db.h"
#include "core/object/object.h"
#include "core/string/ustring.h"

// The optional class is compiled by Xcode, outside the Godot static library.
@protocol MinikAdsBridge
+ (BOOL)available;
+ (BOOL)beginReward;
+ (int)takeResult;
@end

static Class<MinikAdsBridge> ads_bridge() {
	return (Class<MinikAdsBridge>)NSClassFromString(@"MinikRewarded");
}

static bool g_notify_granted = false;

static NSString *to_ns(const String &s) {
	return [NSString stringWithUTF8String:s.utf8().get_data()];
}

static void refresh_permission() {
	[[UNUserNotificationCenter currentNotificationCenter] getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
		g_notify_granted = settings.authorizationStatus == UNAuthorizationStatusAuthorized ||
				settings.authorizationStatus == UNAuthorizationStatusProvisional;
		NSLog(@"MinikNotify: authorization status=%ld granted=%d", (long)settings.authorizationStatus, g_notify_granted);
	}];
}

class MinikNotify : public Object {
	GDCLASS(MinikNotify, Object);

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("hasDemoAds"), &MinikNotify::has_demo_ads);
		ClassDB::bind_method(D_METHOD("beginReward"), &MinikNotify::begin_reward);
		ClassDB::bind_method(D_METHOD("takeResult"), &MinikNotify::take_result);
		ClassDB::bind_method(D_METHOD("schedule", "id", "title", "body", "delay_seconds"), &MinikNotify::schedule);
		ClassDB::bind_method(D_METHOD("cancel", "id"), &MinikNotify::cancel);
		ClassDB::bind_method(D_METHOD("cancelAll"), &MinikNotify::cancel_all);
		ClassDB::bind_method(D_METHOD("requestPermission"), &MinikNotify::request_permission);
		ClassDB::bind_method(D_METHOD("hasPermission"), &MinikNotify::has_permission);
	}

public:
	bool has_demo_ads() { return [ads_bridge() available]; }
	bool begin_reward() { return [ads_bridge() beginReward]; }
	int take_result() { return [ads_bridge() takeResult]; }

	void schedule(int p_id, const String &p_title, const String &p_body, int p_delay) {
		UNMutableNotificationContent *content = [[UNMutableNotificationContent alloc] init];
		content.title = to_ns(p_title);
		content.body = to_ns(p_body);
		content.sound = [UNNotificationSound defaultSound];
		NSTimeInterval delay = p_delay < 1 ? 1 : p_delay;
		UNTimeIntervalNotificationTrigger *trigger = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:delay repeats:NO];
		NSString *ident = [NSString stringWithFormat:@"minik_%d", p_id];
		UNNotificationRequest *req = [UNNotificationRequest requestWithIdentifier:ident content:content trigger:trigger];
		[[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:req withCompletionHandler:^(NSError *error) {
			if (error != nil) {
				NSLog(@"MinikNotify: schedule %@ failed: %@", ident, error);
			} else {
				NSLog(@"MinikNotify: scheduled %@ in %.0fs", ident, delay);
			}
		}];
	}

	void cancel(int p_id) {
		NSString *ident = [NSString stringWithFormat:@"minik_%d", p_id];
		[[UNUserNotificationCenter currentNotificationCenter] removePendingNotificationRequestsWithIdentifiers:@[ ident ]];
		[[UNUserNotificationCenter currentNotificationCenter] removeDeliveredNotificationsWithIdentifiers:@[ ident ]];
	}

	void cancel_all() {
		[[UNUserNotificationCenter currentNotificationCenter] removeAllPendingNotificationRequests];
		[[UNUserNotificationCenter currentNotificationCenter] removeAllDeliveredNotifications];
		NSLog(@"MinikNotify: cancelAll");
	}

	void request_permission() {
		UNAuthorizationOptions opts = UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge;
		[[UNUserNotificationCenter currentNotificationCenter] requestAuthorizationWithOptions:opts
																			  completionHandler:^(BOOL granted, NSError *error) {
																				  g_notify_granted = granted;
																				  NSLog(@"MinikNotify: permission granted=%d error=%@", granted, error);
																			  }];
	}

	bool has_permission() {
		refresh_permission(); // async refresh for the next call
		return g_notify_granted;
	}
};

static MinikNotify *g_minik_notify = nullptr;

void minik_notify_init() {
	NSLog(@"MinikNotify: plugin init");
	g_minik_notify = memnew(MinikNotify);
	Engine::get_singleton()->add_singleton(Engine::Singleton("MinikNotify", g_minik_notify));
	refresh_permission();
}

void minik_notify_deinit() {
	NSLog(@"MinikNotify: plugin deinit");
	if (g_minik_notify) {
		memdelete(g_minik_notify);
		g_minik_notify = nullptr;
	}
}
